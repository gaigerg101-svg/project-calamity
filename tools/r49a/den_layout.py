"""Run 49 lane A: the den's play layer as ONE script (rooms/snow/boss49/arena49.json + a layout still + the hook-graph check).

  python tools/r49a/den_layout.py write          writes arena49.json
  python tools/r49a/den_layout.py still [out]    draws the whole 1920 x 1080 rect (grey play layer, rings, perches) to a PNG (default proofs/r49/a/den_layout.png)
  python tools/r49a/den_layout.py check          the hook graph: every ring's neighbours within HOOK px (the hook reaches 240 from the chest,
                                                 game/relics/grapple.gd:7; the chest is 30 px above the hang), per phase; prints the ring crossing path
                                                 west -> east and the longest hop. Exit 1 when a phase's rings do not join end to end.
Numbers are the hero's own (tuning_data.gd): run 208 px/s, full jump 80 px, wall_jump_out 230 px/s, wall_jump_up 0.9: a zigzag gap of GAP px
between two wall faces (measured in-engine by tools/r49a/den_probe.gd; GG: wall jumping is how HE moves).
"""
from __future__ import annotations

import json
import math
import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "rooms" / "snow" / "boss49" / "arena49.json"
HOOK = 232.0  # a hop between two rings is never longer (the reach is 240 from the chest; 8 px of margin)
W, H = 1920, 1080
GAP = int(os.environ.get("DEN_GAP", "112"))  # the wall zigzag shaft: face to face (DEN_GAP overrides it for the probe's sweep)
FLOOR = 1000
PW = 64  # a pillar's width
START_X = 300  # the hero's start and every respawn: the open floor east of the west pillar (x 96 was inside the 112 px zigzag pocket: the fight started in a cage; F's bot stood there)

SOLIDS = {
    "wall_l": [-32, -200, 64, 1400],
    "wall_r": [1888, -200, 64, 1400],
    "ceiling_a": [32, -40, 1408, 64],
    "ceiling_b": [1536, -40, 352, 64],
    "sky_cap": [1440, -120, 96, 40],
    "floor_w": [32, FLOOR, 608, 80],
    "floor_c": [640, FLOOR, 608, 80],
    "floor_cx": [1248, FLOOR, 32, 80],
    "floor_e": [1280, FLOOR, 608, 80],
    "gate": [1248, 24, 32, FLOOR - 24],
    "lid": [1280, 240, 608, 32],
    "pillar_w": [32 + GAP, 560, PW, 520],
    "pillar_e": [1888 - GAP - PW, 560, PW, 520],
}
ONEWAY = {
    "pl_1": [360, 880, 160, 8],
    "pl_2": [800, 880, 160, 8],
    "pl_3": [1310, 880, 150, 8],  # over shelf_e: a stair (floor 1000, shelf 950, plank 880); ring n's column (x 1520) stays clear for the hook up from the floor
    "ledge_wl": [32, 420, 96, 8],
    "ledge_wr": [1792, 420, 96, 8],
    "crown_l": [1296, 150, 144, 8],
    "crown_r": [1600, 150, 160, 8],  # (was x 1560-1760: the hook from ring u2 up to the exit ring caught it)
    # the lead's notes (13:05): the upper third had only rings; the floor was one flat line. Upper band: a broken beam, a hung cage, a beam under the lid; the pillar tops' line
    # (y 560): ice ledges between the rings; a low rubble shelf (50 px up, walked under or hopped on, never a wall for the dash) in each hall.
    "beam_a": [300, 300, 144, 8],
    "cage_n": [1100, 240, 128, 8],
    "beam_c": [1330, 350, 128, 8],  # (was x 1500: it sat on ring q and caught the hook up from q)
    "ice_1": [455, 560, 90, 8],  # x 455-545: clear of the hook lines f-g (above it) and b-g (beside it); it was x 470-600 (b-g caught it), then 425-520 (f-g caught its corner)
    "ice_2": [1000, 560, 100, 8],
    "ice_3": [1380, 570, 110, 8],
    "cage_c": [840, 400, 240, 8],  # the central hung cage: its two chains and the platform fall in the THIRD collapse (phase 3, ~12 s in); it also blocks the hook from K down to J until then
    "shelf_w": [860, 950, 200, 8],  # (was x 560: it ran through the brazier at x 624 and blocked the floor hook up to ring c); under pl_2: a stair
    "shelf_e": [1290, 950, 180, 8],  # west of ring n's column: a hook straight up from the floor under n must not catch the shelf (the way out starts there)
}
EXTRA_P1 = ["beam_a", "cage_n", "ice_1", "ice_2", "shelf_w"]  # perches of phase 1 (the yard)
EXTRA_P2 = ["beam_c", "ice_3", "shelf_e"]  # the east wing adds
# id: (x, y, from_phase, swing?)
RINGS = {
    "a": (320, 760, 1), "b": (520, 680, 1), "c": (720, 760, 1), "d": (920, 680, 1), "e": (1120, 760, 1),
    "f": (400, 570, 1), "g": (600, 500, 1), "h": (800, 560, 1), "J": (960, 470, 1), "j": (1140, 560, 1),
    "k1": (600, 310, 1), "k2": (790, 330, 1), "K": (960, 320, 1), "k4": (1130, 300, 1),
    "m": (1320, 700, 2), "n": (1520, 760, 2), "o": (1540, 560, 2), "p": (1340, 520, 2),
    "r": (1720, 430, 2), "q": (1580, 380, 3), "u1": (1450, 260, 3), "u2": (1650, 230, 3),
}
SWING = {"J": "cage", "K": "cage"}  # the cage's chain snaps and its rings become a swing (the shaft's bridge/swing idea): the third collapse
PIVOT = (960, 24)
EXIT_RING = (1500, 96)


def build() -> dict:
    rings = {}
    for k, (x, y, fr) in RINGS.items():
        r: dict = {"at": [x, y], "top": 24, "from": fr}
        if k in SWING:
            r["swing"] = SWING[k]
        rings[k] = r
    pw = SOLIDS["pillar_w"]
    pe = SOLIDS["pillar_e"]

    def floor(x0: int, x1: int, breaks: str = "") -> dict:
        p = {"pos": [(x0 + x1) // 2, FLOOR], "kind": "floor", "x0": x0, "x1": x1}
        if breaks:
            p["breaks"] = breaks
        return p

    def ledge(id_: str) -> dict:
        r = ONEWAY[id_]
        return {"pos": [r[0] + r[2] // 2, r[1]], "kind": "ledge", "x0": r[0], "x1": r[0] + r[2]}

    def cage() -> dict:
        r = ONEWAY["cage_c"]
        return {"pos": [r[0] + r[2] // 2, r[1]], "kind": "ledge", "x0": r[0], "x1": r[0] + r[2], "breaks": "cage"}

    def pillar(s: list, name: str) -> list:
        # the top is a footing (`ledge`), the two faces a `pillar` perch for F (kind pillar never sets the room's edge: R49 hunk in r46_geo.gd)
        return [{"pos": [s[0] + s[2] // 2, s[1]], "kind": "ledge", "x0": s[0], "x1": s[0] + s[2]},
                {"pos": [s[0] + s[2] // 2, (s[1] + FLOOR) // 2], "kind": "pillar", "id": name, "x0": s[0], "x1": s[0] + s[2], "y0": s[1], "y1": FLOOR}]

    wl = lambda y0, y1: {"pos": [32, (y0 + y1) // 2], "kind": "wall_l", "y0": y0, "y1": y1}  # noqa: E731
    wr = lambda x, y0, y1: {"pos": [x, (y0 + y1) // 2], "kind": "wall_r", "y0": y0, "y1": y1}  # noqa: E731
    p1 = [floor(32, 640), floor(640, 1248, "crown"), ledge("pl_1"), ledge("pl_2"), ledge("ledge_wl"), *[ledge(k) for k in EXTRA_P1], cage(), *pillar(pw, "pillar_w"), wl(24, FLOOR), wr(1248, 24, FLOOR)]
    p2 = [floor(32, 640), floor(640, 1248, "crown"), floor(1248, 1280, "crown"), floor(1280, 1888), ledge("pl_1"), ledge("pl_2"), ledge("pl_3"), ledge("ledge_wl"),
          ledge("ledge_wr"), *[ledge(k) for k in EXTRA_P1 + EXTRA_P2], cage(), *pillar(pw, "pillar_w"), *pillar(pe, "pillar_e"), wl(24, FLOOR), wr(1888, 272, FLOOR)]
    p3 = [floor(32, 640), floor(640, 1248, "crown"), floor(1248, 1280, "crown"), floor(1280, 1888), ledge("pl_1"), ledge("pl_2"), ledge("pl_3"), ledge("ledge_wl"),
          ledge("ledge_wr"), ledge("crown_l"), ledge("crown_r"), *[ledge(k) for k in EXTRA_P1 + EXTRA_P2], cage(), *pillar(pw, "pillar_w"), *pillar(pe, "pillar_e"), wl(24, FLOOR), wr(1888, 24, FLOOR)]
    d = {
        "_about": "Run 49 lane A: the DEN (docs/goal49/ITER_A.md). World px, top-left (0, 0), 1920 x 1080 (3 x 3 screens): a frozen prison hall, three wings, one per phase of F's fight: "
                  "1 THE YARD (x 32-1248, behind the ice gate), 2 THE SPAN (the gate breaks: the east wing opens, x 1280-1888), 3 THE CROWN (the lid breaks: the upper east gallery opens "
                  "and the middle floor falls into a pit; hooks alone cross it; 12 s later the central cage falls and its chain becomes a swing). Generated by tools/r49a/den_layout.py (the numbers live there). Same format as arena46.json; the "
                  "extra keys are `gap_px` (the wall zigzag shaft, face to face), `art_dir` and `entrance` (the points the entrance beat frames).",
        "rect": [0, 0, W, H],
        "gap_px": GAP,
        "art_dir": "res://art/arenas/snow/boss49/",
        "entrance": {"top": [1500, 190], "mid": [960, 560], "floor": [560, 900], "spur": [40, 900], "sil_x0": 640.0, "sil_x1": 1280.0, "sil_y": 700.0, "floor_y": 1000.0, "fog_w": 1920.0},
        "solids": SOLIDS,
        "oneway": ONEWAY,
        "chains": [
            {"id": "cage_l", "x": 852, "top": 24, "bottom": 400, "holds": "cage_c", "falls": "cage"},
            {"id": "cage_r", "x": 1068, "top": 24, "bottom": 400, "holds": "cage_c", "falls": "cage"},
        ],
        "rings": rings,
        "swing": {"pivot": list(PIVOT), "amp_px": 140, "period_f": 240},
        "collapses": {
            "gate": {"solids": ["gate"], "telegraph_f": 90, "auto_phase": 2, "auto_f": 240},
            "crown": {"solids": ["lid", "floor_c", "floor_cx"], "telegraph_f": 90, "auto_phase": 3, "auto_f": 120, "cp_after": 3},
            "cage": {"oneway": ["cage_c"], "telegraph_f": 90, "auto_phase": 3, "auto_f": 720},  # phase 3's second half: the cage falls, its chain becomes the swing (J, K), the hook from K to J opens
        },
        "segments": {
            "1": {"window": [0, 0, 1280, H], "cp": [START_X, FLOOR], "fall_y": 1400, "reach_y": 1064},
            "2": {"window": [0, 0, W, H], "cp": [START_X, FLOOR], "fall_y": 1400, "reach_y": 1064},
            "3": {"window": [0, 0, W, H], "cp": [START_X, FLOOR], "fall_y": 1140, "reach_y": 1064},
        },
        "_perches": "F's footholds per phase (arena46.json's format): floor / ledge {pos, kind, x0, x1}; wall_l / wall_r {pos (pos.x = the face), y0, y1}; NEW `pillar` "
                    "{pos (the middle), id, x0 / x1 (the two faces' x), y0 (the top) / y1 (the bottom)}: its two faces are wall faces but never the room's edge; its top is also listed as a `ledge`. "
                    "Phase 1's wall_r is the ice gate's west face (x 1248).",
        "perches": {"1": p1, "2": p2, "3": p3},
        "near": [],
        "braziers": [{"at": [56, FLOOR]}, {"at": [1864, FLOOR]}, {"at": [624, FLOOR], "breaks": "crown"}, {"at": [1230, FLOOR], "breaks": "crown"}],
        "exit": {"ring": {"at": list(EXIT_RING), "top": 24}, "open": ["sky_cap"], "out_y": 0, "fallback_f": 2700},
        "_climb": "route 4 = the way out (the walk's climber after the fight: floor -> n -> o -> q -> u1 -> ring X under the roof's crack, then a jump up through it); tools/r49a/den_probe.gd crosses the den with tools/r46r/climb_bot.gd: route 9 = the west pillar's top, every ring of the span on hooks, ending on ring r over the east pillar (then a drop onto its top).",
        "climb": {"4": {"walk_x": 1530, "hooks": [[1520, 760], [1540, 560], [1580, 380], [1450, 260], [1500, 96]], "jump_dir": 0}, "9": {"walk_x": 176, "hooks": [[400, 570], [600, 500], [800, 560], [960, 470], [1140, 560], [1340, 520], [1540, 560], [1720, 430]], "jump_dir": 1},
            "10": {"walk_x": 176, "hooks": [[400, 570], [600, 500], [800, 560], [920, 680], [1120, 760], [1140, 560], [1340, 520], [1540, 560], [1720, 430]], "jump_dir": 1}},
        "boss_spawn": {"1": [1100, FLOOR], "2": [1620, FLOOR], "3": [1640, FLOOR]},  # (phase 3 was x 1760: inside pillar_e, the lint found it)
        "start": [START_X, FLOOR],
        "cam_step": 6,
        "frost_in_f": 24,
        "crack_out_f": 20,
        "spur_life_f": 150,
        "spur_spike_f": 20,
    }
    return d


def write() -> None:
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write(json.dumps(build(), indent=1) + "\n")
    print("wrote", OUT)


def hops(phase: int) -> list[tuple[str, str, float]]:
    pts = {k: (x, y) for k, (x, y, fr) in RINGS.items() if fr <= phase}
    if phase >= 1:
        pts["TOPW"] = (SOLIDS["pillar_w"][0] + PW // 2, 560 - 30)  # a hero standing on the pillar: the chest 30 px over the footing
    if phase >= 2:
        pts["TOPE"] = (SOLIDS["pillar_e"][0] + PW // 2, 560 - 30)
    if phase >= 3:
        pts["X"] = EXIT_RING
    out = []
    ks = sorted(pts)
    for i, a in enumerate(ks):
        for b in ks[i + 1:]:
            dd = math.dist(pts[a], pts[b])
            if dd <= HOOK:
                out.append((a, b, dd))
    return out


def check() -> int:
    bad = 0
    for ph in (1, 2, 3):
        hs = hops(ph)
        pts = {k: (x, y) for k, (x, y, fr) in RINGS.items() if fr <= ph}
        adj: dict[str, list[str]] = {}
        for a, b, _ in hs:
            adj.setdefault(a, []).append(b)
            adj.setdefault(b, []).append(a)
        west = "f"
        east = {1: "j", 2: "TOPE", 3: "X"}[ph]
        seen = {west: None}
        todo = [west]
        while todo:
            c = todo.pop(0)
            for n in adj.get(c, []):
                if n not in seen:
                    seen[n] = c
                    todo.append(n)
        ok = east in seen
        path = []
        c = east
        while c is not None and ok:
            path.append(c)
            c = seen[c]
        longest = max((dd for _, _, dd in hs), default=0)
        iso = [k for k in pts if k not in seen]
        print("phase %d: %d rings, %d hops, west %s -> east %s: %s; path %s; longest hop %.0f px; unreachable from west: %s"
              % (ph, len(pts), len(hs), west, east, "JOINED" if ok else "NOT JOINED", "->".join(reversed(path)), longest, iso))
        bad += 0 if ok else 1
    # the floor hooks: a ring within 232 of a chest standing on the floor (chest 30 over the floor)
    return 1 if bad else 0


def lint() -> int:
    """Layout sanity: every piece inside the rect (the walls and ceiling cap excepted), the hero's start and every spawn clear of solids and standing on the floor, no ring inside a solid or a plank,
    every perch's footing is a real piece, every collapse names real pieces. Exit 1 on any problem."""
    d = build()
    bad: list[str] = []
    solids = d["solids"]
    oneway = d["oneway"]

    def inside(pt, r, pad=0):
        return r[0] - pad <= pt[0] <= r[0] + r[2] + pad and r[1] - pad <= pt[1] <= r[1] + r[3] + pad

    pts = {"start": d["start"]}
    pts.update({"boss_spawn_" + k: v for k, v in d["boss_spawn"].items()})
    pts.update({"cp_" + k: v["cp"] for k, v in d["segments"].items()})
    for name, pt in pts.items():
        probe = (pt[0], pt[1] - 24)  # the body's middle
        for k, r in solids.items():
            if inside(probe, r):
                bad.append(f"{name} {pt} is inside solid {k}")
        if abs(pt[1] - FLOOR) > 2:
            bad.append(f"{name} {pt} is not on the floor line {FLOOR}")
    gone_by = {}  # piece -> the phase from which it is gone (its collapse's phase)
    for cid, c in d["collapses"].items():
        for key in ("solids", "oneway"):
            for pid in c.get(key, []):
                gone_by[pid] = int(c.get("auto_phase", 99))
    for k, v in d["rings"].items():
        for pk, r in list(solids.items()) + list(oneway.items()):
            if inside(v["at"], r, 6) and not (pk in gone_by and int(v.get("from", 1)) >= gone_by[pk]):
                bad.append(f"ring {k} {v['at']} is inside {pk}")
    for k, r in list(solids.items()) + list(oneway.items()):
        if k.startswith(("wall", "ceiling", "sky_cap")):
            continue
        if r[0] < 0 or r[1] < 0 or r[0] + r[2] > W or r[1] + r[3] > H + 80:
            bad.append(f"piece {k} {r} leaves the rect")
    names = set(solids) | set(oneway)
    for cid, c in d["collapses"].items():
        for key in ("solids", "oneway"):
            for pid in c.get(key, []):
                if pid not in names:
                    bad.append(f"collapse {cid} names a missing piece {pid}")
    for ph, ps in d["perches"].items():
        for p in ps:
            if p["kind"] in ("floor", "ledge") and p.get("breaks") and p["breaks"] not in d["collapses"]:
                bad.append(f"phase {ph} perch {p['pos']} breaks on a missing collapse {p['breaks']}")
    print("LAYOUT LINT: %s (%d problems)" % ("GREEN" if not bad else "RED", len(bad)))
    for b in bad:
        print("  " + b)
    return 1 if bad else 0


def still(out: Path) -> None:
    from PIL import Image, ImageDraw
    sc = 1
    im = Image.new("RGB", (W * sc, H * sc), (24, 26, 40))
    dr = ImageDraw.Draw(im)
    for r in range(0, W, 640):
        dr.line([(r, 0), (r, H)], fill=(40, 44, 68))
    for r in range(0, H, 360):
        dr.line([(0, r), (W, r)], fill=(40, 44, 68))
    d = build()
    col = {"solid": (96, 104, 140), "oneway": (150, 160, 200)}
    for k, (x, y, w, h) in d["solids"].items():
        c = (180, 90, 90) if k in ("gate", "lid", "floor_c", "floor_cx") else col["solid"]
        dr.rectangle([x, y, x + w, y + h], fill=c)
    for k, (x, y, w, h) in d["oneway"].items():
        dr.rectangle([x, y, x + w, y + h], fill=col["oneway"])
    for k, r in d["rings"].items():
        x, y = r["at"]
        ph = r["from"]
        c = {1: (110, 200, 230), 2: (120, 220, 140), 3: (240, 200, 90)}[ph]
        dr.line([(x, 24), (x, y)], fill=(60, 70, 90))
        dr.ellipse([x - 6, y - 6, x + 6, y + 6], outline=c, width=2)
        dr.text((x + 8, y - 6), k, fill=c)
    ex = d["exit"]["ring"]["at"]
    dr.ellipse([ex[0] - 6, ex[1] - 6, ex[0] + 6, ex[1] + 6], outline=(255, 120, 200), width=2)
    # a 640 x 360 view at the start: the scale
    dr.rectangle([96 - 320, FLOOR - 360 + 40, 96 + 320, FLOOR + 40], outline=(255, 255, 255))
    dr.text((8, 8), "DEN 1920x1080: white box = one 640x360 view; blue/green/gold rings = phase 1/2/3; red = breaks", fill=(255, 255, 255))
    out.parent.mkdir(parents=True, exist_ok=True)
    im.save(out)
    print("wrote", out)


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "write"
    if cmd == "write":
        write()
    elif cmd == "check":
        sys.exit(check())
    elif cmd == "lint":
        sys.exit(lint())
    elif cmd == "still":
        still(Path(sys.argv[2]) if len(sys.argv) > 2 else ROOT / "proofs" / "r49" / "a" / "den_layout.png")
