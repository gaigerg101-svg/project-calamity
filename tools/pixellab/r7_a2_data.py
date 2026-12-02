#!/usr/bin/env python3
"""r7_a2_data: the AttackData rows of the session 2 clips that r7_timing.py does not cover (Run 07 lane A, A2). Idempotent.

    python -I tools/pixellab/r7_a2_data.py

 - ferrum_dash_slash: the new drawings' holds [4, 2, 6, 10] (the blow lands on tick 5, as hit 1), cancels from contact + 3 (tick 8 = f7): the next move, the dash, the jump and the parry (cancel_all).
"""
from __future__ import annotations

import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
ATT = ROOT / "data" / "attacks"
CLIPS = ROOT / "data" / "anim" / "hero_pl"


def set_field(text: str, key: str, literal: str) -> str:
    line = f"{key} = {literal}"
    pat = re.compile(rf"^{re.escape(key)} = .*$", re.M)
    if pat.search(text):
        return pat.sub(lambda _m: line, text, count=1)
    return text.rstrip("\n") + "\n" + line + "\n"


def dash_slash() -> None:
    p = ATT / "ferrum_dash_slash.tres"
    t = p.read_text(encoding="utf-8")
    holds = json.loads((CLIPS / "dash_slash.json").read_text(encoding="utf-8"))["holds"]
    dmap = [i for i, h in enumerate(holds) for _ in range(h)]
    startup = int(re.search(r"^startup_f = (\d+)$", t, re.M).group(1))
    cancel = startup + 3
    t = set_field(t, "drawing_map", "PackedInt32Array(" + ", ".join(str(v) for v in dmap) + ")")
    t = set_field(t, "body_holds", "PackedInt32Array(" + ", ".join(str(h) for h in holds) + ")")
    t = set_field(t, "cancel_from_f", str(cancel))
    t = set_field(t, "dash_cancel_from_f", str(cancel))
    t = set_field(t, "cancel_all", "true")
    src = re.search(r'^source = "(.*)"$', t, re.M)
    if src and "Run 07 A" not in src.group(1):
        t = set_field(t, "source", '"' + src.group(1) + f' | Run 07 A s2: new full-body drawings (the running hit 1 take), blow on tick {startup + 1}, cancels from f{cancel}"')
    p.write_text(t, encoding="utf-8", newline="\n")
    print(f"ferrum_dash_slash: startup {startup}, cancel f{cancel}, holds {holds}")


if __name__ == "__main__":
    dash_slash()
