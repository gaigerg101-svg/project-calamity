#!/usr/bin/env python3
"""build_arcs: render lane-B arc/finisher recipes with pixelfx, validate like tools/fx_import.py, copy the validated sheets into assets/approved/fx
(the game reads that folder: assets/wip has a .gdignore) and write data/fx_catalog_arcs.json with THOSE paths.

ONE COMMAND to rebuild everything (render, validate, copy, catalog, rects, SpriteFrames, reimport):

  python tools/arcs/build_arcs.py all --godot

Other uses:
  python tools/arcs/build_arcs.py arc_sword_slash [more ids]     render + validate + copy + catalog (+ rects) for those ids
  python tools/arcs/build_arcs.py ID --no-write                  render and validate only (the sheet stays in assets/wip/fx/ID; nothing is copied)
  python tools/arcs/build_arcs.py ID --wip-paths                 the old behaviour: catalog paths point at assets/wip/fx, nothing is copied
  --godot   after the build run tools/fx_import.gd (builds the SpriteFrames .tres next to each approved sheet; its attack-timing step prints harmless
            errors for unmatched attacks) and then `--import` so the .import files exist; both go through the one Godot slot (CALAMITY_GODOT_SLOT)
  --no-rects  skip tools/arcs/arc_rects.py (it normally runs after the catalog changes: the hit boxes are built from the sheets' pixels)

Idempotent: a file that is already identical in assets/approved/fx/<id>/ is not rewritten. The validation is fx_import's own (alpha 0/255, native scale,
master palette, size budget, fps divides 60, layout) plus tools/pixel_lint.py. tools/fx_import.py itself is not edited, only imported.
Note: data/attacks/make_attacks.py reads data/arc_rects.json, so re-run it (lane B only) after a rebuild that changed a sheet.
"""
from __future__ import annotations

import argparse
import json
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
import fx_import  # noqa: E402  (validate, normalise_json, act_block, run_lint are reused as they are)

RECIPES = ROOT / "tools" / "pixelfx" / "calamity-recipes-arcs.json"
CATALOG = ROOT / "data" / "fx_catalog_arcs.json"
WIP = ROOT / "assets" / "wip" / "fx"
EXPORTER = ROOT / "tools" / "arcs" / "export_arc.mjs"
APPROVED = ROOT / "assets" / "approved" / "fx"


def load_recipes() -> dict:
    data = json.loads(RECIPES.read_text(encoding="utf-8"))
    return {k: v for k, v in data.items() if not k.startswith("_")}


def render(gid: str, r: dict) -> tuple[Path, Path]:
    node = shutil.which("node")
    if not node:
        raise fx_import.ImportFail(["node not found on PATH"])
    out = WIP / gid
    out.mkdir(parents=True, exist_ok=True)
    cmd = [node, str(EXPORTER), r["effect"], "--name", gid, "--out", str(out), "--opts", json.dumps(r.get("opts", {})),
           "--angles", ",".join(str(a) for a in r.get("angles", [0])), "--angle-opt", r.get("angle_opt", "angle"),
           "--pad", str(r.get("pad", 1)), "--fps", str(r.get("fps", 30))]
    for key, flag in (("snap", "--snap"), ("ramp", "--ramp"), ("max", "--max"), ("tail_min", "--tail-min"), ("seed", "--seed"),
                      ("speed", "--speed"), ("skip", "--skip"), ("freeze", "--freeze"), ("angle_offset", "--angle-offset")):
        if r.get(key) is not None:
            cmd += [flag, str(r[key])]
    if r.get("drop"):
        cmd += ["--drop", str(r["drop"])]
    if r.get("last") is not None:
        cmd += ["--last", str(r["last"])]
    if r.get("crop"):
        cmd += ["--crop", ",".join(str(v) for v in r["crop"])]
    if r.get("hits"):
        cmd += ["--hits", ",".join(str(v) for v in r["hits"])]
    if r.get("center"):
        cmd += ["--center", ",".join(str(v) for v in r["center"])]
    if r.get("pivot"):
        cmd += ["--pivot", ",".join(str(v) for v in r["pivot"])]
    res = subprocess.run(cmd, cwd=ROOT / "tools" / "pixelfx", capture_output=True, text=True)
    if res.returncode != 0:
        raise fx_import.ImportFail([f"render failed for {gid}: {(res.stdout + res.stderr).strip()}"])
    print(res.stdout.strip())
    return out / f"{gid}.png", out / f"{gid}.json"


def entry_for(gid: str, r: dict, px: dict, folder: str = "approved") -> dict:
    cw, ch = (int(v) for v in px["frameSize"])
    e = {
        "pixelfx_id": px.get("id", ""),
        "palette_ramp": r.get("ramp"),
        "kind": r.get("kind"),
        "angles": sorted(px["angles"]),
        "size": [cw, ch],
        "fps": int(px["fps"]),
        "pivot": [int(px["pivot"][0]), int(px["pivot"][1])],
        "frames": int(px["frames"]),
        "loop": bool(px.get("loop", False)),
        "sheet": f"res://assets/{folder}/fx/{gid}/{gid}.png",
        "json": f"res://assets/{folder}/fx/{gid}/{gid}.json",
        "act": fx_import.act_block(px),
        "sprite_frames": f"res://assets/{folder}/fx/{gid}/{gid}.tres",
    }
    if px["angles"] != e["angles"]:
        e["row_order"] = px["angles"]
    if r.get("_note"):
        e["note"] = r["_note"]
    return e


def copy_if_changed(src: Path, dst: Path) -> bool:
    """Copy src to dst unless the bytes are already equal. True when dst was written."""
    dst.parent.mkdir(parents=True, exist_ok=True)
    data = src.read_bytes()
    if dst.exists() and dst.read_bytes() == data:
        return False
    dst.write_bytes(data)
    return True


def build(gid: str, r: dict, write: bool, wip_paths: bool = False) -> bool:
    try:
        png, js = render(gid, r)
        meta_json = json.loads(js.read_text(encoding="utf-8"))
        px, warns = fx_import.validate(png, meta_json, gid, r.get("kind"))
        for w in warns:
            print(f"warn: {w}")
        fx_import.run_lint(png)
    except fx_import.ImportFail as e:
        print(f"FAIL {gid}: " + "\n  ".join(e.problems), file=sys.stderr)
        return False
    js.write_text(json.dumps(fx_import.normalise_json(meta_json, px, gid), indent=1) + "\n", encoding="utf-8", newline="\n")
    entry = entry_for(gid, r, px, "wip" if wip_paths else "approved")
    print(f"ok: {gid} cell {entry['size']} {entry['frames']}f x {len(px['angles'])} rows @{entry['fps']} pivot {entry['pivot']} act {entry['act']}")
    if write and not wip_paths:
        changed = [f.name for f in (png, js) if copy_if_changed(f, APPROVED / gid / f.name)]
        print(f"  approved/fx/{gid}: " + (", ".join(changed) + " written" if changed else "already identical"))
    if write:
        cat = json.loads(CATALOG.read_text(encoding="utf-8")) if CATALOG.exists() else {}
        cat[gid] = entry
        CATALOG.write_text(json.dumps(dict(sorted(cat.items())), indent=1) + "\n", encoding="utf-8", newline="\n")
    return True


def run_godot_steps() -> int:
    """fx_import.gd for the arcs catalog (SpriteFrames next to the approved sheets), then --import. Both through the one Godot slot."""
    from godot_slot import run_godot
    fx_import.CATALOG = CATALOG
    rc = fx_import.run_godot()  # fx_import.gd --catalog=res://data/fx_catalog_arcs.json (it prints harmless attack-timing errors)
    r = run_godot(["--headless", "--path", str(ROOT), "--import"], exe=str(fx_import.GODOT), timeout_s=600)
    sys.stdout.write(r.stdout[-600:])
    return 0 if r.returncode == 0 else r.returncode or rc


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("ids", nargs="+")
    ap.add_argument("--no-write", action="store_true")
    ap.add_argument("--wip-paths", action="store_true", help="old behaviour: catalog paths point at assets/wip/fx, nothing is copied to approved")
    ap.add_argument("--godot", action="store_true", help="run fx_import.gd (SpriteFrames) and --import afterwards")
    ap.add_argument("--no-rects", action="store_true", help="do not refresh data/arc_rects.json")
    a = ap.parse_args()
    recipes = load_recipes()
    ids = list(recipes) if a.ids == ["all"] else a.ids
    bad = 0
    for gid in ids:
        if gid not in recipes:
            print(f"no recipe {gid}", file=sys.stderr)
            bad += 1
            continue
        if not build(gid, recipes[gid], not a.no_write, a.wip_paths):
            bad += 1
    if not a.no_write and not a.no_rects:
        subprocess.run([sys.executable, str(ROOT / "tools" / "arcs" / "arc_rects.py")], cwd=ROOT, check=False)
    if a.godot and not a.no_write and not a.wip_paths:
        run_godot_steps()
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
