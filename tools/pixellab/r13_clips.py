#!/usr/bin/env python3
"""r13_clips: Run 13 lane B's finale hero clips, through the frozen chain (r12_clips.build -> assemble.py: palette snap, largest blob, costume levels).

    python -I tools/pixellab/r13_clips.py [clip ...]        (no clip = all)    then: python tools/paperdoll/sockets_masks.py and an import

Flight clips use align "none": a take keeps the place PixelLab drew it, so the keys share one centre (about 24 px above the hero's origin, his collider's middle) and hand over without a pop.
Takes: assets/wip/hero_pixellab/takes/r13_*/warm. Keys: assets/wip/hero_pixellab/r13/keys. Log: docs/pixellab_log_r13b.md.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import r12_clips as rc  # noqa: E402
import r13_polish as rp  # noqa: E402


def T(take: str, i: int) -> str:
    return f"takes/r13_{take}/warm/f{i:02d}.png"


def D(take: str, i: int, hold: int, name: str = "", **kw: object) -> dict:
    d = {"name": name or f"{take}_{i}", "src": T(take, i), "hold": hold}
    d.update(kw)
    return d


AIR = {"align": "none"}
SPECS: dict[str, dict] = {
    "fall_idle": {**AIR, "loop": True, "drawings": [D("idle_c", i, 3, f"fall_{i}") for i in range(0, 8)]},  # critic b2: take b read as frozen at game size; take c whips the coat and hair in every frame
    "fall_dive": {**AIR, "loop": False, "drawings": [D("dive_a", 6, 1, "pitch"), D("dive_a", 7, 2, "turn"), D("dive_a", 8, 3, "line")]},
    "fall_dive_hold": {**AIR, "loop": True, "drawings": [D("divehold_a", i, 3, f"hold_{n}") for n, i in enumerate((0, 1, 2, 1))]},  # f3 drew a blade-like line in his hand: a ping-pong of 0-2 instead
    "fall_flare": {**AIR, "loop": False, "drawings": [D("flare_a", 2, 1, "swing"), D("flare_a", 4, 2, "reach"), D("flare_a", 6, 3, "burst"), D("flare_a", 8, 6, "open")]},
    "fall_drift": {**AIR, "loop": False, "drawings": [D("drift_a", 1, 2, "tilt"), D("drift_a", 2, 2, "sweep"), D("drift_a", 3, 4, "lean")]},  # critic b2: f4 was drawn bigger (972 px against ~700)
    "fall_tumble": {**AIR, "loop": True, "drawings": [D("tumble_rot", i, 3, f"tumble_{i}") for i in range(0, 8)]},  # 24 ticks: one full turn. Critic b2: the take's coat went to a flat disc; now the curled key turned 45 degrees a drawing (RotSprite, offline)
    "fall_reel": {**AIR, "loop": False, "drawings": [D("reel_a", 2, 1, "jerk"), D("reel_a", 3, 2, "pull"), D("reel_a", 4, 3, "stretch")]},
    "clash": {**AIR, "loop": False, "canvas": [96, 64], "pivot_x": 48, "smear": [1],  # the contact holds through the beat's 10-tick freeze
              "drawings": [D("reel_a", 2, 2, "drive"), D("clash_b", 0, 2, "smear"), D("clash_b", 0, 10, "contact"), D("clash_b", 3, 8, "recoil")]},
    # The big moments: long holds on the keys, the motion between them quick
    "reach_out": {**AIR, "loop": False, "fist": 4,  # drawing 4 = the full stretch with the fingers closed (drawn: the closing take re-drew the coat as a block)
                  "drawings": [D("reach_a", 2, 4, "lean"), D("reach_a", 4, 5, "strain"), D("reach_a", 6, 7, "stretch"), D("reach_a", 8, 34, "full"), D("reach_a", 8, 40, "caught")]},
    "final_blow": {**AIR, "loop": False, "smear_under": [3, 4], "sword_manual": [("top", 270.0), ("top", 225.0), ("top", 225.0), ("low", 67.5), ("low", 90.0)],  # gather, the held raise, the coil, the smear, the plunge
                   "drawings": [D("blow_a", 3, 4, "gather"), D("blow_b", 0, 22, "raise"), D("blow_b", 4, 3, "coil"), {"name": "smear", "src": "takes/r13_blow_b/warm/f06_clean.png", "hold": 2}, D("blow_b", 8, 40, "plunge")]},
    "push_flail": {**AIR, "loop": False, "drawings": [D("push_a", 1, 3, "jolt"), D("push_a", 2, 4, "shove"), D("push_a", 4, 10, "stumble"), D("push_b", 3, 5, "tip"), D("push_b", 5, 5, "drop"), D("push_b", 7, 6, "falling")]},
    "push_flail_loop": {**AIR, "loop": True, "drawings": [D("flail_a", i, 4, f"flail_{i}") for i in range(0, 8)]},
    # Item 6 (Run 12's weak list): the bow's up-forward and down-forward bands get running legs like the forward band (r12 chain: stride, the hand held at one column, bow keys per drawing)
    "bow_run_aim_upfwd": {"loop": True, "align": "clip", "stride": True, "canvas": [80, 80], "baseline": 75, "pivot_x": 36, "bow": "draw", "bow_from": "bow_draw_upfwd", "boots": True,
                          "drawings": [D("aimup_bow_a", i, 1, f"aim_{i}") for i in range(0, 16)]},
    "bow_run_aim_downfwd": {"loop": True, "align": "clip", "stride": True, "canvas": [80, 80], "baseline": 75, "pivot_x": 36, "bow": "draw", "bow_from": "bow_draw_downfwd", "boots": True,
                            "drawings": [D("aimdown_bow_a", i, 1, f"aim_{i}") for i in range(0, 16)]},
    "hard_land": {**AIR, "loop": False, "drawings": [D("land_a", 0, 45, "impact"), D("land_a", 5, 14, "heave"), D("land_a", 6, 8, "push"), D("land_a", 8, 12, "up")]},  # f1-f4 baked dust: skipped
}


def fist(clip: str, sp: dict) -> None:
    """The caught drawing: the open fingers below the wrist erased and a closed fist drawn there."""
    if "fist" not in sp:
        return
    jp = rc.CLIPS / f"{clip}.json"
    info = json.loads(jp.read_text(encoding="utf-8"))
    w = int(info["cell"][0])
    p = rc.STRIPS / f"{clip}.png"
    strip = np.array(Image.open(p).convert("RGBA"))
    i = int(sp["fist"])
    c = strip[:, i * w:(i + 1) * w]
    c[55:, 49:] = 0
    tan, shade, ink = (0xB0, 0x8D, 0x57), (0x9C, 0x6A, 0x42), (0x23, 0x20, 0x2B)
    body = {(50, 55): tan, (51, 55): tan, (52, 55): tan, (50, 56): tan, (51, 56): tan, (52, 56): tan, (53, 56): shade,
            (51, 57): shade, (52, 57): tan, (53, 57): shade, (52, 58): shade}
    for (x, y), col in body.items():
        c[y, x, :3] = col
        c[y, x, 3] = 255
    solid = c[..., 3] == 255
    for (x, y) in body:
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            xx, yy = x + dx, y + dy
            if 0 <= yy < c.shape[0] and 0 <= xx < w and not solid[yy, xx] and yy >= 55:
                c[yy, xx, :3] = ink
                c[yy, xx, 3] = 255
    Image.fromarray(strip, "RGBA").save(p)


def smear_under(clip: str, sp: dict) -> None:
    """The vanish rule: a smear never hides him. Drawing i keeps only its light smear pixels, and drawing j's body is drawn on top of them (the smear trails behind the body)."""
    if "smear_under" not in sp:
        return
    i, j = sp["smear_under"]
    jp = rc.CLIPS / f"{clip}.json"
    info = json.loads(jp.read_text(encoding="utf-8"))
    w = int(info["cell"][0])
    p = rc.STRIPS / f"{clip}.png"
    strip = np.array(Image.open(p).convert("RGBA"))
    c, body = strip[:, i * w:(i + 1) * w], strip[:, j * w:(j + 1) * w].copy()
    lum = c[..., :3].astype(float) @ np.array([0.2126, 0.7152, 0.0722])
    smear = (c[..., 3] == 255) & (lum > 150)
    out = np.zeros_like(c)
    out[smear] = c[smear]
    solid = body[..., 3] == 255
    out[solid] = body[solid]
    c[:] = out
    Image.fromarray(strip, "RGBA").save(p)


def tumble_rot() -> None:
    """fall_tumble: the curled key (dressed) turned clockwise 0..315 degrees about its own centre, RotSprite, so the shape never changes mid-turn."""
    import sys as _s  # noqa: PLC0415
    _s.path.insert(0, str(Path(__file__).resolve().parent))
    from sword_layer import rotsprite  # noqa: PLC0415
    key = np.array(Image.open(rc.HP / "r13/keys/fall_tumble_costume.png").convert("RGBA"))
    key[key[..., 3] < 128] = 0
    key[key[..., 3] >= 128, 3] = 255
    ys, xs = np.nonzero(key[..., 3] == 255)
    cx, cy = int(round(float(xs.mean()))), int(round(float(ys.mean())))
    out = rc.HP / "takes/r13_tumble_rot/warm"
    out.mkdir(parents=True, exist_ok=True)
    for k in range(8):
        im = key if k == 0 else rotsprite(key, k * 45.0, (cx, cy))
        Image.fromarray(im, "RGBA").save(out / f"f{k:02d}.png")


def bow_from(clip: str, sp: dict) -> None:
    """The bow's aim on a run-aim band is the band's own: angle, draw state and arrow come from the standing clip's full-draw key (the finder would guess them from the hand)."""
    if "bow_from" not in sp:
        return
    src = json.loads((rc.CLIPS / f"{sp['bow_from']}.json").read_text(encoding="utf-8"))
    full = [k for k in src["bow"] if k.get("name") == "full"] or src["bow"][-1:]
    jp = rc.CLIPS / f"{clip}.json"
    info = json.loads(jp.read_text(encoding="utf-8"))
    w, h = int(info["cell"][0]), int(info["cell"][1])
    strip = np.array(Image.open(rc.STRIPS / f"{clip}.png").convert("RGBA"))
    fist = np.zeros((h, w * len(info["bow"]), 4), np.uint8)
    for i, k in enumerate(info["bow"]):
        for f in ("state", "draw", "angle_k", "arrow", "nock_gap"):
            k[f] = full[0][f]
        cell = strip[:, i * w:(i + 1) * w]
        cs = fists(cell)  # the finder took his back hand for the bow hand on the low band: the bow hand is the rightmost fist, the string hand the highest one left at chest height
        if not cs:
            continue
        fx, fy, lbl, fk = cs[0]
        k["x"], k["y"] = int(round(fx)), int(round(fy))
        rest = [c for c in cs[1:] if c[1] < 46]
        if rest:
            bx, by, _, _ = min(rest, key=lambda c: c[1])
            k["back"] = [int(round(bx)), int(round(by))]
        m = lbl == fk
        fist[:, i * w:(i + 1) * w][m] = cell[m]
    Image.fromarray(fist, "RGBA").save(rc.STRIPS / "bow" / f"fist_{clip}.png")
    jp.write_text(json.dumps(info, indent=1), encoding="utf-8")


def boots(clip: str, sp: dict) -> None:
    """The costume's brown boots: these takes drew his boots in the coat's slate. In the bottom rows of every drawing, cloth becomes the boots' leather (the ink outline stays)."""
    if not sp.get("boots"):
        return
    jp = rc.CLIPS / f"{clip}.json"
    info = json.loads(jp.read_text(encoding="utf-8"))
    w = int(info["cell"][0])
    p = rc.STRIPS / f"{clip}.png"
    strip = np.array(Image.open(p).convert("RGBA"))
    cloth = [np.array(rc.pc.hex_to_rgb(h), np.uint8) for h in ("#2e2742", "#4a4e5c", "#5e6a90")]
    for i in range(strip.shape[1] // w):
        c = strip[:, i * w:(i + 1) * w]
        ys = np.nonzero(c[..., 3] == 255)[0]
        bot = int(ys.max())
        for y in range(bot - 4, bot):
            for col in cloth:
                m = (c[y, :, :3] == col).all(axis=1) & (c[y, :, 3] == 255)
                c[y, m, :3] = rc.pc.hex_to_rgb("#6b4230")
    Image.fromarray(strip, "RGBA").save(p)


def fists(c: np.ndarray) -> list[tuple[float, float, np.ndarray, int]]:
    """Skin clusters below the face, rightmost first: (cx, cy, labels, label)."""
    from scipy import ndimage  # noqa: PLC0415
    m = np.zeros(c.shape[:2], bool)
    for col in ((0xB0, 0x8D, 0x57), (0x9C, 0x6A, 0x42), (0xD9, 0xCB, 0xB0)):
        m |= (c[..., :3] == np.array(col, np.uint8)).all(axis=2) & (c[..., 3] == 255)
    m[:22] = False
    lbl, n = ndimage.label(m, structure=np.ones((3, 3)))
    out = []
    for k in range(1, n + 1):
        ys, xs = np.nonzero(lbl == k)
        if len(xs) >= 3:
            out.append((float(xs.mean()), float(ys.mean()), lbl, k))
    return sorted(out, key=lambda t: -t[0])


def pre() -> None:
    pass  # fall_tumble's drawings come from tools/pixellab/r13_tumble_lag.py (the turn with the coat a step behind)
    """The final blow's smear came out white and red. Red means dodge and there is no blood here: the whole smear goes to the sword's steel."""
    src = rc.HP / "takes/r13_blow_b/warm/f06.png"
    a = np.array(Image.open(src).convert("RGBA"))
    r, g, b = (a[..., i].astype(int) for i in range(3))
    solid = a[..., 3] >= 128
    red = solid & (r > 140) & (g < 90) & (b < 90)
    white = solid & (r > 190) & (g > 190) & (b > 190)
    a[red | white, :3] = (0xB5, 0xB4, 0xD0)
    Image.fromarray(a, "RGBA").save(src.with_name("f06_clean.png"))


def sword_keys(clip: str, sp: dict) -> None:
    """The sword layer's hand per drawing: the highest or lowest skin pixels (the fists). Manual angles: 0 = forward, clockwise on screen."""
    if not sp.get("sword_manual"):
        return
    jp = rc.CLIPS / f"{clip}.json"
    info = json.loads(jp.read_text(encoding="utf-8"))
    w = int(info["cell"][0])
    strip = np.array(Image.open(rc.STRIPS / f"{clip}.png").convert("RGBA"))
    skin = [(0xB0, 0x8D, 0x57), (0x9C, 0x6A, 0x42), (0xD9, 0xCB, 0xB0)]
    keys = []
    for i, (where, angle) in enumerate(sp["sword_manual"]):
        c = strip[:, i * w:(i + 1) * w]
        m = np.zeros(c.shape[:2], bool)
        for col in skin:
            m |= (c[..., :3] == np.array(col, np.uint8)).all(axis=2) & (c[..., 3] == 255)
        ys, xs = np.nonzero(m)
        y = int(ys.min()) if where == "top" else int(ys.max())
        band = (ys <= y + 3) if where == "top" else (ys >= y - 3)
        keys.append({"frame": i, "x": int(round(float(xs[band].mean()))), "y": int(round(float(ys[band].mean()))), "angle": float(angle), "front": True})
    info["sword"] = keys
    info["r7"] = {"manual_sockets": True, "about": "Run 13 B: the final blow; the sword layer draws the blade (r13_clips.sword_keys)"}
    jp.write_text(json.dumps(info, indent=1), encoding="utf-8")


def post(clip: str, sp: dict) -> None:
    """Drawn smears on the named drawings: hard alpha, the hero's cloth colours, behind the body."""
    if not sp.get("smear"):
        return
    jp = rc.CLIPS / f"{clip}.json"
    info = json.loads(jp.read_text(encoding="utf-8"))
    w = int(info["cell"][0])
    p = rc.STRIPS / f"{clip}.png"
    strip = np.array(Image.open(p).convert("RGBA"))
    for i in sp["smear"]:
        cell = strip[:, i * w:(i + 1) * w]
        rp.smear(cell, 1.0, True)
    Image.fromarray(strip, "RGBA").save(p)


def main() -> int:
    rc.SPECS.update(SPECS)
    pre()
    for n in sys.argv[1:] or list(SPECS):
        rc.build(n)
        post(n, SPECS[n])
        sword_keys(n, SPECS[n])
        fist(n, SPECS[n])
        smear_under(n, SPECS[n])
        boots(n, SPECS[n])
        bow_from(n, SPECS[n])
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
