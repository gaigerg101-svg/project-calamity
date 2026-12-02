#!/usr/bin/env python3
"""Run 55 lead (step 0 item 8): writes tests/r55_off_test.gd from tests/r54_off_test.gd and pins the five R55 rows OFF in the three older OFF
proofs (r52_w_off_test, r53_off_test, r54_off_test: LEARNED 5). Every replacement is asserted to hit exactly ONE site (Run 22 lesson 1).
Run once on main: python tools/r55/gen_off_test.py   (a second run fails its asserts: the pins are already there)
"""
from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ROWS = '[&"r55_attack_sets", &"r55_enemy_anim", &"r55_new_enemies", &"r55_world_art", &"r55_begin"]'
PIN = ('\tF2Tunables.register_r55()  # Run 55 lead (LEARNED 5): this proof is about the older rows; the R55 rows are pinned OFF here; tests/r55_off_test.gd is their proof\n'
       '\tfor r55_id: StringName in ' + ROWS + ':\n'
       '\t\tF2Tunables.set_value(r55_id, false)\n')


def rep(s: str, old: str, new: str, n: int = 1) -> str:
    assert s.count(old) == n, f"expected {n} site(s) of {old!r}, found {s.count(old)}"
    return s.replace(old, new)


def read(p: Path) -> str:
    with p.open("r", encoding="utf-8", newline="") as fh:
        s = fh.read()
    assert "\r\n" not in s, f"{p.name}: CRLF line ends"
    return s


def write(p: Path, s: str) -> None:
    with p.open("w", encoding="utf-8", newline="") as fh:
        fh.write(s)


def gen_off() -> None:
    s = read(ROOT / "tests/r54_off_test.gd")
    s = rep(s, "extends GdUnitTestSuite\n## Run 54 lead (step 0 item 8,",
            "extends GdUnitTestSuite\n"
            "## Run 55 lead (step 0 item 8, the OFF proof for lanes A, N, D): with the five R55 rows OFF and every older row at its shipped default (the R54\n"
            "## rows as Run 54 shipped them), each room dumps the same tree as recorded at step 0 of Run 55 on main (= v3-r54-final + the lead's OFF-only\n"
            "## hooks); the Hall (the finale scene) dumps the same tree with EVERY R55 row ON (no R55 row acts in the finale). Baseline\n"
            "## tests/fixtures/r55/off_baseline.json; to record (lead only): CALAMITY_R55_WRITE_BASE=1. Below: Run 54's header.\n"
            "## Run 54 lead (step 0 item 8,")
    s = rep(s, 'const BASE: String = "res://tests/fixtures/r54/off_baseline.json"', 'const BASE: String = "res://tests/fixtures/r55/off_baseline.json"')
    s = rep(s, 'const R53_ROWS: Array[StringName] = [&"r53_flow", &"r53_flow_begin", &"r53_look", &"r53_look_begin", &"r53_audio", &"r53_world_anim"]\n', "")
    a = s.index("const R54_ROWS: Array[StringName]")
    b = s.index("var _room: Node = null")
    assert s.count("const R54_ROWS: Array[StringName]") == 1 and s.count("var _room: Node = null") == 1 and a < b
    s = s[:a] + "const R55_ROWS: Array[StringName] = " + ROWS + "\n" + s[b:]  # drops R54_ROWS and the two Hall hunk lists (Run 54's Hall test only)
    s = rep(s, "\tF2Tunables.register_r54()\n\tfor id: StringName in R54_ROWS:\n\t\tF2Tunables.set_value(id, false)\n",
            "\tF2Tunables.register_r54()  # the R54 rows stay at their shipped defaults\n\tF2Tunables.register_r55()\n\tfor id: StringName in R55_ROWS:\n\t\tF2Tunables.set_value(id, false)\n")
    s = rep(s, "\tR54Scope.force = -1\n", "\tR54Scope.force = -1\n\tR55Scope.force = -1\n", 2)
    s = rep(s, 'if OS.get_environment("CALAMITY_R54_WRITE_BASE") == "1":', 'if OS.get_environment("CALAMITY_R55_WRITE_BASE") == "1":')
    s = rep(s, "to record (lead only): CALAMITY_R54_WRITE_BASE=1", "to record (lead only, that run): CALAMITY_R54_WRITE_BASE=1", 2)
    a = s.index("func test_hall_identical_with_every_r54_row_on() -> void:")
    b = s.index("## The Hall's tree without what moves on its own")
    assert a < b
    hall = ('func test_hall_identical_with_every_r55_row_on() -> void:\n'
            '\tvar off: String = _hall_shape(await _build("res://rooms/finale/finale.tscn"))\n'
            '\tvar off2: String = _hall_shape(await _build("res://rooms/finale/finale.tscn"))\n'
            '\tassert_str(off2.md5_text()).override_failure_message("the Hall builds differently twice with the rows OFF").is_equal(off.md5_text())\n'
            '\tfor id: StringName in R55_ROWS:\n'
            '\t\tF2Tunables.set_value(id, true)\n'
            '\tvar on: String = _hall_shape(await _build("res://rooms/finale/finale.tscn"))\n'
            '\tassert_int(on.count("\\n")).is_equal(off.count("\\n"))\n'
            '\tassert_str(on.md5_text()).override_failure_message("the Hall\'s tree changed with the R55 rows ON (no R55 row may act in the finale)").is_equal(off.md5_text())\n'
            '\n\n')
    s = s[:a] + hall + s[b:]
    assert s.count("CALAMITY_R54_DUMP") == 2
    s = s.replace("CALAMITY_R54_DUMP", "CALAMITY_R55_DUMP")
    assert "in R54_ROWS" not in s and "in R53_ROWS" not in s and "HALL_BOSS_FIX_HUNKS.is_empty" not in s  # (Run 54's header still names them)
    write(ROOT / "tests/r55_off_test.gd", s)


def pin(name: str, after: str) -> None:
    p = ROOT / "tests" / name
    s = read(p)
    assert "register_r55" not in s, f"{name}: already pinned"
    write(p, rep(s, after, after + PIN))


if __name__ == "__main__":
    gen_off()
    pin("r52_w_off_test.gd", "\t\tF2Tunables.set_value(r54_id, false)\n")
    pin("r53_off_test.gd", "\t\tF2Tunables.set_value(r54_id, false)\n")
    pin("r54_off_test.gd", "\tF2Tunables.register_r54()\n\tfor id: StringName in R54_ROWS:\n\t\tF2Tunables.set_value(id, false)\n")
    print("wrote tests/r55_off_test.gd; pinned the R55 rows OFF in r52_w_off_test, r53_off_test, r54_off_test")
