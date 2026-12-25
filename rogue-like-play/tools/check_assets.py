"""List what looks out of place among the project's files. Changes nothing.

A dry run and only that: it reads the project and writes one report. It has no
option to delete or move anything, and must not get one; what the report lists
are candidates for a person to look at.

Problems (exit code 1), which every clone of the repository would share:

- an .import or .uid in Git whose own file is gone
- a .gd, .gdshader or .gdshaderinc without its .uid
- an asset whose import failed (Godot marks its .import and does not try, or
  complain, again until the file changes)
- a .gitignore that matches .import or .uid files, which belong in Git

Warnings (exit code 0, or 1 with --strict), which are this machine's business
or a matter of judgement:

- the same leftovers where Git does not have them
- a .uid left out of Git by .git/info/exclude or the user's own ignore file
  (a fresh clone has no such rule, and reports it as a problem)
- empty folders, and images longer than --max-size px on a side

Run from the Godot project root:

	python tools/check_assets.py
	python tools/check_assets.py --max-size 4096 --strict
"""

from __future__ import annotations

import argparse
import os
import subprocess
import sys
from datetime import datetime
from pathlib import Path

PROJECT = Path(__file__).resolve().parents[1]
REPO = PROJECT.parent
REPORT = REPO / "privatedocs" / "asset_check_report.md"
SCRIPTS = (".gd", ".gdshader", ".gdshaderinc")
COMPANIONS = (".import", ".uid")
IMAGES = (".png", ".jpg", ".jpeg", ".webp")


def git(*arguments: str, given: str | None = None, allowed: tuple[int, ...] = (0,)) -> list[str]:
	"""The NUL-separated fields a git command prints, run at the repository's root."""
	done = subprocess.run(["git", *arguments], cwd=REPO, input=None if given is None else given.encode(), capture_output=True)
	if done.returncode not in allowed:
		sys.exit(f"git {arguments[0]} failed: {done.stderr.decode(errors='replace').strip()}")
	return done.stdout.decode().split("\0")[:-1]


def walk() -> tuple[set[str], list[str]]:
	"""Every file of the project and every empty folder, without hidden folders and Python's caches."""
	files: set[str] = set()
	empty: list[str] = []
	for folder, folders, names in os.walk(PROJECT):
		here = Path(folder).relative_to(REPO).as_posix()
		if not folders and not names:
			empty.append(here)
		folders[:] = [name for name in folders if not name.startswith(".") and name != "__pycache__"]
		files.update(f"{here}/{name}" for name in names)
	return files, sorted(empty)


def ignored(paths: list[str]) -> list[tuple[str, str]]:
	"""(rule, path) for each path an ignore rule matches, whether Git already has the path or not."""
	fields = git("check-ignore", "--no-index", "-v", "-z", "--stdin", given="\0".join(paths) + "\0", allowed=(0, 1))
	rows = zip(*[iter(fields)] * 4)
	return [(source.replace("\\", "/"), f"{line}: {pattern}", path) for source, line, pattern, path in rows if not pattern.startswith("!")]


def large_images(paths: list[str], limit: int) -> tuple[list[str], list[str], list[str]]:
	"""Images over the limit: those Godot imports, those it does not (.gdignore), and those that cannot be read."""
	# Asked for here: the other checks take helpers from this file, and need no Pillow.
	from PIL import Image

	# Only the header is read, so a huge picture is not the danger Pillow warns of.
	Image.MAX_IMAGE_PIXELS = None
	imported, originals, unreadable = [], [], []
	for path in paths:
		try:
			with Image.open(REPO / path) as image:
				width, height = image.size
		except OSError:
			unreadable.append(f"`{path}`")
			continue
		if max(width, height) <= limit:
			continue
		row = f"`{path}` ({width}×{height}, {(REPO / path).stat().st_size / 1048576:.1f} MB)"
		(imported if (REPO / f"{path}.import").exists() else originals).append(row)
	return imported, originals, unreadable


def main() -> int:
	parser = argparse.ArgumentParser(description="List asset files that look out of place. Deletes and moves nothing.")
	parser.add_argument("--max-size", type=int, default=2048, help="list images longer than this many px on a side (default 2048)")
	parser.add_argument("--strict", action="store_true", help="exit with 1 for warnings too")
	parser.add_argument("--output", type=Path, default=REPORT, help="where to write the report")
	arguments = parser.parse_args()

	disk, empty = walk()
	tracked = set(git("ls-files", "-z"))
	# What a commit could hold: tracked files, and new ones no rule leaves out.
	repository = {path for path in git("ls-files", "-z", "--cached", "--others", "--exclude-standard") if path in disk}

	companions = sorted(path for path in disk if path.endswith(COMPANIONS))
	orphans = [path for path in companions if path.rsplit(".", 1)[0] not in disk]
	rules = ignored(companions + [f"{PROJECT.name}/probe.png.import", f"{PROJECT.name}/probe.gd.uid"])
	left_out = {path for _, _, path in rules}

	missing, not_added, excluded = [], [], []
	for path in sorted(repository):
		uid = f"{path}.uid"
		if not path.endswith(SCRIPTS):
			continue
		if uid not in disk:
			missing.append(f"`{path}`")
		elif path in tracked and uid not in tracked:
			(excluded if uid in left_out else not_added).append(f"`{uid}`")

	failed = [path for path in companions if path.endswith(".import") and "\nvalid=false" in (REPO / path).read_text(encoding="utf-8")]
	shared_rules = sorted({f"`{source}` {rule}" for source, rule, _ in rules if source.endswith(".gitignore")})
	imported, originals, unreadable = large_images(sorted(path for path in repository if path.lower().endswith(IMAGES)), arguments.max_size)

	problems = [
		("対応する元ファイルがない `.import` / `.uid`（Git管理下）", [f"`{path}`" for path in orphans if path in tracked]),
		("`.uid` がないスクリプトとシェーダー", missing),
		("Gitに未追加の `.uid`（元のスクリプトやシェーダーはGit管理下）", not_added),
		("`.import` / `.uid` を除外している `.gitignore` の行", shared_rules),
		("Godotがimportに失敗したままの素材", [f"`{path.removesuffix('.import')}`" for path in failed]),
		("読み込めない画像", unreadable),
	]
	warnings = [
		("対応する元ファイルがない `.import` / `.uid`（Git管理外。この環境だけに残っているもの）", [f"`{path}`" for path in orphans if path not in tracked]),
		("手元の除外設定（`.git/info/exclude` など）でGit管理外になっている `.uid`", excluded),
		("空のディレクトリ", [f"`{path}/`" for path in empty]),
		(f"長辺が{arguments.max_size}pxを超える画像（Godotがimportするもの）", imported),
	]
	notes = [(f"長辺が{arguments.max_size}pxを超える元絵（Godotはimportしないため、ゲームの容量には影響しない）", originals)]
	return report(arguments.output, "素材の整合チェック", "このレポートは人が確かめる候補の一覧である。ファイルの削除や移動はしていない。", problems, warnings, notes, arguments.strict)


def report(output: Path | None, title: str, about: str, problems: list, warnings: list, notes: list, strict: bool, extra: str = "") -> int:
	"""Write the report (if it has a place), print the counts and return the exit code. Each group is (heading, rows)."""
	problem_count = sum(len(rows) for _, rows in problems)
	warning_count = sum(len(rows) for _, rows in warnings)
	commit = subprocess.run(["git", "rev-parse", "--short", "HEAD"], cwd=REPO, capture_output=True, text=True).stdout.strip()
	lines = [f"# {title}", "", f"- 実行日時: {datetime.now():%Y-%m-%d %H:%M}（commit `{commit}`）", f"- 問題: {problem_count}件、注意: {warning_count}件", f"- {about}", ""]
	for name, groups in (("問題", problems), ("注意", warnings), ("参考", notes)):
		lines += [f"## {name}", ""]
		for heading, rows in groups:
			lines += [f"### {heading}: {len(rows)}件", "", *(f"- {row}" for row in rows), *([""] if rows else [])]
	counts = f"{problem_count} problems, {warning_count} warnings"
	if output is not None:
		output.parent.mkdir(parents=True, exist_ok=True)
		output.write_text("\n".join(lines).rstrip() + "\n" + extra, encoding="utf-8", newline="\n")
		counts += f" -> {os.path.relpath(output, REPO)}"
	print(counts)
	return 1 if problem_count or (strict and warning_count) else 0


if __name__ == "__main__":
	sys.exit(main())
