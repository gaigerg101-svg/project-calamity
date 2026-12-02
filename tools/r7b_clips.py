#!/usr/bin/env python3
"""r7b_clips: Run 07 lane B (B1). Magic casts and beams as FULL-BODY clips: ONE drawing per tick, ONE take per drawing, no belt cut, hands free.

    python -I tools/r7b_clips.py                 build every clip in CLIPS (strips, JSON, contact sheets)
    python -I tools/r7b_clips.py magic_cast_r    build one clip (every direction / version whose name starts with it)

Each clip is its own file, in the format lane A's `HeroPLVisual._discover_clips()` reads (no hard-coded list): a strip `assets/approved/hero_pl/<name>.png` (64x64 cell
per drawing) and `data/anim/hero_pl/<name>.json` with cell, anchor, drawings (name, src, hold: ONE `src` each), holds (60 Hz ticks), loop, layer "full",
`sword: []` (hands free, no blade drawn), `tips` (the hand point of every drawing, cell px: the shot leaves there), release (the drawing the shot leaves on).
Names: <clip>[_<dir>][_run|_air]: `magic_cast_r` is the forward standing cast, `magic_cast_r_upfwd` aimed up-forward, `magic_cast_r_run` forward while running
(legs drawn mid-stride into the cast), `magic_cast_r_upfwd_air` up-forward in the air. All versions of a clip share its holds.

Reads the takes (raw PixelLab frames, 80x80 canvas, the hero's 64x64 cell at 8,8) under assets/wip/hero_pl_b/takes/ and assets/wip/hero_pl_b/r7/takes/. Snaps each take
onto the hero palette (pl_common.snap_hero, one lift per take), drops specks, crops the cell. A drawing may carry erase boxes (baked sparks outside the body).
Nothing here runs in the game.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools" / "pixellab"))
import pl_common as pc  # noqa: E402

TAKES_A = ROOT / "assets" / "wip" / "hero_pl_b" / "takes"       # Run 06 takes (standing, from the idle key)
TAKES_B = ROOT / "assets" / "wip" / "hero_pl_b" / "r7" / "takes"  # Run 07 takes (run / air starts)
STRIPS = ROOT / "assets" / "approved" / "hero_pl"
CLIPDIR = ROOT / "data" / "anim" / "hero_pl"
PROOF = ROOT / "proofs" / "r7" / "b"
CELL = [64, 64]
ANCHOR = [32, 59]
CROP = (8, 8, 72, 72)  # the 80x80 take canvas holds the 64x64 cell at 8,8
BELT_Y = 38            # shoulder = belt - 14, as the Run 06 hand points
DIR_VEC = {"fwd": (1.0, 0.0), "upfwd": (0.7071, -0.7071), "up": (0.0, -1.0), "downfwd": (0.7071, 0.7071), "down": (0.0, 1.0)}

# bolt: 15 ticks = startup 4 + active 1 + recovery 10 (the held cadence stays 15, a balance rule); the shot leaves on tick 5 (drawing 2). beam fire: 25 ticks (small beam 17: its own copy).
HOLDS_CAST = [2, 2, 2, 2, 2, 2, 3]  # 7 drawings, none held longer than 3 ticks: a running cast moves ~12 px of floor per drawing, about a run stride
HOLDS_BEAM = [2, 3, 4, 6, 10]
HOLDS_BEAM_SMALL = [2, 3, 3, 4, 5]


def D(take: str, f: int, **kw) -> dict:
    return {"take": take, "f": f, **kw}


# name -> spec. dir: aim direction (tips are measured along it). take frames: list of D(). `root`: TAKES_A or TAKES_B. `like`: copy another clip's strip + JSON (a name for the same drawings).
CLIPS: dict[str, dict] = {}


def clip(name: str, direction: str, frames: list[dict], holds: list[int], root: Path = TAKES_A, loop: bool = False, release: int = 2, note: str = "", **kw) -> None:
    CLIPS[name] = dict(dir=direction, frames=frames, holds=holds, root=root, loop=loop, release=release, note=note, **kw)


def S(*idx: int, take: str) -> list[dict]:
    return [D(take, i) for i in idx]


def build_all_specs() -> None:
    # ---- standing bolt, right hand: the Run 06 takes, full body (their legs stand where the idle key stands) ----
    clip("magic_cast_r", "fwd", S(1, 2, 3, 4, 6, 7, 8, take="cast_fwd"), HOLDS_CAST, note="standing, forward, right hand")
    clip("magic_cast_r_upfwd", "upfwd", S(1, 2, 3, 4, 6, 7, 8, take="cast_upfwd"), HOLDS_CAST, note="standing, up-forward")
    clip("magic_cast_r_up", "up", S(1, 2, 3, 4, 6, 7, 8, take="cast_up"), HOLDS_CAST, note="standing, straight up")
    clip("magic_cast_r_downfwd", "downfwd", S(0, 3, 4, 5, 6, 7, 8, take="cast_downfwd_v3"), HOLDS_CAST, note="standing, down-forward")
    clip("magic_cast_r_down", "downfwd", S(0, 3, 4, 5, 6, 7, 8, take="cast_downfwd_v3"), HOLDS_CAST, note="standing, down: the down-forward take (the straight-down takes hang the arms and do not read)")
    # ---- the other hand (standing; run and air use the right-hand drawings under the left-hand name). The left takes have baked orbs on 3-4 drawings: those are skipped, a clean one is held twice ----
    clip("magic_cast_l", "fwd", S(1, 2, 6, 6, 7, 7, 8, take="cast_fwd_left"), HOLDS_CAST, note="standing, forward, left hand")
    clip("magic_cast_l_upfwd", "upfwd", S(2, 4, 4, 5, 5, 7, 8, take="cast_upfwd_left"), HOLDS_CAST, note="standing, up-forward, left hand")
    clip("magic_cast_l_up", "up", S(1, 5, 5, 6, 6, 7, 8, take="cast_up_left"), HOLDS_CAST, note="standing, up, left hand")
    clip("magic_cast_l_downfwd", "downfwd", S(0, 4, 4, 5, 5, 7, 8, take="cast_downfwd_left"), HOLDS_CAST, note="standing, down-forward, left hand")
    clip("magic_cast_l_down", "downfwd", S(0, 4, 4, 5, 5, 7, 8, take="cast_downfwd_left"), HOLDS_CAST, note="standing, down, left hand (the down-forward take)")
    # ---- two-hand burst (any situation): 36 ticks = startup 8 + active 18 + recovery 10 ----
    clip("magic_cast_two", "fwd", S(1, 2, 4, 6, 8, take="cast_two"), [8, 4, 10, 8, 6], release=1, note="two hands: gather, thrust, hold, recover (the sigil burst)")
    # ---- beam fire (25 ticks; the small beam 17), standing; the shot leaves on drawing 1 (tick 3) ----
    beam = dict(release=1)
    clip("magic_beam_fire", "fwd", S(1, 2, 3, 5, 8, take="beam_fire"), HOLDS_BEAM, note="beam fire, braced, forward", **beam)
    clip("magic_beam_fire_upfwd", "upfwd", S(1, 2, 3, 5, 8, take="beam_fire_upfwd"), HOLDS_BEAM, note="beam fire up-forward", **beam)
    clip("magic_beam_fire_up", "up", S(2, 3, 4, 6, 8, take="beam_fire_up"), HOLDS_BEAM, note="beam fire straight up (both arms up)", **beam)
    clip("magic_beam_fire_downfwd", "downfwd", S(1, 4, 5, 6, 8, take="beam_fire_downfwd"), HOLDS_BEAM, note="beam fire down-forward", **beam)
    clip("magic_beam_fire_down", "downfwd", S(1, 2, 3, 4, 6, take="beam_fire_down_v3"), HOLDS_BEAM, note="beam fire down (both hands forward and down)", **beam)
    # ---- beam charge loop (30 ticks), standing ----
    clip("magic_beam_charge", "fwd", S(1, 2, 4, 5, 6, 8, take="beam_charge_v6"), [5, 5, 5, 5, 5, 5], loop=True, release=0, note="charge loop: arms wide, hands to the chest, arms wide")
    # ---- Run 07 takes (start = the game's own run / air drawing): running and air versions. Frames with a baked spark or ring are skipped ----
    r7 = dict(root=TAKES_B)
    # GG 9 Nov ("legs move too fast"): the take's legs ran a whole stride in 12 ticks, his run takes 19 (76 px at 4 px per tick). Consecutive take drawings only (no skipped one), f04 held twice: the legs now
    # step 5 times in 12 ticks, one step per 2.4 ticks, the run's own cadence (the holds stay the standing clip's: HeroCombat picks the drawing from its tick map)
    clip("magic_cast_r_run", "fwd", S(1, 2, 3, 4, 4, 5, 6, take="run_a"), HOLDS_CAST, note="running, forward: the legs keep the run's own cadence (one step per 2.4 ticks) through the cast", **r7)
    clip("magic_cast_r_upfwd_run", "upfwd", S(1, 4, 4, 5, 5, 6, 6, take="run_upfwd"), HOLDS_CAST, note="running, up-forward", **r7)
    clip("magic_cast_r_up_run", "up", S(1, 4, 4, 5, 5, 4, 5, take="run_up"), HOLDS_CAST, note="running, straight up", **r7)
    clip("magic_cast_r_air", "fwd", S(0, 3, 4, 5, 6, 7, 8, take="air_fwd"), HOLDS_CAST, note="in the air, forward", **r7)
    clip("magic_cast_r_upfwd_air", "upfwd", S(0, 3, 4, 5, 6, 7, 8, take="air_upfwd"), HOLDS_CAST, note="in the air, up-forward", **r7)
    clip("magic_cast_r_up_air", "up", S(0, 3, 4, 5, 6, 7, 8, take="air_up"), HOLDS_CAST, note="in the air, straight up", **r7)
    clip("magic_cast_r_downfwd_air", "downfwd", S(0, 1, 5, 6, 7, 8, 8, take="air_down"), HOLDS_CAST, note="in the air, down-forward: arm out and down at a spot ahead, torso upright", **r7)
    clip("magic_cast_r_down_air", "downfwd", S(0, 1, 5, 6, 7, 8, 8, take="air_down"), HOLDS_CAST, note="in the air, down (the same drawings as down-forward)", **r7)
    # the forward air beam take had both hands at the face (rejected): the air cast drawings (one arm out) carry it; the same for up and down
    clip("magic_beam_fire_air", "fwd", S(0, 3, 4, 6, 8, take="air_fwd"), HOLDS_BEAM, note="beam fire in the air, forward (the air cast's arm-out drawings)", release=1, **r7)
    clip("magic_beam_fire_up_air", "up", S(0, 3, 4, 6, 8, take="air_up"), HOLDS_BEAM, note="beam fire in the air, up (the air cast's arm-up drawings)", release=1, **r7)
    clip("magic_beam_fire_downfwd_air", "downfwd", S(0, 1, 5, 6, 8, take="air_down"), HOLDS_BEAM, note="beam fire in the air, down-forward (the air cast's drawings)", release=1, **r7)
    clip("magic_beam_fire_down_air", "downfwd", S(0, 1, 5, 6, 8, take="air_down"), HOLDS_BEAM, note="beam fire in the air, down (the air cast's drawings)", release=1, **r7)
    clip("magic_beam_fire_upfwd_air", "upfwd", S(1, 5, 6, 7, 8, take="beam_air_upfwd"), HOLDS_BEAM, note="beam fire in the air, up-forward", release=1, **r7)
    clip("magic_beam_charge_air", "fwd", S(1, 3, 4, 5, 6, 7, take="charge_air"), [5, 5, 5, 5, 5, 5], loop=True, release=0, note="charge loop in the air", **r7)
    # the left hand in motion and in the air: the right-hand drawings under the left-hand name (the shot leaves the same point)
    for src in [n for n in list(CLIPS) if n.startswith("magic_cast_r") and (n.endswith("_run") or n.endswith("_air"))]:
        CLIPS[src.replace("magic_cast_r", "magic_cast_l")] = dict(CLIPS[src], note=CLIPS[src]["note"] + " (left hand: the right-hand drawings)")
    # the beams' small copy (17 ticks) shares every drawing
    for name in [n for n in list(CLIPS) if n.startswith("magic_beam_fire")]:
        c = CLIPS[name]
        CLIPS[name.replace("magic_beam_fire", "magic_beam_small")] = dict(c, holds=HOLDS_BEAM_SMALL, note=c["note"] + " (small beam, 17 ticks)")


build_all_specs()


# ------------------------------------------------------------------ pixels
def load_raw(root: Path, take: str, f: int) -> np.ndarray:
    p = root / take / f"f{f:02d}.png"
    return np.array(Image.open(p).convert("RGBA"))


def cell_of(raw: np.ndarray) -> np.ndarray:
    assert raw.shape[:2] == (80, 80), f"take frames are 80x80, got {raw.shape}"
    return raw[CROP[1]:CROP[3], CROP[0]:CROP[2]].copy()


def auto_lift(raws: list[np.ndarray]) -> float:
    """The cloth lift (-0.15..0.05) whose snapped take matches the idle key's colour mix best (as tools/pixellab/assemble.py does, one number per take)."""
    import form_check as fc  # noqa: PLC0415
    master = pc.load_master()
    ref = fc.colour_hist([pc.snap_hero(np.array(Image.open(pc.IDLE_KEY).convert("RGBA")))], master)
    best, best_v = pc.CLOTH_LIFT, -1.0
    for lift in np.arange(-0.15, 0.0501, 0.01):
        v = float(np.minimum(fc.colour_hist([pc.snap_hero(f, float(lift)) for f in raws], master), ref).sum())
        if v > best_v:
            best, best_v = float(lift), v
    return best


def hip_x(cell: np.ndarray) -> float:
    a = cell[..., 3] > 127
    rows = a[BELT_Y - 4: BELT_Y + 1, :]
    xs = np.where(rows)[1]
    return float(xs.mean()) if len(xs) else 32.0


def tip_of(cell: np.ndarray, direction: str) -> list[int]:
    """The hand point: the opaque pixel farthest from the shoulder along the aim direction (ties: nearest the aim line)."""
    a = cell[..., 3] > 127
    if direction in ("down", "downfwd"):
        a = a.copy()
        a[BELT_Y + 9:, :] = False  # the boots are lower than any hand: look at the arm only
    ys, xs = np.where(a)
    sx, sy = hip_x(cell), BELT_Y - 14
    vx, vy = DIR_VEC[direction]
    proj = (xs - sx) * vx + (ys - sy) * vy
    perp = np.abs((xs - sx) * -vy + (ys - sy) * vx)
    k = int(np.argmax(proj - 0.25 * perp))
    return [int(xs[k]), int(ys[k])]


def make_drawings(spec: dict) -> tuple[list[np.ndarray], list[str]]:
    root: Path = spec["root"]
    raws = [load_raw(root, d["take"], d["f"]) for d in spec["frames"]]
    # one lift per take: the take's own frames decide it (the whole take is judged together, never per drawing)
    lifts: dict[str, float] = {}
    for d in spec["frames"]:
        if d["take"] not in lifts:
            same = [load_raw(root, d["take"], k) for k in range(0, 9) if (root / d["take"] / f"f{k:02d}.png").exists()]
            lifts[d["take"]] = auto_lift(same)
    out, names = [], []
    for d, raw in zip(spec["frames"], raws):
        s = pc.snap_hero(raw, lifts[d["take"]])
        s, _ = pc.keep_largest_blob(s)
        c = cell_of(s)
        for e in d.get("erase", []):
            x0, y0, x1, y1 = e
            c[y0:y1 + 1, x0:x1 + 1, :] = 0
        dx, dy = int(d.get("dx", 0)), int(d.get("dy", 0))
        if dx or dy:
            c = np.roll(np.roll(c, dy, axis=0), dx, axis=1)
        out.append(c)
        names.append(f"{root.name}/{d['take']}/f{d['f']:02d}.png")
    return out, names


def write_clip(name: str, spec: dict) -> list[np.ndarray]:
    drawn, srcs = make_drawings(spec)
    n = len(drawn)
    assert n == len(spec["holds"]), f"{name}: {n} drawings, {len(spec['holds'])} holds"
    strip = np.zeros((CELL[1], CELL[0] * n, 4), dtype=np.uint8)
    for i, c in enumerate(drawn):
        strip[:, i * CELL[0]:(i + 1) * CELL[0]] = c
    STRIPS.mkdir(parents=True, exist_ok=True)
    CLIPDIR.mkdir(parents=True, exist_ok=True)
    Image.fromarray(strip, "RGBA").save(STRIPS / f"{name}.png")
    tips = [tip_of(c, spec["dir"]) for c in drawn]
    holds = [int(h) for h in spec["holds"]]
    js = {
        "clip": name, "layer": "full", "cell": CELL, "anchor": ANCHOR, "loop": bool(spec["loop"]), "holds": holds, "ticks": sum(holds),
        "drawings": [{"name": f"d{i}", "src": s, "hold": holds[i]} for i, s in enumerate(srcs)],
        "sword": [], "tips": tips, "release": int(spec["release"]), "dir": spec["dir"], "plant": False, "note": spec["note"],
    }
    (CLIPDIR / f"{name}.json").write_text(json.dumps(js, indent=1), encoding="utf-8")
    return drawn


GLYPH = {
    "0": "111101101101111", "1": "010110010010111", "2": "111001111100111", "3": "111001111001111", "4": "101101111001001",
    "5": "111100111001111", "6": "111100111101111", "7": "111001001001001", "8": "111101111101111", "9": "111101111001111",
    "t": "111010010010010", "r": "110101110101101", "-": "000000111000000", " ": "000000000000000",
}


def _text(im: Image.Image, x: int, y: int, s: str, col=(235, 235, 235), sc: int = 2) -> None:
    px = im.load()
    for ch in s:
        g = GLYPH.get(ch.lower(), "111101111101101")
        for i, b in enumerate(g):
            if b == "1":
                for yy in range(sc):
                    for xx in range(sc):
                        px[x + (i % 3) * sc + xx, y + (i // 3) * sc + yy] = col + (255,)
        x += 4 * sc


def sheet(names: list[str], out: str, scale: int = 3) -> None:
    """A contact sheet (a still): every drawing of every named clip at 3x on a dark ground, the tick the drawing starts on printed under it (R = the shot leaves),
    the hand point as a red dot, the idle drawing at the left of each row for size and colour."""
    rows = []
    for n in names:
        js = json.loads((CLIPDIR / f"{n}.json").read_text(encoding="utf-8"))
        st = Image.open(STRIPS / f"{n}.png").convert("RGBA")
        rows.append((n, js, st))
    idle = Image.open(STRIPS / "idle.png").convert("RGBA").crop((0, 0, 64, 64))
    cols = max(len(js["holds"]) for _, js, _ in rows) + 1
    cw = 64 * scale + 6
    lab = 18
    W, H = cols * cw + 6, len(rows) * (64 * scale + lab + 14) + 6
    bg = (44, 42, 60, 255)
    img = Image.new("RGBA", (W, H), bg)
    y = 4
    for n, js, st in rows:
        _text(img, 6, y, n[:38], (255, 220, 120), 2)
        y += 12
        big = idle.resize((64 * scale, 64 * scale), Image.NEAREST)
        img.alpha_composite(big, (3, y))
        _text(img, 8, y + 64 * scale + 2, "idle", (160, 160, 180), 2)
        t = 0
        for i, h in enumerate(js["holds"]):
            cell = st.crop((i * 64, 0, (i + 1) * 64, 64))
            big = cell.resize((64 * scale, 64 * scale), Image.NEAREST)
            x = 3 + (i + 1) * cw
            img.alpha_composite(big, (x, y))
            if js.get("tips"):
                tx, ty = js["tips"][i]
                for dy in range(-1, 2):
                    for dx in range(-1, 2):
                        img.putpixel((x + tx * scale + scale // 2 + dx, y + ty * scale + scale // 2 + dy), (255, 40, 40, 255))
            _text(img, x + 4, y + 64 * scale + 2, f"t{t + 1}" + (" r" if i == js.get("release", -1) else ""), (255, 255, 255), 2)
            t += h
        y += 64 * scale + lab
    img.convert("RGB").save(out)
    print("sheet", out, img.size)


def main() -> int:
    names = [a for a in sys.argv[1:]]
    todo = [n for n in CLIPS if not names or any(n.startswith(x) for x in names)]
    for n in todo:
        spec = CLIPS[n]
        if not all((spec["root"] / d["take"] / f"f{d['f']:02d}.png").exists() for d in spec["frames"]):
            print(f"{n}: take frames missing, skipped")
            continue
        drawn = write_clip(n, spec)
        print(f"{n}: {len(drawn)} drawings, holds {spec['holds']} = {sum(spec['holds'])} ticks, tips {[tip_of(c, spec['dir']) for c in drawn]}")
    fam = sorted({n.rsplit("_", 1)[0] if n.endswith(("_run", "_air")) else n for n in todo})
    return 0


def check() -> int:
    """Form check of every magic clip: alpha 0 / 255, colours inside the master palette, one src per drawing, holds sum, 300+ body pixels, feet row, bbox height."""
    master = {tuple(int(v) for v in m[:3]) for m in pc.load_master()}
    bad = 0
    for jp in sorted(CLIPDIR.glob("magic_*.json")):
        js = json.loads(jp.read_text(encoding="utf-8"))
        st = np.array(Image.open(STRIPS / f"{jp.stem}.png").convert("RGBA"))
        n = len(js["holds"])
        msgs = []
        if st.shape[1] != 64 * n or st.shape[0] != 64:
            msgs.append(f"strip {st.shape} for {n} drawings")
        if sum(js["holds"]) != js["ticks"] or len(js["drawings"]) != n or len(js["tips"]) != n or js["sword"] != [] or js["layer"] != "full":
            msgs.append("json fields")
        for i, d in enumerate(js["drawings"]):
            if not isinstance(d.get("src"), str) or set(d) - {"name", "src", "hold"}:
                msgs.append(f"drawing {i}: not exactly one src")
            c = st[:, i * 64:(i + 1) * 64]
            al = set(np.unique(c[..., 3]).tolist())
            if not al <= {0, 255}:
                msgs.append(f"drawing {i}: alpha {sorted(al)}")
            op = c[c[..., 3] == 255][:, :3]
            off = [tuple(int(v) for v in px) for px in np.unique(op, axis=0) if tuple(int(v) for v in px) not in master]
            if off:
                msgs.append(f"drawing {i}: {len(off)} colours outside the master palette")
            ys, xs = np.where(c[..., 3] == 255)
            if len(xs) < 300:
                msgs.append(f"drawing {i}: only {len(xs)} px")
            standing = not jp.stem.endswith(("_run", "_air"))
            if int(ys.max()) > 59 or (standing and int(ys.max()) < 57):
                msgs.append(f"drawing {i}: lowest row {int(ys.max())} (feet baseline 59)")
        print(("FAIL " if msgs else "ok   ") + f"{jp.stem:34s} {n} drawings {js['ticks']} ticks" + ("  " + "; ".join(msgs) if msgs else ""))
        bad += bool(msgs)
    return 1 if bad else 0


if __name__ == "__main__" and "--check" in sys.argv:
    raise SystemExit(check())

if __name__ == "__main__" and "--sheet" in sys.argv:
    i = sys.argv.index("--sheet")
    sheet(sys.argv[i + 2:], sys.argv[i + 1])
    raise SystemExit(0)


if __name__ == "__main__":
    raise SystemExit(main())
