"""Run 22 lane A (item 1; Run 21 lane E: read tools/r21/e_moves_audit.tscn's per-tick log and list the clunky moments.

  pop   the torso centre (his drawn pixels in the top 22 rows, relative to his feet) jumps > 6 px between two ticks
  hold  one body picture stays on screen > 12 ticks while he is not idle/standing still (an authored idle hold is not counted)
  snap  a clip change with a body box jump > 6 px (the in-between is skipped)
Ranked by size x how often GG sees the move (weights below).

  python tools/r22/a_moves_pops.py <audit.json> [--json out.json]
"""
import json
import sys

import numpy as np

_grid = {}


def grid(i, r):
    if i not in _grid:
        g = np.zeros((128, 128), np.float32)
        m = r.get("m", [])
        for k in range(0, len(m), 2):
            x, y = m[k], m[k + 1]
            if 0 <= x < 128 and 0 <= y < 128:
                g[y, x] = 1.0
        _grid[i] = np.fft.rfft2(g)
    return _grid[i]


def best_shift_xy(i, p, j, r, R=14):
    """The signed body movement (dx, dy) from tick i's drawn body to tick j's (+ x forward, + y down): the shift that best lays one on the other, negated."""
    if not p.get("m") or not r.get("m"):
        return (0, 0)
    c = np.fft.irfft2(grid(i, p) * np.conj(grid(j, r)), s=(128, 128))
    best, bs = -1.0, (0, 0)
    for dy in range(-R, R + 1):
        for dx in range(-R, R + 1):
            v = c[dy % 128, dx % 128] - 0.02 * (abs(dx) + abs(dy))  # ties go to the smaller shift
            if v > best:
                best, bs = v, (dx, dy)
    return (-bs[0], -bs[1])


def best_shift(i, p, j, r, R=14):
    """The whole-body shift (px) that best lays tick j's drawn body on tick i's (most shared pixels): an arm moving is 0, a body jump is the jump."""
    t = best_shift_xy(i, p, j, r, R)
    return max(abs(t[0]), abs(t[1]))

POP = 6.0
HOLD = 12
# how often GG sees a segment (1 = rare .. 5 = every second of play)
SEEN = {"idle": 3, "run_start": 5, "stop": 4, "turn": 4, "jump": 5, "jump_run": 5, "double_jump": 4, "dash": 3, "dash_run": 4,
        "dash_air": 4, "hard_land": 2, "sword_combo": 4, "sword_run": 5, "sword_air": 4, "sword_up": 3, "magic": 3, "magic_air": 3,
        "bow": 3, "bow_air": 3, "parry": 5, "parry_run": 4, "hurt": 4, "hurt_air": 3, "rmb_ferrum_tap": 3, "rmb_ferrum_hold": 3, "rmb_ferrum_run": 3, "down_air": 3, "up_air": 3,
        "rmb_arcanum": 3, "rmb_sagitta": 3, "wall": 3}
STILL_CLIPS = {"idle"}


def centre(r):
    return ((r["x0"] + r["x1"]) * 0.5, (r["y0"] + r["y1"]) * 0.5)


def analyse(rows):
    ev = []
    run = 1
    for i in range(1, len(rows)):
        r, p = rows[i], rows[i - 1]
        if r["seg"] in ("end",) or r["seg"] != p["seg"] and p["seg"] == "":
            continue
        same = r["pic"] == p["pic"] and r.get("off") == p.get("off")
        dt = 0.0 if same else (best_shift(i - 1, p, i, r) if "m" in r else ((r["tx"] - p["tx"]) ** 2 + (r["ty"] - p["ty"]) ** 2) ** 0.5)
        db = dt
        clip_change = r["anim"] != p["anim"]
        flip = r["pic"].endswith("f1") != p["pic"].endswith("f1")
        if flip:
            continue  # a turn mirrors the drawing: not a pop
        where = "%s:%d -> %s:%d" % (p["anim"], p["fr"], r["anim"], r["fr"])
        if clip_change and max(dt, db) > POP:
            ev.append({"kind": "snap", "seg": r["seg"], "size": round(max(dt, db), 1), "at": where, "tick": i})
        elif dt > POP:
            ev.append({"kind": "pop", "seg": r["seg"], "size": round(dt, 1), "at": where, "tick": i})
        if r["pic"] == p["pic"]:
            run += 1
        else:
            if run > HOLD and p["anim"] not in STILL_CLIPS and not (abs(p["vx"]) < 1 and p["floor"] and p["move"] == ""):
                ev.append({"kind": "hold", "seg": p["seg"], "size": run, "at": "%s:%d" % (p["anim"], p["fr"]), "tick": i - run})
            run = 1
    for e in ev:
        unit = e["size"] / (POP if e["kind"] != "hold" else HOLD)
        e["score"] = round(unit * SEEN.get(e["seg"], 2), 2)
    return ev


def main():
    path = sys.argv[1]
    rows = json.load(open(path, encoding="utf-8"))["rows"]
    ev = analyse(rows)
    # one line per (kind, at): keep the worst
    best = {}
    for e in ev:
        k = (e["kind"], e["at"].split(" -> ")[0].split(":")[0] + ">" + e["at"].split(" -> ")[-1].split(":")[0], e["seg"])
        if k not in best or e["score"] > best[k]["score"]:
            best[k] = e
    ranked = sorted(best.values(), key=lambda e: -e["score"])
    pops = [e for e in ev if e["kind"] == "pop"]
    snaps = [e for e in ev if e["kind"] == "snap"]
    holds = [e for e in ev if e["kind"] == "hold"]
    summ = {"worst_pop": max([e["size"] for e in pops] or [0]), "worst_snap": max([e["size"] for e in snaps] or [0]),
            "worst_hold": max([e["size"] for e in holds] or [0]), "pops": len(pops), "snaps": len(snaps), "holds": len(holds)}
    print("R22A SUMMARY", json.dumps(summ))
    for e in ranked[:25]:
        r, q = rows[e["tick"]], rows[e["tick"] - 1] if e["kind"] != "hold" else rows[e["tick"]]
        print("  %-5s %-12s %5s  score %5.2f  %s  (tick %d)  lag %.0f>%.0f slide %.1f>%.1f ease %s>%s" % (e["kind"], e["seg"], e["size"], e["score"], e["at"], e["tick"],
              q.get("lag", 0), r.get("lag", 0), q.get("slide", 0), r.get("slide", 0), q.get("r21e", ""), r.get("r21e", "")))
    gaps = [r.get("wing_gap") for r in rows if r.get("wing_gap") is not None and r.get("wing_vis", True)]
    if gaps:
        bad = {}
        for r in rows:
            g = r.get("wing_gap")
            if g is not None and g > 1:
                key = "%s:%d" % (r["anim"], r["fr"])
                bad[key] = max(bad.get(key, 0), g)
        print("R22A WINGS gap max %.1f, ticks > 1 px: %d of %d; poses %s" % (max(gaps), sum(1 for g in gaps if g > 1), len(gaps),
              sorted({r.get("wing_pose", "") for r in rows})))
        for k, g in sorted(bad.items(), key=lambda kv: -kv[1])[:12]:
            print("   gap %.1f at %s" % (g, k))
        summ["wing_gap_max"] = max(gaps)
        summ["wing_gap_ticks"] = sum(1 for g in gaps if g > 1)
    if "--json" in sys.argv:
        json.dump({"summary": summ, "ranked": ranked}, open(sys.argv[sys.argv.index("--json") + 1], "w"), indent=1)


if __name__ == "__main__":
    main()
