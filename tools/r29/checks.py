"""Run 29 (the lead): the checks the honest review asked for (docs/goal28/HONEST_REVIEW.md section 3). Each one catches a problem GG found
by playing; each was seen red once (tests/r29_lead_checks_test.py).

  python tools/r29/checks.py sprites [--all | <png or glob>...]   pixel-step (FAIL), one painter (warn), gold reserve (FAIL)
  python tools/r29/checks.py spec                                    spec vs built for the bosses in data/bosses/spec_bosses.json (FAIL)
  python tools/r29/checks.py frames <dir> [<dir>...]                 value separation, sticker props, repeat in view, gold (FAIL; needs frames.json)
  python tools/r29/checks.py text                                    text family (FAIL)
  python tools/r29/checks.py lines                                   line tells (WARN only, never a fail)
  python tools/r29/checks.py sequence <critic.json>                  sequence drop: neighbouring scenes 2+ points apart (FAIL)
  python tools/r29/checks.py smoke                                   sprites changed since v3-r28-final + spec + text + lines (the smoke check runs this)
  add --json=<out> to write the results. Exit 1 = a FAIL.

The numbers (the review's):
  pixel-step     r1 (share of same-colour runs 1 px long, rows + columns, opaque pixels) < 0.45, or the median run >= 2  -> FAIL (UI and
                 effects excepted: data/checks/r29_exempt.json "pixel_step")
  one painter    |r1 - 0.58 (the hero's median)| > 0.15 -> WARN
  spec vs built  a boss's body bbox or shot count more than 25 % over its spec -> FAIL (a listed exception with a reason in
                 data/checks/r29_exempt.json "spec" turns it into a WARN that the report must carry)
  gold reserve   #ffc934 / #fff08a pixels in a sprite or a frame outside a parry tell (path or frame stop names "parry" or "gold" or "pod",
                 or listed in r29_exempt.json "gold") -> FAIL
  value sep.     greyscale: the median luma of the hero's own colours (his 28 x 48 box minus the ring's colours) vs the 32 px ring's < 25 -> FAIL
  sticker props  a prop's mean luma or saturation > 1.3x the painting around it (frames.json "sprites" with "kind": "prop") -> FAIL
  repeat in view the same texture region twice in one 640 px view (frames.json "sprites", "kind": "prop" or "building") -> FAIL
  text family    a font file referenced by game/ or rooms/ outside data/ui/text_family.json "fonts", or a gradient on story text -> FAIL
  line tells     the theme word said out loud, {name} in more than one line per speaker, 3+ short fragments, a scene's last line an
                 instruction -> WARN
  sequence drop  the whole-sequence critic's scores (critic.json: {"scenes": [{"name", "score"}...]}) drop >= 2 between neighbours -> FAIL
"""
from __future__ import annotations

import fnmatch
import glob
import json
import re
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
EXEMPT_PATH = ROOT / "data" / "checks" / "r29_exempt.json"
SPEC_PATH = ROOT / "data" / "bosses" / "spec_bosses.json"
FAMILY_PATH = ROOT / "data" / "ui" / "text_family.json"
LINES_PATH = ROOT / "data" / "story" / "lines.json"
HERO_R1 = 0.58
GOLD = [(0xFF, 0xC9, 0x34), (0xFF, 0xF0, 0x8A)]
GOLD_WORDS = ("parry", "gold", "pod", "glint")
SPRITE_DIRS = ("assets/story", "assets/bosses", "assets/enemies", "assets/npc", "assets/hero", "assets/cutscenes")
FONT_EXT = (".ttf", ".otf", ".fnt", ".woff", ".woff2")
BASE_TAG = "v3-r28-final"


class Result:
    def __init__(self) -> None:
        self.rows: list[dict] = []

    def add(self, check: str, level: str, what: str, detail: str) -> None:
        self.rows.append({"check": check, "level": level, "what": what, "detail": detail})

    @property
    def fails(self) -> int:
        return sum(1 for r in self.rows if r["level"] == "FAIL")

    @property
    def warns(self) -> int:
        return sum(1 for r in self.rows if r["level"] == "WARN")


def _exempt() -> dict:
    if EXEMPT_PATH.exists():
        return json.loads(EXEMPT_PATH.read_text(encoding="utf-8"))
    return {}


def _rel(p: Path) -> str:
    try:
        return p.resolve().relative_to(ROOT).as_posix()
    except ValueError:
        return p.as_posix()


def _listed(rel: str, patterns: list[str]) -> bool:
    return any(fnmatch.fnmatch(rel, p) for p in patterns)  # '*' crosses '/' here


# ---------------------------------------------------------------- sprites
def runs(img: Image.Image) -> np.ndarray:
    """Lengths of same-colour runs along rows and columns, opaque pixels only (transparent pixels break a run)."""
    a = np.asarray(img.convert("RGBA"), dtype=np.uint32)
    packed = (a[..., 0] << 24) | (a[..., 1] << 16) | (a[..., 2] << 8) | a[..., 3]
    packed = packed.astype(np.int64)
    packed[a[..., 3] == 0] = -1
    out = []
    for m in (packed, packed.T):
        h = m.shape[0]
        flat = np.concatenate([m, np.full((h, 1), -2, dtype=np.int64)], axis=1).ravel()
        change = np.flatnonzero(np.diff(flat) != 0) + 1
        starts = np.concatenate([[0], change])
        ends = np.concatenate([change, [flat.size]])
        vals = flat[starts]
        keep = vals >= 0
        out.append((ends - starts)[keep])
    return np.concatenate(out) if out else np.zeros(0, dtype=np.int64)


def pixel_step(img: Image.Image) -> tuple[float, float, int]:
    r = runs(img)
    if r.size == 0:
        return 1.0, 1.0, 0
    return float((r == 1).mean()), float(np.median(r)), int(r.size)


def gold_pixels(img: Image.Image) -> int:
    a = np.asarray(img.convert("RGBA"))
    m = a[..., 3] > 0
    n = 0
    for g in GOLD:
        n += int((m & (a[..., 0] == g[0]) & (a[..., 1] == g[1]) & (a[..., 2] == g[2])).sum())
    return n


def check_sprites(paths: list[Path], res: Result) -> None:
    ex = _exempt()
    px_ex = ex.get("pixel_step", [])
    gold_ex = ex.get("gold", [])
    for p in paths:
        rel = _rel(p)
        try:
            img = Image.open(p)
        except Exception as e:  # noqa: BLE001
            res.add("pixel-step", "WARN", rel, f"unreadable: {e}")
            continue
        if img.mode not in ("RGBA", "LA", "P") and "transparency" not in img.info:
            continue  # an opaque picture (a painting or a still) is not a sprite
        r1, med, n = pixel_step(img)
        if n < 40:
            continue
        if not _listed(rel, px_ex):
            if r1 < 0.45 or med >= 2:
                res.add("pixel-step", "FAIL", rel, f"r1 {r1:.2f}, median run {med:g} (native: r1 >= 0.45, median 1)")
            elif abs(r1 - HERO_R1) > 0.15:
                res.add("one-painter", "WARN", rel, f"r1 {r1:.2f} vs the hero's {HERO_R1} (> 0.15 apart)")
        g = gold_pixels(img)
        if g and not any(w in rel.lower() for w in GOLD_WORDS) and not _listed(rel, gold_ex):
            res.add("gold-reserve", "FAIL", rel, f"{g} px of #ffc934/#fff08a outside a parry tell")


def sprite_paths(all_: bool, explicit: list[str]) -> list[Path]:
    if explicit:
        out: list[Path] = []
        for a in explicit:
            hits = glob.glob(a, recursive=True) or glob.glob(str(ROOT / a), recursive=True)
            out += [Path(h) for h in hits if h.lower().endswith(".png")]
        return sorted(set(out))
    if all_:
        out = []
        for d in SPRITE_DIRS:
            out += list((ROOT / d).rglob("*.png"))
        return sorted(p for p in out if "/wip/" not in p.as_posix())
    # changed since the run's base
    try:
        names = subprocess.run(["git", "-C", str(ROOT), "diff", "--name-only", "--diff-filter=AM", BASE_TAG, "--", *SPRITE_DIRS],
                               capture_output=True, text=True, check=True).stdout.split()
        names += subprocess.run(["git", "-C", str(ROOT), "ls-files", "--others", "--exclude-standard", "--", *SPRITE_DIRS],
                                capture_output=True, text=True, check=True).stdout.split()
    except Exception:  # noqa: BLE001
        names = []
    return sorted({ROOT / n for n in names if n.lower().endswith(".png") and (ROOT / n).exists()})


# ---------------------------------------------------------------- spec vs built
def _dig(d: dict, dotted: str) -> float | None:
    cur: object = d
    for k in dotted.split("."):
        if isinstance(cur, dict) and k in cur:
            cur = cur[k]
        else:
            return None
    if isinstance(cur, (int, float)):
        return float(cur)
    if isinstance(cur, list) and len(cur) == 2 and all(isinstance(v, (int, float)) for v in cur):
        return float(cur[0]) * float(cur[1])  # a [w, h] box -> its area
    return None


def _merge(base: dict, over: dict) -> dict:
    out = dict(base)
    for k, v in over.items():
        out[k] = _merge(out[k], v) if isinstance(v, dict) and isinstance(out.get(k), dict) else v
    return out


def check_spec(res: Result, spec_path: Path = SPEC_PATH) -> None:
    if not spec_path.exists():
        res.add("spec", "FAIL", _rel(spec_path), "no spec file")
        return
    spec = json.loads(spec_path.read_text(encoding="utf-8"))
    ex = _exempt().get("spec", {})
    for boss, s in spec.get("bosses", {}).items():
        data_path = ROOT / s["data"]
        if not data_path.exists():
            res.add("spec", "WARN", boss, f"{s['data']} missing")
            continue
        built = json.loads(data_path.read_text(encoding="utf-8"))
        side = s.get("on_side")  # the ON side of a switch: an override block merged over the data (e.g. "r29_spec")
        if side and isinstance(built.get(side), dict):
            built = _merge(built, built[side])
        for item in s["items"]:
            want = float(item["spec"])
            got = None
            if "product" in item:
                vals = [_dig(built, k) for k in item["product"]]
                got = None if any(v is None for v in vals) else float(np.prod(vals))
            elif "len" in item:
                cur = built
                for k in item["len"].split("."):
                    cur = cur.get(k) if isinstance(cur, dict) else None
                got = float(len(cur)) if isinstance(cur, list) else None
            else:
                got = _dig(built, item["key"])
            if got is None:
                v = item.get("built_default")
                if v is None:
                    res.add("spec", "WARN", f"{boss}.{item['name']}", "not in the data")
                    continue
                got = float(v)
            ratio = got / want if want else 0.0
            key = f"{boss}.{item['name']}"
            if ratio > 1.25:
                level = "WARN" if key in ex else "FAIL"
                why = f" (excepted: {ex[key]})" if key in ex else ""
                res.add("spec", level, key, f"built {got:g} vs spec {want:g} = {ratio:.2f}x (> 1.25){why}")


# ---------------------------------------------------------------- frames
def _luma(a: np.ndarray) -> np.ndarray:
    return 0.299 * a[..., 0] + 0.587 * a[..., 1] + 0.114 * a[..., 2]


def value_separation(img: np.ndarray, feet: tuple[int, int]) -> float:
    """The hero's pixels = the colours in his 28 x 48 box that never occur in the 32 px ring around it (the painting's colours repeat;
    his palette doesn't). Contrast = |median luma of those - median luma of the ring| (greyscale)."""
    h, w = img.shape[:2]
    x, y = feet
    bx0, bx1, by0, by1 = max(0, x - 14), min(w, x + 14), max(0, y - 48), min(h, y)
    if bx1 <= bx0 or by1 <= by0:
        return 999.0
    rx0, rx1, ry0, ry1 = max(0, bx0 - 32), min(w, bx1 + 32), max(0, by0 - 32), min(h, by1 + 32)
    packed = (img[..., 0].astype(np.int64) << 16) | (img[..., 1].astype(np.int64) << 8) | img[..., 2].astype(np.int64)
    ring = np.zeros((h, w), dtype=bool)
    ring[ry0:ry1, rx0:rx1] = True
    ring[by0:by1, bx0:bx1] = False
    L = _luma(img.astype(np.float32))
    box = packed[by0:by1, bx0:bx1]
    vals, counts = np.unique(packed[ring], return_counts=True)
    rare = vals[counts <= max(2, int(0.004 * ring.sum()))]  # a colour the painting around him barely uses still counts as his
    common = np.setdiff1d(vals, rare)
    hero = ~np.isin(box, common)
    if hero.sum() < 40:
        return 0.0  # nothing of him stands apart from the painting
    return float(abs(np.median(L[by0:by1, bx0:bx1][hero]) - np.median(L[ring])))


def _sat(a: np.ndarray) -> np.ndarray:
    mx = a.max(axis=-1).astype(np.float32)
    mn = a.min(axis=-1).astype(np.float32)
    return np.where(mx > 0, (mx - mn) / np.maximum(mx, 1), 0.0)


def check_frames(dirs: list[Path], res: Result) -> None:
    gold_ex = _exempt().get("gold", [])
    for d in dirs:
        fj = d / "frames.json"
        if not fj.exists():
            res.add("frames", "WARN", _rel(d), "no frames.json: value separation, props and repeats skipped")
            continue
        index = json.loads(fj.read_text(encoding="utf-8"))
        for fr in index.get("frames", []):
            f = d / fr["file"]
            if not f.exists():
                continue
            img = np.asarray(Image.open(f).convert("RGB"))
            tag = f"{_rel(d)}/{fr['file']}"
            hs = fr.get("hero_screen")
            if hs and fr.get("hero", True):
                c = value_separation(img, (int(hs[0]), int(hs[1])))
                if c < 25:
                    res.add("value-separation", "FAIL", tag, f"hero contrast {c:.1f} < 25 (greyscale, 32 px ring)")
            stop = str(fr.get("stop", "")) + fr["file"]
            if not any(wd in stop.lower() for wd in GOLD_WORDS) and not _listed(tag, gold_ex):
                g = 0
                for gc in GOLD:
                    g += int(((img[..., 0] == gc[0]) & (img[..., 1] == gc[1]) & (img[..., 2] == gc[2])).sum())
                if g >= 6:
                    res.add("gold-reserve", "FAIL", tag, f"{g} px of #ffc934/#fff08a on screen outside a parry tell")
            sprites = fr.get("sprites", [])
            seen: dict[str, list] = {}
            for sp in sprites:
                kind = sp.get("kind", "")
                if kind not in ("prop", "building"):
                    continue
                x0, y0, x1, y1 = [int(v) for v in sp["rect"]]
                x0, y0, x1, y1 = max(0, x0), max(0, y0), min(img.shape[1], x1), min(img.shape[0], y1)
                if x1 - x0 < 4 or y1 - y0 < 4:
                    continue
                key = f"{sp.get('texture', '')}|{sp.get('region', '')}"
                if key in seen and not sp.get("flip_differs", False):
                    res.add("repeat-in-view", "FAIL", tag, f"{sp.get('texture')} twice in one view ({seen[key]} and {[x0, y0]})")
                seen.setdefault(key, [x0, y0])
                if kind == "prop":
                    patch = img[y0:y1, x0:x1].astype(np.float32)
                    mask = np.asarray(sp.get("mask")) if sp.get("mask") is not None else None
                    px = patch.reshape(-1, 3) if mask is None else patch[mask.astype(bool)]
                    pad = 24
                    ax0, ay0, ax1, ay1 = max(0, x0 - pad), max(0, y0 - pad), min(img.shape[1], x1 + pad), min(img.shape[0], y1 + pad)
                    around = img[ay0:ay1, ax0:ax1].astype(np.float32).copy()
                    keep = np.ones(around.shape[:2], dtype=bool)
                    keep[y0 - ay0:y1 - ay0, x0 - ax0:x1 - ax0] = False
                    bg = around[keep]
                    if px.size == 0 or bg.size == 0:
                        continue
                    lp, lb = float(_luma(px).mean()), float(_luma(bg).mean())
                    sp_, sb = float(_sat(px).mean()), float(_sat(bg).mean())
                    if lp > 1.3 * max(lb, 1.0) or sp_ > 1.3 * max(sb, 0.02):
                        res.add("sticker-props", "FAIL", tag, f"{sp.get('name', sp.get('texture'))}: luma {lp:.0f} vs {lb:.0f}, sat {sp_:.2f} vs {sb:.2f} (> 1.3x)")


# ---------------------------------------------------------------- text family
def check_text(res: Result) -> None:
    if not FAMILY_PATH.exists():
        res.add("text-family", "WARN", _rel(FAMILY_PATH), "no approved family yet (lane D writes it)")
        return
    fam = json.loads(FAMILY_PATH.read_text(encoding="utf-8"))
    ok = {f.replace("res://", "") for f in fam.get("fonts", [])}
    ex = set(fam.get("exempt_files", []))
    pat = re.compile(r"res://[^\"'\s)]+\.(?:ttf|otf|fnt|woff2?)", re.I)
    for base in ("game", "rooms"):
        for p in (ROOT / base).rglob("*"):
            if p.suffix not in (".gd", ".tscn", ".tres"):
                continue
            rel = _rel(p)
            if rel in ex:
                continue
            txt = p.read_text(encoding="utf-8", errors="replace")
            for m in pat.findall(txt):
                if m.replace("res://", "") not in ok:
                    res.add("text-family", "FAIL", rel, f"font {m} outside the approved two")
    for rel in fam.get("story_text_files", ["game/story/story_lines.gd"]):
        p = ROOT / rel
        if p.exists():
            txt = p.read_text(encoding="utf-8", errors="replace")
            if re.search(r"Gradient|_opal\(|lerp\(\s*a_col|gradient", txt):
                res.add("text-family", "FAIL", rel, "a gradient on story text (Desire gets one solid colour)")


# ---------------------------------------------------------------- line tells
THEME_WORDS = ("second chance", "ichor gives", "takes something back", "power")
INSTRUCTION = re.compile(r"^(follow|step|spar|go|take|come|run|find|choose|press|get up)\b", re.I)


def check_lines(res: Result) -> None:
    if not LINES_PATH.exists():
        return
    data = json.loads(LINES_PATH.read_text(encoding="utf-8"))
    lines = data.get("lines", {})
    names: dict[str, int] = {}
    for k, r in lines.items():
        t = str(r.get("text", ""))
        who = str(r.get("who", ""))
        low = t.lower()
        for w in THEME_WORDS:
            if w in low:
                res.add("line-tells", "WARN", k, f"the theme said out loud ('{w}')")
        if "{name}" in t:
            names[who] = names.get(who, 0) + 1
        frags = [s.strip() for s in re.split(r"[.!?]+", t) if s.strip()]
        short = [s for s in frags if len(s.split()) <= 3]
        if len(frags) >= 3 and len(short) >= 2:
            res.add("line-tells", "WARN", k, f"{len(frags)} fragments, {len(short)} of 3 words or fewer")
        last = frags[-1] if frags else ""
        if INSTRUCTION.match(last) and who in ("seren", "corvin", "desire"):
            res.add("line-tells", "WARN", k, f"ends on an instruction ('{last}')")
    for who, n in names.items():
        if n > 1:
            res.add("line-tells", "WARN", who, "{name} in %d lines (> 1 per speaker)" % n)


# ---------------------------------------------------------------- sequence drop
def check_sequence(path: Path, res: Result) -> None:
    d = json.loads(path.read_text(encoding="utf-8"))
    sc = d.get("scenes", [])
    for a, b in zip(sc, sc[1:]):
        drop = float(a["score"]) - float(b["score"])
        if drop >= 2:
            res.add("sequence-drop", "FAIL", f"{a['name']} -> {b['name']}", f"{a['score']} -> {b['score']} (a drop of {drop:g})")


# ---------------------------------------------------------------- main
def main(argv: list[str]) -> int:
    if not argv:
        print(__doc__)
        return 2
    cmd, rest = argv[0], argv[1:]
    opts = dict(a[2:].split("=", 1) for a in rest if a.startswith("--") and "=" in a)
    flags = {a for a in rest if a.startswith("--") and "=" not in a}
    pos = [a for a in rest if not a.startswith("--")]
    res = Result()
    if cmd == "sprites":
        check_sprites(sprite_paths("--all" in flags, pos), res)
    elif cmd == "spec":
        check_spec(res)
    elif cmd == "frames":
        check_frames([Path(p) for p in pos], res)
    elif cmd == "text":
        check_text(res)
    elif cmd == "lines":
        check_lines(res)
    elif cmd == "sequence":
        check_sequence(Path(pos[0]), res)
    elif cmd in ("smoke", "all"):
        check_sprites(sprite_paths(cmd == "all", []), res)
        check_spec(res)
        check_text(res)
        check_lines(res)
        if pos:
            check_frames([Path(p) for p in pos], res)
    else:
        print(__doc__)
        return 2
    for r in res.rows:
        print(f"{r['level']:4s} {r['check']:16s} {r['what']}: {r['detail']}")
    print(f"R29 CHECKS {cmd}: {res.fails} FAIL, {res.warns} WARN")
    if "json" in opts:
        Path(opts["json"]).write_text(json.dumps(res.rows, indent=1), encoding="utf-8")
    return 1 if res.fails else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
