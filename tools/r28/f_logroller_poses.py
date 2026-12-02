"""Run 28 lane F: the Logroller's motion as rig curves on its estimated skeleton (assets/wip/r28f/logroller/src/pad.png, 112x96, facing
east; the near arm is RIGHT (in front), the far arm LEFT (behind the hunch)). Each clip -> animate_with_skeleton_v3 keypoints.
Clips: walk (6, a lumbering step), heave (6: the tell, both arms up over the head and back, he leans back on his heels: the log goes here),
throw (4: the arms whip forward and down), swat (6: the free arm drawn back, then a slow club down in front), death (6: he folds forward).

    python tools/r28/f_logroller_poses.py   -> assets/wip/r28f/logroller/src/poses.json + poses_3x.png
"""
import json
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "assets/wip/r28f/logroller/src"
W, H = 112, 96
BASE = {"NOSE": (0.6799, 0.4759, -2), "NECK": (0.5289, 0.5023, -2), "RIGHT SHOULDER": (0.6086, 0.5272, 0), "RIGHT ELBOW": (0.6121, 0.6589, 0),
        "RIGHT ARM": (0.6501, 0.7602, 0), "LEFT SHOULDER": (0.4493, 0.4773, -4), "LEFT ELBOW": (0.4327, 0.5772, -4), "LEFT ARM": (0.3935, 0.6728, -4),
        "RIGHT HIP": (0.4873, 0.6825, -1), "RIGHT KNEE": (0.5503, 0.7768, -1), "RIGHT LEG": (0.5254, 0.8378, -1), "LEFT HIP": (0.4172, 0.6756, -3),
        "LEFT KNEE": (0.4422, 0.7768, -3), "LEFT LEG": (0.4101, 0.8309, -3), "RIGHT EYE": (0.6703, 0.4773, -1), "LEFT EYE": (0.6513, 0.4552, -3),
        "RIGHT EAR": (0.6371, 0.4704, 0), "LEFT EAR": (0.5206, 0.4385, -4)}
HEAD = ["NOSE", "RIGHT EYE", "LEFT EYE", "RIGHT EAR", "LEFT EAR"]
UPPER = HEAD + ["NECK", "RIGHT SHOULDER", "LEFT SHOULDER", "RIGHT ELBOW", "RIGHT ARM", "LEFT ELBOW", "LEFT ARM"]


def px() -> dict:
    return {k: [v[0] * W, v[1] * H, v[2]] for k, v in BASE.items()}


def shift(p: dict, keys: list, dx: float, dy: float = 0.0) -> None:
    for k in keys:
        p[k][0] += dx
        p[k][1] += dy


def setj(p: dict, k: str, x: float, y: float) -> None:
    p[k][0], p[k][1] = x, y


def walk(i: int) -> dict:
    p = px()
    import math
    ph = i / 6.0 * 2 * math.pi
    a, b = math.sin(ph), math.sin(ph + math.pi)
    shift(p, UPPER, 0, -abs(math.sin(ph)) * 1.5)
    for side, s in (("RIGHT", a), ("LEFT", b)):
        h = p[f"{side} HIP"]
        setj(p, f"{side} KNEE", h[0] + 4 + s * 5, h[1] + 9 - max(s, 0) * 2)
        setj(p, f"{side} LEG", h[0] + 2 + s * 7, h[1] + 15 - max(s, 0) * 3)
    shift(p, ["RIGHT ELBOW", "RIGHT ARM"], -a * 3)
    shift(p, ["LEFT ELBOW", "LEFT ARM"], -b * 3)
    return p


def heave(i: int) -> dict:
    t = i / 5.0
    p = px()
    shift(p, UPPER, -4 * t, -2 * t)  # leans back on his heels
    for side in ("RIGHT", "LEFT"):
        s = p[f"{side} SHOULDER"]
        setj(p, f"{side} ELBOW", s[0] - 2 - 4 * t, s[1] - 6 - 4 * t)
        setj(p, f"{side} ARM", s[0] - 1 - 8 * t, s[1] - 13 - 4 * t)  # both hands up over the head and back
    return p


def throw(i: int) -> dict:
    t = i / 3.0
    p = px()
    shift(p, UPPER, 6 * min(1, t * 1.5), 1 + 2 * t)  # the whole body pitches forward
    for side in ("RIGHT", "LEFT"):
        s = p[f"{side} SHOULDER"]
        setj(p, f"{side} ELBOW", s[0] + 8, s[1] + 2 + 4 * t)
        setj(p, f"{side} ARM", s[0] + 15 - 3 * t, s[1] + 6 + 8 * t)
    h = p["RIGHT HIP"]
    setj(p, "RIGHT KNEE", h[0] + 9, h[1] + 7)
    setj(p, "RIGHT LEG", h[0] + 11, h[1] + 15)
    return p


def swat(i: int) -> dict:
    p = px()
    s = p["RIGHT SHOULDER"]
    if i < 3:  # drawn back and up
        t = (i + 1) / 3.0
        shift(p, UPPER, -2 * t, -1 * t)
        s = p["RIGHT SHOULDER"]
        setj(p, "RIGHT ELBOW", s[0] - 4 * t, s[1] - 6 * t)
        setj(p, "RIGHT ARM", s[0] - 6 * t, s[1] - 13 * t)
    else:  # the club comes down in front
        t = (i - 2) / 3.0
        shift(p, UPPER, 4 * t, 2 * t)
        s = p["RIGHT SHOULDER"]
        setj(p, "RIGHT ELBOW", s[0] + 8, s[1] + 2)
        setj(p, "RIGHT ARM", s[0] + 16, s[1] + 4 + 6 * t)
    return p


def death(i: int) -> dict:
    t = i / 5.0
    p = px()
    shift(p, UPPER, 8 * t, 12 * t)  # folds forward onto his knees
    for side in ("RIGHT", "LEFT"):
        h = p[f"{side} HIP"]
        h[1] += 6 * t
        setj(p, f"{side} KNEE", h[0] + 6, h[1] + 8 - 2 * t)
        setj(p, f"{side} LEG", h[0] - 2 - 4 * t, h[1] + 10 - 4 * t)
        s = p[f"{side} SHOULDER"]
        setj(p, f"{side} ELBOW", s[0] + 4, s[1] + 8)
        setj(p, f"{side} ARM", s[0] + 8, s[1] + 14 - 4 * t)
    return p


CLIPS = {
    "walk": [walk(i) for i in range(6)],
    "heave": [heave(i) for i in range(6)],
    "throw": [throw(i) for i in range(4)],
    "swat": [swat(i) for i in range(6)],
    "death": [death(i) for i in range(6)],
}
BONES = [("NECK", "NOSE"), ("NECK", "RIGHT SHOULDER"), ("RIGHT SHOULDER", "RIGHT ELBOW"), ("RIGHT ELBOW", "RIGHT ARM"), ("NECK", "LEFT SHOULDER"),
         ("LEFT SHOULDER", "LEFT ELBOW"), ("LEFT ELBOW", "LEFT ARM"), ("NECK", "RIGHT HIP"), ("RIGHT HIP", "RIGHT KNEE"), ("RIGHT KNEE", "RIGHT LEG"),
         ("NECK", "LEFT HIP"), ("LEFT HIP", "LEFT KNEE"), ("LEFT KNEE", "LEFT LEG")]


def as_kp(p: dict) -> list:
    return [{"label": k, "x": round(min(max(v[0] / W, 0.0), 1.0), 4), "y": round(min(max(v[1] / H, 0.0), 1.0), 4), "z_index": v[2]} for k, v in p.items()]


def main() -> None:
    out = {"base": as_kp(px()), "size": [W, H]}
    src = Image.open(SRC / "pad.png").convert("RGBA")
    cols = max(len(v) for v in CLIPS.values())
    sheet = Image.new("RGB", (W * 3 * cols, H * 3 * len(CLIPS)), (20, 18, 28))
    for r, (name, frames) in enumerate(CLIPS.items()):
        out[name] = [as_kp(p) for p in frames]
        for c, p in enumerate(frames):
            cell = Image.new("RGB", (W, H), (20, 18, 28))
            cell.paste(src, (0, 0), src)
            cell = cell.resize((W * 3, H * 3), Image.NEAREST)
            d = ImageDraw.Draw(cell)
            for a, b in BONES:
                d.line([(p[a][0] * 3, p[a][1] * 3), (p[b][0] * 3, p[b][1] * 3)], fill=(255, 80, 80) if "RIGHT" in a + b else (80, 200, 255), width=2)
            sheet.paste(cell, (c * W * 3, r * H * 3))
    (SRC / "poses.json").write_text(json.dumps(out), encoding="utf-8")
    sheet.save(SRC / "poses_3x.png")
    print({k: len(v) for k, v in CLIPS.items()})


if __name__ == "__main__":
    main()
