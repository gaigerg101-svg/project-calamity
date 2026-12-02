#!/usr/bin/env python3
"""Run 63 flip proof (the lead's helper, from tools/r62/pin_flip.py): pin R63 rows OFF, VALUE ONLY, in an older test that reads the OLD (OFF) side (docs/goal63/FLIP_PROOF.md).
Adds `_r63_pin_rows()` at the end of before_test (after a `_r62_pin_rows()` line, else `_r61_pin_rows()`, else `_r60_pin_rows()`, when there is one), `_r63_unpin_rows()` first in after_test,
and the helper block at the end of the file. A second call with more rows widens `_R63_PINNED` (one site, asserted). No game code.

  python tools/r63/pin_flip.py tests/lab_menu_test.gd r63_grades [r63_profile ...]
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROWS = ["r63_combat", "r63_three_weapons", "r63_yard", "r63_snow", "r63_wasteland", "r63_beacons", "r63_light", "r63_boss_fs", "r63_boss_wh", "r63_last_fight", "r63_grades", "r63_profile", "r63_smooth", "r63_songs", "r63_sfx", "r63_steps_all", "r63_ambience"]

HELPER = '''


# Run 63 flip proof (the lead's helper, docs/goal63/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R63_PINNED: Array[StringName] = [%s]
var _r63_saved: Dictionary = {}


func _r63_pin_rows() -> void:
	for id: StringName in _R63_PINNED:
		if not _r63_saved.has(id):  # a re-pin after a clear keeps the first saved value
			_r63_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r63_unpin_rows() -> void:
	for id: StringName in _r63_saved:
		var v: Variant = _r63_saved[id]
		F2Tunables.set_value(id, v if v != null else _r63_default(id))
	_r63_saved.clear()


func _r63_default(id: StringName) -> bool:
	match id:
		&"r63_combat": return F2Tunables.R63_COMBAT_DEFAULT
		&"r63_three_weapons": return F2Tunables.R63_THREE_WEAPONS_DEFAULT
		&"r63_yard": return F2Tunables.R63_YARD_DEFAULT
		&"r63_snow": return F2Tunables.R63_SNOW_DEFAULT
		&"r63_wasteland": return F2Tunables.R63_WASTELAND_DEFAULT
		&"r63_beacons": return F2Tunables.R63_BEACONS_DEFAULT
		&"r63_light": return F2Tunables.R63_LIGHT_DEFAULT
		&"r63_boss_fs": return F2Tunables.R63_BOSS_FS_DEFAULT
		&"r63_boss_wh": return F2Tunables.R63_BOSS_WH_DEFAULT
		&"r63_last_fight": return F2Tunables.R63_LAST_FIGHT_DEFAULT
		&"r63_grades": return F2Tunables.R63_GRADES_DEFAULT
		&"r63_profile": return F2Tunables.R63_PROFILE_DEFAULT
		&"r63_smooth": return F2Tunables.R63_SMOOTH_DEFAULT
		&"r63_songs": return F2Tunables.R63_SONGS_DEFAULT
		&"r63_sfx": return F2Tunables.R63_SFX_DEFAULT
		&"r63_steps_all": return F2Tunables.R63_STEPS_ALL_DEFAULT
		&"r63_ambience": return F2Tunables.R63_AMBIENCE_DEFAULT
	return false
'''


def func_end(lines: list[str], start: int) -> int:
    """Index just after the last body line of the func starting at `start`."""
    last = start
    for i in range(start + 1, len(lines)):
        ln = lines[i]
        if ln.strip() == "":
            continue
        if ln[0] in "\t ":
            last = i
            continue
        break
    return last + 1


def main() -> int:
    path = Path(sys.argv[1])
    rows = sys.argv[2:]
    assert rows and all(r in ROWS for r in rows), "rows: %s" % ROWS
    s = path.read_text(encoding="utf-8")
    m = re.search(r"^const _R63_PINNED: Array\[StringName\] = \[(.*)\]$", s, re.M)
    if m:
        have = re.findall(r'&"(\w+)"', m.group(1))
        new = have + [r for r in rows if r not in have]
        assert s.count(m.group(0)) == 1
        s = s.replace(m.group(0), "const _R63_PINNED: Array[StringName] = [%s]" % ", ".join('&"%s"' % r for r in new))
        path.write_text(s, encoding="utf-8", newline="\n")
        print("widened", path.name, new)
        return 0
    lines = s.split("\n")
    bt = [i for i, ln in enumerate(lines) if ln.startswith("func before_test() -> void:")]
    at = [i for i, ln in enumerate(lines) if ln.startswith("func after_test() -> void:")]
    assert len(bt) <= 1 and len(at) <= 1
    # after_test first (later indices shift otherwise): first line of its body
    if at:
        lines.insert(at[0] + 1, "\t_r63_unpin_rows()  # Run 63 flip proof")
    if bt:
        b = bt[0]
        p62 = [i for i in range(b, func_end(lines, b)) if lines[i].strip().startswith("_r62_pin_rows()")]
        p61 = [i for i in range(b, func_end(lines, b)) if lines[i].strip().startswith("_r61_pin_rows()")]
        p60 = [i for i in range(b, func_end(lines, b)) if lines[i].strip().startswith("_r60_pin_rows()")]
        pos = p62[0] + 1 if p62 else p61[0] + 1 if p61 else p60[0] + 1 if p60 else func_end(lines, b)
        lines.insert(pos, "\t_r63_pin_rows()  # Run 63 flip proof")
    s = "\n".join(lines)
    if not bt:
        s = s.rstrip("\n") + "\n\n\nfunc before_test() -> void:\n\t_r63_pin_rows()  # Run 63 flip proof\n"
    if not at:
        s = s.rstrip("\n") + "\n\n\nfunc after_test() -> void:\n\t_r63_unpin_rows()  # Run 63 flip proof\n"
    s = s.rstrip("\n") + HELPER % ", ".join('&"%s"' % r for r in rows)
    path.write_text(s, encoding="utf-8", newline="\n")
    print("pinned", path.name, rows)
    return 0


if __name__ == "__main__":
    sys.exit(main())
