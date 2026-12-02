#!/usr/bin/env python3
"""Run 22 lane C (D4): render the enemy nature-effect candidates of tools/r22/c_fx_recipes.json with pixelfx (tools/arcs/build_arcs.render: the
same exporter, palette snap and alpha 0/255 as every effect in the game) into assets/wip/fx/<id>/ (the game never reads wip), and write contact
sheets of their frames: proofs/r22/c/fx_pick_<n>.png (every candidate as a filmstrip at 2x on the room's floor tone).
    python tools/r22/c_fx_build.py render [id ...]      render the candidates (all by default)
    python tools/r22/c_fx_build.py sheet                the contact sheets
    python tools/r22/c_fx_build.py approve id=game_id [...]   copy a picked candidate to assets/enemies/fx/<game_id>/ (EnemyFx reads it)
"""
from __future__ import annotations

import json
import os
import shutil
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
sys.path.insert(0, str(ROOT / "tools" / "arcs"))
import build_arcs  # noqa: E402

REC = {k: v for k, v in json.loads((ROOT / "tools/r22/c_fx_recipes.json").read_text(encoding="utf-8")).items() if not k.startswith("_")}
WIP = ROOT / "assets" / "wip" / "fx"
PROOF = ROOT / "proofs" / os.environ.get("CALAMITY_RUN_DIR", "r22") / "c"  # follows the run


PALETTE = ROOT / "tools" / "r22" / "c_fx_palette.json"  # art/palette.json + the amalgam ramp (its aura magenta); the game's palette file is untouched


def _render_one(gid: str, r: dict):
    """build_arcs.render with --palette: the same command line, the amalgam ramp known to the snap."""
    import subprocess
    out = WIP / gid
    out.mkdir(parents=True, exist_ok=True)
    cmd = [shutil.which("node"), str(build_arcs.EXPORTER), r["effect"], "--name", gid, "--out", str(out), "--opts", json.dumps(r.get("opts", {})),
           "--angles", "0", "--pad", str(r.get("pad", 1)), "--fps", str(r.get("fps", 30)), "--palette", str(PALETTE)]
    for key, flag in (("snap", "--snap"), ("ramp", "--ramp"), ("max", "--max"), ("tail_min", "--tail-min"), ("seed", "--seed"), ("speed", "--speed")):
        if r.get(key) is not None:
            cmd += [flag, str(r[key])]
    if r.get("crop"):
        cmd += ["--crop", ",".join(str(v) for v in r["crop"])]
    res = subprocess.run(cmd, cwd=ROOT / "tools" / "pixelfx", capture_output=True, text=True)
    if res.returncode != 0:
        raise RuntimeError((res.stdout + res.stderr).strip())
    print(res.stdout.strip())
    return out / f"{gid}.png", out / f"{gid}.json"


def render(ids: list[str]) -> None:
    for gid in ids:
        try:
            png, js = _render_one(gid, REC[gid])
        except Exception as ex:  # noqa: BLE001
            print("FAILED", gid, str(ex)[:300])
            continue
        im = Image.open(png).convert("RGBA")
        al = sorted(set(a for (_, _, _, a) in im.get_flattened_data()))
        print(gid, im.size, "alpha", al)


def frames_of(gid: str) -> list[Image.Image]:
    js = json.loads((WIP / gid / f"{gid}.json").read_text(encoding="utf-8"))
    im = Image.open(WIP / gid / f"{gid}.png").convert("RGBA")
    out = []
    for fr in js["frames"]:
        f = fr["frame"]
        out.append(im.crop((f["x"], f["y"], f["x"] + f["w"], f["y"] + f["h"])))
    return out


def sheet(prefix: str = "c22", types: list[str] | None = None) -> None:
    """Run 23 C: `sheet c23 lancer,duelist` draws only that run's candidates (proofs/<run>/c/fx_pick_c23_0.png)."""
    groups = [types] if types else [["thrall", "lancer", "hound", "acolyte", "duelist"], ["pilgrim", "miner", "warden", "moth", "ox"]]
    for n, grp in enumerate(groups):
        rows = []
        for t in grp:
            for k in range(3):
                gid = f"{prefix}_{t}_{k}"
                if (WIP / gid / f"{gid}.png").exists():
                    rows.append((gid, frames_of(gid)))
        sc = 2
        cell_h = max((max(f.height for f in fr) for _, fr in rows), default=40) * sc + 14
        W = 1900
        S = Image.new("RGB", (W, cell_h * len(rows) // 2 + cell_h), (26, 22, 38))
        d = ImageDraw.Draw(S)
        colw = W // 2
        for i, (gid, fr) in enumerate(rows):
            cx, cy = (i % 2) * colw, (i // 2) * cell_h
            d.text((cx + 4, cy + 1), f"{gid} {REC[gid]['effect']} ({len(fr)}f)", fill=(255, 255, 0))
            take = [fr[int(j * (len(fr) - 1) / 7)] for j in range(8)] if len(fr) > 8 else fr
            x = cx + 4
            for f in take:
                im = f.resize((f.width * sc, f.height * sc), Image.NEAREST)
                if x + im.width > cx + colw:
                    break
                S.paste(im, (x, cy + 12), im)
                x += im.width + 4
        PROOF.mkdir(parents=True, exist_ok=True)
        name = f"fx_pick_{n}.png" if prefix == "c22" else f"fx_pick_{prefix}_{n}.png"
        S.save(PROOF / name)
        print("wrote", PROOF / name, S.size)


def approve(pairs: list[str]) -> None:
    for p in pairs:
        src, dst = p.split("=")
        d = ROOT / "assets" / "enemies" / "fx" / dst
        d.mkdir(parents=True, exist_ok=True)
        shutil.copy2(WIP / src / f"{src}.png", d / f"{dst}.png")
        js = json.loads((WIP / src / f"{src}.json").read_text(encoding="utf-8"))
        (d / f"{dst}.json").write_text(json.dumps(js, indent=1), encoding="utf-8")
        print("approved", src, "->", d)


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "render"
    if cmd == "render":
        render(sys.argv[2:] or list(REC))
    elif cmd == "sheet":
        sheet(sys.argv[2], sys.argv[3].split(",")) if len(sys.argv) > 3 else sheet()
    elif cmd == "approve":
        approve(sys.argv[2:])
