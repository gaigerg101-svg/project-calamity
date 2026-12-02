#!/usr/bin/env python3
"""Run 61 flip proof (the lead's helper): pin R61 rows OFF, VALUE ONLY, in an older test that reads the OLD (OFF) side (docs/goal61/FLIP_PROOF.md).
Adds `_r61_pin_rows()` at the end of before_test (after a `_r60_pin_rows()` line when there is one), `_r61_unpin_rows()` first in after_test,
and the helper block at the end of the file. A second call with more rows widens `_R61_PINNED` (one site, asserted). No game code.

  python tools/r61/pin_flip.py tests/lab_menu_test.gd r61_menu [r61_yard ...]
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROWS = ["r61_yard", "r61_menu", "r61_death", "r61_feel", "r61_no_choice", "r61_route", "r61_snow", "r61_sfx", "r61_songs"]

HELPER = '''


# Run 61 flip proof (the lead's helper, docs/goal61/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R61_PINNED: Array[StringName] = [%s]
var _r61_saved: Dictionary = {}


func _r61_pin_rows() -> void:
	for id: StringName in _R61_PINNED:
		if not _r61_saved.has(id):  # a re-pin after a clear keeps the first saved value
			_r61_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r61_unpin_rows() -> void:
	for id: StringName in _r61_saved:
		var v: Variant = _r61_saved[id]
		F2Tunables.set_value(id, v if v != null else _r61_default(id))
	_r61_saved.clear()


func _r61_default(id: StringName) -> bool:
	match id:
		&"r61_yard": return F2Tunables.R61_YARD_DEFAULT
		&"r61_menu": return F2Tunables.R61_MENU_DEFAULT
		&"r61_death": return F2Tunables.R61_DEATH_DEFAULT
		&"r61_feel": return F2Tunables.R61_FEEL_DEFAULT
		&"r61_no_choice": return F2Tunables.R61_NO_CHOICE_DEFAULT
		&"r61_route": return F2Tunables.R61_ROUTE_DEFAULT
		&"r61_snow": return F2Tunables.R61_SNOW_DEFAULT
		&"r61_sfx": return F2Tunables.R61_SFX_DEFAULT
		&"r61_songs": return F2Tunables.R61_SONGS_DEFAULT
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
    m = re.search(r"^const _R61_PINNED: Array\[StringName\] = \[(.*)\]$", s, re.M)
    if m:
        have = re.findall(r'&"(\w+)"', m.group(1))
        new = have + [r for r in rows if r not in have]
        assert s.count(m.group(0)) == 1
        s = s.replace(m.group(0), "const _R61_PINNED: Array[StringName] = [%s]" % ", ".join('&"%s"' % r for r in new))
        path.write_text(s, encoding="utf-8", newline="\n")
        print("widened", path.name, new)
        return 0
    lines = s.split("\n")
    bt = [i for i, ln in enumerate(lines) if ln.startswith("func before_test() -> void:")]
    at = [i for i, ln in enumerate(lines) if ln.startswith("func after_test() -> void:")]
    assert len(bt) <= 1 and len(at) <= 1
    # after_test first (later indices shift otherwise): first line of its body
    if at:
        lines.insert(at[0] + 1, "\t_r61_unpin_rows()  # Run 61 flip proof")
    if bt:
        b = bt[0]
        p60 = [i for i in range(b, func_end(lines, b)) if lines[i].strip().startswith("_r60_pin_rows()")]
        pos = p60[0] + 1 if p60 else func_end(lines, b)
        lines.insert(pos, "\t_r61_pin_rows()  # Run 61 flip proof")
    s = "\n".join(lines)
    if not bt:
        s = s.rstrip("\n") + "\n\n\nfunc before_test() -> void:\n\t_r61_pin_rows()  # Run 61 flip proof\n"
    if not at:
        s = s.rstrip("\n") + "\n\n\nfunc after_test() -> void:\n\t_r61_unpin_rows()  # Run 61 flip proof\n"
    s = s.rstrip("\n") + HELPER % ", ".join('&"%s"' % r for r in rows)
    path.write_text(s, encoding="utf-8", newline="\n")
    print("pinned", path.name, rows)
    return 0


if __name__ == "__main__":
    sys.exit(main())
