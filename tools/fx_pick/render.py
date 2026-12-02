"""Run 08 A1 step 1: render every pick-page candidate with the local pixelfx game exporter.

  python tools/fx_pick/render.py [--force] [--only 01,02]

Uses tools/pixelfx/tools/game-export.mjs (alpha 0/255, light 0, palette snap to art/palette.json, native scale 1).
pixelfx is run from the main checkout (C:/Users/gaige/calamity-demo-3/tools/pixelfx) when this worktree has no
node_modules; it has no dependencies, so either works. Output: proofs/fx_pick/sheets/<NN>_<L>/fx.png + fx.json.
"""
from __future__ import annotations

import argparse
import json
import shutil
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from rows import LETTERS, ROWS  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
PIXELFX = ROOT / "tools" / "pixelfx"
OUT = ROOT / "proofs" / "fx_pick" / "sheets"
PALETTE = ROOT / "art" / "palette.json"
MAX_FRAMES = 48


def meta(effect: str) -> dict:
    js = (
        "import {loadEffect} from './tools/lib/fxlib.mjs';"
        f"const m=(await loadEffect('{effect}')).meta;"
        "console.log(JSON.stringify({d:m.duration,loop:!!m.loop,actor:!!m.actor,size:m.size,name:m.name,desc:m.desc}));"
    )
    r = subprocess.run(["node", "--input-type=module", "-e", js], cwd=PIXELFX, capture_output=True, text=True)
    if r.returncode != 0:
        raise RuntimeError(r.stderr.strip())
    return json.loads(r.stdout.strip().splitlines()[-1])


def pick_fps(duration: float) -> int:
    for f in (30, 20, 15, 12, 10, 6):
        if duration * f <= MAX_FRAMES:
            return f
    return 6


def ramp_colours(name: str) -> list[str]:
    pal = json.loads(PALETTE.read_text(encoding="utf-8"))
    ramp = list(pal["ramps"][name])
    if ramp[-1].lower() != "#f8f2e0":
        ramp.append("#f8f2e0")
    return ramp


def render(job: tuple[str, str, str, str], force: bool) -> str:
    rid, letter, effect, ramp = job
    out = OUT / f"{rid}_{letter}"
    if effect == "nothing":
        out.mkdir(parents=True, exist_ok=True)
        (out / "meta.json").write_text(json.dumps({"effect": "nothing"}), encoding="utf-8")
        return f"{rid}{letter} nothing"
    meta_path = out / "meta.json"
    if (out / "fx.png").exists() and meta_path.exists() and not force:
        if json.loads(meta_path.read_text(encoding="utf-8")).get("effect") == effect:
            return f"{rid}{letter} cached"
    out.mkdir(parents=True, exist_ok=True)
    base, _, angle = effect.partition("@")
    m = meta(base)
    fps = pick_fps(m["d"])
    palette = ramp_colours(ramp)
    cmd = ["node", "tools/game-export.mjs", base, "--name", "fx", "--out", str(out), "--opts",
           json.dumps({"palette": palette}), "--fps", str(fps), "--pad", "1",
           "--snap", f"{ramp},white", "--palette", str(PALETTE)] + (["--angles", angle] if angle else [])
    r = subprocess.run(cmd, cwd=PIXELFX, capture_output=True, text=True, timeout=300)
    if r.returncode != 0:
        return f"{rid}{letter} FAIL {effect}: {(r.stdout + r.stderr).strip()[-300:]}"
    m.update({"effect": effect, "ramp": ramp, "palette": palette, "fps": fps})
    (out / "meta.json").write_text(json.dumps(m), encoding="utf-8")
    return f"{rid}{letter} ok {effect} fps {fps}"


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--force", action="store_true")
    ap.add_argument("--only", default="")
    a = ap.parse_args()
    only = set(a.only.split(",")) if a.only else None
    jobs = []
    for rid, _ev, ramp, _anc, _clip, _drw, cands in ROWS:
        if only and rid not in only:
            continue
        for letter, eff in zip(LETTERS, cands):
            jobs.append((rid, letter, eff, ramp))
    if not shutil.which("node"):
        print("node not found")
        return 1
    with ThreadPoolExecutor(8) as ex:
        for line in ex.map(lambda j: render(j, a.force), jobs):
            print(line, flush=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
