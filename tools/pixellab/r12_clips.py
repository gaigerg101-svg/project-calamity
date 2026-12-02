#!/usr/bin/env python3
"""r12_clips: Run 12 lane B's new hero clips (walls, grapple hangs, sprint, float, bow parry), built through the frozen chain.

    python -I tools/pixellab/r12_clips.py [clip ...]        (no clip = all)

Per clip: writes tools/pixellab/recipes/<clip>.json and runs assemble.py on it (snap to the hero palette, largest blob, one shift for the
whole take so the drawings keep the take's own registration), then adds Run 12 keys to data/anim/hero_pl/<clip>.json:
  grip   [x, y] per drawing, anchor-relative (facing right): the top of the rope fist (hangs) - where the rope meets the hand
  wall   "back" | "front": which side of the drawing touches the wall (wall_* clips: back = behind him, grapple_hang_wall: front)
  stride px per drawing (sprint): ground the planted boot travels back over the drawing (the sprint advances by distance, like the run)
  bow    per drawing (bow_parry): the bow hand, the bow state and angle (BowLayer), found by bow_clip.hands on the assembled drawing
Wall clips are shifted so the wall side of the body touches the collider's edge (the hero's 12 px body: x = anchor -6 / +6).
Takes: assets/wip/hero_pixellab/takes/r12_*/raw (fetch_job.py); keys: assets/wip/hero_pixellab/r12/keys. Nothing here runs in the game.
"""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import pl_common as pc  # noqa: E402

HERE = Path(__file__).resolve().parent
ROOT = pc.ROOT
HP = ROOT / "assets" / "wip" / "hero_pixellab"
CLIPS = ROOT / "data" / "anim" / "hero_pl"
STRIPS = ROOT / "assets" / "approved" / "hero_pl"
WINE_TO_LEATHER = {"#7a3f48": "#6b4230", "#5a1e2e": "#6b4230", "#c07a62": "#9c6a42"}
HALF_BODY = 6  ## px: half the hero collider's width (hero.tscn: 12 x 46)


WARM = ("wallhug_a", "wallslide_a", "wallcling_a", "walljump_a", "bowguard_a", "sprint_c", "dashslash_a", "dashrec_a", "float_b", "ledge_b", "aimback_bow_c", "aimback_mag_c", "hug_b", "ledge_c", "bowsnap_a", "slide_b", "float_c", "sprint_d", "aimback_bow_d", "aimback_mag_d", "aimfwd_mag_b", "aimback_bow_e", "hug_c", "hug_d", "ledge_d", "float_d")  ## takes from the transfer_outfit keys: warm_boost.py first (boots, satchel, skin)


def T(take: str, i: int) -> str:
    return f"takes/r12_{take}/{'warm' if take in WARM else 'raw'}/f{i:02d}.png"


def D(take: str, i: int, hold: int, name: str = "", **kw: object) -> dict:
    d = {"name": name or f"{take}_{i}", "src": T(take, i), "hold": hold}
    d.update(kw)
    return d


# clip -> recipe body (canvas 64x64, baseline 59, pivot 32 unless said). "take_ref" = the drawing whose feet sit on the baseline (align take).
SPECS: dict[str, dict] = {
    "grapple_hang_ledge": {"loop": True, "take_ref": T("ledge_d", 3), "grip": True,  # knees tucked, the body swung off the line of the arms; the take there and back
                           "drawings": [D("ledge_d", i, 7, f"hang_{n}") for n, i in enumerate((1, 2, 3, 4, 5, 4, 3, 2))]},
    "grapple_hang_wall": {"loop": True, "take_ref": T("hug_d", 7), "grip": "fist", "erase_rope": True, "wall": "front",  # both boots on the wall, knees bent, sitting back on the rope
                          "drawings": [D("hug_d", i, 10, f"hug_{n}") for n, i in enumerate((6, 7, 8, 7))]},
    "wall_slide": {"loop": True, "take_ref": "r12/keys/warm/wall_slide_costume.png", "wall": "back",  # the rear hand drags on the wall, the coat flaps in big changing shapes
                   "drawings": [D("slide_b", i, 4, f"slide_{i}") for i in range(0, 8)]},
    "wall_cling": {"loop": True, "take_ref": "r12/keys/warm/wall_slide_costume.png", "wall": "back",
                   "drawings": [D("wallcling_a", 5, 10, "cling_a"), D("wallcling_a", 6, 10, "cling_b"), D("wallcling_a", 7, 10, "cling_c"), D("wallcling_a", 8, 10, "cling_d")]},
    "wall_jump": {"loop": False, "take_ref": "r12/keys/warm/wall_slide_costume.png", "wall": "back",
                  "canvas": [80, 64],  # move_state reads wall_jump for 12 ticks (lane A); the stretched drawings start forward so the boots never sink into the wall he just left
                  "drawings": [D("walljump_a", 2, 1, "coil"), D("walljump_a", 3, 2, "push"), D("walljump_a", 4, 2, "launch", dx=8), D("walljump_a", 5, 2, "stretch", dx=6),
                               D("walljump_a", 6, 2, "fly_a", dx=3), D("walljump_a", 7, 3, "fly_b")]},
    "sprint": {"loop": True, "align": "clip", "stride": True, "run_phase0": 19.0, "canvas": [96, 64], "pivot_x": 44,  # take c: the huge-stride key, starts in the run's long flight (run d2, 19 px into its cycle)
               "drawings": [D("sprint_d", i, 2, f"sprint_{i}") for i in range(0, 16)]},
    # Firing while moving: full-body drawings, distance-driven (hero_pl_visual._r12_aim_step). The bow layer sits on the hand of each drawing; the magic ones carry the hand point (tips).
    "bow_run_aim_fwd": {"loop": True, "align": "clip", "stride": True, "canvas": [80, 80], "baseline": 75, "pivot_x": 36,  # 32 drawings: 80 px cells keep the strip inside the lint budget (2560 px)
                         "bow": "draw", "drawings": [D("aimfwd_bow_b", i, 1, f"aim_{i}") for i in range(0, 32)]},
    "bow_run_aim_back": {"loop": True, "align": "clip", "stride": True, "canvas": [80, 80], "baseline": 75, "pivot_x": 36,  # 32 drawings: 80 px cells keep the strip inside the lint budget (2560 px)
                         "bow": "draw", "drawings": [D("aimback_bow_e", i, 1, f"aim_{i}") for i in range(0, 32)]},
    "magic_run_aim_fwd": {"loop": True, "align": "clip", "stride": True, "tips": True, "drawings": [D("aimfwd_mag_b", i, 2, f"aim_{i}") for i in range(0, 16)]},
    "magic_run_aim_back": {"loop": True, "align": "clip", "stride": True, "tips": True, "drawings": [D("aimback_mag_d", i, 2, f"aim_{i}") for i in range(0, 16)]},
    "bow_parry": {"loop": False, "take_ref": "r12/keys/warm/bow_guard_costume.png", "canvas": [96, 80], "baseline": 75, "pivot_x": 44, "bow": "rest",
                  "drawings": [D("bowguard_a", 1, 1, "raise_a"), D("bowguard_a", 1, 1, "raise_b"), D("bowsnap_a", 2, 1, "snap"), D("bowsnap_a", 7, 1, "recoil"),
                               D("bowsnap_a", 3, 1, "riposte_ready"), D("bowguard_a", 1, 1, "lower_a"), D("bowguard_a", 1, 1, "lower_b")]},
    "float": {"loop": True, "take_ref": T("float_d", 0),  # limbs spread, the coat hem lifting on one side then the other
              "drawings": [D("float_d", i, 7, f"float_{i}") for i in range(0, 8)]},
    # 4 drawings, the same count as lane C's drawing_map; the sword is its own layer (socket per drawing below)
    "dash_slash": {"loop": False, "align": "clip", "sword": [157.5, 0.0, 11.25, 33.75],
                   "drawings": [D("dashslash_a", 1, 4, "anticipate"), D("dashslash_a", 5, 2, "contact"), D("dashslash_a", 7, 6, "follow"), D("dashrec_a", 2, 10, "recover")]},
}


def wall_shift(take_ref: str, side: str, lift: float | None) -> int:
    """dx that puts the wall side of the take's reference drawing (assembled at dx 0) on the collider edge."""
    f = pc.snap_hero(np.array(Image.open(HP / take_ref).convert("RGBA")), lift)
    f, _ = pc.keep_largest_blob(f)
    ys, xs = np.nonzero(f[..., 3] == 255)
    top, bot = ys.min(), ys.max()
    low = ys > top + 0.45 * (bot - top)  # below the shoulders: the raised rope arm and a flaring coat do not count
    feet = float(np.mean(pc.feet_rows(f)[0]))
    if side == "back":
        edge = xs[low].min()
        return int(round((-HALF_BODY) - (edge - feet)))
    edge = xs[low].max()
    return int(round((HALF_BODY - 1) - (edge - feet)))


def grip_of(cell: np.ndarray, anchor: tuple[int, int]) -> list[int]:
    ys, xs = np.nonzero(cell[..., 3] == 255)
    y0 = int(ys.min())
    top = xs[ys <= y0 + 2]
    return [int(round(float(top.mean()))) - anchor[0], y0 - anchor[1]]


def spread(cells: list[np.ndarray]) -> float:
    """The widest gap between the boots over a clip (px): the step length the legs are drawn with."""
    return max(pc.front_foot_x(c) - pc.rear_foot_x(c) for c in cells)


def boots(c: np.ndarray) -> list[float]:
    """The centre x of each run of opaque pixels on the lowest row (runs split by gaps of 3 columns or more)."""
    ys, xs = np.nonzero(c[..., 3] == 255)
    row = np.sort(xs[ys == ys.max()])
    runs: list[list[int]] = [[int(row[0])]]
    for x in row[1:]:
        if x - runs[-1][-1] >= 3:
            runs.append([int(x)])
        else:
            runs[-1].append(int(x))
    return [float(np.mean(r)) for r in runs]


def slide_of(st: list[float], cells: list[np.ndarray], speed: float, sgn: int) -> float:
    """Mean boot slide (px/tick) at `speed` with stride table `st` (the foot lock on), the same replay as r12_slide.py."""
    cycle, d, hx, prev, out = sum(st), 0.0, 0.0, None, []
    for _ in range(int(cycle / speed * 4)):
        d += speed
        hx += speed * sgn
        m, acc, k = d % cycle, 0.0, len(st) - 1
        for i, v in enumerate(st):
            if m < acc + v:
                k = i
                break
            acc += v
        world = [hx + b + max(-2.0, min(2.0, -round(m - acc - st[k] * 0.5) * sgn)) for b in boots(cells[k])]
        if prev is not None:
            best = min(abs(w - q) for w in world for q in prev)
            if best <= 8.0:
                out.append(best)
        prev = world
    return float(np.mean(out)) if out else 99.0


def strides_back(cells: list[np.ndarray], speed: float = 4.0, min_cycle: float = 56.0) -> list[float]:
    """A back-pedal's legs take short steps, so its true ground per cycle would flail at run speed. An even stride, the cycle (at least 14 ticks, so the steps read) with the least boot slide."""
    best = min(np.arange(min_cycle, 97.0, 2.0), key=lambda c: slide_of([c / len(cells)] * len(cells), cells, speed, -1))
    st = [round(float(best) / len(cells), 2)] * len(cells)
    print(f"  stride (back): cycle {sum(st):.1f} px, slide {slide_of(st, cells, speed, -1):.2f} px/tick")
    return st


def strides(cells: list[np.ndarray], back: bool = False) -> list[float]:
    """px of ground per drawing: how far the planted boot travels inside the drawing from this one to the next (backward through the body on a run, forward on a back-pedal),
    so the legs cover the ground they are drawn covering. A drawing with no boot to follow (flight, a new step) takes the median of the others."""
    n = len(cells)
    out: list[float | None] = []
    sgn = 1.0 if back else -1.0  # the planted boot's motion in the drawing
    for i in range(n):
        a, b = boots(cells[i]), boots(cells[(i + 1) % n])
        moves = [(q - p) * sgn for p in a for q in b if 0.0 <= (q - p) * sgn <= 12.0]
        out.append(min(moves) if moves else None)
    known = [v for v in out if v is not None]
    med = float(np.median(known)) if known else 4.0
    res = [round(max(0.5, float(v if v is not None else med)), 2) for v in out]
    print(f"  stride: cycle {sum(res):.1f} px, {len(known)} of {n} drawings measured, median {med:.1f}")
    return res


def add_tips(info: dict, cells: list[np.ndarray]) -> None:
    """The magic clips' keys (tests/r7_b1, MagicTips): the palm point of every drawing, cell px."""
    import bow_clip as bc  # noqa: PLC0415
    tips = []
    for c in cells:
        h = bc.hands(c)
        xs = [x for x, _ in h["front_px"]]
        tips.append([int(max(xs)), int(h["front"][1])])
    for d in info["drawings"]:
        d.pop("shift", None)  # tests/r7_b1: a magic drawing is exactly one src
    info.update({"tips": tips, "sword": [], "layer": "full", "release": 0, "plant": False})


def add_sword(info: dict, cells: list[np.ndarray], angles: list[float]) -> None:
    """The sword layer's hand per drawing (manual angles: 0 = forward, clockwise on screen), the Run 07 socket format."""
    import bow_clip as bc  # noqa: PLC0415
    keys = []
    for i, c in enumerate(cells):
        h = bc.hands(c, band=0.75)
        fx, fy = h["front"]
        if angles[i] > 90.0 and h["back"] is not None:  # the coil: the sword fist is the one drawn back
            fx, fy = int(round(h["back"]["cx"])), int(round(h["back"]["cy"]))
        keys.append({"frame": i, "x": int(fx), "y": int(fy), "angle": float(angles[i]), "front": True})
    info["sword"] = keys
    info["r7"] = {"manual_sockets": True, "about": "Run 12 B: the redone dash slash; the sword layer draws the blade (r12_clips.add_sword)"}


def add_bow(clip: str, info: dict, cells: list[np.ndarray], kind: str, cw: int, ch: int) -> None:
    """Bow keys per drawing (BowLayer) + the fist strip drawn over the grip."""
    import bow_clip as bc  # noqa: PLC0415
    keys = []
    fist = np.zeros((ch, cw * len(cells), 4), np.uint8)
    for i, c in enumerate(cells):
        h = bc.hands(c)
        k = bc.pick_bow(h, kind if kind == "draw" else "rest")
        fx, fy = h["front"]
        if kind == "rest":
            pass  # a guard: the grip is on the fist, wherever the catch knocks it
        for (x, y) in h["front_px"]:
            if abs(x - fx) <= 3 and abs(y - fy) <= 3:
                fist[y, i * cw + x] = c[y, x]
        back = None
        if h["back"] is not None:
            back = [int(round(h["back"]["cx"])), int(round(h["back"]["cy"]))]
        keys.append({"lock": kind == "rest", "frame": i, "name": info["drawings"][i]["name"], "x": int(fx), "y": int(fy), "state": k["state"], "draw": int(k["draw"]),
                     "angle_k": int(k["angle_k"]), "arrow": bool(k["arrow"]), "nock_gap": k["gap"], "back": back})
    info["bow"] = keys
    Image.fromarray(fist, "RGBA").save(STRIPS / "bow" / f"fist_{clip}.png")


def build(clip: str) -> None:
    sp = SPECS[clip]
    recipe = {"clip": clip, "canvas": sp.get("canvas", [64, 64]), "baseline": int(sp.get("baseline", 59)), "pivot_x": int(sp.get("pivot_x", 32)), "align": sp.get("align", "take"), "take_ref": sp.get("take_ref", ""),
              "loop": bool(sp["loop"]), "lift": "auto", "drawings": [dict(d) for d in sp["drawings"]]}
    dressed = any("/warm/" in str(d["src"]) for d in sp["drawings"])  # drawn from a transfer_outfit key
    if dressed:
        recipe["cloth_match"] = True  # the idle key's night / dusk / slate mix
        recipe["cloth_quantile"] = True
    if "wall" in sp:
        dx = wall_shift(sp["take_ref"], str(sp["wall"]), None)
        for d in recipe["drawings"]:
            d["dx"] = int(d.get("dx", 0)) + dx
    rp = HERE / "recipes" / f"{clip}.json"
    rp.write_text(json.dumps(recipe, indent=1), encoding="utf-8")
    subprocess.run([sys.executable, "-I", str(HERE / "assemble.py"), str(rp)], check=True)
    if clip == "grapple_hang_ledge":  # he hangs from the hook: the fist goes on his origin column and the body swings off it
        raw = np.array(Image.open(STRIPS / f"{clip}.png").convert("RGBA"))
        w = int(recipe["canvas"][0])
        g0 = grip_of(raw[:, :w], (int(recipe["pivot_x"]), int(recipe["baseline"])))
        for d in recipe["drawings"]:
            d["dx"] = int(d.get("dx", 0)) - g0[0]
        rp.write_text(json.dumps(recipe, indent=1), encoding="utf-8")
        subprocess.run([sys.executable, "-I", str(HERE / "assemble.py"), str(rp)], check=True)
    if "aim_" in clip:  # the aiming hand stays put in the cell: the take drifts in its frame, and the legs (not the whole body) must do the moving
        import bow_clip as bc  # noqa: PLC0415
        raw = np.array(Image.open(STRIPS / f"{clip}.png").convert("RGBA"))
        w = int(recipe["canvas"][0])
        hx = [bc.hands(raw[:, i * w:(i + 1) * w])["front"][0] for i in range(raw.shape[1] // w)]
        mean = float(np.mean(hx))
        for d, x in zip(recipe["drawings"], hx):
            d["dx"] = int(d.get("dx", 0)) + int(round(mean - x))
        rp.write_text(json.dumps(recipe, indent=1), encoding="utf-8")
        subprocess.run([sys.executable, "-I", str(HERE / "assemble.py"), str(rp)], check=True)
    jp = CLIPS / f"{clip}.json"
    info = json.loads(jp.read_text(encoding="utf-8"))
    strip = np.array(Image.open(STRIPS / f"{clip}.png").convert("RGBA"))
    cw, ch = info["cell"]
    anchor = (int(info["anchor"][0]), int(info["anchor"][1]))
    if sp.get("erase_rope"):  # the take drew the rope; the game draws its own from the fist
        w0 = int(recipe["canvas"][0])
        for i in range(strip.shape[1] // w0):
            c = strip[:, i * w0:(i + 1) * w0]
            ys, xs = np.nonzero(c[..., 3] == 255)
            top = int(ys.min())
            xr = int(round(float(np.median(xs[ys <= top + 5]))))
            for y in range(top, c.shape[0]):
                row = c[y, :, 3] == 255
                a = xr
                while a > 0 and row[a - 1]:
                    a -= 1
                b = xr
                while b < c.shape[1] - 1 and row[b + 1]:
                    b += 1
                if not row[xr]:
                    continue
                if b - a + 1 > 2:  # the fist
                    break
                c[y, a:b + 1] = 0
    if clip == "magic_run_aim_back":  # one hand drawing, one arm angle: the take's hand changes shape every drawing
        w0 = int(recipe["canvas"][0])
        import bow_clip as bc  # noqa: PLC0415
        ref = strip[:, 0:w0].copy()
        hx0, hy0 = bc.hands(ref)["front"]
        x0, y0, y1 = hx0 - 11, hy0 - 8, hy0 + 7
        for i in range(1, strip.shape[1] // w0):
            c = strip[:, i * w0:(i + 1) * w0]
            c[y0:y1, x0:] = ref[y0:y1, x0:]
    if clip == "bow_run_aim_back":  # leaned back 2 px, the chest bobbing with the stride (the take stands too straight)
        w0 = int(recipe["canvas"][0])
        waist = int(recipe["baseline"]) - 26
        n0 = strip.shape[1] // w0
        for i in range(n0):
            c = strip[:, i * w0:(i + 1) * w0]
            up = c[:waist].copy()
            c[:waist] = 0
            bob = int(round(np.sin(4.0 * np.pi * i / n0)))
            for y in range(waist):
                lean = 2 if y < waist - 12 else 1
                ty = y + bob
                if 0 <= ty < waist:
                    c[ty, :w0 - lean] = up[y, lean:]
    if dressed:  # the idle has no wine: warm_boost's reddish boots and satchel go to the idle's leather
        for src, dst in WINE_TO_LEATHER.items():
            m = (strip[..., :3] == np.array(pc.hex_to_rgb(src), np.uint8)).all(axis=2) & (strip[..., 3] == 255)
            strip[m, :3] = pc.hex_to_rgb(dst)
        if clip.startswith("bow_"):
            import bow_clip as bc  # noqa: PLC0415
            cw0 = int(recipe["canvas"][0])
            for i in range(strip.shape[1] // cw0):
                c = strip[:, i * cw0:(i + 1) * cw0]
                if recipe["drawings"][i].get("name") == "recoil":  # both fists are pulled in against the chest here: one blob with the strap
                    up = c[:int(recipe["baseline"]) - 24]
                    m = (up[..., :3] == np.array(pc.hex_to_rgb("#9c6a42"), np.uint8)).all(axis=2) & (up[..., 3] == 255)
                    up[m, :3] = pc.hex_to_rgb("#b08d57")
                h = bc.hands(c)  # the idle's hands are the bright tan; the dressed takes draw them a step darker
                for (x, y) in h["front_px"] + (h["back"]["px"] if h["back"] else []):
                    if tuple(c[y, x, :3]) == pc.hex_to_rgb("#9c6a42"):
                        c[y, x, :3] = pc.hex_to_rgb("#b08d57")
                ys = np.nonzero(c[..., 3] == 255)[0]
                while ys.max() - ys.min() + 1 > 50:  # the cap's top row goes
                    c[ys.min()] = 0
                    ys = np.nonzero(c[..., 3] == 255)[0]
        Image.fromarray(strip, "RGBA").save(STRIPS / f"{clip}.png")
    cells = [strip[:, i * cw:(i + 1) * cw] for i in range(len(info["holds"]))]
    if sp.get("grip") == "fist":  # the fist is not the highest thing on a lean-out: the rightmost hand
        import bow_clip as bc  # noqa: PLC0415
        info["grip"] = []
        for c in cells:
            h = bc.hands(c, band=0.75)
            info["grip"].append([int(h["front"][0]) - anchor[0], min(y for _, y in h["front_px"]) - anchor[1]])
    elif sp.get("grip"):
        info["grip"] = [grip_of(c, anchor) for c in cells]
    if "wall" in sp:
        info["wall"] = sp["wall"]
    if sp.get("stride"):
        info["stride"] = strides_back(cells) if "back" in clip else strides(cells)
        if clip == "sprint":  # the planted boot of every drawing and which step it belongs to (tests/r6_a1 and r12_b measure the slide with these)
            xs = [boots(c)[-1] if len(boots(c)) == 1 else min(boots(c)) for c in cells]
            stance, cur = [0] * len(xs), 0
            for i in range(1, len(xs)):
                if not 0.0 <= xs[i - 1] - xs[i] <= 12.0:
                    cur += 1
                stance[i] = cur
            if 0.0 <= xs[-1] - xs[0] <= 12.0:  # the loop joins the last step to the first
                last = stance[-1]
                stance = [0 if v == last else v for v in stance]
            info["feet_x"] = [round(v, 1) for v in xs]
            info["stance"] = stance
        info["run_phase0"] = float(sp.get("run_phase0", 0.0))
    if sp.get("tips"):
        add_tips(info, cells)
    if sp.get("sword"):
        add_sword(info, cells, list(sp["sword"]))
    if sp.get("bow"):
        add_bow(clip, info, cells, str(sp["bow"]), cw, ch)
    info["about"] = "Run 12 lane B: tools/pixellab/r12_clips.py (grip = top of the rope fist, anchor-relative, facing right; wall = the side that touches the wall)"
    jp.write_text(json.dumps(info, indent=1), encoding="utf-8")
    print(f"  {clip}: grip {info.get('grip', '-')}")


def main() -> int:
    names = sys.argv[1:] or list(SPECS)
    for n in names:
        build(n)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
