"""Find where the Markdown documents no longer match the repository. Changes nothing.

It reads every Markdown file Git has, or would take, and writes one report:
when each was last committed, links that lead nowhere, and paths written as
code (`game/main.gd`, `res://...`) that no file answers to.

Broken links are problems (exit code 1). A path that is gone is a warning
(exit code 0, or 1 with --strict): a sentence may name a file on purpose to
say it was removed, which only a reader can tell. Two kinds are listed apart
and never counted: bare names (`progress.json`), which are often files outside
the repository, and what the records in RECORDS say, since they tell of the
past and are not kept up to date.

Web addresses are not fetched and a link's #heading is not looked up.
Placeholders (<name>, %s) are skipped, and so are paths Git ignores, such as
logs a command writes. A path may be written from the document, the
repository's root or the Godot project's, or be the end of a longer path.

Run from the Godot project root:

	python tools/check_docs_sync.py
	python tools/check_docs_sync.py --strict
"""

from __future__ import annotations

import argparse
import posixpath
import re
import subprocess
import sys
from datetime import date
from fnmatch import fnmatchcase
from pathlib import Path, PurePosixPath
from urllib.parse import unquote

from check_assets import PROJECT, REPO, git, ignored, report

REPORT = REPO / "privatedocs" / "docs_sync_report.md"
RECORDS = ("docs/履歴/", "docs/絵の制作記録/", "_audit/")

FENCE = re.compile(r"^\s*(```|~~~)")
CODE = re.compile(r"(`+)(.+?)\1")
LINK = re.compile(r"\]\(\s*(?:<([^>]*)>|([^\s)]+))[^)]*\)|^\s*\[[^\]]+\]:\s*(\S+)|(?:href|src)=\"([^\"]+)\"")
# Where one path ends and the next begins in a command or a list of them.
SPLIT = re.compile(r"[\s、。，,;；|()（）「」\"'=]+(?![^{]*\})")
SCHEME = re.compile(r"^[a-zA-Z][\w+.-]*:")
SUFFIXES = {".gd", ".gdshader", ".gdshaderinc", ".tscn", ".tres", ".godot", ".cfg", ".py", ".ps1", ".md", ".txt", ".csv", ".json", ".import", ".uid", ".translation", ".png", ".jpg", ".svg", ".ogg", ".wav", ".mp3", ".flac", ".ttf", ".otf"}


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


def read(document: str, tree: Tree) -> tuple[list[str], list[tuple[int, str]]]:
	"""The broken links (as report rows) and the paths nothing answers to (line, path)."""
	broken, gone = [], []
	fenced = False
	for number, line in enumerate((REPO / document).read_text(encoding="utf-8-sig").splitlines(), 1):
		if FENCE.match(line):
			fenced = not fenced
			continue
		codes = [line] if fenced else [found[2] for found in CODE.finditer(line)]
		for path in dict.fromkeys(path for code in codes for path in named_paths(code)):
			if not tree.answers(path, document):
				gone.append((number, path))
		if fenced:
			continue
		for found in LINK.finditer(CODE.sub("", line)):
			target = next(group for group in found.groups() if group is not None)
			path = unquote(target.split("#")[0].split("?")[0])
			if not path or SCHEME.match(target) or target.startswith("//"):
				continue
			if not tree.holds(posixpath.normpath(posixpath.join(posixpath.dirname(document), path))):
				broken.append(f"`{document}:{number}` → `{target}`")
	return broken, gone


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


def main() -> int:
	parser = argparse.ArgumentParser(description="Find broken links and missing paths in the Markdown documents. Changes nothing.")
	parser.add_argument("--strict", action="store_true", help="exit with 1 for warnings too")
	parser.add_argument("--output", type=Path, default=REPORT, help="where to write the report")
	arguments = parser.parse_args()

	files = {path for path in git("ls-files", "-z", "--cached", "--others", "--exclude-standard") if (REPO / path).exists()}
	documents = sorted(path for path in files if path.endswith(".md"))
	tree = Tree(files)
	broken: list[str] = []
	gone: list[tuple[str, int, str]] = []
	for document in documents:
		links, paths = read(document, tree)
		broken += links
		gone += [(document, number, path) for number, path in paths]

	# A path Git ignores is an output or a file kept on one machine, not a lost one.
	asked = {candidate + ("/" if path.endswith("/") else ""): None for document, _, path in gone for candidate in candidates(path, document) if not candidate.startswith("..")}
	unkept = {path.rstrip("/") for _, _, path in ignored(list(asked))} if asked else set()
	current, names, records = [], [], []
	for document, number, path in gone:
		if not unkept.intersection(candidates(path, document)):
			group = records if document.startswith(RECORDS) else current if "/" in path else names
			group.append(f"`{document}:{number}` → `{path}`")

	problems = [("リンク切れ", broken)]
	warnings = [("存在しないファイルやディレクトリを指しているパス", current)]
	notes = [
		("リポジトリにないファイル名（セーブデータや配布物など、リポジトリの外のファイルを指す場合もある）", names),
		("過去の記録（" + "、".join(f"`{folder}`" for folder in RECORDS) + "）に出てくる、今は存在しないパス", records),
	]
	about = "文書は書き換えていない。Webページへのリンクと、リンク先の見出し（`#` 以降）は調べていない。"
	return report(arguments.output, "文書の整合チェック", about, problems, warnings, notes, arguments.strict, dates(documents))


if __name__ == "__main__":
	sys.exit(main())
