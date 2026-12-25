"""Find where the Markdown documents no longer match the repository. Changes nothing.

It reads every Markdown file Git has, or would take, and prints links that lead
nowhere and paths written as code (`game/main.gd`, `res://...`) that no file
answers to. A document under docs/ may begin with a front matter of these four
keys, each of them optional:

	---
	status: active
	verified_at: 2026-12-26
	verified_commit: 2456c94
	covers:
	  - rogue-like-play/combat/
	  - rogue-like-play/data/foes/*.tres
	---

`status` is active, planned or deprecated. `verified_commit` is the commit the
text was last held against, and `covers` the files and folders it describes:
once a commit since then changed one of them, the document is STALE.

Problems (exit code 1):

- a broken link in any document
- in docs/, a path that is gone, unless the document is planned or deprecated
  (those name what is not there yet, or no longer)

Warnings (exit code 0, or 1 with --strict):

- a path that is gone in a document outside docs/ or a deprecated one
- in an active document, words that tell of something removed
- a front matter that cannot be read, or whose commit Git does not know
- a STALE document (exit code 1 with --strict-stale too)

Listed and never counted: planned and deprecated documents, bare names
(`progress.json`), which are often files outside the repository, and what the
records in RECORDS say, since they tell of the past and are not kept up to
date.

Web addresses are not fetched and a link's #heading is not looked up.
Placeholders (<name>, %s) are skipped, and so are paths Git ignores, such as
logs a command writes. A path may be written from the document, the
repository's root or the Godot project's, or be the end of a longer path.

Run from the Godot project root. A report, with the date of each document's
last commit, is written only when asked for; its path is from the repository's
root:

	python tools/check_docs_sync.py
	python tools/check_docs_sync.py --report
	python tools/check_docs_sync.py --report privatedocs/reports/docs_sync_report.md --strict-stale
"""

from __future__ import annotations

import argparse
import posixpath
import re
import subprocess
import sys
from dataclasses import dataclass, field
from datetime import date
from fnmatch import fnmatchcase
from pathlib import Path, PurePosixPath
from urllib.parse import unquote

from check_assets import PROJECT, REPO, git, ignored, report

REPORT = REPO / "privatedocs" / "reports" / "docs_sync_report.md"
DOCS = "docs/"
RECORDS = ("docs/絵の制作記録/", "_audit/")
STATUSES = ("active", "planned", "deprecated")
# Rows printed under one heading; the report has them all.
SHOWN = 20

# Words an active document may still have about something that was taken away.
REMOVED = re.compile(r"廃止|撤去|削除済み|削除した|使わなくなった|今は使っていない|現在は使っていない|旧仕様|deprecated|obsolete", re.IGNORECASE)
FENCE = re.compile(r"^\s*(```|~~~)")
CODE = re.compile(r"(`+)(.+?)\1")
LINK = re.compile(r"\]\(\s*(?:<([^>]*)>|([^\s)]+))[^)]*\)|^\s*\[[^\]]+\]:\s*(\S+)|(?:href|src)=\"([^\"]+)\"")
# Where one path ends and the next begins in a command or a list of them.
SPLIT = re.compile(r"[\s、。，,;；|()（）「」\"'=]+(?![^{]*\})")
SCHEME = re.compile(r"^[a-zA-Z][\w+.-]*:")
SUFFIXES = {".gd", ".gdshader", ".gdshaderinc", ".tscn", ".tres", ".godot", ".cfg", ".py", ".ps1", ".md", ".txt", ".csv", ".json", ".import", ".uid", ".translation", ".png", ".jpg", ".svg", ".ogg", ".wav", ".mp3", ".flac", ".ttf", ".otf"}


@dataclass
class Front:
	"""What a document says of itself."""

	status: str = ""
	verified_at: str = ""
	verified_commit: str = ""
	covers: list[str] = field(default_factory=list)
	wrong: list[str] = field(default_factory=list)
	# How many lines it takes, its two --- included.
	lines: int = 0


def front_matter(lines: list[str]) -> Front:
	"""The least of YAML: `key: value`, and a list of `- item` under covers."""
	front = Front()
	if not lines or lines[0].rstrip() != "---":
		return front
	try:
		front.lines = next(number for number, line in enumerate(lines[1:], 2) if line.rstrip() == "---")
	except StopIteration:
		front.wrong.append("フロントマターを閉じる `---` がない")
		return front
	key = ""
	for number, line in enumerate(lines[1 : front.lines - 1], 2):
		text = re.sub(r"(^|\s)#.*$", "", line).strip()
		if not text:
			continue
		if text.startswith("- ") and key == "covers":
			front.covers.append(text[2:].strip().strip("\"'").replace("\\", "/"))
			continue
		key, colon, value = (part.strip() for part in text.partition(":"))
		value = value.strip("\"'")
		if not colon or key not in ("status", "verified_at", "verified_commit", "covers") or (key == "covers" and value):
			front.wrong.append(f"{number}行目を読めない: `{text}`")
		elif key != "covers":
			setattr(front, key, value)
	if front.status and front.status not in STATUSES:
		front.wrong.append(f"`status: {front.status}` は {'・'.join(STATUSES)} のどれでもない")
	if front.verified_commit and not front.covers:
		front.wrong.append("`verified_commit` があるのに `covers` がない")
	return front


def changed_since(commit: str) -> list[str] | None:
	"""The files commits have changed since that one, or None if Git does not know it."""
	known = subprocess.run(["git", "rev-parse", "--verify", "--quiet", "--end-of-options", commit + "^{commit}"], cwd=REPO, capture_output=True, text=True)
	return None if known.returncode else git("diff", "--name-only", "--no-renames", "-z", f"{known.stdout.strip()}..HEAD")


def covered(path: str, cover: str) -> bool:
	return any(path == whole or path.startswith(f"{whole}/") or fnmatchcase(path, whole) for whole in covers_as(cover))


def covers_as(cover: str) -> list[str]:
	"""A cover may be written from the repository's root or the Godot project's."""
	cover = posixpath.normpath(cover.removeprefix("res://"))
	return [cover, f"{PROJECT.name}/{cover}"]


def expand(text: str) -> list[str]:
	"""a_{b,c}.png as a_b.png and a_c.png."""
	found = re.search(r"\{([^{}]*)\}", text)
	if found is None:
		return [text]
	return [whole for part in found[1].split(",") for whole in expand(text[: found.start()] + part.strip() + text[found.end() :])]


def named_paths(code: str) -> list[str]:
	"""The words of a piece of code that name a file or a folder."""
	paths = []
	for word in SPLIT.split(code):
		word = re.sub(r":\d+$", "", word.removeprefix("res://").removeprefix("./"))
		if not word or SCHEME.match(word) or word.startswith(("/", "~", "$", "-", "..")) or "://" in word:
			continue
		if re.search(r"[<>%\\]|\.\.\.|…", word):
			continue
		for path in expand(word):
			name = posixpath.basename(path)
			stem, suffix = posixpath.splitext(name)
			# `.uid` and `*.import` name a kind of file, not one.
			if (suffix in SUFFIXES and stem.strip("*")) or (path.endswith("/") and path.strip("/*.")):
				paths.append(path)
	return paths


class Tree:
	"""What the repository holds, asked by path the way the documents write them."""

	def __init__(self, files: set[str]) -> None:
		self.files = files
		self.folders = {str(parent) for path in files for parent in PurePosixPath(path).parents}
		self.every = files | {f"{folder}/" for folder in self.folders}

	def holds(self, path: str) -> bool:
		return path in self.files or path.rstrip("/") in self.folders

	def answers(self, path: str, document: str) -> bool:
		if "*" in path:
			return any(fnmatchcase(entry, path) or fnmatchcase(entry, f"*/{path}") for entry in self.every)
		# `_wall.png` is how a family of names ends.
		end = path if path.startswith("_") else f"/{path}"
		return any(self.holds(candidate) for candidate in candidates(path, document)) or any(entry.endswith(end) for entry in self.every)


def candidates(path: str, document: str) -> list[str]:
	return [posixpath.normpath(posixpath.join(base, path)) for base in (posixpath.dirname(document), "", PROJECT.name)]


def read(document: str, lines: list[str], front: Front, tree: Tree) -> tuple[list[str], list[tuple[int, str]], list[str]]:
	"""The broken links (as report rows), the paths nothing answers to (line, path) and the lines about things removed."""
	broken, gone, removed = [], [], []
	fenced = False
	for number, line in enumerate(lines, 1):
		if number <= front.lines:
			continue
		if FENCE.match(line):
			fenced = not fenced
			continue
		codes = [line] if fenced else [found[2] for found in CODE.finditer(line)]
		for path in dict.fromkeys(path for code in codes for path in named_paths(code)):
			if not tree.answers(path, document):
				gone.append((number, path))
		if fenced:
			continue
		word = REMOVED.search(line) if front.status == "active" else None
		if word:
			removed.append(f"`{document}:{number}` 「{word[0]}」")
		for found in LINK.finditer(CODE.sub("", line)):
			target = next(group for group in found.groups() if group is not None)
			path = unquote(target.split("#")[0].split("?")[0])
			if not path or SCHEME.match(target) or target.startswith("//"):
				continue
			if not tree.holds(posixpath.normpath(posixpath.join(posixpath.dirname(document), path))):
				broken.append(f"`{document}:{number}` → `{target}`")
	return broken, gone, removed


def dates(documents: list[str]) -> str:
	"""A table of when each document last changed in Git, the oldest first."""
	changed = {entry[3:] for entry in git("status", "--porcelain", "-z", "--untracked-files=all")}
	rows = []
	for document in documents:
		day = subprocess.run(["git", "log", "-1", "--format=%cs", "--", document], cwd=REPO, capture_output=True, text=True).stdout.strip()
		state = "未commitの変更あり" if document in changed else ""
		age = f"{(date.today() - date.fromisoformat(day)).days}日前" if day else ""
		rows.append((day or "未commit", f"| {day or '未commit'} | {age} | `{document}` | {state} |"))
	return "\n".join(["", "## 文書の更新日（Gitの最終commit日。古い順）", "", "| 更新日 | 経過 | 文書 | 状態 |", "| --- | --- | --- | --- |", *(row for _, row in sorted(rows))]) + "\n"


def show(groups: list[tuple[str, list[str]]]) -> None:
	for heading, rows in groups:
		if rows:
			print(f"{heading}: {len(rows)}件", *(f"  - {row}" for row in rows[:SHOWN]), *([f"  … ほか{len(rows) - SHOWN}件"] if len(rows) > SHOWN else []), sep="\n")


def main() -> int:
	parser = argparse.ArgumentParser(description="Find broken links, missing paths and stale documents among the Markdown files. Changes nothing.")
	parser.add_argument("--strict", action="store_true", help="exit with 1 for any warning too")
	parser.add_argument("--strict-stale", action="store_true", help="exit with 1 for STALE documents too")
	parser.add_argument("--report", "--output", nargs="?", type=Path, const=REPORT, help="also write a report (default place: privatedocs/reports/docs_sync_report.md)")
	arguments = parser.parse_args()
	sys.stdout.reconfigure(errors="replace")

	files = {path for path in git("ls-files", "-z", "--cached", "--others", "--exclude-standard") if (REPO / path).exists()}
	documents = sorted(path for path in files if path.endswith(".md"))
	tree = Tree(files)
	broken: list[str] = []
	gone: list[tuple[str, int, str]] = []
	removed: list[str] = []
	unread: list[str] = []
	stale: list[str] = []
	fronts: dict[str, Front] = {}
	for document in documents:
		lines = (REPO / document).read_text(encoding="utf-8-sig").splitlines()
		front = front_matter(lines) if document.startswith(DOCS) else Front()
		fronts[document] = front
		links, paths, words = read(document, lines, front, tree)
		broken += links
		removed += words
		gone += [(document, number, path) for number, path in paths]
		gone += [(document, 1, cover) for cover in front.covers if not any(tree.answers(path, document) for path in covers_as(cover))]
		unread += [f"`{document}` {reason}" for reason in front.wrong]
		if front.verified_commit and front.covers:
			since = changed_since(front.verified_commit)
			if since is None:
				unread.append(f"`{document}` の `verified_commit: {front.verified_commit}` がGitに見つからない")
				continue
			moved = [path for path in since if any(covered(path, cover) for cover in front.covers)]
			if moved:
				stale.append(f"STALE `{document}`（{front.verified_at or '確認日なし'}、`{front.verified_commit}` で確認）は、その後に対象の{len(moved)}ファイルが変わった: " + "、".join(f"`{path}`" for path in moved[:3]) + (" など" if len(moved) > 3 else ""))

	# A path Git ignores is an output or a file kept on one machine, not a lost one.
	asked = {candidate + ("/" if path.endswith("/") else ""): None for document, _, path in gone for candidate in candidates(path, document) if not candidate.startswith("..")}
	unkept = {path.rstrip("/") for _, _, path in ignored(list(asked))} if asked else set()
	lost, elsewhere, foretold, names, records = [], [], [], [], []
	for document, number, path in gone:
		if not unkept.intersection(candidates(path, document)):
			status = fronts[document].status
			if document.startswith(RECORDS):
				group = records
			elif "/" not in path:
				group = names
			elif status == "planned":
				group = foretold
			else:
				group = lost if document.startswith(DOCS) and status != "deprecated" else elsewhere
			group.append(f"`{document}:{number}` → `{path}`")

	def of(status: str) -> list[str]:
		return [f"`{document}`" + (f"（{front.verified_at} に確認）" if front.verified_at else "") for document, front in fronts.items() if front.status == status]

	problems = [("リンク切れ", broken), ("`docs/` の文書が指している、存在しないファイルやディレクトリ", lost)]
	warnings = [
		("`docs/` の外の文書または廃止した文書が指している、存在しないファイルやディレクトリ", elsewhere),
		("有効な文書（`status: active`）に残っている、廃止したものの説明かもしれない行", removed),
		("読めないフロントマター", unread),
		("確認した後に対象が変わった文書（STALE）", stale),
	]
	statuses = [("計画中の文書（`status: planned`）", of("planned")), ("廃止した文書（`status: deprecated`）", of("deprecated"))]
	notes = [
		*statuses,
		("計画中の文書が指している、まだ存在しないファイルやディレクトリ", foretold),
		("リポジトリにないファイル名（セーブデータや配布物など、リポジトリの外のファイルを指す場合もある）", names),
		("過去の記録（" + "、".join(f"`{folder}`" for folder in RECORDS) + "）に出てくる、今は存在しないパス", records),
	]
	show(problems + warnings + statuses)
	kept = [document for document in documents if document.startswith(DOCS) and not document.startswith(RECORDS)]
	print(f"docs/ の文書{len(kept)}件のうち、status があるのは{sum(bool(fronts[document].status) for document in kept)}件")
	about = "文書は書き換えていない。Webページへのリンクと、リンク先の見出し（`#` 以降）は調べていない。"
	place = REPO / arguments.report if arguments.report else None
	code = report(place, "文書の整合チェック", about, problems, warnings, notes, arguments.strict, dates(documents) if place else "")
	return 1 if arguments.strict_stale and stale else code


if __name__ == "__main__":
	sys.exit(main())
