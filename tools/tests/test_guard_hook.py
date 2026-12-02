"""Tests for .claude/hooks/pre_write_guard.py (the PreToolUse Write/Edit guard)."""
from __future__ import annotations

import json
import subprocess
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HOOK = ROOT / ".claude/hooks/pre_write_guard.py"


def run(tool: str, rel: str, **extra: str) -> int:
    ti = {"file_path": str(ROOT / rel), **extra}
    r = subprocess.run([sys.executable, str(HOOK)], input=json.dumps({"tool_name": tool, "tool_input": ti}),
                       capture_output=True, text=True)
    return r.returncode


class GuardHookTest(unittest.TestCase):
    def test_untyped_var_blocked(self) -> None:
        self.assertEqual(run("Write", "game/x.gd", content="extends Node\nvar a = 5\n"), 2)

    def test_typed_code_allowed(self) -> None:
        code = "extends Node\nvar a := 5\nvar b: int = 3\nfunc f() -> void:\n\tif a == 5: pass\n"
        self.assertEqual(run("Write", "game/x.gd", content=code), 0)

    def test_godot3_syntax_blocked(self) -> None:
        for frag in ("\tyield(get_tree(), 'idle_frame')", "export var speed := 1", "onready var s := $S",
                     "var x: KinematicBody2D", "var n := s.instance()"):
            self.assertEqual(run("Edit", "game/x.gd", new_string=frag), 2, frag)

    def test_protected_paths(self) -> None:
        self.assertEqual(run("Write", "assets/approved/hero/a.png", content="x"), 2)
        self.assertEqual(run("Edit", "addons/gdUnit4/plugin.gd", new_string="x"), 2)
        self.assertEqual(run("Write", "data/gg_locks.json", content="{}"), 2)
        self.assertEqual(run("Edit", "data/tuning/hero.tres", new_string="run_speed_px_s = 300.0"), 2)

    def test_other_files_allowed(self) -> None:
        self.assertEqual(run("Write", "docs/x.md", content="var a = 5"), 0)


if __name__ == "__main__":
    unittest.main()
