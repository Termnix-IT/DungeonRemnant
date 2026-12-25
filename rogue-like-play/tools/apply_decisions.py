"""Carry out what a person decided in the ledger of files to clear away.

The ledger is a CSV (privatedocs/decisions.csv) with these columns:

	id,scope,kind,target,evidence,ai_suggestion,decision,archive_to,note

A tool or an AI may propose rows; only a person fills in `decision`. Rows whose
scope is `repo` and whose decision is DELETE or ARCHIVE are carried out. KEEP,
HOLD, an empty or unknown decision and any other scope are listed and left
alone. Without --apply nothing is changed.

`target` is a file or a folder, written from the repository's root (res://
works too). `archive_to` is a folder (ending in /, or one that exists) to move
it into, or its whole new path.

The run stops, and nothing is changed, when

- --apply is given and `git status --porcelain` is not empty
- a row cannot be read for certain: a missing or repeated id, a path outside
  the repository or in another case, an ARCHIVE without archive_to or onto
  something that exists, targets inside one another
- a file and its .uid or .import are not decided alike (or would be parted)

A row is held back, with those paired with it, when something that stays still
names it: its file name, its uid://, the class_name of a script, or the module
name of a Python script. All that Git has or would take is searched, but for
privatedocs/. A name put together while the game runs cannot be found this
way; read the code that loads such files before deciding.

What Git does not have cannot be brought back, so deleting it also needs
--include-untracked. A tracked file archived to a place Git ignores is taken
out of Git and moved; elsewhere it is `git mv`.

What was carried out goes to privatedocs/decisions_history/ and the rest stays
in the ledger. The exit code is 1 when the run stopped or failed, and 0
otherwise, rows held back or not. Run from the Godot project root:

	python tools/apply_decisions.py
	python tools/apply_decisions.py --apply
	python tools/apply_decisions.py --ignore-refs-in _audit/
"""

from __future__ import annotations

import argparse
import csv
import io
import os
import posixpath
import re
import shutil
import subprocess
import sys
from collections import Counter
from dataclasses import dataclass, field
from datetime import datetime
from pathlib import Path
from urllib.parse import quote

from check_assets import COMPANIONS, PROJECT, REPO, git, ignored

LEDGER = REPO / "privatedocs" / "decisions.csv"
HISTORY = REPO / "privatedocs" / "decisions_history"
COLUMNS = ["id", "scope", "kind", "target", "evidence", "ai_suggestion", "decision", "archive_to", "note"]
ACTIONS = ("DELETE", "ARCHIVE")
# Never searched for names: they hold none.
MEDIA = (".png", ".jpg", ".jpeg", ".webp", ".ogg", ".wav", ".mp3", ".flac", ".ttf", ".otf", ".zip", ".exe", ".pck")
UID = re.compile(rb"uid://[a-z0-9]+")


class Stop(Exception):
	"""The ledger or the repository is not fit to go on with: one line per reason."""


@dataclass(eq=False)
class Row:
	fields: dict[str, str]
	target: str = ""
	destination: str = ""
	files: list[str] = field(default_factory=list)
	partners: list[Row] = field(default_factory=list)
	held: list[str] = field(default_factory=list)

	@property
	def id(self) -> str:
		return self.fields["id"].strip()

	@property
	def decision(self) -> str:
		return self.fields["decision"].strip()

	def new_place(self, path: str) -> str:
		return self.destination + path[len(self.target) :]


# --- The ledger ---


def read_ledger(path: Path) -> tuple[list[str], list[Row], bool]:
	"""Its columns, its rows, and whether it began with a BOM."""
	try:
		raw = path.read_bytes()
		text = raw.decode("utf-8-sig")
	except FileNotFoundError:
		raise Stop([f"台帳がありません: {path}", "1行目に次の見出しを書いたCSVを作ってください: " + ",".join(COLUMNS)])
	except UnicodeDecodeError:
		raise Stop([f"台帳をUTF-8として読めません: {path}（Excelでは「CSV UTF-8」形式で保存してください）"])
	reader = csv.DictReader(io.StringIO(text, newline=""), strict=True)
	columns = list(reader.fieldnames or [])
	lost = [name for name in COLUMNS if name not in columns]
	if lost:
		raise Stop(["台帳に必要な列がありません: " + ", ".join(lost)])
	rows = []
	try:
		for fields in reader:
			if None in fields or None in fields.values():
				raise Stop([f"台帳の{reader.line_num}行目は列の数が合いません（カンマを含む値は \" で囲んでください）"])
			rows.append(Row(fields))
	except csv.Error as error:
		raise Stop([f"台帳の{reader.line_num}行目を読めません: {error}"])
	return columns, rows, raw.startswith(b"\xef\xbb\xbf")


def write_ledger(path: Path, columns: list[str], rows: list[Row], bom: bool, mode: str = "w") -> None:
	with path.open(mode, encoding="utf-8-sig" if bom else "utf-8", newline="") as file:
		writer = csv.DictWriter(file, columns, lineterminator="\n")
		writer.writeheader()
		writer.writerows(row.fields for row in rows)


def why_skipped(row: Row) -> str:
	scope = row.fields["scope"].strip()
	if scope != "repo":
		return f"scope が {scope or '空欄'}"
	if row.decision in ACTIONS:
		return ""
	if row.decision in ("KEEP", "HOLD"):
		return row.decision
	return f"不明な decision「{row.decision}」" if row.decision else "decision が空欄"


# --- What each row means ---


def repo_path(text: str) -> str:
	"""A path of the ledger from the repository's root, with / and no way out."""
	text = text.strip().replace("\\", "/")
	if text.startswith("res://"):
		text = f"{PROJECT.name}/{text[6:]}"
	path = posixpath.normpath(text)
	parts = path.split("/")
	if not text or path == "." or path.startswith("/") or ":" in path or parts[0] == ".." or ".git" in [part.lower() for part in parts]:
		raise ValueError("リポジトリ内のパスではありません")
	root = REPO.resolve()
	real = (root / path).resolve()
	# A link leads elsewhere; another case is not the name Git knows.
	if not real.is_relative_to(root) or real.relative_to(root).as_posix() != path:
		raise ValueError("シンボリックリンクやジャンクションを経由しているか、大文字と小文字が実際の名前と違います")
	return path


def inside(path: str, folder: str) -> bool:
	return path == folder or path.startswith(f"{folder}/")


def files_of(target: str) -> list[str]:
	place = REPO / target
	if not place.is_dir():
		return [target] if place.exists() else []
	return sorted((Path(folder) / name).relative_to(REPO).as_posix() for folder, _, names in os.walk(place) for name in names)


def resolve(rows: list[Row], kept: list[str]) -> list[str]:
	"""Fill in the paths of the rows to carry out; what is wrong with them. `kept` may not be touched."""
	wrong = []
	for row in rows:
		try:
			row.target = repo_path(row.fields["target"])
		except ValueError as error:
			wrong.append(f"[{row.id}] target「{row.fields['target']}」: {error}")
			continue
		if any(inside(row.target, path) or inside(path, row.target) for path in kept):
			wrong.append(f"[{row.id}] 台帳とその履歴は対象にできません: {row.target}")
		row.files = files_of(row.target)
		if row.decision != "ARCHIVE":
			continue
		given = row.fields["archive_to"].strip()
		if not given:
			wrong.append(f"[{row.id}] ARCHIVE なのに archive_to が空欄です: {row.target}")
			continue
		try:
			place = repo_path(given)
		except ValueError as error:
			wrong.append(f"[{row.id}] archive_to「{given}」: {error}")
			continue
		if given.endswith(("/", "\\")) or (REPO / place).is_dir():
			place = f"{place}/{posixpath.basename(row.target)}"
		row.destination = place
		if inside(place, row.target):
			wrong.append(f"[{row.id}] 退避先が対象そのものか、その中にあります: {place}")
		elif (REPO / place).exists():
			wrong.append(f"[{row.id}] 退避先に同じ名前のものがあります: {place}")
	for index, row in enumerate(rows):
		for other in rows[index + 1 :]:
			if row.target and other.target and (inside(row.target, other.target) or inside(other.target, row.target)):
				wrong.append(f"[{row.id}] と [{other.id}] の target が重なっています: {row.target} / {other.target}")
			if row.destination and row.destination.casefold() == other.destination.casefold():
				wrong.append(f"[{row.id}] と [{other.id}] の退避先が同じです: {row.destination}")
	return wrong


def pair(rows: list[Row], every: list[Row]) -> list[str]:
	"""Tie each file to its .uid and .import; the pairs that are not decided alike."""
	owner = {path: row for row in rows for path in row.files}
	written = {row.fields["target"].strip().replace("\\", "/"): row for row in every}
	wrong = []
	for path, row in owner.items():
		own = [path.rsplit(".", 1)[0]] if path.endswith(COMPANIONS) else []
		for other in own + [path + suffix for suffix in COMPANIONS]:
			if not (REPO / other).exists():
				continue
			mate = owner.get(other)
			if mate is None or mate.decision != row.decision:
				listed = mate or written.get(other)
				now = f"、[{listed.id}] で「{listed.decision or '空欄'}」になっています" if listed else "台帳にありません"
				wrong.append(f"[{row.id}] {path} は {row.decision} ですが、対の {other} は{now}。同じ判定にそろえてください")
			elif mate is not row:
				row.partners.append(mate)
				if row.destination and not own and mate.new_place(other) != row.new_place(path) + other[len(path) :]:
					wrong.append(f"[{row.id}] と [{mate.id}] の退避先がそろっていません: {row.new_place(path)} / {mate.new_place(other)}")
	return wrong


# --- Who still names them ---


def named(names: dict[bytes, set[Row]]) -> re.Pattern[bytes] | None:
	"""Finds any of the names standing on its own."""
	if not names:
		return None
	longest_first = sorted(names, key=len, reverse=True)
	return re.compile(rb"(?<![\w-])(?:" + b"|".join(map(re.escape, longest_first)) + rb")(?!\w)", re.IGNORECASE)


def references(rows: list[Row], left_out: list[str]) -> dict[Row, list[tuple[str, str]]]:
	"""(file, "file:line name") for each place in the repository that names a row's files."""
	# Names looked for everywhere, in Godot's own files only, and in Python only.
	names: dict[bytes, set[Row]] = {}
	classes: dict[bytes, set[Row]] = {}
	modules: dict[bytes, set[Row]] = {}

	def add(group: dict[bytes, set[Row]], name: bytes, row: Row) -> None:
		group.setdefault(name.lower(), set()).add(row)

	for row in rows:
		if (REPO / row.target).is_dir():
			add(names, row.target.removeprefix(f"{PROJECT.name}/").encode(), row)
		for path in row.files:
			name = posixpath.basename(path)
			add(names, name.encode(), row)
			add(names, quote(name).encode(), row)
			if name.endswith((".uid", ".import", ".tscn", ".tres")):
				text = (REPO / path).read_bytes()
				# A scene or a resource has its own on the first line; the rest are what it uses.
				own = text if name.endswith(COMPANIONS) else text.split(b"\n", 1)[0]
				for uid in UID.findall(own)[:1]:
					add(names, uid, row)
			elif name.endswith(".gd"):
				for found in re.findall(rb"^\s*(?:@\w+[^\n]*\s)?class_name\s+(\w+)", (REPO / path).read_bytes(), re.MULTILINE):
					add(classes, found, row)
			elif name.endswith(".py"):
				add(modules, name[:-3].encode(), row)

	found: dict[Row, list[tuple[str, str]]] = {row: [] for row in rows}
	groups = [(names, named(names), ""), (classes, named(classes), (".gd", ".tscn", ".tres", ".godot")), (modules, named(modules), ".py")]
	for path in git("ls-files", "-z", "--cached", "--others", "--exclude-standard"):
		if path.lower().endswith(MEDIA) or any(inside(path, folder) for folder in left_out) or not (REPO / path).is_file():
			continue
		text = (REPO / path).read_bytes()
		for group, pattern, suffixes in groups:
			if pattern is None or not path.endswith(suffixes):
				continue
			for match in pattern.finditer(text):
				line = text.count(b"\n", 0, match.start()) + 1
				for row in group[match[0].lower()]:
					found[row].append((path, f"{path}:{line} {match[0].decode('utf-8', 'replace')}"))
	return found


def hold_back(rows: list[Row], tracked: set[str], include_untracked: bool, left_out: list[str]) -> None:
	"""Mark every row that must not be carried out, until no mark leads to another."""
	for row in rows:
		loose = [path for path in row.files if path not in tracked]
		if not (REPO / row.target).exists():
			row.held.append("対象が見つかりません")
		elif row.decision == "DELETE" and (loose or not row.files) and not include_untracked:
			row.held.append(f"Gitが追跡していないため、消すと元に戻せません（{len(loose)}ファイル）。消してよければ --include-untracked を付けてください")
	owner = {path: row for row in rows for path in row.files}
	found = references(rows, left_out)
	again = True
	while again:
		again = False
		for row in rows:
			if row.held:
				continue
			row.held += [f"対の [{mate.id}] を実行できません" for mate in dict.fromkeys(row.partners) if mate.held]
			staying = [place for path, place in found[row] if path not in row.files and (path not in owner or owner[path].held)]
			if staying:
				row.held.append("参照が残っています: " + "、".join(dict.fromkeys(staying[:5])) + (f" ほか{len(staying) - 5}件" if len(staying) > 5 else ""))
			again = again or bool(row.held)


# --- Carrying them out ---


def run_git(*arguments: str) -> None:
	done = subprocess.run(["git", "--literal-pathspecs", *arguments], cwd=REPO, capture_output=True)
	if done.returncode:
		raise OSError(f"git {arguments[0]}: {done.stderr.decode(errors='replace').strip()}")


def way(row: Row, tracked: set[str]) -> str:
	known = any(path in tracked for path in row.files)
	if row.decision == "DELETE":
		return "git rm" if known else "ファイルを削除"
	if not known:
		return "ファイルを移動"
	return "Gitから外して移動" if ignored([row.destination]) else "git mv"


def carry_out(row: Row, how: str) -> None:
	place = REPO / row.target
	if row.decision == "DELETE":
		if how == "git rm":
			run_git("rm", "-r", "-q", "--", row.target)
		# What Git did not have (allowed by --include-untracked).
		if place.is_dir():
			shutil.rmtree(place)
		elif place.exists():
			place.unlink()
		return
	goal = REPO / row.destination
	goal.parent.mkdir(parents=True, exist_ok=True)
	if how == "git mv":
		run_git("mv", "--", row.target, row.destination)
		return
	shutil.move(place, goal)
	if how == "Gitから外して移動":
		run_git("rm", "-r", "-q", "--cached", "--", row.target)


def keep_history(columns: list[str], rows: list[Row], bom: bool) -> Path:
	HISTORY.mkdir(parents=True, exist_ok=True)
	stamp = f"{datetime.now():%Y%m%d_%H%M%S}"
	for extra in ["", *(f"_{number}" for number in range(2, 100))]:
		try:
			write_ledger(HISTORY / f"{stamp}{extra}.csv", columns, rows, bom, "x")
			return HISTORY / f"{stamp}{extra}.csv"
		except FileExistsError:
			continue
	raise OSError(f"履歴を書き込めません: {HISTORY}")


def run(arguments: argparse.Namespace) -> int:
	given: Path = arguments.ledger
	ledger = (given if given.is_absolute() or given.exists() else REPO / given).resolve()
	columns, every, bom = read_ledger(ledger)
	rows = [row for row in every if not why_skipped(row)]
	if arguments.apply:
		dirty = subprocess.run(["git", "status", "--porcelain"], cwd=REPO, capture_output=True, check=True).stdout.decode(errors="replace").splitlines()
		if dirty:
			raise Stop(["commitしていない変更があるため、--apply は実行できません:", *dirty[:10], *(["…"] if len(dirty) > 10 else [])])
		try:
			ledger.open("r+b").close()
		except OSError as error:
			raise Stop([f"台帳に書き込めません（Excelなどで開いていれば閉じてください）: {error}"])

	kept = [path.relative_to(REPO.resolve()).as_posix() for path in (ledger, HISTORY.resolve()) if path.is_relative_to(REPO.resolve())]
	ids = Counter(row.id for row in every)
	wrong = [f"id「{row.id}」が空欄か、ほかの行と重なっています: {row.fields['target']}" for row in rows if not row.id or ids[row.id] > 1]
	wrong += resolve(rows, kept)
	# Pairs are judged by path, so only once every path is certain.
	wrong = wrong or pair(rows, every)
	if wrong:
		raise Stop(wrong)
	tracked = set(git("ls-files", "-z"))
	hold_back(rows, tracked, arguments.include_untracked, ["privatedocs", *(folder.replace("\\", "/").strip("/") for folder in arguments.ignore_refs_in)])

	ready = [(row, way(row, tracked)) for row in rows if not row.held]
	held = [row for row in rows if row.held]
	skipped = [row for row in every if row not in rows]
	print(f"{'実行' if arguments.apply else 'Dry-run（何も変更しません）'}: {ledger}")
	print(f"\n実行対象: {len(ready)}件")
	for row, how in ready:
		print(f"  [{row.id}] {row.decision} {row.target}" + (f" → {row.destination}" if row.destination else "") + f"（{how}）")
	print(f"\nブロック: {len(held)}件")
	for row in held:
		print(f"  [{row.id}] {row.decision} {row.target}")
		for reason in row.held:
			print(f"      {reason}")
	print(f"\nスキップ: {len(skipped)}件")
	for row in skipped:
		print(f"  [{row.id}] {row.fields['target']}（{why_skipped(row)}）")
	if arguments.ignore_refs_in:
		print("\n参照を調べなかった場所: " + "、".join(arguments.ignore_refs_in))
	if ready:
		print("\nファイル名を実行時に組み立てて読む素材は、この検索では見つかりません。読む側のコードも確かめてください。")
	if not arguments.apply or not ready:
		return 0

	done: list[Row] = []
	failure = ""
	for row, how in ready:
		try:
			carry_out(row, how)
		except OSError as error:
			failure = f"[{row.id}] {row.target}: {error}"
			break
		done.append(row)
	if done:
		history = keep_history(columns, done, bom)
		rest = ledger.with_name(ledger.name + ".tmp")
		write_ledger(rest, columns, [row for row in every if row not in done], bom)
		os.replace(rest, ledger)
		print(f"\n適用したID（{len(done)}件）: " + ", ".join(row.id for row in done))
		print(f"履歴: {history}")
	if failure:
		print(f"\n途中で失敗したため、残りは実行していません: {failure}\ngit status で状態を確かめてください。", file=sys.stderr)
		return 1
	counts = Counter(row.decision for row in done)
	what = " and ".join(f"{verb} {counts[action]}" for action, verb in (("DELETE", "delete"), ("ARCHIVE", "archive")) if counts[action])
	print(f"\n推奨コミットメッセージの例:\n\n  chore: {what} unused file{'s' if len(done) > 1 else ''}\n\n  Decided in the ledger: {', '.join(row.id for row in done)}")
	return 0


def main() -> int:
	parser = argparse.ArgumentParser(description="Carry out the DELETE and ARCHIVE rows of the ledger. Changes nothing without --apply.")
	parser.add_argument("ledger", nargs="?", type=Path, default=LEDGER, help="the ledger (default privatedocs/decisions.csv)")
	parser.add_argument("--apply", action="store_true", help="really delete and move")
	parser.add_argument("--include-untracked", action="store_true", help="also delete what Git does not have, for good")
	parser.add_argument("--ignore-refs-in", action="append", default=[], metavar="PATH", help="do not count what this file or folder names (records of the past, such as _audit/)")
	arguments = parser.parse_args()
	sys.stdout.reconfigure(errors="replace")
	sys.stderr.reconfigure(errors="replace")
	try:
		return run(arguments)
	except Stop as stop:
		print("停止しました。何も変更していません。", *(f"  {line}" for line in stop.args[0]), sep="\n", file=sys.stderr)
		return 1


if __name__ == "__main__":
	sys.exit(main())
