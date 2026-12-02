"""Run 48 lane A item 3: the Hall's last jumps. Every adjacent-drawing jump of >= 70 % (the meter's _diff: best +-shift, silhouette or colour
change over the union) where one of the two drawings shows for 1-2 ticks, in every R47 Hall clip (p1_*), on the game's own tick map
(tick_to_frame, then the ext loop once) of the BUILT extension. No Godot.

  python tools/r48a/hall_jumps.py [--ext=assets/bosses/desire_r47] [--min=70] [--maxhold=2] [--clips=p1_cast_a,...] [--all]

Prints one line per jump: clip, part (map / ext), tick, #a (hold) -> #b (hold), diff %, and the frame names (r15 index < base = an existing
drawing; >= base = a Run 47 drawing, its segment in the name). --all prints every step of every clip.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
for p in ("tools/r47", "tools/r46"):
    sys.path.insert(0, str(ROOT / p))
import clip_compare as CC  # noqa: E402
import fluid_meter as FM  # noqa: E402


def runs(m: list[int]) -> list[list[int]]:
    out: list[list[int]] = []
    for v in m:
        if out and out[-1][0] == v:
            out[-1][1] += 1
        else:
            out.append([v, 1])
    return out


def main(argv: list[str]) -> int:
    o = dict(a[2:].split("=", 1) for a in argv[1:] if a.startswith("--") and "=" in a)
    at = CC.Atlas2(ROOT / o.get("ext", "assets/bosses/desire_r47"))
    lo = float(o.get("min", "70"))
    mh = int(o.get("maxhold", "2"))
    show_all = "--all" in argv
    names = list(at.m15["frame_names"]) + list(at.ext["frame_names"])
    anims = at.ext["animations"]
    clips = o["clips"].split(",") if "clips" in o else sorted(c for c, a in anims.items() if a.get("r47") and c.startswith("p1_"))
    cache: dict[tuple[int, int], float] = {}
    hits = 0
    for c in clips:
        m, ext = at.new_map(c)
        for part, mm in (("map", m), ("ext", ext)):
            if not mm:
                continue
            r = runs(mm)
            t = 0
            for k in range(len(r) - 1):
                a, ha = r[k]
                b, hb = r[k + 1]
                t += ha
                key = (a, b)
                if key not in cache:
                    cache[key] = FM._diff(at.cell(a), at.cell(b))
                d = cache[key]
                flag = d >= lo and (ha <= mh or hb <= mh)
                if flag:
                    hits += 1
                if flag or show_all:
                    print(f"{'JUMP' if flag else '    '} {c:22s} {part} t{t:3d}  #{a:4d} ({ha:2d}) -> #{b:4d} ({hb:2d})  {d:5.1f} %   {names[a][:28]:28s} -> {names[b][:28]}")
    print(f"{hits} jumps >= {lo:.0f} % on a drawing held <= {mh} ticks in {len(clips)} clips")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
