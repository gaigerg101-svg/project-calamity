"""Run 48 lane F: tools/r20/gate_shards.py's own checks (--only, the line-streamed gdUnit stats and summary, the user-log rotation and cap)."""
from __future__ import annotations

import importlib.util
import os
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parents[1]


def _load():
    spec = importlib.util.spec_from_file_location("gate_shards_r48f", HERE / "r20" / "gate_shards.py")
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


class GateShardsTest(unittest.TestCase):
    def setUp(self) -> None:
        self.gs = _load()
        self.tmp = tempfile.TemporaryDirectory()
        self.dir = Path(self.tmp.name)

    def tearDown(self) -> None:
        self.tmp.cleanup()

    def test_only_is_one_based_sorted_and_checked(self) -> None:
        self.assertEqual(self.gs.parse_only("2,3"), [2, 3])
        self.assertEqual(self.gs.parse_only("3,2,2"), [2, 3])
        self.assertEqual(self.gs.parse_only(""), [1, 2, 3])
        with self.assertRaises(SystemExit):
            self.gs.parse_only("0")
        with self.assertRaises(SystemExit):
            self.gs.parse_only("4")

    def test_default_timeout_is_an_hour(self) -> None:
        self.assertEqual(self.gs.DEFAULT_TIMEOUT, 3600)

    def test_gdunit_stats_and_summary_read_line_by_line(self) -> None:
        log = self.dir / "gate_shard2_gdunit.log"
        log.write_text("\x1b[32mRun Test Suite: res://tests/a_test.gd\x1b[0m\nres://tests/a_test.gd > test_x FAILED\n"
                       "Run Test Suite: res://tests/b_test.gd\nOverall Summary: 2 test suites | 1 failure\n", encoding="utf-8")
        (self.dir / "gate_shard2.log").write_text("[PASS] import\ncheck.ps1: 1 step(s) FAILED: gdunit\n", encoding="utf-8")
        ran, fails, overall = self.gs.gdunit_stats(log)
        self.assertEqual((ran, fails), (2, ["a_test::test_x"]))
        self.assertTrue(overall.startswith("Overall Summary"))
        lines = self.gs.summarize(self.dir, [2, 3], [[], ["a", "b"], ["c"]], {2: 1}, "abcdef12", 5)
        text = "\n".join(lines)
        self.assertIn("shard(s) 1 NOT run", text)
        self.assertIn("shard 2: exit 1, 2/2 suites ran, 1 failed cases", text)
        self.assertIn("shard 3: exit ?, 0/1 suites ran", text)
        self.assertIn("- a_test::test_x", text)
        self.assertTrue((self.dir / "gate_summary.md").exists())

    def test_user_logs_rotate_before_and_cap_after(self) -> None:
        self.gs.USER_DIRS_ROOT = self.dir
        logs = self.dir / self.gs.shard_tag(2) / "Godot" / "app_userdata" / "Project Calamity (Demo 3)" / "logs"
        logs.mkdir(parents=True)
        (logs / "godot_old.log").write_bytes(b"x" * 100)
        self.assertEqual(self.gs.rotate_user_logs([2]), 100)
        self.assertEqual(self.gs.shard_user_logs(2), [])
        (logs / "godot.log").write_bytes(b"a" * 500 + b"END\n")
        self.gs.LOG_CAP, self.gs.LOG_KEEP = 200, 50
        notes = self.gs.cap_user_logs([2])
        self.assertEqual(len(notes), 1)
        data = (logs / "godot.log").read_bytes()
        self.assertTrue(data.endswith(b"END\n"))
        self.assertLess(len(data), 200)
        self.assertEqual(self.gs.shard_user_logs(3), [])  # shard 3's folder does not exist: nothing touched

    def test_each_shard_has_its_own_user_tag(self) -> None:
        self.assertEqual([self.gs.shard_tag(n) for n in (1, 2, 3)], ["calamity-demo-3-ci", "calamity-demo-3-ci2", "calamity-demo-3-ci3"])


if __name__ == "__main__":
    unittest.main()
