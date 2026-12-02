#!/usr/bin/env python3
"""Run 53 lane F: reads a feel log (tools/r53f/feel_log.gd) and prints the numbers ANSWERS 2 asks for, per room.

  python tools/r53f/feel_report.py <feel.jsonl> [<audit.jsonl>]
Camera (base position, without the shake): per room the ticks, SNAP8 = ticks the view's y moved > 8 px AND more than his own y step + 1
(a move he did not make), the worst such step; X20 the same for x at 20 px; OBS = the R52 observer's camsnap count (y > 14 / x > 20 on the screen centre).
Shake: runs of ticks with a non-zero offset (count, the longest, the biggest px; over budget = > 4 px or > 8 ticks).
Hits: per Crunch kind (light / finisher / kill ...) the victim freeze (max of HitFeedback's and the crunch's), the push asked, the measured knockback.
"""
from __future__ import annotations

import json
import sys
from collections import defaultdict
from pathlib import Path


def rows(p: Path) -> tuple[list[list], list[dict]]:
    cam: list[list] = []
    ev: list[dict] = []
    if not p.exists():
        return cam, ev
    for ln in p.read_text(encoding="utf-8", errors="replace").splitlines():
        try:
            r = json.loads(ln)
        except json.JSONDecodeError:
            continue
        if isinstance(r, list) and r and r[0] == "c":
            cam.append(r)
        elif isinstance(r, dict):
            ev.append(r)
    return cam, ev


def report(feel: Path, audit: Path | None = None) -> list[str]:
    cam, ev = rows(feel)
    out: list[str] = []
    per: dict[str, dict] = defaultdict(lambda: {"ticks": 0, "snap8": 0, "worst": 0, "worst_t": 0, "x20": 0, "worst_x": 0, "runs": [], "cap_ticks": 0})
    prev = None
    run_len = 0
    run_amp = 0
    run_room = ""
    since_room = 0
    for r in cam:
        _, t, room, cx, cy, ox, oy, hx, hy, st, fl = r
        d = per[room]
        d["ticks"] += 1
        if prev is not None and prev[2] == room and t == prev[1] + 1:
            since_room += 1
            dcy, dhy = cy - prev[4], hy - prev[8]
            dcx, dhx = cx - prev[3], hx - prev[7]
            if abs(dhy) >= 100 or abs(dhx) >= 100:
                d["tp_t"] = t  # he was moved 100+ px in one tick: a respawn or the bot's ASSIST
            far = t - d.get("tp_t", -1000) <= 40  # the view's own pan after it (Run 52's follow), not a snap
            if far:
                d["catchup"] = d.get("catchup", 0) + 1
            if since_room > 3 and abs(dhy) < 100 and abs(dhx) < 100 and not far:
                beyond = abs(dcy) - abs(dhy)
                if abs(dcy) > 8 and beyond > 1:
                    d["snap8"] += 1
                if beyond > d["worst"]:
                    d["worst"], d["worst_t"] = beyond, t
                bx = abs(dcx) - abs(dhx)
                if abs(dcx) > 20 and bx > 1:
                    d["x20"] += 1
                d["worst_x"] = max(d["worst_x"], bx)
        else:
            since_room = 0
        amp = max(abs(ox), abs(oy))
        if amp > 0:
            run_len += 1
            run_amp = max(run_amp, amp)
            run_room = room
        elif run_len:
            per[run_room]["runs"].append((run_len, run_amp))
            run_len = run_amp = 0
        prev = r
    if run_len:
        per[run_room]["runs"].append((run_len, run_amp))
    obs: dict[str, int] = defaultdict(int)
    if audit and audit.exists():
        for ln in audit.read_text(encoding="utf-8", errors="replace").splitlines():
            try:
                a = json.loads(ln)
            except json.JSONDecodeError:
                continue
            if a.get("k") == "camsnap":
                obs[str(a.get("room", ""))] += 1
    out.append("CAMERA per room: ticks | catch-up ticks (<= 40 ticks after a respawn / teleport of 100+ px: the view's own pan, not counted) | SNAP8 (y > 8 px beyond his step) | worst y beyond his step (t) | X20 | worst x beyond | OBS camsnaps")
    for room, d in per.items():
        out.append(f"  {room:14s} {d['ticks']:6d} | catch-up {d.get('catchup', 0):4d} | snap8 {d['snap8']:3d} | worst {d['worst']:3d} px (t {d['worst_t']}) | x20 {d['x20']:3d} | worst x {d['worst_x']:3d} | obs {obs.get(room, 0)}")
    out.append("SHAKE per room: runs | longest ticks | biggest px | over budget (> 4 px or > 8 ticks)")
    for room, d in per.items():
        rs = d["runs"]
        if rs:
            out.append(f"  {room:14s} runs {len(rs):3d} | longest {max(x[0] for x in rs):3d} | biggest {max(x[1] for x in rs):2d} px | over {sum(1 for x in rs if x[0] > 8 or x[1] > 4)}")
    # FRAMING: where he stands on the screen (his feet's y in the 360 px view) while he climbs (his y 30 ticks ago is 40+ px lower), drops (40+ px
    # higher) or goes level: the px of room the view shows ahead of him (above when climbing = his screen y - 48 body; below when dropping = 360 - his screen y)
    by_t = {r[1]: r for r in cam}
    fr: dict[str, dict[str, list[int]]] = defaultdict(lambda: {"climb": [], "drop": [], "level": []})
    for r in cam:
        p30 = by_t.get(r[1] - 30)
        if p30 is None or p30[2] != r[2] or abs(r[8] - p30[8]) > 600:
            continue
        sy = r[8] - r[4] + 180
        k = "climb" if r[8] - p30[8] <= -40 else ("drop" if r[8] - p30[8] >= 40 else "level")
        fr[r[2]][k].append(sy)
    out.append("FRAMING per room: his feet's screen y (median, of 360) climbing / dropping / level, and the view ahead (above when climbing, below when dropping)")
    for room, d in fr.items():
        def med(a: list[int]) -> int:
            return sorted(a)[len(a) // 2] if a else -1
        c, dr, lv = med(d["climb"]), med(d["drop"]), med(d["level"])
        out.append(f"  {room:14s} climb {c:4d} (n {len(d['climb']):4d}, sees {c - 48 if c >= 0 else -1:4d} px above) | drop {dr:4d} (n {len(d['drop']):4d}, sees {360 - dr if dr >= 0 else -1:4d} px below) | level {lv:4d}")
    hits = [e for e in ev if e.get("k") == "hit"]
    knocks = {(e["victim"], e["t"] - e["ticks"]): e for e in ev if e.get("k") == "knock"}
    by: dict[str, list] = defaultdict(list)
    for h in hits:
        key = f"{h.get('kind') or h.get('tier') or '?'}/{h.get('weight') or '?'}"
        kn = knocks.get((h["victim"], h["t"]))
        by[key].append((max(h.get("hf_freeze", -1), h.get("cr_freeze", -1)), h.get("push", -1), kn["dx"] if kn else None, h.get("shake", -1)))
    out.append(f"HITS {len(hits)}: kind/victim weight: n | victim freeze ticks (min-max) | push asked px | measured knockback |dx| px (min-max) | shake px")
    for key in sorted(by):
        v = by[key]
        fz = [x[0] for x in v]
        pu = sorted({x[1] for x in v})
        dx = [abs(x[2]) for x in v if x[2] is not None]
        sh = sorted({x[3] for x in v})
        out.append(f"  {key:22s} n {len(v):3d} | freeze {min(fz)}-{max(fz)} | push {pu} | knock {min(dx) if dx else '-'}-{max(dx) if dx else '-'} | shake {sh}")
    # LOOPS: ticks each drawing of a near enemy's clip is held (the "e" rows: --feel_enemy=)
    holds: dict[str, list[int]] = defaultdict(list)
    last: dict[str, tuple] = {}
    for ln in feel.read_text(encoding="utf-8", errors="replace").splitlines() if feel.exists() else []:
        try:
            r = json.loads(ln)
        except json.JSONDecodeError:
            continue
        if isinstance(r, list) and r and r[0] == "e":
            _, t, room, name, clip, idx = r
            k = name
            if k in last and last[k][1] == clip and last[k][2] == idx and last[k][0] == t - 1:
                last[k] = (t, clip, idx, last[k][3] + 1)
            else:
                if k in last:
                    holds[f"{name}.{last[k][1]}"].append(last[k][3])
                last[k] = (t, clip, idx, 1)
    if holds:
        out.append("LOOPS: ticks a drawing is held (median, n; the first and last runs of a clip are cut short)")
        for key in sorted(holds):
            h = sorted(holds[key][1:-1]) if len(holds[key]) > 2 else sorted(holds[key])
            if h:
                out.append(f"  {key:28s} median {h[len(h) // 2]} ticks (n {len(h)}, max {max(h)})")
    hurts = [e for e in ev if e.get("k") == "hurt"]
    lands = [e for e in ev if e.get("k") == "land"]
    big = [e for e in lands if abs(e.get("dy_floor", 0)) >= 20]
    out.append(f"HURTS {len(hurts)}; LANDINGS {len(lands)} ({len(big)} on a ledge >= 20 px from the last floor)")
    return out


if __name__ == "__main__":
    f = Path(sys.argv[1])
    a = Path(sys.argv[2]) if len(sys.argv) > 2 else None
    print("\n".join(report(f, a)))
