"""Run 43 E: tiny FK skeleton for PixelLab custom rigs (the motion is authored here, PixelLab draws every frame on these poses).
A rig file (tools/r43e/rigs/<name>.json): {"canvas": [W, H], "src": "<padded png>", "joints": [{"n": short name, "p": parent|null, "side": near|mid|far, "est": label|null, "x": px, "y": px, "z": int}]}.
x, y in canvas pixels of the padded source. `pose(rig, rot, off, root)` returns {joint: (x, y)} in pixels:
  rot[j] = degrees applied at joint j to everything BELOW it (a joint's own position stays; its children swing about it),
  off[j] = extra (dx, dy) added to the joint after FK (squash, lift, a shot), root = (dx, dy) for the whole body.
Positive degrees turn clockwise on screen (y down). `api(rig, poses)` = the JSON for animate_with_skeleton_v3 (fractions, 3 decimals, short names).
`strip(rig, poses, path)` = a 3x animatic of the bones over the faint source drawing for the lead's/own eye before a generation is spent."""
from __future__ import annotations

import json
import math
import os
import sys

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))


class Rig:
    def __init__(self, path: str):
        if not os.path.isabs(path) and not os.path.exists(path):
            path = os.path.join(HERE, "rigs", path + ("" if path.endswith(".json") else ".json"))
        d = json.load(open(path, encoding="utf8"))
        self.canvas = tuple(d["canvas"])
        self.src = d.get("src", "")
        self.j = d["joints"]
        self.ix = {j["n"]: i for i, j in enumerate(self.j)}
        self.base = {j["n"]: (float(j["x"]), float(j["y"])) for j in self.j}
        self.par = {j["n"]: j["p"] for j in self.j}
        self.kids: dict[str, list[str]] = {j["n"]: [] for j in self.j}
        for j in self.j:
            if j["p"]:
                self.kids[j["p"]].append(j["n"])
        self.order = [j["n"] for j in self.j]  # parents first (the file lists them so)

    def rig_json(self) -> list[dict]:
        return [{"name": j["n"], "parent": j["p"], "side": j.get("side", "mid"), "estimate": j.get("est")} for j in self.j]


def pose(rig: Rig, rot: dict | None = None, off: dict | None = None, root: tuple = (0.0, 0.0)) -> dict:
    rot = rot or {}
    off = off or {}
    pos: dict[str, tuple[float, float]] = {}
    acc: dict[str, float] = {}
    for n in rig.order:
        p = rig.par[n]
        if p is None:
            pos[n] = (rig.base[n][0] + root[0], rig.base[n][1] + root[1])
            acc[n] = math.radians(rot.get(n, 0.0))
        else:
            ox, oy = rig.base[n][0] - rig.base[p][0], rig.base[n][1] - rig.base[p][1]
            a = acc[p]
            c, s = math.cos(a), math.sin(a)
            pos[n] = (pos[p][0] + ox * c - oy * s, pos[p][1] + ox * s + oy * c)
            acc[n] = a + math.radians(rot.get(n, 0.0))
    for n, (dx, dy) in off.items():
        pos[n] = (pos[n][0] + dx, pos[n][1] + dy)
        # an offset on a joint drags its whole subtree (a shot head takes its snout)
        stack = list(rig.kids[n])
        while stack:
            k = stack.pop()
            pos[k] = (pos[k][0] + dx, pos[k][1] + dy)
            stack.extend(rig.kids[k])
    return pos


def api(rig: Rig, poses: list[dict], z: bool = False) -> str:
    W, H = rig.canvas
    out = []
    for ps in poses:
        fr = []
        for j in rig.j:
            if j.get("virt"):  # an FK-only joint (the mid-hip, the head's centre): never sent
                continue
            x, y = ps[j["n"]]
            e = {"label": j["n"], "x": round(x / W, 3), "y": round(y / H, 3)}
            if z:
                e["z_index"] = int(j.get("z", 0))
            fr.append(e)
        out.append(fr)
    return json.dumps(out, separators=(",", ":"))


def first(rig: Rig) -> str:
    return api(rig, [pose(rig)])[1:-1]


def strip(rig: Rig, poses: list[dict], path: str, sc: int = 3, labels: list[str] | None = None, cols: int = 8, crop: bool = True) -> None:
    W, H = rig.canvas
    src = None
    sp = os.path.join(ROOT, rig.src) if rig.src and not os.path.isabs(rig.src) else rig.src
    if sp and os.path.exists(sp):
        src = Image.open(sp).convert("RGBA")
    xs = [p[0] for ps in poses for p in ps.values()] + [0.0]
    ys = [p[1] for ps in poses for p in ps.values()]
    x0, x1, y0, y1 = 0, W, 0, H
    if crop:
        x0, x1 = max(0, int(min(xs) - 14)), min(W, int(max(xs) + 14))
        y0, y1 = max(0, int(min(ys) - 14)), min(H, int(max(ys) + 14))
    cw, ch = x1 - x0, y1 - y0
    n = len(poses)
    rows = (n + cols - 1) // cols
    sheet = Image.new("RGBA", (min(n, cols) * (cw * sc + 4) + 4, rows * (ch * sc + 14) + 4), (28, 36, 64, 255))
    d = ImageDraw.Draw(sheet)
    col = {"near": (255, 214, 120, 255), "mid": (160, 230, 255, 255), "far": (150, 120, 190, 255)}
    for i, ps in enumerate(poses):
        ox, oy = 4 + (i % cols) * (cw * sc + 4), 4 + (i // cols) * (ch * sc + 14) + 10
        if src is not None:
            g = src.crop((x0, y0, x1, y1))
            a = g.getchannel("A").point(lambda v: 70 if v else 0)
            g.putalpha(a)
            sheet.alpha_composite(g.resize((cw * sc, ch * sc), Image.NEAREST), (ox, oy))
        d.rectangle([ox, oy, ox + cw * sc - 1, oy + ch * sc - 1], outline=(255, 255, 255, 40))
        d.text((ox + 2, oy - 10), (labels[i] if labels else str(i)), fill=(255, 255, 255, 255))
        for j in rig.j:
            if j["p"]:
                ax, ay = ps[j["p"]]
                bx, by = ps[j["n"]]
                d.line([(ox + (ax - x0) * sc, oy + (ay - y0) * sc), (ox + (bx - x0) * sc, oy + (by - y0) * sc)], fill=col[j.get("side", "mid")], width=2)
        for j in rig.j:
            x, y = ps[j["n"]]
            d.ellipse([ox + (x - x0) * sc - 2, oy + (y - y0) * sc - 2, ox + (x - x0) * sc + 2, oy + (y - y0) * sc + 2], fill=(255, 80, 80, 255))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    sheet.save(path)
    print("strip", path, sheet.size)


def ease(t: float) -> float:
    return t * t * (3 - 2 * t)


def wave(t: float, ph: float = 0.0) -> float:
    return math.sin((t + ph) * 2 * math.pi)


def settle(rig: "Rig", ps: dict, feet: tuple, ground_y: float) -> dict:
    """Translate a pose so its lowest foot joint rests on ground_y (a fall or a lunge keeps the soles on the floor)."""
    low = max(ps[f][1] for f in feet)
    dy = ground_y - low
    return {k: (x, y + dy) for k, (x, y) in ps.items()}
