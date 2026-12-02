#!/usr/bin/env python3
"""Run 57 lead: set the APPROVE page's moonshot card, table row and lede to the row's final default.
  python tools/r57/approve_moon.py on|off
Idempotent: each block is found by its start and end markers and replaced whole (one site each, asserted)."""
from __future__ import annotations

import re
import sys
from pathlib import Path

P = Path(__file__).resolve().parents[2] / "docs" / "goal57" / "approve_r57.html"

LEDE = {
    "on": "<b>Three switches are ON (the new boss, no fall, the wreck that stays); each turns back with one press in F2.</b>",
    "off": "<b>Both main switches are ON; each turns back with one press in F2.</b>",
}
ROW = {
    "on": '["F2 > WORLD > R57 MOONSHOT", "ON", ',
    "off": '["F2 > WORLD > R57 MOONSHOT", "OFF (your call)", ',
}
CARD = {
    "on": '''  { id: "q4", title: "F2 WORLD > R57 MOONSHOT: ON. A broken turret or pod falls off the machine and STAYS on the floor as a solid piece you can stand on. OFF = a broken part bursts and nothing stays.",
    press: "F2 > JUMP TO > \\"W5 R57 TRENCH\\", jump and strike the lamp on its roof until it breaks: it falls and lies on the floor. The pod on its back falls when the armour comes off.",
    why: "Why ON: it was the run's optional extra and it was built, walked and looked at in time. The same 24 real-damage fights were read again with it ON and stayed inside every band ({{MOON_READ}}). It changes the floor a little: the pieces are low steps, never walls.",
    figs: [
      { files: ["moon_off_on.png"], cap: "OFF above, ON below, every tick" },
      { files: ["moon_in_game.png"], cap: "In game: the broken piece on the floor" },
    ],
    opts: ["Keep ON", "OFF", "Drop it"], pre: "Keep ON" },
''',
    "off": '''  { id: "q4", title: "F2 WORLD > R57 MOONSHOT: OFF (your call). ON = a turret or pod you break falls off the machine and STAYS on the floor as a solid piece you can stand on.",
    press: "turn it ON (F2 > WORLD > R57 MOONSHOT), then F2 > JUMP TO > \\"W5 R57 TRENCH\\", jump and strike the lamp on its roof until it breaks: it falls and lies on the floor. The pod on its back falls when the armour comes off.",
    why: "Why OFF: it was ON for 44 minutes tonight and then measured again. On the same code and the same 24 real-damage fights: {{MOON_READ}}. With pieces on the floor the fight drifts to the arena's two ends, and there the leap covers the whole floor. The pieces are drawn and it works; it is a balance question, not a bug.",
    figs: [
      { files: ["moon_off_on.png"], cap: "OFF above, ON below, every tick" },
      { files: ["moon_in_game.png"], cap: "In game with the switch ON: the broken piece on the floor" },
    ],
    opts: ["Keep OFF", "ON as it is", "ON after a fix for the leap at the ends"], pre: "Keep OFF" },
''',
}


def main() -> int:
    if len(sys.argv) != 2 or sys.argv[1] not in ("on", "off"):
        print(__doc__)
        return 64
    mode = sys.argv[1]
    s = P.read_text(encoding="utf-8")
    m = re.findall(r"<b>(?:Three switches are ON|Both main switches are ON)[^<]*</b>", s)
    assert len(m) == 1, ("lede", len(m))
    s = s.replace(m[0], LEDE[mode])
    m = re.findall(r'\["F2 > WORLD > R57 MOONSHOT", "[^"]*", ', s)
    assert len(m) == 1, ("row", len(m))
    s = s.replace(m[0], ROW[mode])
    m = re.findall(r'  \{ id: "q4", .*?\n(?=\];)', s, re.S)
    assert len(m) == 1, ("card", len(m))
    s = s.replace(m[0], CARD[mode])
    P.write_text(s, encoding="utf-8", newline="\n")
    print("approve page: the moonshot card is", mode.upper(), "| placeholders left:", sorted(set(re.findall(r"\{\{[A-Z_]+\}\}", s))))
    return 0


if __name__ == "__main__":
    sys.exit(main())
