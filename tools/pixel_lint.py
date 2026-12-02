#!/usr/bin/env python3
"""pixel_lint: zero-mixel checks for PNG art (kickoff section 8.1).

    python tools/pixel_lint.py [paths...] [--json] [--quiet]

Default scan: assets/approved/ (see tools/lint_rules.json). Exit 0 = clean,
1 = at least one failure, 2 = bad usage. Folder to rule mapping, palette
choice and size budgets are data driven by tools/lint_rules.json.

Checks per PNG:
  scale     GCD of all same-colour run lengths (rows and columns) must be 1
  alpha     alpha is only 0 or 255
  palette   colours inside the master palette or the extended/biome set
  size      per-folder file size, frame cell and frame size budgets
  baseline  (strips with a JSON sidecar) feet row stable within tolerance
  flicker   (strips with a JSON sidecar) no isolated pixel that lives for 1 frame

A sidecar with  "exempt": "pixel-ok: reason"  is reported as EXEMPT, not failed.
"""
from __future__ import annotations

import argparse
import fnmatch  # noqa: F401  (kept for rule extensions)
import json
import math
import sys
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_RULES = ROOT / "tools" / "lint_rules.json"

# ---------------------------------------------------------------------------
# data classes
# ---------------------------------------------------------------------------


@dataclass
class Problem:
    check: str
    message: str


@dataclass
class Result:
    path: Path
    status: str = "ok"  # ok | fail | exempt
    problems: list[Problem] = field(default_factory=list)
    exempt_reason: str = ""
    rule: str = ""

    def add(self, check: str, message: str) -> None:
        self.problems.append(Problem(check, message))
        self.status = "fail"


# ---------------------------------------------------------------------------
# config
# ---------------------------------------------------------------------------


def load_json(path: Path) -> Any:
    with open(path, "r", encoding="utf-8") as fh:
        return json.load(fh)


class Config:
    """Rules + palette, loaded once per run."""

    def __init__(self, rules_path: Path | None = None, palette_path: Path | None = None):
        self.rules_path = Path(rules_path or DEFAULT_RULES)
        self.rules = load_json(self.rules_path)
        pal_rel = self.rules.get("palette", "art/palette.json")
        self.palette_path = Path(palette_path) if palette_path else (ROOT / pal_rel)
        pal = load_json(self.palette_path)
        self.master = {_hex_key(m["hex"]) for m in pal["master"]}
        self.extended = {_hex_key(m["hex"]) for m in pal.get("extended", [])}
        self.biomes = {k: {_hex_key(h) for h in v} for k, v in pal.get("biomes", {}).items()}
        self.folders: dict[str, dict] = self.rules.get("folders", {})
        self.default_rule: dict = self.rules.get("default", {})
        self.anchors = [a.lower() for a in self.rules.get("anchors", ["approved", "wip"])]
        self.tolerance = int(self.rules.get("baseline_tolerance", 1))
        self.skip_words = [w.lower() for w in self.rules.get("baseline_skip_words", ["jump", "fall", "air"])]

    @property
    def default_paths(self) -> list[Path]:
        return [ROOT / p for p in self.rules.get("default_paths", ["assets/approved"])]


def _hex_key(h: str) -> int:
    h = h.lstrip("#")
    return (int(h[0:2], 16) << 16) | (int(h[2:4], 16) << 8) | int(h[4:6], 16)


def _hex_str(k: int) -> str:
    return "#%06x" % k


# ---------------------------------------------------------------------------
# helpers: paths, sidecars
# ---------------------------------------------------------------------------


def rel_parts(path: Path, cfg: Config) -> tuple[str, ...]:
    """Path components below the approved/ or wip/ anchor, else below the last known rule folder."""
    parts = path.resolve().parts
    for i in range(len(parts) - 2, -1, -1):
        if parts[i].lower() in cfg.anchors:
            return tuple(parts[i + 1:])
    for i in range(len(parts) - 2, -1, -1):
        if parts[i].lower() in cfg.folders:
            return tuple(parts[i:])
    return tuple(parts[-1:])


def find_sidecar(path: Path) -> Path | None:
    for cand in (path.with_suffix(".json"), path.with_name(path.name + ".json")):
        if cand.is_file():
            return cand
    return None


def read_sidecar(path: Path) -> tuple[dict | None, str | None]:
    sc = find_sidecar(path)
    if sc is None:
        return None, None
    try:
        data = load_json(sc)
        return (data if isinstance(data, dict) else {}), None
    except (OSError, ValueError) as exc:
        return None, f"sidecar {sc.name} unreadable: {exc}"


def exempt_reason(side: dict | None) -> str | None:
    if not side:
        return None
    ex = side.get("exempt")
    if ex is None or ex is False:
        return None
    text = ex if isinstance(ex, str) else json.dumps(ex)
    return text if "pixel-ok" in text.lower() or ex is True else None


# ---------------------------------------------------------------------------
# core checks
# ---------------------------------------------------------------------------


def load_rgba(path: Path) -> np.ndarray:
    with Image.open(path) as im:
        return np.array(im.convert("RGBA"), dtype=np.uint8)


def pack(rgba: np.ndarray) -> np.ndarray:
    """uint32 per pixel; fully transparent pixels collapse to 0 so their hidden RGB is ignored."""
    a = rgba[..., 3]
    p = (
        (rgba[..., 0].astype(np.uint32) << 24)
        | (rgba[..., 1].astype(np.uint32) << 16)
        | (rgba[..., 2].astype(np.uint32) << 8)
        | a.astype(np.uint32)
    )
    p[a == 0] = 0
    return p


def _run_lengths(p: np.ndarray, skip_transparent_border: bool) -> np.ndarray:
    """All horizontal same-value run lengths of a 2D array (vectorised)."""
    h, w = p.shape
    if w < 1:
        return np.empty(0, dtype=np.int64)
    chg = np.ones((h, w + 1), dtype=bool)
    if w > 1:
        chg[:, 1:w] = p[:, 1:] != p[:, :-1]
    flat = np.flatnonzero(chg.ravel())
    row = flat // (w + 1)
    col = flat % (w + 1)
    same_row = row[1:] == row[:-1]
    start_col = col[:-1][same_row]
    end_col = col[1:][same_row]
    r = row[:-1][same_row]
    lengths = end_col - start_col
    if skip_transparent_border:
        transparent = p[r, start_col] == 0
        border = (start_col == 0) | (end_col == w)
        lengths = lengths[~(transparent & border)]
    return lengths.astype(np.int64)


def pixel_scale(rgba: np.ndarray) -> int:
    """GCD of all same-colour run lengths in rows and columns. >1 means the image was upscaled.
    Single-colour images return 1. Transparent runs touching the image border are ignored."""
    p = pack(rgba)
    if p.min() == p.max():
        return 1
    lens = np.concatenate([_run_lengths(p, True), _run_lengths(np.ascontiguousarray(p.T), True)])
    if lens.size == 0:
        return 1
    return int(np.gcd.reduce(np.unique(lens)))


def check_scale(rgba: np.ndarray, res: Result) -> None:
    g = pixel_scale(rgba)
    if g > 1:
        res.add("scale", f"pixel scale {g}: all same-colour runs are multiples of {g} (image was upscaled x{g}; native size would be {rgba.shape[1] // g}x{rgba.shape[0] // g})")


def check_alpha(rgba: np.ndarray, res: Result) -> None:
    a = rgba[..., 3]
    soft = (a != 0) & (a != 255)
    n = int(soft.sum())
    if n:
        vals = sorted({int(v) for v in np.unique(a[soft])})
        res.add("alpha", f"{n} soft-alpha pixels (alpha must be 0 or 255), values {vals[:6]}{'...' if len(vals) > 6 else ''}")


def allowed_set(cfg: Config, mode: str, biome: str | None) -> set[int] | None:
    if mode == "any":
        return None
    if mode == "master":
        return cfg.master
    if mode == "extended":
        if biome and biome in cfg.biomes:
            return cfg.biomes[biome] | cfg.master
        return cfg.extended | cfg.master
    return None


def check_palette(rgba: np.ndarray, allowed: set[int], label: str, res: Result) -> None:
    opaque = rgba[..., 3] >= 128
    px = rgba[opaque][:, :3].astype(np.uint32)
    if px.size == 0:
        return
    keys = (px[:, 0] << 16) | (px[:, 1] << 8) | px[:, 2]
    uniq, counts = np.unique(keys, return_counts=True)
    bad = [(int(c), int(k)) for k, c in zip(uniq, counts) if int(k) not in allowed]
    if bad:
        bad.sort(reverse=True)
        ex = ", ".join(f"{_hex_str(k)}x{c}" for c, k in bad[:4])
        res.add("palette", f"{len(bad)} off-palette colour(s) for {label} (of {len(uniq)} used): {ex}{'...' if len(bad) > 4 else ''}")


def frames_from_sidecar(side: dict, w: int, h: int) -> list[tuple[int, int, int, int]] | None:
    """Frame rects (x, y, w, h) from an Aseprite-style or simple sidecar, or None."""
    fr = side.get("frames")
    rects: list[tuple[int, int, int, int]] = []

    def rect_of(item: Any) -> tuple[int, int, int, int] | None:
        if isinstance(item, dict):
            if "frame" in item and isinstance(item["frame"], dict):
                item = item["frame"]
            if all(k in item for k in ("x", "y", "w", "h")):
                return int(item["x"]), int(item["y"]), int(item["w"]), int(item["h"])
        if isinstance(item, (list, tuple)) and len(item) == 4:
            return tuple(int(v) for v in item)  # type: ignore[return-value]
        return None

    if isinstance(fr, list):
        for it in fr:
            r = rect_of(it)
            if r is None:
                return None
            rects.append(r)
        return rects or None
    if isinstance(fr, dict):
        for it in fr.values():
            r = rect_of(it)
            if r is None:
                return None
            rects.append(r)
        return rects or None
    size = side.get("frame_size") or side.get("cell")
    if isinstance(size, (list, tuple)) and len(size) == 2 and size[0] > 0 and size[1] > 0:
        fw, fh = int(size[0]), int(size[1])
        count = int(fr) if isinstance(fr, int) else (w // fw) * (h // fh)
        per_row = max(1, w // fw)
        for i in range(count):
            rects.append(((i % per_row) * fw, (i // per_row) * fh, fw, fh))
        return rects or None
    return None


def animations_of(side: dict, n_frames: int, stem: str) -> dict[str, list[int]]:
    anims: dict[str, list[int]] = {}
    spec = side.get("animations")
    if isinstance(spec, dict):
        for name, v in spec.items():
            if isinstance(v, dict) and "from" in v and "to" in v:
                anims[name] = list(range(int(v["from"]), int(v["to"]) + 1))
            elif isinstance(v, dict) and isinstance(v.get("frames"), list):
                anims[name] = [int(i) for i in v["frames"]]
            elif isinstance(v, list):
                anims[name] = [int(i) for i in v]
    tags = (side.get("meta") or {}).get("frameTags") if isinstance(side.get("meta"), dict) else None
    if isinstance(tags, list):
        for t in tags:
            if isinstance(t, dict) and "name" in t:
                anims[str(t["name"])] = list(range(int(t["from"]), int(t["to"]) + 1))
    if not anims:
        anims[str(side.get("name") or stem)] = list(range(n_frames))
    return {k: [i for i in v if 0 <= i < n_frames] for k, v in anims.items()}


def check_size(rgba: np.ndarray, rule: dict, rects: list[tuple[int, int, int, int]] | None, res: Result) -> None:
    h, w = rgba.shape[:2]
    ms = rule.get("max_size")
    if ms and (w > ms[0] or h > ms[1]):
        res.add("size", f"{w}x{h} exceeds the folder budget {ms[0]}x{ms[1]}")
    cell = rule.get("cell")
    if cell:
        cw, ch = cell
        if rects:
            bad = [r for r in rects if r[2] > cw or r[3] > ch]
            if bad:
                res.add("size", f"{len(bad)} frame(s) larger than the {cw}x{ch} cell (first: {bad[0][2]}x{bad[0][3]})")
        elif w % cw or h % ch:
            res.add("size", f"{w}x{h} is not a multiple of the {cw}x{ch} frame cell")
    mf = rule.get("max_frame")
    if mf:
        if rects:
            bad = [r for r in rects if r[2] > mf[0] or r[3] > mf[1]]
            if bad:
                res.add("size", f"{len(bad)} frame(s) larger than {mf[0]}x{mf[1]} (first: {bad[0][2]}x{bad[0][3]})")
        elif h > mf[1]:
            res.add("size", f"height {h} exceeds the frame budget {mf[1]} (no sidecar frame list)")


def _crop(rgba: np.ndarray, r: tuple[int, int, int, int]) -> np.ndarray:
    x, y, w, h = r
    return rgba[max(0, y):y + h, max(0, x):x + w]


def _isolated(op: np.ndarray) -> np.ndarray:
    pad = np.pad(op, 1)
    h, w = op.shape
    n = np.zeros(op.shape, dtype=np.int32)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            if dy or dx:
                n += pad[1 + dy:1 + dy + h, 1 + dx:1 + dx + w]
    return op & (n == 0)


def check_animation(rgba: np.ndarray, side: dict, stem: str, cfg: Config, res: Result) -> None:
    h, w = rgba.shape[:2]
    rects = frames_from_sidecar(side, w, h)
    if not rects:
        return
    anims = animations_of(side, len(rects), stem)
    crops = [_crop(rgba, r) for r in rects]
    for name, idxs in anims.items():
        if len(idxs) < 2:
            continue
        # feet baseline
        if not any(word in name.lower() for word in cfg.skip_words):
            base: dict[int, int] = {}
            for i in idxs:
                rows = np.flatnonzero((crops[i][..., 3] > 0).any(axis=1))
                if rows.size:
                    base[i] = int(rows.max())
            if len(base) >= 2:
                med = float(np.median(list(base.values())))
                bad = {i: b for i, b in base.items() if abs(b - med) > cfg.tolerance}
                if bad:
                    show = ", ".join(f"f{i}={b}" for i, b in list(bad.items())[:4])
                    res.add("baseline", f"animation '{name}': feet baseline moves more than {cfg.tolerance}px from the median row {med:g} ({show})")
        # flicker: an isolated pixel that is not present at the same position in an adjacent frame
        flick: list[str] = []
        for k, i in enumerate(idxs):
            op = crops[i][..., 3] > 0
            iso = _isolated(op)
            if not iso.any():
                continue
            neigh = [idxs[j] for j in (k - 1, k + 1) if 0 <= j < len(idxs)]
            ys, xs = np.nonzero(iso)
            for y, x in zip(ys.tolist(), xs.tolist()):
                persists = False
                for j in neigh:
                    c = crops[j]
                    if y < c.shape[0] and x < c.shape[1] and c[y, x, 3] > 0:
                        persists = True
                        break
                if not persists:
                    flick.append(f"f{i}@({x},{y})")
        if flick:
            res.add("flicker", f"animation '{name}': {len(flick)} isolated pixel(s) live for a single frame ({', '.join(flick[:4])}{'...' if len(flick) > 4 else ''})")


# ---------------------------------------------------------------------------
# driver
# ---------------------------------------------------------------------------


def rule_for(parts: tuple[str, ...], cfg: Config) -> tuple[str, dict]:
    if len(parts) >= 2 and parts[0].lower() in cfg.folders:
        return parts[0].lower(), cfg.folders[parts[0].lower()]
    return "default", cfg.default_rule


def biome_for(parts: tuple[str, ...], side: dict | None, cfg: Config) -> str | None:
    if side and isinstance(side.get("biome"), str):
        return side["biome"]
    for seg in parts[1:-1]:
        if seg.lower() in cfg.biomes:
            return seg.lower()
    return None


def lint_file(path: Path, cfg: Config) -> Result:
    res = Result(path)
    parts = rel_parts(path, cfg)
    side, side_err = read_sidecar(path)
    reason = exempt_reason(side)
    if reason is not None:
        res.status = "exempt"
        res.exempt_reason = reason
        return res
    rule_name, rule = rule_for(parts, cfg)
    res.rule = rule_name
    if side_err:
        res.add("sidecar", side_err)
    try:
        rgba = load_rgba(path)
    except Exception as exc:  # noqa: BLE001
        res.add("read", f"cannot read image: {exc}")
        return res
    check_scale(rgba, res)
    check_alpha(rgba, res)
    mode = rule.get("palette", "any")
    biome = biome_for(parts, side, cfg) if mode == "extended" else None
    allowed = allowed_set(cfg, mode, biome)
    if allowed is not None:
        label = f"{mode} palette" + (f" (biome {biome})" if biome else "")
        check_palette(rgba, allowed, label, res)
    rects = frames_from_sidecar(side, rgba.shape[1], rgba.shape[0]) if side else None
    check_size(rgba, rule, rects, res)
    if rule.get("anim") and side:
        check_animation(rgba, side, path.stem, cfg, res)
    return res


def collect(paths: list[Path]) -> list[Path]:
    files: list[Path] = []
    for p in paths:
        if p.is_dir():
            files.extend(sorted(x for x in p.rglob("*.png") if x.is_file()))
        elif p.is_file() and p.suffix.lower() == ".png":
            files.append(p)
    return files


def lint_paths(paths: list[Path] | None = None, cfg: Config | None = None) -> list[Result]:
    cfg = cfg or Config()
    targets = paths if paths else cfg.default_paths
    return [lint_file(f, cfg) for f in collect([Path(t) for t in targets])]


def _display(path: Path) -> str:
    try:
        return path.resolve().relative_to(ROOT).as_posix()
    except ValueError:
        return path.as_posix()


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description="Zero-mixel pixel art lint (kickoff 8.1).")
    ap.add_argument("paths", nargs="*", help="files or folders (default: assets/approved)")
    ap.add_argument("--json", action="store_true", help="print a JSON report")
    ap.add_argument("--quiet", action="store_true", help="only print failures")
    ap.add_argument("--rules", type=Path, default=None, help="rules json (default tools/lint_rules.json)")
    ap.add_argument("--palette", type=Path, default=None, help="palette json (default art/palette.json)")
    args = ap.parse_args(argv)

    try:
        cfg = Config(args.rules, args.palette)
    except (OSError, ValueError, KeyError) as exc:
        print(f"pixel_lint: cannot load rules/palette: {exc}", file=sys.stderr)
        return 2
    for p in args.paths:
        if not Path(p).exists():
            print(f"pixel_lint: path not found: {p}", file=sys.stderr)
            return 2
    results = lint_paths([Path(p) for p in args.paths] or None, cfg)
    fails = [r for r in results if r.status == "fail"]
    exempt = [r for r in results if r.status == "exempt"]

    if args.json:
        out = {
            "files": len(results),
            "failed": len(fails),
            "exempt": len(exempt),
            "passed": len(results) - len(fails) - len(exempt),
            "results": [
                {
                    "path": _display(r.path),
                    "status": r.status,
                    "rule": r.rule,
                    "exempt_reason": r.exempt_reason,
                    "problems": [{"check": p.check, "message": p.message} for p in r.problems],
                }
                for r in results
            ],
        }
        print(json.dumps(out, indent=1))
        return 1 if fails else 0

    for r in results:
        if r.status == "fail":
            for p in r.problems:
                print(f"FAIL {_display(r.path)} [{p.check}] {p.message}")
        elif r.status == "exempt" and not args.quiet:
            print(f"EXEMPT {_display(r.path)} ({r.exempt_reason})")
    if not args.quiet:
        ok = len(results) - len(fails) - len(exempt)
        print(f"pixel_lint: {len(results)} files, {ok} ok, {len(fails)} failed, {len(exempt)} exempt")
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
