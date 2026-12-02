#!/usr/bin/env python3
"""Run 62 flip proof (the lead's helper, from tools/r61/pin_flip.py): pin R62 rows OFF, VALUE ONLY, in an older test that reads the OLD (OFF) side (docs/goal62/FLIP_PROOF.md).
Adds `_r62_pin_rows()` at the end of before_test (after a `_r61_pin_rows()` line, else a `_r60_pin_rows()` line, when there is one), `_r62_unpin_rows()` first in after_test,
and the helper block at the end of the file. A second call with more rows widens `_R62_PINNED` (one site, asserted). No game code.

  python tools/r62/pin_flip.py tests/lab_menu_test.gd r62_map [r62_concise ...]
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROWS = ["r62_no_dialogue", "r62_titles", "r62_map", "r62_concise", "r62_boss_ends", "r62_dash_key", "r62_sling"]

HELPER = '''


# Run 62 flip proof (the lead's helper, docs/goal62/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R62_PINNED: Array[StringName] = [%s]
var _r62_saved: Dictionary = {}


func _r62_pin_rows() -> void:
	for id: StringName in _R62_PINNED:
		if not _r62_saved.has(id):  # a re-pin after a clear keeps the first saved value
			_r62_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r62_unpin_rows() -> void:
	for id: StringName in _r62_saved:
		var v: Variant = _r62_saved[id]
		F2Tunables.set_value(id, v if v != null else _r62_default(id))
	_r62_saved.clear()


func _r62_default(id: StringName) -> bool:
	match id:
		&"r62_no_dialogue": return F2Tunables.R62_NO_DIALOGUE_DEFAULT
		&"r62_titles": return F2Tunables.R62_TITLES_DEFAULT
		&"r62_map": return F2Tunables.R62_MAP_DEFAULT
		&"r62_concise": return F2Tunables.R62_CONCISE_DEFAULT
		&"r62_boss_ends": return F2Tunables.R62_BOSS_ENDS_DEFAULT
		&"r62_dash_key": return F2Tunables.R62_DASH_KEY_DEFAULT
		&"r62_sling": return F2Tunables.R62_SLING_DEFAULT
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
    m = re.search(r"^const _R62_PINNED: Array\[StringName\] = \[(.*)\]$", s, re.M)
    if m:
        have = re.findall(r'&"(\w+)"', m.group(1))
        new = have + [r for r in rows if r not in have]
        assert s.count(m.group(0)) == 1
        s = s.replace(m.group(0), "const _R62_PINNED: Array[StringName] = [%s]" % ", ".join('&"%s"' % r for r in new))
        path.write_text(s, encoding="utf-8", newline="\n")
        print("widened", path.name, new)
        return 0
    lines = s.split("\n")
    bt = [i for i, ln in enumerate(lines) if ln.startswith("func before_test() -> void:")]
    at = [i for i, ln in enumerate(lines) if ln.startswith("func after_test() -> void:")]
    assert len(bt) <= 1 and len(at) <= 1
    # after_test first (later indices shift otherwise): first line of its body
    if at:
        lines.insert(at[0] + 1, "\t_r62_unpin_rows()  # Run 62 flip proof")
    if bt:
        b = bt[0]
        p61 = [i for i in range(b, func_end(lines, b)) if lines[i].strip().startswith("_r61_pin_rows()")]
        p60 = [i for i in range(b, func_end(lines, b)) if lines[i].strip().startswith("_r60_pin_rows()")]
        pos = p61[0] + 1 if p61 else p60[0] + 1 if p60 else func_end(lines, b)
        lines.insert(pos, "\t_r62_pin_rows()  # Run 62 flip proof")
    s = "\n".join(lines)
    if not bt:
        s = s.rstrip("\n") + "\n\n\nfunc before_test() -> void:\n\t_r62_pin_rows()  # Run 62 flip proof\n"
    if not at:
        s = s.rstrip("\n") + "\n\n\nfunc after_test() -> void:\n\t_r62_unpin_rows()  # Run 62 flip proof\n"
    s = s.rstrip("\n") + HELPER % ", ".join('&"%s"' % r for r in rows)
    path.write_text(s, encoding="utf-8", newline="\n")
    print("pinned", path.name, rows)
    return 0


if __name__ == "__main__":
    sys.exit(main())
