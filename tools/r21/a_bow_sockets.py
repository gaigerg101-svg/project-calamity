#!/usr/bin/env python3
"""Run 21 lane A (P2): the paper doll's masks and sockets for the bow clips this run rebuilt, without touching any other clip's sockets.

  python tools/r21/a_bow_sockets.py bow_loose_air [clip ...]

tools/paperdoll/sockets_masks.py + tools/r16d/eye_sockets.py rewrite EVERY socket file (and later runs hand-fixed many eyes), so this keeps a
copy of every socket file, runs both, keeps only the named clips' new files and puts every other file back byte for byte. The eye of each named
clip is then moved by the offset between the eye found now and the committed eye of its first drawing (same picture), so a hand fix carries over.
Masks: sockets_masks.py writes all masks deterministically (unchanged strips give the same bytes).
"""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOCK = ROOT / "data" / "anim" / "hero_pl" / "sockets"
# a new clip's first drawing is the full draw of this committed clip (frame index)
REF = {"bow_loose_up_air": ("bow_draw_up_air", 2), "bow_loose_upfwd_air": ("bow_draw_upfwd_air", 2),
       "bow_loose_downfwd_air": ("bow_draw_downfwd_air", 2)}


def main() -> int:
    clips = [a for a in sys.argv[1:] if not a.startswith("--")]
    keep = {p.name: p.read_bytes() for p in SOCK.glob("*.json")}
    subprocess.run([sys.executable, "-I", str(ROOT / "tools" / "paperdoll" / "sockets_masks.py")], check=True, capture_output=True)
    subprocess.run([sys.executable, "-I", str(ROOT / "tools" / "r16d" / "eye_sockets.py")], check=True, capture_output=True)
    fresh = {c: json.loads((SOCK / f"{c}_sockets.json").read_text(encoding="utf-8")) for c in clips}
    for p in SOCK.glob("*.json"):
        if p.name in keep:
            p.write_bytes(keep[p.name])
        elif p.stem.removesuffix("_sockets") not in clips:
            p.unlink()
    for c in clips:
        new = fresh[c]
        nd = new["strips"][c]["drawings"]
        rc, ri = REF.get(c, (c, 0))
        old_p = SOCK / f"{rc}_sockets.json"
        if f"{rc}_sockets.json" in keep:
            od = json.loads(keep[f"{rc}_sockets.json"].decode("utf-8"))["strips"][rc]["drawings"]
            dx = od[ri]["eye"][0] - nd[0]["eye"][0]
            dy = od[ri]["eye"][1] - nd[0]["eye"][1]
            for dr in nd:
                if "eye" in dr:
                    dr["eye"] = [dr["eye"][0] + dx, dr["eye"][1] + dy]
            print(c, "eye offset from", old_p.name, (dx, dy))
        (SOCK / f"{c}_sockets.json").write_text(json.dumps(new, indent=1), encoding="utf-8", newline="\n")
        print(c, [dr.get("eye") for dr in nd])
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
