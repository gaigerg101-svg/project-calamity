#!/usr/bin/env python3
"""fx_import: pixelfx sheet -> validated game asset + data/fx_catalog.json entry (kickoff 7.5).

  python tools/fx_import.py SHEET.png SHEET.json --id ferrum_slash_arc [--kind arc] [--ramp ferrum]
  python tools/fx_import.py --recipe ferrum_slash_arc      # render with node, then import
  python tools/fx_import.py --recipe all
  python tools/fx_import.py --check                        # catalog vs files on disk
  add  --godot  to run tools/fx_import.gd afterwards (builds SpriteFrames, writes AttackData timing)
  add  --catalog data/fx_catalog_relics.json  to write another catalog (relic effects, builder 2's file;
       game/components/fx_spawner.gd merges it into the main one)

Validation (any failure exits 1 and writes nothing to assets/approved):
  alpha      every pixel alpha is 0 or 255 (zero-mixel rule 3)
  scale      native pixel scale 1: GCD of same-colour opaque run lengths is 1 (no upscaling, rule 7)
  palette    every opaque colour is in art/palette.json master (when the file exists)
  size       frame cell inside the kickoff 7.5 budget for --kind (spark 8-24, impact 24-48, arc 48-96,
             charged <=128, boss <=320); the folder-wide cap of tools/lint_rules.json is checked by pixel_lint
  fps        divides 60 so every frame lasts a whole number of physics ticks
  layout     JSON frame rects tile the PNG as angles (rows) x frames (columns)
then runs  python tools/pixel_lint.py  on a staged copy, copies png + json to
assets/approved/fx/<id>/ and updates data/fx_catalog.json.

Sheets come from tools/pixelfx/tools/game-export.mjs (clean by construction). A plain upstream
`render.mjs --sheet` export is accepted too if it already passes (render with {"light":0} and no translucency).
"""
from __future__ import annotations

import argparse
import json
import math
import shutil
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
CATALOG = ROOT / "data" / "fx_catalog.json"
PALETTE = ROOT / "art" / "palette.json"
APPROVED = ROOT / "assets" / "approved" / "fx"
WIP = ROOT / "assets" / "wip" / "fx"
RECIPES = ROOT / "tools" / "pixelfx" / "calamity-recipes.json"


def load_recipes() -> dict:
    """calamity-recipes.json plus every tools/pixelfx/calamity-recipes-*.json (Run 03: one recipe file per lane, so two builders never edit the same file)."""
    out: dict = {}
    for path in [RECIPES] + sorted(RECIPES.parent.glob("calamity-recipes-*.json")):
        out.update(json.loads(path.read_text(encoding="utf-8")))
    return {k: v for k, v in out.items() if not k.startswith("_")}
EXPORTER = ROOT / "tools" / "pixelfx" / "tools" / "game-export.mjs"
LINT = ROOT / "tools" / "pixel_lint.py"
GODOT = Path("C:/Godot/Godot.exe")

# kickoff 7.5 size budget (largest cell side, native px): kind -> (min, max)
# arc_aimed (Day 02): one arc pre-rendered at the 16 aim angles; each arc stays inside the arc budget, the cell is their union
BUDGETS = {"spark": (8, 24), "impact": (24, 48), "arc": (48, 128), "arc_aimed": (48, 160), "charged": (48, 128), "boss": (96, 320)}
FX_CAP = 320  # tools/lint_rules.json folders.fx.max_frame


class ImportFail(Exception):
    def __init__(self, problems: list[str]):
        super().__init__("; ".join(problems))
        self.problems = problems


def infer_kind(game_id: str) -> str | None:
    if game_id.startswith("dust") or game_id.startswith("spark"):
        return "spark"
    if game_id.startswith("hit") or "impact" in game_id:
        return "impact"
    if game_id.endswith("_arc") or "slash" in game_id:
        return "arc"
    return None


def hex_key(h: str) -> int:
    h = h.lstrip("#")
    return (int(h[0:2], 16) << 16) | (int(h[2:4], 16) << 8) | int(h[4:6], 16)


def angle_name(deg: float) -> str:
    return "a%03d" % (int(round(deg)) % 360)


# ---------------------------------------------------------------------------
# validation
# ---------------------------------------------------------------------------


def native_scale(rgba: np.ndarray, rects: list[tuple[int, int, int, int]]) -> tuple[int, int]:
    """GCD of all horizontal and vertical same-colour OPAQUE run lengths inside the frame cells.
    Returns (gcd, number of runs seen). A GCD above 1 with plenty of runs means the art was upscaled."""
    lengths: set[int] = set()
    n = 0
    key = (
        (rgba[..., 0].astype(np.uint32) << 16) | (rgba[..., 1].astype(np.uint32) << 8) | rgba[..., 2].astype(np.uint32)
    )
    opaque = rgba[..., 3] == 255
    for (x, y, w, h) in rects:
        k = key[y:y + h, x:x + w]
        o = opaque[y:y + h, x:x + w]
        for arr, oo in ((k, o), (k.T, o.T)):
            for row, orow in zip(arr, oo):
                run = 0
                prev = None
                for v, op in zip(row.tolist() + [-1], orow.tolist() + [False]):
                    if op and v == prev:
                        run += 1
                    else:
                        if run:
                            lengths.add(run)
                            n += 1
                        run = 1 if op else 0
                        prev = v if op else None
    if not lengths:
        return 1, 0
    return int(np.gcd.reduce(sorted(lengths))), n


def validate(png: Path, meta_json: dict, game_id: str, kind: str | None) -> tuple[dict, list[str]]:
    """Return (normalised pixelfx meta, warnings). Raises ImportFail on problems."""
    problems: list[str] = []
    warns: list[str] = []
    if "frames" not in meta_json or "meta" not in meta_json or "pixelfx" not in meta_json["meta"]:
        raise ImportFail(["JSON is not a pixelfx sheet: need frames[] and meta.pixelfx (fps, pivot, frameSize, frames)"])
    px = dict(meta_json["meta"]["pixelfx"])
    for k in ("fps", "pivot", "frameSize", "frames"):
        if k not in px:
            problems.append(f"meta.pixelfx.{k} missing")
    if problems:
        raise ImportFail(problems)
    fps = int(px["fps"])
    angles = [int(a) for a in px.get("angles", [0])]
    n_frames = int(px["frames"])
    cw, ch = (int(v) for v in px["frameSize"])
    img = Image.open(png).convert("RGBA")
    rgba = np.array(img, dtype=np.uint8)
    H, W = rgba.shape[:2]

    # fps
    if fps <= 0 or 60 % fps:
        problems.append(f"fps {fps} does not divide 60: frames would not land on whole physics ticks (render with --fps 30, 20, 15 or 12)")

    # layout: rows = angles, columns = frames
    rects_json = [f["frame"] for f in meta_json["frames"]]
    if len(rects_json) != n_frames * len(angles):
        problems.append(f"{len(rects_json)} frame rects but frames({n_frames}) x angles({len(angles)}) = {n_frames * len(angles)}")
    rects: list[tuple[int, int, int, int]] = []
    for i, r in enumerate(rects_json):
        x, y, w, h = int(r["x"]), int(r["y"]), int(r["w"]), int(r["h"])
        rects.append((x, y, w, h))
        if (w, h) != (cw, ch):
            problems.append(f"frame {i} is {w}x{h}, expected the cell {cw}x{ch}")
            break
        if x < 0 or y < 0 or x + w > W or y + h > H:
            problems.append(f"frame {i} rect {x},{y},{w},{h} is outside the {W}x{H} PNG")
            break
    # one angle: a plain upstream grid (meta.pixelfx.columns); several angles: one row per angle, one column per frame
    cols = int(px.get("columns", n_frames)) if len(angles) == 1 else n_frames
    cols = max(1, cols)
    rows = math.ceil(n_frames / cols) * len(angles)
    if not problems:
        for i, (x, y, w, h) in enumerate(rects):
            row, col = divmod(i, cols)
            if (x, y) != (col * cw, row * ch):
                problems.append(f"frame {i} at {x},{y}: layout must be a grid of {cols} columns (angles one row each), expected {col * cw},{row * ch}")
                break
    if (W, H) != (cols * cw, rows * ch):
        problems.append(f"PNG is {W}x{H} but the layout needs {cols * cw}x{rows * ch}")

    # alpha 0/255
    a = rgba[..., 3]
    soft = (a != 0) & (a != 255)
    if soft.any():
        vals = sorted({int(v) for v in np.unique(a[soft])})[:6]
        problems.append(f"{int(soft.sum())} soft-alpha pixels (alpha must be 0 or 255): {vals}; export with tools/pixelfx/tools/game-export.mjs (it dithers translucency)")

    # native scale
    if not problems:
        g, runs = native_scale(rgba, rects)
        if g > 1 and runs >= 12:
            problems.append(f"pixel scale {g}: every same-colour run is a multiple of {g} (sheet was upscaled; never scale an effect)")

    # palette
    if PALETTE.exists():
        pal = json.loads(PALETTE.read_text(encoding="utf-8"))
        master = {hex_key(m["hex"]) for m in pal["master"]}
        opq = rgba[a == 255][:, :3].astype(np.uint32)
        if opq.size:
            keys = (opq[:, 0] << 16) | (opq[:, 1] << 8) | opq[:, 2]
            uniq, counts = np.unique(keys, return_counts=True)
            bad = [(int(c), int(k)) for k, c in zip(uniq, counts) if int(k) not in master]
            if bad:
                bad.sort(reverse=True)
                ex = ", ".join("#%06x x%d" % (k, c) for c, k in bad[:4])
                problems.append(f"{len(bad)} off-palette colour(s) of {len(uniq)} used ({ex}); re-export with --snap <ramp names>")
    else:
        warns.append("art/palette.json not found: palette check skipped")

    # size budget
    side = max(cw, ch)
    if kind:
        if kind not in BUDGETS:
            problems.append(f"unknown kind '{kind}' (use one of {', '.join(BUDGETS)})")
        else:
            lo, hi = BUDGETS[kind]
            if side > hi:
                problems.append(f"cell {cw}x{ch} is over the {kind} budget ({lo}-{hi} px, kickoff 7.5)")
            elif side < lo:
                warns.append(f"cell {cw}x{ch} is under the usual {kind} range ({lo}-{hi} px)")
    elif side > FX_CAP:
        problems.append(f"cell {cw}x{ch} is over the folder cap {FX_CAP}")
    else:
        warns.append("no --kind given (spark/impact/arc/charged/boss): size budget not checked")

    if problems:
        raise ImportFail(problems)
    px["angles"] = angles
    px["fps"] = fps
    return px, warns


# ---------------------------------------------------------------------------
# import
# ---------------------------------------------------------------------------


def run_lint(png: Path) -> None:
    if not LINT.exists():
        print("note: tools/pixel_lint.py not found, using the built-in alpha/scale/palette checks only")
        return
    r = subprocess.run([sys.executable, str(LINT), str(png)], cwd=ROOT, capture_output=True, text=True)
    if r.returncode != 0:
        raise ImportFail(["pixel_lint failed:\n" + (r.stdout + r.stderr).strip()])


def normalise_json(src: dict, px: dict, name: str) -> dict:
    """Copy of the sheet JSON with per-angle frameTags a000/a045/a315 and the image name set."""
    j = json.loads(json.dumps(src))
    n = int(px["frames"])
    angles = px["angles"]
    j["meta"]["image"] = f"{name}.png"
    j["meta"]["frameTags"] = [
        {"name": angle_name(a), "from": i * n, "to": i * n + n - 1, "direction": "forward"} for i, a in enumerate(angles)
    ]
    j["meta"]["pixelfx"] = px
    for i, f in enumerate(j["frames"]):
        f["filename"] = f"{name} {angle_name(angles[i // n])} {i % n}"
    return j


def act_block(px: dict) -> dict | None:
    act = px.get("act")
    if not act:
        return None
    hits = act.get("hits", [])
    return {
        "windup": round(float(act.get("windup", 0.0)), 4),
        "hits": [round(float(h["t"]), 4) for h in hits],
        "freeze": round(max([float(h.get("freeze", 0.0)) for h in hits] or [0.0]), 4),
        "recovery": round(float(act.get("recovery", 0.0)), 4),
    }


def load_catalog() -> dict:
    if CATALOG.exists():
        return json.loads(CATALOG.read_text(encoding="utf-8"))
    return {}


def save_catalog(cat: dict) -> None:
    CATALOG.parent.mkdir(parents=True, exist_ok=True)
    CATALOG.write_text(json.dumps(dict(sorted(cat.items())), indent=1) + "\n", encoding="utf-8", newline="\n")


def import_sheet(png: Path, js: Path, game_id: str, kind: str | None, ramp: str | None, dry: bool = False) -> dict:
    meta_json = json.loads(js.read_text(encoding="utf-8"))
    kind = kind or infer_kind(game_id)
    px, warns = validate(png, meta_json, game_id, kind)
    for w in warns:
        print(f"warn: {w}")
    ramp = ramp or px.get("ramp")
    out_json = normalise_json(meta_json, px, game_id)

    stage = WIP / game_id / "_stage"
    stage.mkdir(parents=True, exist_ok=True)
    try:
        shutil.copyfile(png, stage / f"{game_id}.png")
        (stage / f"{game_id}.json").write_text(json.dumps(out_json, indent=1) + "\n", encoding="utf-8", newline="\n")
        run_lint(stage / f"{game_id}.png")
    finally:
        shutil.rmtree(stage, ignore_errors=True)

    cw, ch = (int(v) for v in px["frameSize"])
    entry = {
        "pixelfx_id": px.get("id", ""),
        "palette_ramp": ramp,
        "kind": kind,
        "angles": sorted(px["angles"]),
        "size": [cw, ch],
        "fps": int(px["fps"]),
        "pivot": [int(px["pivot"][0]), int(px["pivot"][1])],
        "frames": int(px["frames"]),
        "loop": bool(px.get("loop", False)),
        "sheet": f"res://assets/approved/fx/{game_id}/{game_id}.png",
        "json": f"res://assets/approved/fx/{game_id}/{game_id}.json",
        "act": act_block(px),
        "sprite_frames": f"res://assets/approved/fx/{game_id}/{game_id}.tres",
    }
    if px["angles"] != entry["angles"]:
        # keep the sheet row order (rows follow the JSON angles list); the catalog list is sorted for lookups
        entry["row_order"] = px["angles"]
    if dry:
        print(f"[dry run] {game_id}: {json.dumps(entry)}")
        return entry
    dest = APPROVED / game_id
    dest.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(png, dest / f"{game_id}.png")
    (dest / f"{game_id}.json").write_text(json.dumps(out_json, indent=1) + "\n", encoding="utf-8", newline="\n")
    cat = load_catalog()
    cat[game_id] = entry
    save_catalog(cat)
    print(f"ok: {game_id}  cell {cw}x{ch}  {entry['frames']} frames x {len(px['angles'])} angles @{entry['fps']}fps  -> {dest}")
    return entry


def render_recipe(game_id: str) -> tuple[Path, Path, dict]:
    recipes = load_recipes()
    if game_id not in recipes:
        raise ImportFail([f"no recipe '{game_id}' in {RECIPES.relative_to(ROOT)} (known: {', '.join(recipes)})"])
    r = recipes[game_id]
    node = shutil.which("node")
    if not node:
        raise ImportFail(["node not found on PATH (needed to render pixelfx)"])
    out = WIP / game_id
    out.mkdir(parents=True, exist_ok=True)
    cmd = [node, str(EXPORTER), r["effect"], "--name", game_id, "--out", str(out),
           "--opts", json.dumps(r.get("opts", {})), "--angles", ",".join(str(a) for a in r.get("angles", [0])),
           "--angle-opt", r.get("angle_opt", "angle"), "--pad", str(r.get("pad", 1)), "--fps", str(r.get("fps", 30))]
    if r.get("snap"):
        cmd += ["--snap", r["snap"]]
    if r.get("ramp"):
        cmd += ["--ramp", r["ramp"]]
    if r.get("max"):
        cmd += ["--max", str(r["max"])]
    if r.get("tail_min"):
        cmd += ["--tail-min", str(r["tail_min"])]
    if r.get("glow"):  # Run 12: bake the effect's light as a dithered halo (game-export --glow)
        cmd += ["--glow", str(r["glow"])]
    res = subprocess.run(cmd, cwd=ROOT / "tools" / "pixelfx", capture_output=True, text=True)
    if res.returncode != 0:
        raise ImportFail([f"render failed for {game_id}: {(res.stdout + res.stderr).strip()}"])
    print(res.stdout.strip())
    return out / f"{game_id}.png", out / f"{game_id}.json", r


def check_catalog() -> int:
    cat = load_catalog()
    bad = 0
    for gid, e in cat.items():
        for key in ("sheet", "json"):
            p = ROOT / e[key].replace("res://", "")
            if not p.exists():
                print(f"MISSING {gid}: {e[key]}")
                bad += 1
        tres = ROOT / e["sprite_frames"].replace("res://", "")
        if not tres.exists():
            print(f"note: {gid}: {e['sprite_frames']} not built yet (run tools/fx_import.gd)")
    print(f"catalog: {len(cat)} entries, {bad} problems")
    return 1 if bad else 0


def run_godot() -> int:
    if not GODOT.exists():
        print("Godot not found at C:/Godot/Godot.exe; run tools/fx_import.gd by hand")
        return 1
    args = [str(GODOT), "--headless", "--path", str(ROOT), "--script", "res://tools/fx_import.gd"]
    if CATALOG.resolve() != (ROOT / "data" / "fx_catalog.json").resolve():
        args += ["--", "--catalog=res://" + CATALOG.resolve().relative_to(ROOT.resolve()).as_posix()]
    from godot_slot import run_godot
    r = run_godot(args[1:], exe=args[0], timeout_s=180)  # THE one Godot slot, hard kill timeout
    sys.stdout.write(r.stdout)
    return r.returncode


def main() -> int:
    ap = argparse.ArgumentParser(description="pixelfx sheet -> assets/approved/fx + data/fx_catalog.json")
    ap.add_argument("sheet", nargs="?", help="sheet PNG")
    ap.add_argument("sheet_json", nargs="?", help="sheet JSON")
    ap.add_argument("--id", help="game id (ferrum_slash_arc, hit_impact, dust_jump...)")
    ap.add_argument("--kind", choices=sorted(BUDGETS), help="size budget class (inferred from the id when omitted)")
    ap.add_argument("--ramp", help="palette ramp name for the catalog (art/palette.json ramps.*)")
    ap.add_argument("--recipe", help="render with node from tools/pixelfx/calamity-recipes*.json, then import ('all' for every recipe)")
    ap.add_argument("--check", action="store_true", help="check the catalog against files on disk")
    ap.add_argument("--dry-run", action="store_true", help="validate and lint, write nothing")
    ap.add_argument("--godot", action="store_true", help="run tools/fx_import.gd afterwards")
    ap.add_argument("--catalog", help="catalog file to write (default data/fx_catalog.json; relics use data/fx_catalog_relics.json)")
    args = ap.parse_args()
    if args.catalog:
        global CATALOG
        CATALOG = (ROOT / args.catalog).resolve()

    if args.check:
        return check_catalog()
    failed = 0
    jobs: list[tuple[str, Path, Path, str | None, str | None]] = []
    try:
        if args.recipe:
            ids = list(load_recipes()) if args.recipe == "all" else [args.recipe]
            for gid in ids:
                try:
                    png, js, r = render_recipe(gid)
                    jobs.append((gid, png, js, r.get("kind"), r.get("ramp")))
                except ImportFail as e:
                    print(f"FAIL {gid}: " + "\n  ".join(e.problems), file=sys.stderr)
                    failed += 1
        else:
            if not (args.sheet and args.sheet_json and args.id):
                ap.error("need SHEET.png SHEET.json --id GAME_ID (or --recipe / --check)")
            jobs.append((args.id, Path(args.sheet), Path(args.sheet_json), args.kind, args.ramp))
        for gid, png, js, kind, ramp in jobs:
            try:
                import_sheet(png, js, gid, kind, ramp, args.dry_run)
            except ImportFail as e:
                print(f"FAIL {gid}: " + "\n  ".join(e.problems), file=sys.stderr)
                failed += 1
    except (OSError, ValueError, KeyError) as e:
        print(f"FAIL: {type(e).__name__}: {e}", file=sys.stderr)
        return 1
    if failed:
        return 1
    if args.godot and not args.dry_run:
        return run_godot()
    if not args.dry_run:
        print("next: C:/Godot/Godot.exe --headless --path . --import  then  --script res://tools/fx_import.gd (or rerun with --godot)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
