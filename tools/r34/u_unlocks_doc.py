#!/usr/bin/env python3
"""Run 34 lane U: writes docs/goal34/UNLOCKS.md from data/ui/hints.json "unlocks" (the test reads the same table). Run: python tools/r34/u_unlocks_doc.py"""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
d = json.loads((ROOT / "data/ui/hints.json").read_text(encoding="utf-8"))
caps = d["caps"]
rows = []
for k in ["weapon", "parry", "ichor", "tab", "dash", "double_jump"]:
    u = d["unlocks"][k]
    cap = u.get("cap", "")
    card = ("%s (%s)" % (caps[cap]["words"], " + ".join(caps[cap]["keys"]))) if cap else "the HUD's counter appears with the first drop"
    stop = ("%d ticks (%.1f s), only he is held" % (u["stop_ticks"], u["stop_ticks"] / 60.0)) if u["stop_ticks"] else ("none: " + u.get("stop_why", ""))
    rows.append("| %s | %s | %s | %s | %s | %s |" % (k.upper().replace("_", " "), u["given"], card, stop, u["try"], u["needs"]))
text = """# The unlock table, awakening to the Sapheart (Run 34 lane U, item 4)

Generated from `data/ui/hints.json` "unlocks" by `tools/r34/u_unlocks_doc.py`; `tests/r34_u_unlock_test.gd` reads the same table (no empty cell, the stop <= 1.5 s,
every cap exists). The beat for each power: **a stop <= 1.5 s** (only HE is held, never near a live enemy), **its name and key on a floor cap**, **a safe spot to try it
within 10 s**, **a place soon after that needs it**. Gaps are filled by a place or an object, never by a line of dialogue (GG, tonight).
F2 FEEL > R34 SHORT HINTS ON (OFF = Run 33: no stop, caps over his head).

| Power | Given | Name + key card | Stop | Tried safely | Needed |
|---|---|---|---|---|---|
%s

## The one open gap
**Double jump:** the climb out of the Forest is single-jump (ledges 28-58 px apart, painted and collided from the chunk's own data), so nothing before THE HALL needs the second
jump. A fill needs a painted ledge (an Ichor burl on a root only a double jump reaches, in the climb's first screen, lit like the Forest's secret), i.e. lane A's art,
and a collider rect in `rooms/forest/chunks/j0.tscn`. Not built tonight (no art made from a mock-up, no placeholder): recorded in `docs/goal34/IDEAS.md`.

## What changed tonight
- TAB and DASH and DOUBLE JUMP now stop him for 54 ticks (0.9 s) as the cap stands (`UnlockBeat`, hooked in `Kit.unlock`); the stop never starts with an enemy within 160 px.
- The WEAPON's key (ATTACK, with the mouse) now stands on the Forest's first screen once he has control (the awakening hands it over in a cutscene, where a cap would sit on Desire).
- A shrine he walked past untouched (Ichor, no Tab) gets a floor cap "Q TOUCH" at it (50-420 px past it); Q touches it from 90 px, so the cap tells the truth.
- At the awakening a person who has not chosen after 4 s sees 1 / 2 / 3 ON the three weapons.
- Every cap stands on the floor (planted ahead of him; PARRY beside the Mawroot; DASH at the lip), reads the keys card's key (SHIFT for the dash), and comes from one table.
""" % "\n".join(rows)
with open(ROOT / "docs/goal34/UNLOCKS.md", "w", encoding="utf-8", newline="\n") as fh:
    fh.write(text)
print("wrote docs/goal34/UNLOCKS.md")
