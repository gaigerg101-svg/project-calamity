"""Run 56 lane T: the blind reader's lesson grids (ANSWERS 7a, docs/goal56/READER_PROMPT.md).

Per lesson: four frames at 1x, 0.5 s (30 ticks) apart, as ONE 2x2 grid of 1280x720 (left to right, then top to bottom), saved under a
NEUTRAL name (grid_01.png ...) in <out>/grids/; the key (grid -> lesson, place, its right input, the ticks used) goes to
<out>/KEY_not_for_readers.json and .txt, OUTSIDE the grids folder (the lead gives a reader only <out>/grids/). Two or more control grids:
four stills from a moment with no cap (the baseline) or with the cap and the ghost hidden (later rounds: a film made with
--r56t_hide_caps=1), mixed in under the same neutral names.

The stills are a walk's (`walkthrough.py --still_ticks=30`): `<tick>_<context>.png`, tick = the walk's own frame counter. A frame is the
first still at or after the wanted tick (at most 29 ticks late); a missing frame fails the grid (no silent repeat).

Where a lesson starts:
  * the baseline: the spec's own "tick" per lesson (read from the film's timeline and stills by the lane; written in the spec);
  * later rounds: --log=<walk_log.json>: the walk's timeline notes "r56t cap <lesson> t=<tick>" (the lesson controller's cap log, noted
    by the walk's # R56T hunk the tick the cap first shows); the spec's "tick" is then only the fallback, logged as such.
A spec entry may give "dir" (another stills folder: the Forest probe's, the slowB half) instead of the spec's top "stills".

Usage (no Godot; reads PNG / JPG stills only):
  python tools/r56t/lesson_strips.py --spec=tools/r56t/specs/baseline.json --out=<dir> [--log=<walk_log.json>] [--seed=56]
The spec: {"stills": "<dir>", "lessons": [{"id": "H1_move", "place": "home", "input": "...", "tick": 660, "dir": "<optional>"}, ...],
           "controls": [{"id": "C1", "tick": 6000, "what": "...", "dir": "<optional>"}, ...]}
"""
from __future__ import annotations

import argparse
import json
import os
import random
import re
import sys

from PIL import Image

W, H = 640, 360
STEP = 30  # ticks between the four frames (0.5 s)
LATE_MAX = 29
NAME = re.compile(r"^(\d+)_(.+)\.(png|jpg)$")


def index(dir_: str) -> list[tuple[int, str]]:
    out: list[tuple[int, str]] = []
    for n in os.listdir(dir_):
        m = NAME.match(n)
        if m:
            out.append((int(m.group(1)), os.path.join(dir_, n)))
    out.sort()
    return out


def pick(stills: list[tuple[int, str]], tick: int) -> tuple[int, str] | None:
    for t, p in stills:
        if t >= tick:
            return (t, p) if t - tick <= LATE_MAX else None
    return None


def anchor_tick(log_path: str, e: dict) -> int:
    """A spec entry's own anchor in the walk's timeline: {"line": "<id>", "plus": ticks} (the line's start) or {"enter": "<ctx>", "plus": ticks}."""
    if not log_path or not (e.get("line") or e.get("enter")):
        return -1
    with open(log_path, encoding="utf-8") as f:
        d = json.load(f)
    want = ("line " + e["line"]) if e.get("line") else ("enter " + e["enter"])
    for ev in d.get("timeline", []):
        if str(ev.get("what", "")) == want:
            return int(round(float(ev["t"]) * 60.0)) + int(e.get("plus", 0))
    return -1


def cap_ticks(log_path: str) -> dict[str, int]:
    with open(log_path, encoding="utf-8") as f:
        d = json.load(f)
    out: dict[str, int] = {}
    rx = re.compile(r"r56t cap (\S+) t=(\d+)")
    for e in d.get("timeline", []):
        m = rx.search(str(e.get("what", "")))
        if m and m.group(1) not in out:
            out[m.group(1)] = int(m.group(2))
    return out


def grid(frames: list[str]) -> Image.Image:
    g = Image.new("RGB", (W * 2, H * 2), (0, 0, 0))
    for i, p in enumerate(frames):
        im = Image.open(p).convert("RGB")
        if im.size != (W, H):
            raise SystemExit(f"FAIL: {p} is {im.size}, not 640x360 (a still must be 1x)")
        g.paste(im, ((i % 2) * W, (i // 2) * H))
    return g


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--spec", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--log", default="")
    ap.add_argument("--seed", type=int, default=56)
    ap.add_argument("--first", type=int, default=1, help="the first neutral number (a second set in the same round never reuses a name)")
    a = ap.parse_args()
    with open(a.spec, encoding="utf-8") as f:
        spec = json.load(f)
    caps = cap_ticks(a.log) if a.log else {}
    cache: dict[str, list[tuple[int, str]]] = {}

    def stills_of(e: dict) -> list[tuple[int, str]]:
        d = e.get("dir") or spec["stills"]
        if d not in cache:
            cache[d] = index(d)
        return cache[d]

    items: list[dict] = []
    for e in spec.get("lessons", []):
        at = anchor_tick(a.log, e)
        t0 = caps.get(e["id"], at if at >= 0 else int(e.get("tick", -1)))
        src = "cap log" if e["id"] in caps else ("timeline" if at >= 0 else "spec")
        items.append({**e, "kind": "lesson", "t0": t0, "from": src})
    for e in spec.get("controls", []):
        at = anchor_tick(a.log, e)
        items.append({**e, "kind": "control", "t0": at if at >= 0 else int(e.get("tick", -1)), "from": "timeline" if at >= 0 else "spec", "input": "(control: no cap)"})
    rnd = random.Random(a.seed)
    rnd.shuffle(items)
    gdir = os.path.join(a.out, "grids")
    os.makedirs(gdir, exist_ok=True)
    for n in os.listdir(gdir):  # a re-run never leaves an old grid under a neutral name
        if n.startswith("grid_"):
            os.remove(os.path.join(gdir, n))
    key: list[dict] = []
    fails = 0
    for i, e in enumerate(items, 1):
        name = f"grid_{i + a.first - 1:02d}.png"
        st = stills_of(e)
        got = [pick(st, e["t0"] + k * STEP) for k in range(4)] if e["t0"] >= 0 else [None]
        if any(g is None for g in got):
            print(f"FAIL {e['id']}: a frame is missing near tick {e['t0']} in {e.get('dir') or spec['stills']}")
            fails += 1
            continue
        grid([p for _, p in got]).save(os.path.join(gdir, name))
        key.append({"grid": name, "id": e["id"], "kind": e["kind"], "place": e.get("place", ""), "input": e.get("input", ""),
                    "what": e.get("what", ""), "t0": e["t0"], "t0_from": e["from"], "frames": [os.path.basename(p) for _, p in got]})
    with open(os.path.join(a.out, "KEY_not_for_readers.json"), "w", encoding="utf-8", newline="\n") as f:
        json.dump(key, f, indent=1)
    with open(os.path.join(a.out, "KEY_not_for_readers.txt"), "w", encoding="utf-8", newline="\n") as f:
        for k in key:
            f.write(f"{k['grid']}  {k['kind']:8s} {k['id']:14s} {k['place']:9s} t0={k['t0']} ({k['t0_from']})  right input: {k['input']}\n")
    print(f"{len(key)} grids in {gdir} ({sum(1 for k in key if k['kind'] == 'control')} controls); key: {os.path.join(a.out, 'KEY_not_for_readers.txt')}; fails {fails}")
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
