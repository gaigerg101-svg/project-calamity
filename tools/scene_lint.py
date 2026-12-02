#!/usr/bin/env python3
"""Scene lint (kickoff 8.1): zero-mixel rules for scenes, imports, code and settings.

Checks
  .tscn/.tres  no scale other than (1,1) (a negative x flip is reported as a warning;
               prefer flip_h), no rotation, Camera2D zoom = (1,1), texture_filter never
               Linear or mipmapped
  .import      textures: mipmaps/generate=false, lossless or VRAM-uncompressed
  .gd          no tween/animation/assignment of scale, rotation or skew, no zoom other
               than 1 (game/ and rooms/ only)
  project.godot  the kickoff section 3 settings are still set
A line comment `# pixel-ok: <reason>` lets one .gd line through; every use is listed
as EXEMPT so GG sees it.

Run:  python tools/scene_lint.py [--json] [--quiet]     exit 0 clean / 1 problems
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SKIP_DIRS = {".godot", "addons", ".git", "exports", "_to_delete", "node_modules", "reports", ".venv"}
CODE_DIRS = ("game", "rooms")

# Godot CanvasItem.texture_filter: 0 inherit, 1 nearest, 2 linear, 3 nearest-mip,
# 4 linear-mip, 5 nearest-mip-aniso, 6 linear-mip-aniso
BAD_FILTERS = {"2", "3", "4", "5", "6"}

# (key, expected, default-if-absent). None default = must be present.
PROJECT_RULES: list[tuple[str, str, str | None]] = [
    ("display/window/size/viewport_width", "640", None),
    ("display/window/size/viewport_height", "360", None),
    ("display/window/stretch/mode", '"viewport"', None),
    ("display/window/stretch/aspect", '"keep"', '"keep"'),
    ("display/window/stretch/scale_mode", '"integer"', None),
    ("rendering/textures/canvas_textures/default_texture_filter", "0", None),
    ("rendering/2d/snap/snap_2d_transforms_to_pixel", "true", None),
    ("rendering/2d/snap/snap_2d_vertices_to_pixel", "true", None),
    ("rendering/viewport/hdr_2d", "true", None),
    ("physics/common/physics_ticks_per_second", "60", "60"),
    ("debug/gdscript/warnings/untyped_declaration", "2", None),
]

RE_SCALE = re.compile(r"^scale\s*=\s*Vector2\(\s*([-0-9.e]+)\s*,\s*([-0-9.e]+)\s*\)")
RE_ROT = re.compile(r"^rotation\s*=\s*([-0-9.e]+)")
RE_SKEW = re.compile(r"^skew\s*=\s*([-0-9.e]+)")
RE_ZOOM = re.compile(r"^zoom\s*=\s*Vector2\(\s*([-0-9.e]+)\s*,\s*([-0-9.e]+)\s*\)")
RE_FILTER = re.compile(r"^texture_filter\s*=\s*(\d+)")
RE_NODE = re.compile(r'^\[node name="([^"]+)" type="([^"]+)"')

GD_RULES: list[tuple[re.Pattern[str], str]] = [
    (re.compile(r"""tween_property\([^,]+,\s*["'^:&]*(scale|rotation|rotation_degrees|skew)\b"""), "tweens {0}"),
    (re.compile(r"""\.(?:track_set_path|value_track_set|add_track)\b.*\b(scale|rotation|skew)\b"""), "animates {0}"),
    (re.compile(r"""(?:^|[\s.])(scale|rotation|rotation_degrees|skew|global_rotation|global_scale)\s*[-+*/]?=(?!=)"""), "sets {0}"),
    (re.compile(r"""(?:^|[\s.])zoom\s*=(?!=)(?!\s*(?:Vector2\.ONE\b|Vector2\(\s*1(?:\.0)?\s*,\s*1(?:\.0)?\s*\)))"""), "sets a camera zoom other than (1, 1)"),
    (re.compile(r"""\bset_zoom\s*\("""), "sets a camera zoom"),
    (re.compile(r"""tween_(?:property|method)\([^,]+,\s*["'^:&]*(zoom|origin)\b"""), "tweens {0}: a smooth zoom is never allowed"),
    (re.compile(r"""\b(Engine\.time_scale\s*=\s*0(?:\.0*)?\s*(?:$|#))"""), "stops time: hit-stop is per entity, slow motion stays above 0"),
]
## Run 13 lane C (BEATS.md rule 3): the smash zoom is the ONE magnification in the game. Only the beat player may switch it on, the shader's factor is the constant 2,
## and a beat's data has no way to ask for anything else.
SMASH_SHADER = "game/camera/smash.gdshader"
# Run 63 lead: the route bosses' kill beat (B6: an authored beat, 20 ticks of hit-stop + the instant integer 2x smash on the last blow) drives the
# beat overlay's own smash through Beats.overlay; it is the only caller outside the beat player.
SMASH_OWNERS = ("game/beats/beats.gd", "game/beats/beat_overlay.gd", "game/bosses/r63b_kill_beat.gd")
RE_SET_SMASH = re.compile(r"\.set_smash\s*\(")
BEAT_OPS = {"freeze", "slow", "letterbox", "pan", "smash", "unsmash", "shake", "flash", "aura", "dip", "cue", "panel", "card", "rings", "wait", "control", "sound", "edge", "fx", "silhouette", "mark", "weather", "follow",
            # Run 14 camera kit (lane B; docs/design/BEATS.md, data/camera_kit.json)
            "trauma", "impact", "ring", "vignette", "cloud", "frame2", "cut", "snap", "hook", "closeup", "wait_song", "wait_beat"}


def walk(exts: tuple[str, ...]):
    for p in ROOT.rglob("*"):
        if p.is_file() and p.suffix in exts and not (set(p.relative_to(ROOT).parts) & SKIP_DIRS):
            yield p


def rel(p: Path) -> str:
    return p.relative_to(ROOT).as_posix()


def lint_scenes(problems: list[dict], warnings: list[dict]) -> None:
    for p in walk((".tscn", ".tres")):
        node, ntype = "", ""
        for i, raw in enumerate(p.read_text(encoding="utf-8", errors="replace").splitlines(), 1):
            line = raw.strip()
            m = RE_NODE.match(line)
            if m:
                node, ntype = m.group(1), m.group(2)
                continue
            if line.startswith("[") and not line.startswith("[node"):
                node, ntype = "", ""
            m = RE_SCALE.match(line)
            if m:
                sx, sy = float(m.group(1)), float(m.group(2))
                if (sx, sy) != (1.0, 1.0):
                    rec = {"file": rel(p), "line": i, "node": node, "msg": f"scale {sx:g},{sy:g}"}
                    if sx == -1.0 and sy == 1.0:
                        rec["msg"] += " (a flip: prefer flip_h)"
                        warnings.append(rec)
                    else:
                        problems.append(rec)
            m = RE_ROT.match(line) or RE_SKEW.match(line)
            if m and float(m.group(1)) != 0.0:
                problems.append({"file": rel(p), "line": i, "node": node, "msg": line})
            m = RE_ZOOM.match(line)
            if m and ntype == "Camera2D" and (float(m.group(1)), float(m.group(2))) != (1.0, 1.0):
                problems.append({"file": rel(p), "line": i, "node": node, "msg": f"Camera2D {line}"})
            m = RE_FILTER.match(line)
            if m and m.group(1) in BAD_FILTERS:
                problems.append({"file": rel(p), "line": i, "node": node, "msg": f"texture_filter {m.group(1)} (Linear or mipmaps)"})


def lint_imports(problems: list[dict]) -> None:
    for p in walk((".import",)):
        text = p.read_text(encoding="utf-8", errors="replace")
        if 'importer="texture"' not in text:
            continue
        if re.search(r"^mipmaps/generate=true", text, re.M):
            problems.append({"file": rel(p), "line": 0, "msg": "mipmaps/generate=true"})
        m = re.search(r"^compress/mode=(\d+)", text, re.M)
        if m and m.group(1) not in ("0", "3"):
            problems.append({"file": rel(p), "line": 0, "msg": f"compress/mode={m.group(1)} (must be 0 lossless or 3 VRAM uncompressed)"})


def lint_code(problems: list[dict], exempt: list[dict]) -> None:
    for d in CODE_DIRS:
        base = ROOT / d
        if not base.exists():
            continue
        for p in base.rglob("*.gd"):
            for i, raw in enumerate(p.read_text(encoding="utf-8", errors="replace").splitlines(), 1):
                code = raw.split("#", 1)[0] if "pixel-ok" not in raw else raw
                if raw.lstrip().startswith("#") or raw.lstrip().startswith("##"):
                    continue
                for rx, msg in GD_RULES:
                    m = rx.search(code.split("# pixel-ok")[0])
                    if not m:
                        continue
                    rec = {"file": rel(p), "line": i, "msg": msg.format(m.group(1) if m.groups() else ""), "code": raw.strip()}
                    if "# pixel-ok" in raw:
                        rec["reason"] = raw.split("# pixel-ok", 1)[1].lstrip(": ").strip()
                        exempt.append(rec)
                    else:
                        problems.append(rec)
                    break


def lint_smash(problems: list[dict], root: Path | None = None) -> None:
    """Run 13 lane C: exactly one instant integer 2x zoom, in the beat player; nothing else."""
    base = root or ROOT
    shader = base / SMASH_SHADER
    if shader.exists():
        text = shader.read_text(encoding="utf-8")
        if not re.search(r"^const float SMASH = 2\.0;\s*$", text, re.M):
            problems.append({"file": SMASH_SHADER, "line": 0, "msg": "the smash zoom must be the constant 2.0"})
        if re.search(r"uniform\s+float", text):
            problems.append({"file": SMASH_SHADER, "line": 0, "msg": "a float uniform in the smash shader could carry a smooth zoom"})
    for d in CODE_DIRS:
        code_dir = base / d
        if not code_dir.exists():
            continue
        for p in code_dir.rglob("*.gd"):
            r = p.relative_to(base).as_posix()
            if r in SMASH_OWNERS:
                continue
            for i, raw in enumerate(p.read_text(encoding="utf-8", errors="replace").splitlines(), 1):
                if RE_SET_SMASH.search(raw.split("#", 1)[0]):
                    problems.append({"file": r, "line": i, "msg": "only the beat player switches the smash zoom", "code": raw.strip()})
    beats_dir = base / "data" / "beats"
    if beats_dir.exists():
        for p in sorted(beats_dir.glob("*.json")):
            r = p.relative_to(base).as_posix()
            d = json.loads(p.read_text(encoding="utf-8"))
            for key in ("steps", "short"):
                for step in d.get(key, []):
                    if step.get("op") not in BEAT_OPS:
                        problems.append({"file": r, "line": 0, "msg": f"unknown beat step {step.get('op')}"})
                    if "zoom" in step or "factor" in step:
                        problems.append({"file": r, "line": 0, "msg": "a beat step cannot set a zoom: smash is 2x, unsmash is 1x"})


def lint_project(problems: list[dict]) -> None:
    text = (ROOT / "project.godot").read_text(encoding="utf-8")
    values: dict[str, str] = {}
    section = ""
    for line in text.splitlines():
        line = line.strip()
        if line.startswith("[") and line.endswith("]"):
            section = line[1:-1]
            continue
        if "=" in line and not line.startswith(";") and section:
            k, v = line.split("=", 1)
            values[f"{section}/{k.strip()}"] = v.strip()
    for key, want, default in PROJECT_RULES:
        got = values.get(key, default)
        if got != want:
            problems.append({"file": "project.godot", "line": 0, "msg": f"{key} = {got} (want {want})"})


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--json", action="store_true")
    ap.add_argument("--quiet", action="store_true")
    a = ap.parse_args()
    problems: list[dict] = []
    warnings: list[dict] = []
    exempt: list[dict] = []
    lint_scenes(problems, warnings)
    lint_imports(problems)
    lint_code(problems, exempt)
    lint_smash(problems)
    lint_project(problems)
    if a.json:
        print(json.dumps({"problems": problems, "warnings": warnings, "exempt": exempt}, indent=1))
    else:
        for r in problems:
            print(f"FAIL   {r['file']}:{r['line']}  {r.get('node', '')} {r['msg']}".rstrip())
        for r in warnings:
            print(f"WARN   {r['file']}:{r['line']}  {r.get('node', '')} {r['msg']}".rstrip())
        for r in exempt:
            print(f"EXEMPT {r['file']}:{r['line']}  {r['msg']}  (pixel-ok: {r.get('reason', '')})")
        if not a.quiet or problems:
            print(f"scene_lint: {len(problems)} problem(s), {len(warnings)} warning(s), {len(exempt)} exempt")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
