"""Run 50 R: the spacing meter. Judges a rig clip AS PLAYED (the game's own R46Look._a_frame: each segment of the clip is stretched to the
move table's ticks), at BOTH tempos (first meeting and learned), from the specs' own part poses (the part transforms the bake used), not from
the pixels' colours.

  python tools/r50r/spacing.py pounce rake1 walk            (Run 49 clips: assets/bosses/rimefang_r49, poses from tools/r49r/tracks49.SPECS)
  python tools/r50r/spacing.py --r49all                     every Run 49 clip (the "before" table)
  python tools/r50r/spacing.py --r50 gallop flight coil     Run 50 clips: assets/bosses/rimefang_r50, poses from tools/r50r/tracks50.SPECS
  python tools/r50r/spacing.py --r50all                     every Run 50 clip that has a spec
  options: --tempo name=tell,strike,recover (adds a tempo, e.g. T's --tempo t45=45,16,28), --move=3 (px: a jump at least this big makes the
           hold before it "moving"), --detail (the as-played sequence per tempo), --json=<file>

Per clip and tempo it reports:
  hold   the longest hold (ticks, as played) of a drawing that is followed by a jump of >= --move px: a hold in a MOVING segment. Drawings named
         in the clip json "keys" (contact / apex / hit / land / coil...) are key poses: their hold is reported apart as `key` (bar 3-5); the
         coil (any key whose name starts with "coil") is exempt by name.
  jump   the largest move of ANY part between two drawings shown one after the other (px, the farthest pixel of that part; whole-drawing feet-line
         lifts included). Pairs that touch a smear drawing (json "smears", or a 1-tick drawing at a rig crossing) are left out and shown as `smear`.
         A drawing the tempo skips is skipped here too: the jump is measured between the drawings the player actually sees.
  shared neighbouring drawings that share a hold: runs of >= 3 shown drawings with the same as-played hold (uniform timing; loops are exempt).
  cross  the crossings between rigs (a cut by parts): index:played-hold; "ok" when a 1-tick drawing sits at the cut (the smear).
  ones   the largest part jump between two drawings that each play ONE tick (motion on ones, 60 drawings a second: continuous, never a hold-and-pop);
         its bar is 9 px (a planted paw at 6.5 px/tick MUST move 6.5 px a tick in the drawing to stand still on the floor).
  PASS = hold <= 2, key <= 5 (coil exempt), jump <= 6, ones <= 9, every crossing on a 1-tick drawing (the bar in docs/goal50/LANE_RULES.md).
Clips with no spec (roll, roll_land: tools/r49r/make_ball.py) fall back to the silhouettes: jump = the Hausdorff distance between the two drawings'
outlines (a lower bound on a part's jump), marked `img`.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tools/r49r"))
sys.path.insert(0, str(HERE))
import bake  # noqa: E402
import clip49  # noqa: E402

R49 = ROOT / "assets/bosses/rimefang_r49"
R50 = ROOT / "assets/bosses/rimefang_r50"
MOVE_PX = 3.0
BAR_HOLD, BAR_KEY, BAR_JUMP, BAR_ONES = 2, 5, 6.0, 9.0

if not getattr(bake.Rig, "_r50_dir", False):  # every Rig remembers its folder (the part layers are re-read for the pixel sets)
    _orig_init = bake.Rig.__init__

    def _init(self: bake.Rig, rig_dir: Path = bake.RIG_DIR) -> None:
        _orig_init(self, rig_dir)
        self.dir = rig_dir

    bake.Rig.__init__ = _init  # type: ignore[method-assign]
    bake.Rig._r50_dir = True  # type: ignore[attr-defined]

_PTS: dict[str, list[np.ndarray]] = {}


def _part_points(rig: bake.Rig) -> list[np.ndarray]:
    """Every opaque pixel centre of every part's own layer (rest pose), as 3 x N homogeneous points."""
    key = str(getattr(rig, "dir", ""))  # by folder: ids are reused once a build's rigs are freed
    if key in _PTS:
        return _PTS[key]
    out = []
    rd = getattr(rig, "dir", None)
    for p in rig.parts:
        a = np.array(Image.open(Path(rd) / f"{p['name']}.png").convert("RGBA"))
        ys, xs = np.where(a[..., 3] > 0)
        out.append(np.stack([xs + 0.5, ys + 0.5, np.ones(len(xs))], axis=0))
    _PTS[key] = out
    return out


def spec_of(name: str, r50: bool) -> dict | None:
    if r50:
        try:
            import tracks50  # noqa: E402
        except ImportError:
            return None
        if name not in tracks50.SPECS:
            return None
        fn = tracks50.SPECS[name][0]
        return fn() if callable(fn) else getattr(tracks50, fn)()
    import tracks49  # noqa: E402
    if name not in tracks49.SPECS:
        return None
    return getattr(tracks49, tracks49.SPECS[name][0])()


def poses_of(spec: dict, r50: bool) -> tuple[list[dict], list[bake.Rig], list[int], list[str]]:
    """(part poses, rig per drawing, feet-line shift per drawing, rig name per drawing) exactly as the bake made them (clip49.build)."""
    if r50:
        import clip50  # noqa: E402
        frames, info, poses = clip50.build(spec)
        names = clip50.rig_names(spec, len(poses))
    else:
        frames, info, poses = clip49.build(spec, None)
        names = [spec.get("rig_of", {}).get(i, "stand") for i in range(len(poses))]
    return poses, info["rigs"], info["shifts"], names


def world_points(rig: bake.Rig, pose: dict, shift: int) -> list[np.ndarray]:
    ox, oy = getattr(rig, "offset", (0, 0))
    W = rig.worlds(pose)
    out = []
    for pi, pts in enumerate(_part_points(rig)):
        q = W[pi] @ pts
        out.append(np.stack([q[0] + ox, q[1] + oy + shift], axis=0))
    return out


def part_jump(a: list[np.ndarray], b: list[np.ndarray], rig: bake.Rig) -> tuple[float, str]:
    best, who = 0.0, ""
    for pi, (pa, pb) in enumerate(zip(a, b)):
        if pa.shape[1] == 0:
            continue
        d = float(np.sqrt(((pa - pb) ** 2).sum(0)).max())
        if d > best:
            best, who = d, rig.parts[pi]["name"]
    return best, who


def img_jump(fa: np.ndarray, fb: np.ndarray) -> float:
    from scipy import ndimage
    ma, mb = fa[..., 3] > 0, fb[..., 3] > 0
    if not ma.any() or not mb.any():
        return 0.0
    ea = ma & ~ndimage.binary_erosion(ma)
    eb = mb & ~ndimage.binary_erosion(mb)
    da = ndimage.distance_transform_edt(~eb)
    db = ndimage.distance_transform_edt(~ea)
    return float(max(da[ea].max(), db[eb].max()))


# ---------------------------------------------------------------------------------------------------------------- as played
def seg_bounds(d: dict) -> dict[str, tuple[int, int]]:
    n = int(d["frames"])
    ev = d.get("events", {})
    te = int(ev.get("tell_end", 0))
    so = int(ev.get("strike_off", te))
    re = int(ev.get("recover_end", n - 1))
    out = {"tell": (0, max(0, te - 1)), "strike": (te, max(te, so - 1)), "recover": (so, max(so, re))}
    return {k: (min(max(lo, 0), n - 1), min(max(hi, min(max(lo, 0), n - 1)), n - 1)) for k, (lo, hi) in out.items()}


def a_frame(holds: list[int], lo: int, hi: int, k: float, eps: float = 0.0) -> int:
    """R46Look._a_frame (game/bosses/snow/r46/r46_look.gd); eps = its Run 50 float guard (clips read from rimefang_r50 only)."""
    total = float(sum(holds[lo:hi + 1]))
    want, acc = k * total + eps, 0.0
    for i in range(lo, hi + 1):
        acc += float(holds[i])
        if want < acc:
            return i
    return hi


def played(d: dict, tempo: list[int] | None, eps: float = 0.0) -> list[int]:
    """The drawing on screen for every game tick of the clip at that tempo."""
    holds = [int(h) for h in d["holds"]]
    if d.get("kind", "motion") in ("idle", "loop") or tempo is None:
        out = []
        for i, h in enumerate(holds):
            out += [i] * h
        return out
    sb = seg_bounds(d)
    out = []
    for seg, T in zip(("tell", "strike", "recover"), tempo):
        lo, hi = sb[seg]
        for t in range(int(T)):
            out.append(a_frame(holds, lo, hi, t / float(T), eps))
    return out


def runs(seq: list[int]) -> list[tuple[int, int]]:
    out: list[tuple[int, int]] = []
    for f in seq:
        if out and out[-1][0] == f:
            out[-1] = (f, out[-1][1] + 1)
        else:
            out.append((f, 1))
    return out


# ---------------------------------------------------------------------------------------------------------------- the meter
def key_of(d: dict) -> dict[int, str]:
    out: dict[int, str] = {}
    for name, ix in (d.get("keys") or {}).items():
        for i in (ix if isinstance(ix, list) else [ix]):
            out[int(i)] = str(name)
    return out


def measure(name: str, r50: bool = False, extra_tempos: dict | None = None, move: float = MOVE_PX, detail: bool = False) -> list[dict]:
    base = R50 if r50 else R49
    d = json.loads((base / f"{name}.json").read_text(encoding="utf-8"))
    spec = spec_of(name, r50)
    n = int(d["frames"])
    keys = key_of(d)
    smears = set(int(i) for i in d.get("smears", []))
    if spec is not None:
        smears |= set(int(i) for i in spec.get("arc", {}).keys()) | set(int(i) for i in spec.get("smear", {}).keys())
        poses, rigs, shifts, rnames = poses_of(spec, r50)
        wp = [world_points(rigs[i], poses[i], shifts[i]) for i in range(n)]
        src = "parts"
    else:
        a = np.array(Image.open(base / f"{name}.png").convert("RGBA"))
        cw = int(d["cell"][0])
        frs = [a[:, i * cw:(i + 1) * cw] for i in range(n)]
        rnames = ["?"] * n
        src = "img"
    cache: dict[tuple[int, int], tuple[float, str]] = {}

    def jump(i: int, j: int) -> tuple[float, str]:
        if (i, j) not in cache:
            if src == "img":
                cache[(i, j)] = (img_jump(frs[i], frs[j]), "silhouette")
            elif rnames[i] != rnames[j]:
                cache[(i, j)] = (-1.0, "crossing")
            else:
                cache[(i, j)] = part_jump(wp[i], wp[j], rigs[i])
        return cache[(i, j)]

    tempos: dict[str, list[int] | None] = {}
    tp = d.get("tempo") or {}
    loop = d.get("kind", "motion") in ("idle", "loop") or bool(d.get("loop", False))
    if loop or not tp:
        tempos["own"] = None
    else:
        tempos["first"] = [int(x) for x in tp.get("first", [])] or None
        tempos["learned"] = [int(x) for x in tp.get("learned", tp.get("first", []))] or None
    for k, v in (extra_tempos or {}).items():
        tempos[k] = v
    rows = []
    for tname, tempo in tempos.items():
        seq = played(d, tempo, 0.000001 if r50 else 0.0)
        rr = runs(seq)
        if loop and len(rr) > 1 and rr[0][0] != rr[-1][0]:
            rr_cyc = rr + [rr[0]]  # the loop wraps: the last drawing jumps to the first
        else:
            rr_cyc = rr
        hold_mov, hold_at, key_max, key_at = 0, -1, 0, -1
        jmax, jat, jpart, jsm, jones = 0.0, "", "", 0.0, 0.0
        crosses: list[str] = []
        cross_ok = True
        over2 = 0
        for k in range(len(rr_cyc) - 1):
            (i, h), (j, h2) = rr_cyc[k], rr_cyc[k + 1]
            dj, who = jump(i, j)
            if dj < 0:  # a crossing between rigs
                ok = min(h, h2) == 1
                cross_ok &= ok
                crosses.append(f"{i}>{j}:{h}/{h2}{'' if ok else '!'}")
                continue
            sm = (i in smears or j in smears)
            if sm:
                jsm = max(jsm, dj)
            elif h == 1 and h2 == 1:  # two drawings of one tick each: motion on ones (60 a second), read as continuous; its own bar
                jones = max(jones, dj)
            elif dj > jmax:
                jmax, jat, jpart = dj, f"{i}>{j}", who
            if dj >= move:
                if i in keys:
                    if not keys[i].startswith("coil") and h > key_max:
                        key_max, key_at = h, i
                elif h > hold_mov:
                    hold_mov, hold_at = h, i
                if i not in keys and h > BAR_HOLD:
                    over2 += 1
        shared = 0
        if not loop:
            k = 0
            while k < len(rr) - 2:
                if rr[k][1] == rr[k + 1][1] == rr[k + 2][1]:
                    shared += 1
                    k += 3
                else:
                    k += 1
        ok = hold_mov <= BAR_HOLD and key_max <= BAR_KEY and jmax <= BAR_JUMP and jones <= BAR_ONES and cross_ok
        row = {"clip": name, "tempo": tname, "ticks": len(seq), "drawings": n, "shown": len(set(seq)), "hold": hold_mov, "hold_at": hold_at,
               "holds_over_2": over2, "key": key_max, "key_at": key_at, "jump": round(jmax, 1), "jump_at": jat, "jump_part": jpart, "smear_jump": round(jsm, 1), "ones_jump": round(jones, 1),
               "shared": shared, "crossings": crosses, "src": src, "pass": ok}
        if detail:
            row["runs"] = rr
        rows.append(row)
    return rows


def fmt(rows: list[dict]) -> list[str]:
    out = ["| clip | tempo | ticks | drawings shown/all | hold (moving) @ | holds>2 moving | key @ | jump px @ part | ones jump | smear jump | shared | crossings | result |",
           "|---|---|---|---|---|---|---|---|---|---|---|---|---|"]
    for r in rows:
        out.append(f"| {r['clip']} | {r['tempo']} | {r['ticks']} | {r['shown']}/{r['drawings']} | {r['hold']} @{r['hold_at']} | {r['holds_over_2']} | {r['key']} @{r['key_at']} | "
                   f"{r['jump']} @{r['jump_at']} {r['jump_part']}{' (img)' if r['src'] == 'img' else ''} | {r['ones_jump']} | {r['smear_jump']} | {r['shared']} | {' '.join(r['crossings']) or '-'} | "
                   f"{'**PASS**' if r['pass'] else 'FAIL'} |")
    return out


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("clips", nargs="*")
    ap.add_argument("--r50", action="store_true")
    ap.add_argument("--r49all", action="store_true")
    ap.add_argument("--r50all", action="store_true")
    ap.add_argument("--tempo", action="append", default=[])
    ap.add_argument("--move", type=float, default=MOVE_PX)
    ap.add_argument("--detail", action="store_true")
    ap.add_argument("--stage", action="store_true")
    ap.add_argument("--json", default="")
    a = ap.parse_args()
    r50 = a.r50 or a.r50all
    if a.stage:  # clips the lead has not looked at yet (tools/r50r/staged)
        global R50
        R50 = HERE / "staged"
    names = list(a.clips)
    if a.r49all:
        names = sorted(p.stem for p in R49.glob("*.json") if not p.stem.endswith(("_red", "_gold")))
    if a.r50all:
        import tracks50  # noqa: E402
        names = [k for k in tracks50.SPECS if (R50 / f"{k}.json").exists()]
    extra = {}
    for t in a.tempo:
        k, v = t.split("=")
        extra[k] = [int(x) for x in v.split(",")]
    rows: list[dict] = []
    for nm in names:
        rows += measure(nm, r50, extra, a.move, a.detail)
    for line in fmt(rows):
        print(line)
    if a.detail:
        for r in rows:
            print(r["clip"], r["tempo"], " ".join(f"{i}x{h}" for i, h in r["runs"]))
    fails = [f"{r['clip']}/{r['tempo']}" for r in rows if not r["pass"]]
    print(f"SPACING {len(rows) - len(fails)}/{len(rows)} PASS" + (f"; FAIL: {', '.join(fails)}" if fails else ""))
    if a.json:
        Path(a.json).write_text(json.dumps(rows, indent=1, default=str), encoding="utf-8")
    return 0 if not fails else 1


if __name__ == "__main__":
    sys.exit(main())
