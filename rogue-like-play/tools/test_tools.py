"""Tests of apply_decisions.py and check_docs_sync.py, each on a small repository of its own in the temp folder.

	python -m unittest discover -s tools
"""

from __future__ import annotations

import csv
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

TOOLS = Path(__file__).resolve().parent
COLUMNS = ["id", "scope", "kind", "target", "evidence", "ai_suggestion", "decision", "archive_to", "note"]
GAME = "rogue-like-play"


class Repository(unittest.TestCase):
	"""A repository to break, with copies of the tools in it."""

	def setUp(self) -> None:
		self.repo = Path(tempfile.mkdtemp(prefix="decisions-")).resolve()
		self.addCleanup(shutil.rmtree, self.repo, onexc=self.force)
		(self.repo / GAME / "tools").mkdir(parents=True)
		for name in ("apply_decisions.py", "check_assets.py", "check_docs_sync.py"):
			shutil.copy(TOOLS / name, self.repo / GAME / "tools" / name)
		self.git("init", "-q")
		for key, value in (("user.name", "test"), ("user.email", "test@example.invalid"), ("core.autocrlf", "false"), ("commit.gpgsign", "false")):
			self.git("config", key, value)
		self.write(".git/info/exclude", "/privatedocs/\n/shelf/\n__pycache__/\nlocal*\n")

	@staticmethod
	def force(function, path, _error) -> None:
		# Git's objects are read-only on Windows.
		os.chmod(path, 0o700)
		function(path)

	def git(self, *arguments: str) -> str:
		return subprocess.run(["git", "-c", "core.quotepath=false", *arguments], cwd=self.repo, check=True, capture_output=True).stdout.decode()

	def write(self, path: str, text: str = "x\n") -> None:
		(self.repo / path).parent.mkdir(parents=True, exist_ok=True)
		(self.repo / path).write_text(text, encoding="utf-8", newline="\n")

	def commit(self) -> None:
		self.git("add", "-A")
		self.git("commit", "-q", "-m", "files")

	def run_python(self, script: str, *arguments: str) -> tuple[int, str]:
		done = subprocess.run([sys.executable, f"tools/{script}", *arguments], cwd=self.repo / GAME, capture_output=True, env={**os.environ, "PYTHONUTF8": "1"})
		output = (done.stdout + done.stderr).decode()
		self.assertNotIn("Traceback", output)
		return done.returncode, output

	def exists(self, path: str) -> bool:
		return (self.repo / path).exists()


class ApplyDecisions(Repository):
	def ledger(self, *rows: tuple, bom: bool = False) -> None:
		"""Rows of (id, target, decision[, archive_to[, scope]])."""
		(self.repo / "privatedocs").mkdir(exist_ok=True)
		with (self.repo / "privatedocs/decisions.csv").open("w", encoding="utf-8-sig" if bom else "utf-8", newline="") as file:
			writer = csv.writer(file)
			writer.writerow(COLUMNS)
			for row in rows:
				name, target, decision, archive_to, scope = (*row, "", "repo")[:5] if len(row) == 3 else (*row, "repo")[:5]
				writer.writerow([name, scope, "file", target, "", "", decision, archive_to, "備考, カンマ入り"])

	def left(self) -> list[str]:
		with (self.repo / "privatedocs/decisions.csv").open(encoding="utf-8-sig", newline="") as file:
			return [row["id"] for row in csv.DictReader(file)]

	def history(self) -> list[dict]:
		found = []
		for path in (self.repo / "privatedocs/decisions_history").glob("*.csv"):
			with path.open(encoding="utf-8-sig", newline="") as file:
				found += csv.DictReader(file)
		return found

	def run_tool(self, *arguments: str) -> tuple[int, str]:
		return self.run_python("apply_decisions.py", *arguments)

	def test_dry_run_changes_nothing(self) -> None:
		self.write("a.txt")
		self.commit()
		self.ledger(("1", "a.txt", "DELETE"), bom=True)
		code, output = self.run_tool()
		self.assertEqual(code, 0)
		self.assertIn("実行対象: 1件", output)
		self.assertTrue(self.exists("a.txt"))
		self.assertEqual(self.left(), ["1"])
		self.assertEqual(self.git("status", "--porcelain"), "")

	def test_apply_keeps_what_was_not_decided(self) -> None:
		for name in ("a.txt", "b.txt", "日本語 c.txt", "d.txt", "e.txt", "f.txt"):
			self.write(name)
		self.commit()
		self.ledger(("1", "a.txt", "DELETE"), ("2", "b.txt", "KEEP"), ("3", "日本語 c.txt", "ARCHIVE", "old/"), ("4", "d.txt", ""), ("5", "e.txt", "delete"), ("6", "f.txt", "DELETE", "", "external"), bom=True)
		code, output = self.run_tool("--apply")
		self.assertEqual(code, 0, output)
		self.assertIn("スキップ: 4件", output)
		self.assertIn("適用したID（2件）: 1, 3", output)
		self.assertEqual(self.left(), ["2", "4", "5", "6"])
		self.assertEqual([(row["id"], row["note"]) for row in self.history()], [("1", "備考, カンマ入り"), ("3", "備考, カンマ入り")])
		self.assertEqual(self.git("diff", "--cached", "--name-status", "-M").split("\n")[:2], ["D\ta.txt", "R100\t日本語 c.txt\told/日本語 c.txt"])
		self.assertTrue(all(map(self.exists, ("b.txt", "d.txt", "e.txt", "f.txt"))))

	def test_apply_refuses_a_dirty_tree(self) -> None:
		self.write("a.txt")
		self.commit()
		self.write("new.txt")
		self.ledger(("1", "a.txt", "DELETE"))
		code, output = self.run_tool("--apply")
		self.assertEqual(code, 1)
		self.assertIn("new.txt", output)
		self.assertTrue(self.exists("a.txt"))

	def test_rows_that_stop_the_run(self) -> None:
		for name in ("a.txt", "b.txt", "dir/c.txt"):
			self.write(name)
		self.commit()
		for rows, reason in (
			([("1", "a.txt", "ARCHIVE")], "archive_to が空欄"),
			([("1", "a.txt", "ARCHIVE", "b.txt")], "同じ名前のもの"),
			([("1", "../a.txt", "DELETE")], "リポジトリ内のパスではありません"),
			([("1", "C:/a.txt", "DELETE")], "リポジトリ内のパスではありません"),
			([("1", ".git/config", "DELETE")], "リポジトリ内のパスではありません"),
			([("1", ".", "DELETE")], "リポジトリ内のパスではありません"),
			([("1", "", "DELETE")], "リポジトリ内のパスではありません"),
			([("1", "privatedocs", "DELETE")], "台帳とその履歴"),
			([("1", "a.txt", "DELETE"), ("1", "b.txt", "KEEP")], "重なっています"),
			([("1", "dir", "DELETE"), ("2", "dir/c.txt", "DELETE")], "重なっています"),
		):
			with self.subTest(reason=reason, rows=rows):
				# A sound row beside it is not carried out either.
				self.ledger(*rows, ("9", "b.txt" if rows[0][1] != "b.txt" else "a.txt", "HOLD"))
				code, output = self.run_tool("--apply")
				self.assertEqual(code, 1)
				self.assertIn(reason, output)
				self.assertEqual(self.git("status", "--porcelain"), "")

	@unittest.skipUnless(sys.platform == "win32", "only where names of another case are the same file")
	def test_another_case_stops(self) -> None:
		self.write("a.txt")
		self.commit()
		self.ledger(("1", "A.txt", "ARCHIVE", "old/"))
		code, output = self.run_tool("--apply")
		self.assertEqual(code, 1)
		self.assertIn("大文字と小文字", output)

	def test_a_broken_ledger_stops(self) -> None:
		self.write("a.txt")
		self.commit()
		self.write("privatedocs/decisions.csv", ",".join(COLUMNS) + "\n1,repo,file,a.txt,,,DELETE,,note, with a loose comma\n")
		code, output = self.run_tool("--apply")
		self.assertEqual(code, 1)
		self.assertIn("列の数が合いません", output)

	def test_pairs_are_decided_alike(self) -> None:
		self.write(f"{GAME}/a.gd", "extends Node\n")
		self.write(f"{GAME}/a.gd.uid", "uid://aaa\n")
		self.commit()
		self.ledger(("1", f"{GAME}/a.gd", "DELETE"))
		self.assertIn("台帳にありません", self.run_tool("--apply")[1])
		self.ledger(("1", f"{GAME}/a.gd.uid", "DELETE"), ("2", "res://a.gd", ""))
		self.assertEqual(self.run_tool("--apply")[0], 1)
		self.ledger(("1", "res://a.gd", "ARCHIVE", "old/"), ("2", "res://a.gd.uid", "ARCHIVE", "other/"))
		self.assertIn("退避先がそろっていません", self.run_tool("--apply")[1])
		self.assertTrue(self.exists(f"{GAME}/a.gd"))
		self.ledger(("1", "res://a.gd", "DELETE"), ("2", "res://a.gd.uid", "DELETE"))
		code, output = self.run_tool("--apply")
		self.assertEqual(code, 0, output)
		self.assertFalse(self.exists(f"{GAME}/a.gd") or self.exists(f"{GAME}/a.gd.uid"))

	def test_references_hold_a_row_and_its_pair(self) -> None:
		self.write(f"{GAME}/by_name.png")
		self.write(f"{GAME}/by_name.png.import", 'uid="uid://bbb"\n')
		self.write(f"{GAME}/by_uid.gd", "extends Node\n")
		self.write(f"{GAME}/by_uid.gd.uid", "uid://ccc\n")
		self.write(f"{GAME}/by_class.gd", "class_name Lonely\n")
		self.write(f"{GAME}/free.gd", "# uses nothing\n")
		self.write(f"{GAME}/user.gd", 'load("res://BY_NAME.png")\nload("uid://ccc")\nvar x: Lonely\n# not_free.gd\n')
		self.commit()
		names = ("by_name.png", "by_name.png.import", "by_uid.gd", "by_uid.gd.uid", "by_class.gd", "free.gd")
		self.ledger(*((str(number), f"res://{name}", "DELETE") for number, name in enumerate(names, 1)))
		code, output = self.run_tool("--apply")
		self.assertEqual(code, 0, output)
		self.assertIn("適用したID（1件）: 6", output)
		self.assertIn(f"{GAME}/user.gd:1", output)
		self.assertIn("対の [1] を実行できません", output)
		self.assertEqual(self.left(), ["1", "2", "3", "4", "5"])

	def test_targets_that_name_each_other(self) -> None:
		self.write("a.md", "b.md\n")
		self.write("b.md", "a.md\n")
		self.write("c.md", "nothing\n")
		self.write("d.md", "c.md\n")
		self.write("e.txt", "d.md\n")
		self.commit()
		# d is held by e, and so c, which only d names, is held too.
		self.ledger(*((name, f"{name}.md", "DELETE") for name in "abcd"))
		code, output = self.run_tool("--apply")
		self.assertIn("適用したID（2件）: a, b", output)
		self.assertEqual(self.left(), ["c", "d"])

	def test_records_can_be_left_out_of_the_search(self) -> None:
		self.write("a.txt")
		self.write("_audit/old.md", "a.txt\n")
		self.write("_audit2.md", "nothing\n")
		self.commit()
		self.ledger(("1", "a.txt", "DELETE"))
		self.assertIn("ブロック: 1件", self.run_tool()[1])
		self.assertIn("実行対象: 1件", self.run_tool("--ignore-refs-in", "_audit/")[1])

	def test_untracked_files_need_a_word(self) -> None:
		self.write("a.txt")
		self.commit()
		self.write("local.txt")
		self.write("local_kept.txt")
		self.ledger(("1", "local.txt", "DELETE"), ("2", "local_kept.txt", "ARCHIVE", "shelf/"))
		self.run_tool("--apply")
		self.assertTrue(self.exists("local.txt"))
		self.assertTrue(self.exists("shelf/local_kept.txt"))
		self.run_tool("--apply", "--include-untracked")
		self.assertFalse(self.exists("local.txt"))
		self.assertEqual(self.left(), [])
		self.assertEqual(len(self.history()), 2)

	def test_archive_out_of_git(self) -> None:
		self.write("dir/a.txt")
		self.write("b.txt")
		self.commit()
		self.ledger(("1", "dir", "ARCHIVE", "shelf/deep/"))
		code, output = self.run_tool("--apply")
		self.assertEqual(code, 0, output)
		self.assertTrue(self.exists("shelf/deep/dir/a.txt"))
		self.assertEqual(self.git("ls-files", "dir", "shelf"), "")

	def test_a_folder_with_untracked_files(self) -> None:
		self.write("dir/a.txt")
		self.commit()
		self.write("dir/local.txt")
		self.ledger(("1", "dir", "DELETE"))
		self.assertIn("ブロック: 1件", self.run_tool("--apply")[1])
		self.assertTrue(self.exists("dir/a.txt"))
		self.run_tool("--apply", "--include-untracked")
		self.assertFalse(self.exists("dir"))


class CheckDocsSync(Repository):
	def page(self, status: str = "", commit: str = "", covers: tuple[str, ...] = (), text: str = "") -> None:
		front = ["---", *([f"status: {status}"] if status else []), *([f"verified_commit: {commit}", "verified_at: 2026-01-02"] if commit else []), *(["covers:"] if covers else []), *(f"  - {cover}" for cover in covers), "---"]
		self.write("docs/page.md", "\n".join([*front, "", text]) + "\n")

	def check(self, *arguments: str) -> tuple[int, str]:
		return self.run_python("check_docs_sync.py", *arguments)

	def test_a_missing_path_fails_but_in_a_plan(self) -> None:
		for status, code in (("", 1), ("active", 1), ("planned", 0), ("deprecated", 0)):
			with self.subTest(status=status):
				self.page(status, text="`game/gone.gd`")
				self.assertEqual(self.check()[0], code)
		self.page("planned", text="[x](gone.md)")
		self.assertEqual(self.check()[0], 1)

	def test_words_about_removed_things(self) -> None:
		self.page("active", text="この画面は廃止した。")
		code, output = self.check()
		self.assertEqual(code, 0)
		self.assertIn("docs/page.md:5", output)
		self.assertEqual(self.check("--strict")[0], 1)
		self.page("", text="この画面は廃止した。")
		self.assertIn("0 warnings", self.check()[1])

	def test_stale(self) -> None:
		self.write(f"{GAME}/combat/a.gd")
		self.write(f"{GAME}/combat2/b.gd")
		self.commit()
		first = self.git("rev-parse", "HEAD").strip()
		self.page("active", first, ("res://combat/",))
		self.write(f"{GAME}/combat2/b.gd", "changed\n")
		self.commit()
		self.assertNotIn("STALE", self.check()[1])
		self.write(f"{GAME}/combat/a.gd", "changed\n")
		self.commit()
		code, output = self.check()
		self.assertEqual(code, 0)
		self.assertIn("STALE `docs/page.md`", output)
		self.assertEqual(self.check("--strict-stale")[0], 1)

	def test_a_front_matter_that_cannot_be_used(self) -> None:
		self.write(f"{GAME}/combat/a.gd")
		self.commit()
		self.page("done", "0123456789", (f"{GAME}/combat/",))
		output = self.check()[1]
		self.assertIn("status: done", output)
		self.assertIn("Gitに見つからない", output)
		self.page("active", covers=("combat/gone/",))
		self.assertEqual(self.check()[0], 1)

	def test_the_report_and_the_lists(self) -> None:
		self.page("planned")
		self.commit()
		self.assertIn("計画中の文書（`status: planned`）: 1件", self.check()[1])
		self.assertFalse(self.exists("privatedocs"))
		self.check("--report", "privatedocs/reports/docs_sync_report.md")
		self.assertTrue(self.exists("privatedocs/reports/docs_sync_report.md"))


if __name__ == "__main__":
	unittest.main()
