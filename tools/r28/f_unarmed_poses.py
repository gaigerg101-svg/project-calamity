"""Run 28 lane F: the empty-handed kit's motion, authored as rig curves (docs/design/ANIM_PIPELINE.md, the rig-driven skeleton):
punch 1 (a jab with the front/far arm), punch 2 (a cross with the near/rear arm, the hips turn), kick (a side kick with the near leg),
air kick (a flying kick, the near leg out and down, the far leg tucked). Every pose is the estimated skeleton of the hero's idle
(assets/wip/r28f/unarmed/src/idle_pad.png, 112x80, facing east) moved joint by joint; poses are exaggerated (sprites are small).

    python tools/r28/f_unarmed_poses.py            -> assets/wip/r28f/unarmed/src/poses.json + a 3x stick sheet poses_3x.png
The json's "<clip>" lists are animate_with_skeleton_v3 `keypoints` (fractions of 112x80), "base" its `first_frame_keypoints`.
"""
import json
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "assets/wip/r28f/unarmed/src"
W, H = 112, 80
BASE = {"NOSE": (0.5196, 0.3785, -2), "NECK": (0.4956, 0.4494, -2), "RIGHT SHOULDER": (0.4618, 0.4532, 0), "RIGHT ELBOW": (0.452, 0.5478, 0),
        "RIGHT ARM": (0.4564, 0.6363, 0), "LEFT SHOULDER": (0.5294, 0.4456, -4), "LEFT ELBOW": (0.5468, 0.5371, -4), "LEFT ARM": (0.5555, 0.6272, -4),
        "RIGHT HIP": (0.4934, 0.6134, -1), "RIGHT KNEE": (0.4814, 0.7447, -1), "RIGHT LEG": (0.464, 0.8561, -1), "LEFT HIP": (0.5337, 0.6134, -3),
        "LEFT KNEE": (0.5359, 0.7477, -3), "LEFT LEG": (0.5337, 0.8545, -3), "RIGHT EYE": (0.5021, 0.3632, -1), "LEFT EYE": (0.5272, 0.3617, -3),
        "RIGHT EAR": (0.4836, 0.3586, 0), "LEFT EAR": (0.5185, 0.3556, -4)}
HEAD = ["NOSE", "RIGHT EYE", "LEFT EYE", "RIGHT EAR", "LEFT EAR"]
UPPER = HEAD + ["NECK", "RIGHT SHOULDER", "LEFT SHOULDER"]


def px() -> dict:
    return {k: [v[0] * W, v[1] * H, v[2]] for k, v in BASE.items()}


def shift(p: dict, keys: list, dx: float, dy: float = 0.0) -> None:
    for k in keys:
        p[k][0] += dx
        p[k][1] += dy


def arm(p: dict, side: str, elbow: tuple, wrist: tuple) -> None:
    p[f"{side} ELBOW"][:2] = list(elbow)
    p[f"{side} ARM"][:2] = list(wrist)


def leg(p: dict, side: str, knee: tuple, ankle: tuple) -> None:
    p[f"{side} KNEE"][:2] = list(knee)
    p[f"{side} LEG"][:2] = list(ankle)


def guard(p: dict, lean: float = 0.0) -> None:
    """Fists up by the chin (relative to the shoulders, so a lean carries them)."""
    rs, ls = p["RIGHT SHOULDER"], p["LEFT SHOULDER"]
    arm(p, "RIGHT", (rs[0] + 1, rs[1] + 7), (rs[0] + 6, rs[1] + 2))
    arm(p, "LEFT", (ls[0] + 3, ls[1] + 7), (ls[0] + 6, ls[1] + 1))


def pose(lean: float = 0.0, drop: float = 0.0) -> dict:
    p = px()
    shift(p, UPPER, lean, drop)
    shift(p, ["RIGHT HIP", "LEFT HIP"], lean * 0.4, drop)
    return p


def jab(t: str) -> dict:
    if t == "guard":
        p = pose(1)
        guard(p)
    elif t == "wind":
        p = pose(-1, 1)
        guard(p)
        ls = p["LEFT SHOULDER"]
        arm(p, "LEFT", (ls[0] + 1, ls[1] + 6), (ls[0] + 4, ls[1] + 2))
    elif t == "strike":
        p = pose(4, 1)
        guard(p)
        ls = p["LEFT SHOULDER"]
        arm(p, "LEFT", (ls[0] + 8, ls[1]), (ls[0] + 16, ls[1] - 1))
        leg(p, "LEFT", (p["LEFT KNEE"][0] + 3, p["LEFT KNEE"][1]), (p["LEFT LEG"][0] + 4, p["LEFT LEG"][1]))
    elif t == "hold":
        p = jab("strike")
        shift(p, UPPER + ["LEFT ELBOW", "LEFT ARM", "RIGHT ELBOW", "RIGHT ARM"], 1)
    elif t == "back":
        p = pose(2, 1)
        guard(p)
        ls = p["LEFT SHOULDER"]
        arm(p, "LEFT", (ls[0] + 5, ls[1] + 4), (ls[0] + 9, ls[1] + 1))
    else:
        p = pose(1)
        guard(p)
    return p


def cross(t: str) -> dict:
    if t == "guard":
        p = pose(1)
        guard(p)
    elif t == "wind":
        p = pose(-2, 1)
        guard(p)
        shift(p, ["RIGHT SHOULDER", "RIGHT ELBOW", "RIGHT ARM"], -2)
    elif t == "strike":
        p = pose(5, 2)
        p["RIGHT SHOULDER"][0] += 5  # the hips and shoulders turn: the rear shoulder comes through
        guard(p)
        rs = p["RIGHT SHOULDER"]
        arm(p, "RIGHT", (rs[0] + 8, rs[1]), (rs[0] + 16, rs[1] - 1))
        leg(p, "RIGHT", (p["RIGHT KNEE"][0] + 2, p["RIGHT KNEE"][1]), (p["RIGHT LEG"][0] - 1, p["RIGHT LEG"][1]))
    elif t == "hold":
        p = cross("strike")
        shift(p, UPPER + ["RIGHT ELBOW", "RIGHT ARM", "LEFT ELBOW", "LEFT ARM"], 1)
    elif t == "back":
        p = pose(2, 1)
        p["RIGHT SHOULDER"][0] += 2
        guard(p)
    else:
        p = pose(1)
        guard(p)
    return p


def kick(t: str) -> dict:
    if t == "guard":
        p = pose(0)
        guard(p)
    elif t == "chamber":
        p = pose(-3, 0)
        guard(p)
        h = p["RIGHT HIP"]
        leg(p, "RIGHT", (h[0] + 6, h[1] + 3), (h[0] + 1, h[1] + 9))
    elif t == "strike":
        p = pose(-6, 1)
        guard(p)
        h = p["RIGHT HIP"]
        leg(p, "RIGHT", (h[0] + 9, h[1] - 1), (h[0] + 19, h[1] - 2))
        shift(p, ["RIGHT ELBOW", "RIGHT ARM"], -3, 2)
    elif t == "hold":
        p = kick("strike")
        p["RIGHT LEG"][0] += 1
    elif t == "back":
        p = pose(-3, 0)
        guard(p)
        h = p["RIGHT HIP"]
        leg(p, "RIGHT", (h[0] + 6, h[1] + 4), (h[0] + 3, h[1] + 11))
    else:
        p = pose(0)
        guard(p)
    return p


def air_kick(t: str) -> dict:
    up = -6  # in the air: the whole body higher in the cell (the feet leave the ground line)
    if t == "tuck":
        p = pose(0, up)
        shift(p, ["RIGHT HIP", "LEFT HIP"], 0, 0)
        guard(p)
        for s, dx in (("RIGHT", 4), ("LEFT", 6)):
            h = p[f"{s} HIP"]
            leg(p, s, (h[0] + dx, h[1] + 6), (h[0] + dx - 4, h[1] + 12))
        shift(p, ["RIGHT HIP", "LEFT HIP", "RIGHT KNEE", "LEFT KNEE", "RIGHT LEG", "LEFT LEG"], 0, up)
    elif t in ("strike", "hold"):
        p = pose(-4, up)
        h = p["RIGHT HIP"]
        shift(p, ["RIGHT HIP", "LEFT HIP"], 0, up)
        h = p["RIGHT HIP"]
        leg(p, "RIGHT", (h[0] + 9, h[1] + 5), (h[0] + 18 + (1 if t == "hold" else 0), h[1] + 11))
        h2 = p["LEFT HIP"]
        leg(p, "LEFT", (h2[0] + 2, h2[1] + 7), (h2[0] - 5, h2[1] + 10))
        rs, ls = p["RIGHT SHOULDER"], p["LEFT SHOULDER"]
        arm(p, "RIGHT", (rs[0] - 6, rs[1] + 2), (rs[0] - 12, rs[1] + 1))  # arms out behind for balance
        arm(p, "LEFT", (ls[0] + 3, ls[1] + 6), (ls[0] + 6, ls[1] + 2))
    else:  # back to the tuck
        p = air_kick("tuck")
    return p


CLIPS = {
    "unarmed_punch_1": [jab(t) for t in ("guard", "wind", "strike", "hold", "back", "end")],
    "unarmed_punch_2": [cross(t) for t in ("guard", "wind", "strike", "hold", "back", "end")],
    "unarmed_kick": [kick(t) for t in ("guard", "chamber", "strike", "hold", "back", "end")],
    "unarmed_air_kick": [air_kick(t) for t in ("tuck", "tuck", "strike", "hold", "hold", "back")],
}


def as_kp(p: dict) -> list:
    return [{"label": k, "x": round(min(max(v[0] / W, 0.0), 1.0), 4), "y": round(min(max(v[1] / H, 0.0), 1.0), 4), "z_index": v[2]} for k, v in p.items()]


BONES = [("NECK", "NOSE"), ("NECK", "RIGHT SHOULDER"), ("RIGHT SHOULDER", "RIGHT ELBOW"), ("RIGHT ELBOW", "RIGHT ARM"), ("NECK", "LEFT SHOULDER"),
         ("LEFT SHOULDER", "LEFT ELBOW"), ("LEFT ELBOW", "LEFT ARM"), ("NECK", "RIGHT HIP"), ("RIGHT HIP", "RIGHT KNEE"), ("RIGHT KNEE", "RIGHT LEG"),
         ("NECK", "LEFT HIP"), ("LEFT HIP", "LEFT KNEE"), ("LEFT KNEE", "LEFT LEG")]


def main() -> None:
    out = {"base": as_kp(px()), "size": [W, H]}
    src = Image.open(SRC / "idle_pad.png").convert("RGBA")
    sheet = Image.new("RGB", (W * 3 * 6, H * 3 * len(CLIPS)), (20, 18, 28))
    for r, (name, frames) in enumerate(CLIPS.items()):
        out[name] = [as_kp(p) for p in frames]
        for c, p in enumerate(frames):
            cell = Image.new("RGB", (W, H), (20, 18, 28))
            cell.paste(src, (0, 0), src)
            cell = cell.resize((W * 3, H * 3), Image.NEAREST)
            d = ImageDraw.Draw(cell)
            for a, b in BONES:
                col = (255, 80, 80) if "RIGHT" in a + b else (80, 200, 255)
                d.line([(p[a][0] * 3, p[a][1] * 3), (p[b][0] * 3, p[b][1] * 3)], fill=col, width=2)
            sheet.paste(cell, (c * W * 3, r * H * 3))
    (SRC / "poses.json").write_text(json.dumps(out, indent=1))
    sheet.save(SRC / "poses_3x.png")
    print("poses", {k: len(v) for k, v in CLIPS.items()})


if __name__ == "__main__":
    main()
