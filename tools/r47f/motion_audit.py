"""Run 47 lane F: THE MOTION AUDIT. Reads the per-tick log a capture-free walk writes when CALAMITY_R47_AUDIT=1 and --r47census are both on
(DesireVisual._census_log, '# R47' hunk): one line per physics tick {t, id, i, x, y (Desire's rounded position), px, py (its raw logic position), bx, by (where its body
sprite is drawn), cx, cy (the camera's centre), hx, hy (the hero), tw (tweens processed this tick), fl, st}.

  python tools/r47f/motion_audit.py <audit.jsonl> [--md=docs/goal47/MOTION_AUDIT.md] [--label=Hall]

Spans it names (every one with its ticks, the clip id and the numbers; "moves" = the drawn body travels):
  HOLD       one drawing on screen > 12 ticks while the body travels >= 12 px over the span (the drawing slides: Run 20's hold log, per phase)
  SUBPIXEL   the body sprite is drawn on a half pixel (a float position that reached the screen)
  JITTER     a 1 px back-and-forth in the drawn body (+1, -1, +1, -1 within 8 ticks) or in the camera's centre
  SLIDE      one drawing on screen 9-12 ticks while the body travels >= 24 px over the span (a shorter slide than HOLD)
  CAMERA     the camera's own centre stutters: its per-tick step alternates 0 / 1 px (0,1,0,1,...) for 8+ ticks, or reverses direction (+1 then -1) while a pan is on
  START      the body starts from rest at >= 6 px/tick in one tick (a strike, a lunge: by design fast; listed per clip id so the fast ones are chosen, not found)
  STOP       the body stops from >= 6 px/tick to rest in one tick (no settle): counted per clip id, with the worst speed
  TWEEN      a tween processed during a fight stage (another time source than the physics tick; counted per stage)
Numbers per phase: ticks, travel per clip, the worst of each class. Exit code 0 always (it names, it does not judge).
"""
from __future__ import annotations

import json
import sys
from collections import Counter, defaultdict
from pathlib import Path


def load(p: str) -> list[dict]:
    rows = []
    for ln in Path(p).read_text(encoding="utf-8").splitlines():
        ln = ln.strip()
        if ln.startswith("{"):
            try:
                rows.append(json.loads(ln))
            except json.JSONDecodeError:
                pass
    rows.sort(key=lambda r: r["t"])
    # one row per tick (the last of a tick wins)
    by_t: dict[int, dict] = {}
    for r in rows:
        by_t[int(r["t"])] = r
    return [by_t[k] for k in sorted(by_t)]


def spans_hold(rows: list[dict]) -> list[str]:
    out: list[str] = []
    i = 0
    n = len(rows)
    while i < n:
        j = i
        while j + 1 < n and rows[j + 1]["i"] == rows[i]["i"] and rows[j + 1]["t"] == rows[j]["t"] + 1:
            j += 1
        L = j - i + 1
        if L > 12:
            xs = [r.get("bx", r["x"]) for r in rows[i:j + 1]]
            ys = [r.get("by", r["y"]) for r in rows[i:j + 1]]
            travel = ((max(xs) - min(xs)) ** 2 + (max(ys) - min(ys)) ** 2) ** 0.5
            if travel >= 12:
                out.append(f"HOLD {L} ticks, drawing {rows[i]['i']} ({rows[i]['id']}), t {rows[i]['t']}-{rows[j]['t']}, body travels {travel:.0f} px, stage {rows[i].get('st', '')}")
        i = j + 1
    return out


def alternations(vals: list[float], t0: list[int], what: str, win: int = 8) -> list[str]:
    out: list[str] = []
    d = [vals[k + 1] - vals[k] for k in range(len(vals) - 1)]
    k = 0
    while k < len(d) - 3:
        if all(abs(d[k + m]) == 1 for m in range(4)) and all(d[k + m] == -d[k + m + 1] for m in range(3)):
            e = k + 4
            while e < len(d) and abs(d[e]) == 1 and d[e] == -d[e - 1] and e - k < win * 4:
                e += 1
            out.append(f"JITTER {what} +-1 px x{e - k} at t {t0[k]}-{t0[min(e, len(t0) - 1)]}")
            k = e
        else:
            k += 1
    return out


def analyse(rows: list[dict], label: str) -> str:
    lines = [f"## {label}: {len(rows)} ticks ({len(rows) / 60:.1f} s)", ""]
    if not rows or "bx" not in rows[0]:
        lines.append("no audit fields in the log (run with CALAMITY_R47_AUDIT=1)")
        return "\n".join(lines) + "\n"
    findings: dict[str, list[str]] = defaultdict(list)
    findings["HOLD"] = spans_hold(rows)
    # sub-pixel draw positions
    sub = [r for r in rows if abs(r["bx"] - round(r["bx"])) > 0.01 or abs(r["by"] - round(r["by"])) > 0.01]
    if sub:
        ids = Counter(r["id"] for r in sub).most_common(5)
        findings["SUBPIXEL"].append(f"SUBPIXEL {len(sub)} ticks drawn on a fractional pixel, first t {sub[0]['t']} ({sub[0]['bx']}, {sub[0]['by']}); ids {ids}")
    # jitter in segments of consecutive ticks
    seg_start = 0
    for k in range(1, len(rows) + 1):
        if k == len(rows) or rows[k]["t"] != rows[k - 1]["t"] + 1:
            seg = rows[seg_start:k]
            if len(seg) > 6:
                ts = [r["t"] for r in seg]
                findings["JITTER"] += alternations([r["bx"] for r in seg], ts, "body x")
                findings["JITTER"] += alternations([r["by"] for r in seg], ts, "body y")
                findings["JITTER"] += alternations([r["cx"] for r in seg], ts, "camera x")
                findings["JITTER"] += alternations([r["cy"] for r in seg], ts, "camera y")
            seg_start = k
    # camera: stutter (0/1 alternation) and reversals, on consecutive ticks only
    cam_stutter = 0
    cam_rev = 0
    run = 0
    last_nz = 0
    for k in range(2, len(rows)):
        p, a, b = rows[k - 2], rows[k - 1], rows[k]
        if not (a["t"] == p["t"] + 1 and b["t"] == a["t"] + 1):
            run = 0
            continue
        d0 = a["cx"] - p["cx"]
        d1 = b["cx"] - a["cx"]
        if abs(d0) <= 1 and abs(d1) <= 1 and (abs(d0) + abs(d1)) == 1:
            run += 1
        else:
            run = 0
        if run == 8:
            cam_stutter += 1
            findings["CAMERA"].append(f"CAMERA x steps 0/1 px alternately for 8+ ticks at t {b['t']} (stage {b.get('st', '')}, id {b['id']})")
        if d1 != 0:
            if last_nz * d1 < 0:
                cam_rev += 1
                if cam_rev <= 12:
                    findings["CAMERA"].append(f"CAMERA x reverses ({last_nz:+.0f} then {d1:+.0f}) at t {b['t']} (stage {b.get('st', '')}, id {b['id']})")
            last_nz = d1
    # speed starts and stops per clip, and slides
    starts: Counter = Counter()
    stops: Counter = Counter()
    w_start: dict[str, tuple[float, int]] = {}
    w_stop: dict[str, tuple[float, int]] = {}
    for k in range(2, len(rows)):
        p, a, b = rows[k - 2], rows[k - 1], rows[k]
        if not (a["t"] == p["t"] + 1 and b["t"] == a["t"] + 1):
            continue
        v0 = ((a["bx"] - p["bx"]) ** 2 + (a["by"] - p["by"]) ** 2) ** 0.5
        v1 = ((b["bx"] - a["bx"]) ** 2 + (b["by"] - a["by"]) ** 2) ** 0.5
        if v0 < 1.0 and v1 >= 6 and v1 < 120:
            starts[b["id"]] += 1
            if v1 > w_start.get(b["id"], (0.0, 0))[0]:
                w_start[b["id"]] = (v1, b["t"])
        if v1 < 1.0 and v0 >= 6 and v0 < 120:
            stops[a["id"]] += 1
            if v0 > w_stop.get(a["id"], (0.0, 0))[0]:
                w_stop[a["id"]] = (v0, a["t"])
    for cid, cnt in starts.most_common(12):
        findings["START"].append(f"START {cnt}x in {cid}: up to {w_start[cid][0]:.0f} px/tick from rest at t {w_start[cid][1]}")
    for cid, cnt in stops.most_common(12):
        findings["STOP"].append(f"STOP {cnt}x in {cid}: from up to {w_stop[cid][0]:.0f} px/tick to rest at t {w_stop[cid][1]}")
    # slides (9-12 ticks on one drawing with >= 24 px of travel)
    i = 0
    n = len(rows)
    while i < n:
        j = i
        while j + 1 < n and rows[j + 1]["i"] == rows[i]["i"] and rows[j + 1]["t"] == rows[j]["t"] + 1:
            j += 1
        L = j - i + 1
        if 9 <= L <= 12:
            xs = [r["bx"] for r in rows[i:j + 1]]
            ys = [r["by"] for r in rows[i:j + 1]]
            tr = ((max(xs) - min(xs)) ** 2 + (max(ys) - min(ys)) ** 2) ** 0.5
            if tr >= 24:
                findings["SLIDE"].append(f"SLIDE {L} ticks on drawing {rows[i]['i']} ({rows[i]['id']}) at t {rows[i]['t']}, body travels {tr:.0f} px, stage {rows[i].get('st', '')}")
        i = j + 1
    # tweens during fight stages
    tw = Counter(r.get("st", "") for r in rows if int(r.get("tw", 0)) > 0)
    for st, cnt in tw.most_common():
        findings["TWEEN"].append(f"TWEEN {cnt} ticks with a tween running in stage '{st}'")
    # travel per clip
    travel: dict[str, float] = defaultdict(float)
    ticks_of: Counter = Counter()
    for k in range(1, len(rows)):
        a, b = rows[k - 1], rows[k]
        if b["t"] == a["t"] + 1:
            travel[b["id"]] += ((b["bx"] - a["bx"]) ** 2 + (b["by"] - a["by"]) ** 2) ** 0.5
            ticks_of[b["id"]] += 1
    lines.append("| class | count | worst |")
    lines.append("|---|---|---|")
    for cls in ("HOLD", "SLIDE", "SUBPIXEL", "JITTER", "CAMERA", "START", "STOP", "TWEEN"):
        f = findings.get(cls, [])
        lines.append(f"| {cls} | {len(f)} | {(f[0] if f else '-').replace('|', '/')[:150]} |")
    lines.append("")
    for cls in ("HOLD", "SLIDE", "SUBPIXEL", "JITTER", "CAMERA", "START", "STOP", "TWEEN"):
        for f in findings.get(cls, [])[:25]:
            lines.append("- " + f)
    lines += ["", "Travel per clip (px, ticks): " + ", ".join(f"{c} {travel[c]:.0f}/{ticks_of[c]}" for c, _ in ticks_of.most_common(10))]
    return "\n".join(lines) + "\n"


def main() -> int:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    opts = dict(a[2:].split("=", 1) if "=" in a else (a[2:], "1") for a in sys.argv[1:] if a.startswith("--"))
    if not args:
        print(__doc__)
        return 1
    rows = load(args[0])
    label = opts.get("label", Path(args[0]).stem)
    if "by-stage" in opts:
        text = ""
        for st, nm in (("chamber", "THE HALL (chamber)"), ("ledge", "THE CLOISTER (ledge)"), ("fall", "THE FALL (fall)")):
            sub = [r for r in rows if r.get("st") == st]
            if sub:
                text += analyse(sub, f"{label}: {nm}") + "\n"
    else:
        text = analyse(rows, label)
    print(text)
    if "md" in opts:
        p = Path(opts["md"])
        p.parent.mkdir(parents=True, exist_ok=True)
        if "append" in opts and p.exists():
            p.write_text(p.read_text(encoding="utf-8") + "\n" + text, encoding="utf-8", newline="\n")
        else:
            p.write_text(text, encoding="utf-8", newline="\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
