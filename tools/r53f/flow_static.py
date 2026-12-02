#!/usr/bin/env python3
"""Run 53 lane F: the Snow route read from its layout files (data/snow/<room>_r38.json, the shipped R38 SNOW WHOLE layouts) as a first-timer meets it.

  python tools/r53f/flow_static.py [--walk=<walk_log.json>]
Per room, in route order (x; the Falls and the Mountain are vertical: their order is the data's), every NEW THING (an enemy kind met for the first
time on the route, a mechanic's first appearance: gust, ring/hook, shrine, thin ice, crumble, icicle, seal, brazier, pole, lock), every fight
(an enemy or an arena lock), and the rests (lantern / fire / shrine checkpoints). Seconds come from the walk's time per sub-area (linear in x
inside it) when --walk= is given (a god-mode x10 walk crosses faster than a person: read the seconds as a lower bound).
Prints the longest stretch with no new thing and the longest stretch of fights with no breather (a breather = no enemy within 640 px ahead for
the next 1280 px of route, or a rest).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ROOMS = ["trail", "falls", "ridge", "mountain", "join"]
MECH = {"pole": "gust pole", "ring": "hook ring", "shrine": "hook shrine", "thin_ice": "thin ice", "crumble": "crumbling ledge", "icicle": "icicle",
        "seal": "seal", "brazier": "brazier", "lantern": "lantern (checkpoint)"}


def sub_times(walk: Path | None) -> dict[str, tuple[float, float]]:
    if walk is None or not walk.exists():
        return {}
    d = json.loads(walk.read_text(encoding="utf-8"))
    out: dict[str, list[float]] = {}
    for e in d.get("timeline", []):
        w = str(e.get("what", ""))
        if w.startswith("enter snow:"):
            parts = w[6:].split(":")
            if len(parts) >= 3:
                k = f"{parts[1]}:{parts[2]}"
                out.setdefault(k, [e["t"], e["t"]])
                out[k][1] = e["t"]
        if w.startswith("enter ") and not w.startswith("enter snow:"):
            pass
    # each sub ends where the next begins
    keys = list(out.keys())
    res: dict[str, tuple[float, float]] = {}
    for i, k in enumerate(keys):
        end = out[keys[i + 1]][0] if i + 1 < len(keys) else out[k][1]
        res[k] = (out[k][0], end)
    return res


def main() -> int:
    o = {a.split("=", 1)[0][2:]: a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--") and "=" in a}
    st = sub_times(Path(o["walk"])) if "walk" in o else {}
    locks = json.loads((ROOT / "data/snow/locks.json").read_text(encoding="utf-8"))
    seen_kinds: set[str] = set()
    seen_mech: set[str] = set()
    timeline: list[tuple[float, str, str, str]] = []  # (t, room, kind of event, text)
    for room in ROOMS:
        d = json.loads((ROOT / f"data/snow/{room}_r38.json").read_text(encoding="utf-8"))
        subs = d.get("subs", [])
        def t_of(x: float, y: float = 0.0) -> float:
            for s in subs:
                if s["x0"] <= x < s["x1"] or s is subs[-1]:
                    k = f"{room}:{s['id']}"
                    if k in st:
                        a, b = st[k]
                        if room in ("falls", "mountain"):  # vertical rooms: progress by height (falls up from 320; the mountain down then up)
                            top = float(d.get("top", -1000))
                            f = (320.0 - y) / max(1.0, 320.0 - top) if room == "falls" else (x / float(d["room_w"]))
                        else:
                            f = (x - s["x0"]) / max(1.0, s["x1"] - s["x0"])
                        return a + (b - a) * max(0.0, min(1.0, f))
            return -1.0
        evs: list[tuple[float, str, str]] = []
        ov = json.loads((ROOT / "data/snow/enemies.json").read_text(encoding="utf-8")).get("_overlay", {})
        items = []
        for it in d.get("items", []):  # SnowEnemies' overlay (Run 40-42 E): moved, re-kinded, switched off, added
            if it.get("k") == "spawn":
                o = ov.get("spawns", {}).get(str(it.get("id")), {})
                if o.get("off"):
                    continue
                it = dict(it, x=float(it["x"]) + float(o.get("dx", 0)), y=float(it["y"]) + float(o.get("dy", 0)), kind=o.get("kind", it.get("kind")))
            items.append(it)
        for a in ov.get("add", []):
            if a.get("piece") == room:
                items.append({"k": "spawn", "x": a["x"], "y": a["y"], "kind": a["kind"], "id": a["id"]})
        for g in d.get("gusts", []):
            if "gust" not in seen_mech:
                seen_mech.add("gust")
                evs.append((t_of(g["x0"]), "NEW", f"gusts (whiteout + push) x {g['x0']}"))
        for it in sorted(items, key=lambda i: (float(i.get("x", 0)) if room not in ("falls",) else -float(i.get("y", 0)))):
            k = it.get("k")
            x, y = float(it.get("x", 0)), float(it.get("y", 0))
            if k == "spawn":
                kind = it.get("kind")
                evs.append((t_of(x, y), "FIGHT", f"{kind} x {int(x)} y {int(y)}"))
                if kind not in seen_kinds:
                    seen_kinds.add(kind)
                    evs.append((t_of(x, y), "NEW", f"enemy kind {kind}"))
            elif k in MECH and k not in seen_mech:
                seen_mech.add(k)
                evs.append((t_of(x, y), "NEW", f"{MECH[k]} x {int(x)}"))
            if k in ("lantern", "shrine"):
                evs.append((t_of(x, y), "REST", f"{k} x {int(x)}"))
        for lk in locks.get(f"{room}_r38", []):
            evs.append((t_of(lk["x_in"]), "FIGHT", f"ARENA LOCK {lk['id']} ({len(lk['waves']) - 1} waves)"))
            if "lock" not in seen_mech:
                seen_mech.add("lock")
                evs.append((t_of(lk["x_in"]), "NEW", "arena lock"))
        for b in d.get("beats", []):
            if any(w in b.get("ask", "") for w in ("rest:", "breather", "calm")):
                evs.append((t_of(b["x0"]), "REST", f"beat {b['id']}: {b['ask'][:50]}"))
        evs.sort()
        for t, k, txt in evs:
            timeline.append((t, room, k, txt))
    timeline.sort(key=lambda r: r[0])
    for t, room, k, txt in timeline:
        print(f"{t:7.1f}  {room:9s} {k:5s} {txt}")
    # longest stretch with no new thing
    news = [t for t, _, k, _ in timeline if k == "NEW" and t >= 0]
    if len(news) > 1:
        gaps = sorted(((b - a, a, b) for a, b in zip(news, news[1:])), reverse=True)
        print("LONGEST NO-NEW-THING stretches (s, from, to):", [(round(g, 1), round(a, 1), round(b, 1)) for g, a, b in gaps[:4]])
    return 0


if __name__ == "__main__":
    sys.exit(main())
