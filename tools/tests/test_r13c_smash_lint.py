"""Run 13 lane C: the lint allows the one smash zoom and fails anything else. Run: python -m unittest discover -s tools/tests -v"""
from __future__ import annotations

import json
import shutil
import sys
import tempfile
import unittest
from pathlib import Path

TOOLS = Path(__file__).resolve().parent.parent
ROOT = TOOLS.parent
sys.path.insert(0, str(TOOLS))

import scene_lint as sl  # noqa: E402

GOOD_SHADER = (ROOT / sl.SMASH_SHADER).read_text(encoding="utf-8")


class SmashLint(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = Path(tempfile.mkdtemp(prefix="r13c_lint_"))
        (self.tmp / "game/camera").mkdir(parents=True)
        (self.tmp / "game/beats").mkdir(parents=True)
        (self.tmp / "data/beats").mkdir(parents=True)
        (self.tmp / sl.SMASH_SHADER).write_text(GOOD_SHADER, encoding="utf-8")

    def tearDown(self) -> None:
        shutil.rmtree(self.tmp, ignore_errors=True)

    def run_lint(self) -> list[dict]:
        out: list[dict] = []
        sl.lint_smash(out, self.tmp)
        return out

    def code_rule_hits(self, line: str) -> bool:
        return any(rx.search(line) for rx, _ in sl.GD_RULES)

    def test_the_real_tree_is_clean(self) -> None:
        out: list[dict] = []
        sl.lint_smash(out)
        self.assertEqual(out, [])

    def test_the_smash_is_allowed(self) -> None:
        (self.tmp / "game/beats/beats.gd").write_text("overlay.set_smash(true, Vector2i.ZERO)\n", encoding="utf-8")
        (self.tmp / "data/beats/a.json").write_text(json.dumps({"steps": [{"op": "smash", "target": "hero"}, {"op": "unsmash"}]}), encoding="utf-8")
        self.assertEqual(self.run_lint(), [])

    def test_another_factor_fails(self) -> None:
        (self.tmp / sl.SMASH_SHADER).write_text(GOOD_SHADER.replace("SMASH = 2.0", "SMASH = 1.5"), encoding="utf-8")
        self.assertTrue(self.run_lint())

    def test_a_uniform_zoom_fails(self) -> None:
        (self.tmp / sl.SMASH_SHADER).write_text(GOOD_SHADER + "\nuniform float zoom = 1.0;\n", encoding="utf-8")
        self.assertTrue(self.run_lint())

    def test_a_smash_from_elsewhere_fails(self) -> None:
        (self.tmp / "game/camera/x.gd").write_text("Beats.overlay.set_smash(true, Vector2i.ZERO)\n", encoding="utf-8")
        self.assertTrue(self.run_lint())

    def test_a_beat_cannot_ask_for_a_zoom(self) -> None:
        (self.tmp / "data/beats/a.json").write_text(json.dumps({"steps": [{"op": "smash", "target": "hero", "zoom": 1.5}]}), encoding="utf-8")
        self.assertTrue(self.run_lint())
        (self.tmp / "data/beats/a.json").write_text(json.dumps({"steps": [{"op": "zoom_to", "f": 30}]}), encoding="utf-8")
        self.assertTrue(self.run_lint())

    def test_code_rules(self) -> None:
        self.assertTrue(self.code_rule_hits("\tzoom = Vector2(2, 2)"))
        self.assertTrue(self.code_rule_hits("\tcam.zoom = Vector2(1.5, 1.5)"))
        self.assertTrue(self.code_rule_hits("\tcam.set_zoom(Vector2(2, 2))"))
        self.assertTrue(self.code_rule_hits('\ttw.tween_property(cam, "zoom", Vector2(2, 2), 0.3)'))
        self.assertTrue(self.code_rule_hits("\tEngine.time_scale = 0"))
        self.assertTrue(self.code_rule_hits("\tEngine.time_scale = 0.0"))
        self.assertFalse(self.code_rule_hits("\tzoom = Vector2.ONE"))
        self.assertFalse(self.code_rule_hits("\tEngine.time_scale = 0.5"))
        self.assertFalse(self.code_rule_hits("\tEngine.time_scale = float(hz) / float(BASE_HZ)"))


if __name__ == "__main__":
    unittest.main()
