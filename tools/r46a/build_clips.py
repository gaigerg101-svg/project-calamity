"""Run 46 lane A: build the shipped Rimefang clips from the picked takes (one spec per clip, F's move table ticks), then the meter at both
tempos, a 3x sheet and a 1x strip per clip.

  python tools/r46a/build_clips.py walk idle slam roar ...      (no args: every spec)
  python tools/r46a/build_clips.py --meter walk idle            (also run tools/r46/fluid_meter.py at both tempos, in parallel)

A spec: take (assets/bosses/rimefang_r46/src/takes/<take>), cell height (176 / 240), kind, segments = [(frame list, first ticks,
learned ticks), ...] in the order tell, strike, recover (one segment for a loop), extras (hold / hits / recock ranges by source frame).
The cleanup is tools/r46a/clean.py; detached debris the model drew (impact flecks, ice chips) is dropped (components < 40 px); consecutive
near-identical source frames (< 2 % different) are merged before the ticks are spread, so no drawing is held past the meter's bar.
"""
from __future__ import annotations

import json
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import clean as C  # noqa: E402
import make_clip as M  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
TAKES = ROOT / "assets/bosses/rimefang_r46/src/takes"
PROOF = ROOT / "proofs/r46/a/clips"
R = lambda a, b: list(range(a, b + 1))  # noqa: E731  inclusive range

SPECS: dict[str, dict] = {
    # the prowl: 24 drawings, one gait cycle, 4 ticks each (96 ticks), loops on the stance (the pinned last frame is dropped)
    # the stalk: w3 (lead 23 Nov: "a hunter, low and slow"): the body and head low, long reaching steps, 24 drawings over 104 ticks
    # (was w2, a normal-height prowl over 96)
    "walk": {"take": "walk_w3", "h": 176, "kind": "loop", "segments": [(R(0, 23), 104, 104)]},
    # reserve (lead 23 Nov: "the stalk should look like a hunter, low and slow"): two low stalk takes, built dry and judged before replacing walk
    "walk_w3": {"take": "walk_w3", "h": 176, "kind": "loop", "segments": [(R(0, 23), 104, 104)]},
    "walk_w4": {"take": "walk_w4", "h": 176, "kind": "loop", "segments": [(R(0, 23), 104, 104)]},
    "throw_h3": {"take": "throw_h3", "h": 176, "kind": "motion", "segments": [(R(1, 6), 6, 6), (R(7, 16), 10, 10), (R(17, 20), 10, 10)]},
    # the breath: 16 drawings, 6 ticks each (a 96-tick breath; idle bar: hold <= 8)
    "idle": {"take": "idle_i2", "h": 176, "kind": "idle", "segments": [(R(0, 15), 96, 96)]},
    # the pounce (c1): crouch tell 32|18, flight 16, land + recover 28
    "pounce": {"take": "pounce_c1", "h": 176, "kind": "motion", "segments": [(R(1, 12), 32, 18), (R(13, 18), 16, 16), (R(19, 28), 28, 28)]},
    # rear + slam (s1): rear tell 40|24, slam 6, recover 30
    "slam": {"take": "slam_s1x", "h": 240, "kind": "motion", "segments": [(R(1, 19), 40, 24), (R(20, 21), 6, 6), (R(22, 30), 30, 30)]},
    # roar (o2): rise 36|20, the held roar 24 (F loops "hold"), down 14
    # one claw swing (k2): cock tell 30|16 (recock = its last 40 %), swing 10, recover 26; the model's pale slash arc is stripped (desmear)
    # rake1 = k2 with the smeared swing drawing (f10) replaced by 3 in-betweens drawn without effects (rake1_ib, f9 -> f11)
    # (lead 23 Nov: the in-betweens' crescent and whip line cut; the near-same recovery replaced by rake1_rec1: the paw plants, the tail
    #  swings over and settles). Swing = cocked paw -> lunged paw as a SNAP (the claw smear is its own pixelfx layer on these ticks).
    "rake1": {"take": "rake1_k2y", "h": 176, "kind": "motion", "segments": [(R(1, 9), 30, 16), (R(10, 11), 10, 10), (R(12, 23), 26, 26)],
              "recock": (6, 9), "fast": [10]},
    # stagger (t2): the chest drops to the floor (the back level for the ride): buckle 20|14, the dazed sway F loops ("hold"), rise 14
    # stagger (t2 alone: one source, no spliced in-betweens, which popped at their joins): the buckle is a SNAP (f7-f10 one tick each),
    # the dazed sway F loops ("hold"), the rise = the buckle played backwards (same drawings, no new texture)
    "stagger": {"take": "stagger_t2", "h": 176, "kind": "motion", "segments": [(R(1, 10), 20, 14), (R(11, 28), 72, 72), (list(range(10, 0, -1)), 16, 16)],
                "hold": (11, 28), "fast": [7, 8, 9, 10, 11]},
    # ridden (d1): the thrash loop, stance to stance, 24 drawings x 5
    "ridden": {"take": "ridden_d1", "h": 176, "kind": "loop", "segments": [(R(0, 23), 100, 100)]},
    # the beaten collapse at 1 hp (x2 f1-f24): stagger, the front legs fold, it slides onto its side
    "plea_in": {"take": "death_x2", "h": 176, "kind": "motion", "segments": [(R(1, 8), 24, 24), (R(9, 16), 20, 20), (R(17, 24), 24, 24)]},
    # the kill from the lying pose (x2 f24-f32): the cracks go dark
    # the kill from the lying pose: a last weak roar (death_d3, lying -> lying), then the cracks go dark (death_x2 f26-f32)
    "death": {"take": "death_d3x", "h": 176, "kind": "motion", "segments": [(R(1, 4), 12, 12), (R(5, 10), 18, 18), (R(11, 22), 36, 36)],
              "fast": [2, 11]},  # the last roar's jolt up and the head's drop are snaps (one tick each)
    # the plea: lying beaten, breathing weakly (plea_p1, both ends pinned to the lying drawing), 12 x 6
    "plea": {"take": "plea_p1", "h": 176, "kind": "idle", "segments": [(R(0, 11), 72, 72)]},
    # the throw-off (h1): dip 6, buck 8 (the hero flies on strike_on), land 10
    # the throw-off: h3 (reserve): the hindquarters kicked high, the spine twisted, the head thrown down snarling (was h1, a smaller buck)
    "throw": {"take": "throw_h3", "h": 176, "kind": "motion", "segments": [(R(1, 6), 6, 6), (R(7, 16), 10, 10), (R(17, 20), 10, 10)]},
    # roar = o2 with in-betweens spliced in (roar_ib1 between o2 f6-f7, roar_ib2 between f27-f29: tools/r46a/compose_take.py, pieces.json)
    # roll (pixminimax m2: curl, a drawn tumble of 26 drawings, uncurl; every angle a drawn pose, never a rotated still):
    # curl + rev 40|26, the tumble F loops ("hold"), uncurl 30
    "roll": {"take": "roll_m2", "h": 176, "kind": "motion", "segments": [(R(1, 8), 40, 26), (R(9, 34), 52, 52), (R(35, 40), 30, 30)], "hold": (9, 34)},
    # the wall cling (wall on the RIGHT): a living loop drawn from Run 45's cling drawing (both ends pinned to it, the pinned drawing itself
    # dropped: it was a rotated still); origin = the paws on the wall (anchor_x) at the body's middle (ground_y), "origin": "wall"
    "cling": {"take": "cling_g1", "h": 224, "w": 160, "kind": "idle", "segments": [(R(1, 15), 90, 90)], "no_ground": True,
              "anchor_x": 136, "ground_y": 112, "origin": "wall"},
    # the wall climb (the wall launch's tell, F: 34|18): a climbing loop on the same wall drawing as the cling
    "climb": {"take": "climb_c1", "h": 224, "w": 160, "kind": "loop", "segments": [(R(1, 15), 60, 60)], "no_ground": True,
              "anchor_x": 136, "ground_y": 112, "origin": "wall"},
    "roar": {"take": "roar_o2x", "h": 240, "kind": "motion", "segments": [(R(1, 11), 36, 20), (R(12, 29), 24, 24), (R(30, 39), 14, 14)], "hold": (12, 29)},
}


def _components_keep(a: np.ndarray, min_px: int = 40) -> np.ndarray:
    """Drop detached specks/debris: keep the biggest 8-connected component and any other >= min_px."""
    m = a[..., 3] > 0
    h, w = m.shape
    lab = np.zeros((h, w), np.int32)
    sizes = [0]
    cur = 0
    for y0, x0 in zip(*np.where(m)):
        if lab[y0, x0]:
            continue
        cur += 1
        stack = [(y0, x0)]
        lab[y0, x0] = cur
        n = 0
        while stack:
            y, x = stack.pop()
            n += 1
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    yy, xx = y + dy, x + dx
                    if 0 <= yy < h and 0 <= xx < w and m[yy, xx] and not lab[yy, xx]:
                        lab[yy, xx] = cur
                        stack.append((yy, xx))
        sizes.append(n)
    if cur <= 1:
        return a
    big = int(np.argmax(sizes))
    keep = np.zeros(cur + 1, bool)
    for i, s in enumerate(sizes):
        keep[i] = i == big or s >= min_px
    keep[0] = False
    out = a.copy()
    out[~keep[lab]] = 0
    return out


def _desmear(f: np.ndarray, neigh: list[np.ndarray], grow: int = 4) -> np.ndarray:
    """Strip a model-drawn slash arc: light pixels (lum > 150) outside the neighbours' silhouettes grown by `grow` px."""
    m = np.zeros(f.shape[:2], bool)
    for g in neigh:
        m |= g[..., 3] > 0
    for _ in range(grow):
        p = np.pad(m, 1)
        m = p[1:-1, 1:-1] | p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]
    lum = f[..., 0] * 0.299 + f[..., 1] * 0.587 + f[..., 2] * 0.114
    kill = (f[..., 3] > 0) & (lum > 150) & ~m
    out = f.copy()
    out[kill] = 0
    return out


def _diff(a: np.ndarray, b: np.ndarray) -> float:
    m = (a[..., 3] > 0) | (b[..., 3] > 0)
    return float(((np.abs(a.astype(int) - b.astype(int)).sum(-1) > 0) & m).sum()) / max(1, int(m.sum()))


def _spread(n: int, ticks: int) -> tuple[list[int], list[int]]:
    if n <= ticks:
        base = [ticks // n] * n
        rem = ticks - sum(base)
        for i in range(rem):
            base[int((i + 0.5) * n / rem)] += 1
        return list(range(n)), base
    keep = sorted({int(round(i * (n - 1) / max(1, ticks - 1))) for i in range(ticks)})
    return keep, [1] * len(keep)


def build(cid: str, spec: dict) -> dict:
    src = TAKES / spec["take"]
    h = spec["h"]
    w = spec.get("w", 256)
    ground = C.GROUND_ROW + (88 if h == 240 else 0)  # the tall canvas (body_e0_pad256x240) stands the body 88 px lower: feet row 234
    files = {int(p.stem[1:]): p for p in src.glob("f*.png")}
    segs = spec["segments"]
    cleaned: dict[int, np.ndarray] = {}
    air = set(spec.get("air", []))
    if spec.get("no_ground"):
        air = {i for idxs, _, _ in segs for i in idxs}
    if spec["kind"] == "motion" and cid == "pounce":
        air = set(segs[1][0])
    desmear = set(spec.get("desmear", []))
    for idxs, _, _ in segs:
        for i in idxs:
            f = C.clean(Image.open(files[i]))
            if i in desmear:
                f = _desmear(f, [C.clean(Image.open(files[j])) for j in (i - 1, i + 1) if j in files and j not in desmear])
            f = C.outline_pass(_components_keep(f))
            cleaned[i] = f if i in air else C.to_ground(f, ground)
    # merge near-identical neighbours inside each segment
    merged_segs: list[list[int]] = []
    for idxs, _, _ in segs:
        keep = [idxs[0]]
        for i in idxs[1:]:
            if _diff(cleaned[keep[-1]], cleaned[i]) >= (0.02 if spec["kind"] == "idle" else 0.04):
                keep.append(i)
        merged_segs.append(keep)
    out: dict = {}
    for tempo_i, tempo in enumerate(("first", "learned")):
        frames: list[np.ndarray] = []
        holds: list[int] = []
        srcmap: list[int] = []
        starts: list[int] = []
        for (idxs, t_first, t_learned), mseg in zip(segs, merged_segs):
            ticks = t_first if tempo_i == 0 else t_learned
            starts.append(len(frames))
            keep, hs = _spread(len(mseg), ticks)
            fast = set(spec.get("fast", []))
            if fast and len(keep) > 1:
                # a snap (the stagger's buckle): these drawings show 1 tick; the freed ticks go to the others (each <= 5)
                freed = 0
                for j, k in enumerate(keep):
                    if mseg[k] in fast and hs[j] > 1:
                        freed += hs[j] - 1
                        hs[j] = 1
                slow = [j for j, k in enumerate(keep) if mseg[k] not in fast]
                while freed > 0 and slow:
                    moved = False
                    for j in slow:
                        if freed and hs[j] < 5:
                            hs[j] += 1
                            freed -= 1
                            moved = True
                    if not moved:
                        break
            for k, hh in zip(keep, hs):
                frames.append(cleaned[mseg[k]])
                holds.append(hh)
                srcmap.append(mseg[k])
        n = len(frames)
        if len(segs) >= 3:
            ev = {"tell_end": starts[1], "strike_on": starts[1], "strike_off": starts[2], "recover_end": n - 1}
        else:
            ev = {"tell_end": 0, "strike_on": 0, "strike_off": n - 1, "recover_end": n - 1}
        extra: dict = {}
        for key in ("hold", "recock"):
            if key in spec:
                a, b = spec[key]
                idx = [i for i, s in enumerate(srcmap) if a <= s <= b]
                if idx:
                    extra[key] = [idx[0], idx[-1]]
        if "hits" in spec:
            extra["hits"] = [[min(i for i, s in enumerate(srcmap) if s >= a), max(i for i, s in enumerate(srcmap) if s <= b)] for a, b in spec["hits"]]
        strip = np.zeros((h, w * n, 4), np.uint8)
        for i, f in enumerate(frames):
            strip[:, i * w:(i + 1) * w] = f
        name = cid if tempo == "first" else f"{cid}_learned"
        if tempo == "first":
            M.CELL = (w, h)
            M.GROUND_Y = spec.get("ground_y", ground)
            M.ANCHOR_X = spec.get("anchor_x", 128)
            p = M.write_clip(strip, cid, holds, ev, f"pixminimax take {spec['take']} (tools/r46a/jobs.json), cleaned by tools/r46a/clean.py",
                             tempo={"first": [s[1] for s in segs], "learned": [s[2] for s in segs]}, kind=spec["kind"])
            meta = json.loads(p.read_text())
            meta.update(extra)
            if "origin" in spec:
                meta["origin"] = spec["origin"]
            meta["source_frames"] = srcmap
            p.write_text(json.dumps(meta, separators=(",", ":")))
            C.sheet3x(frames, PROOF / f"{cid}_sheet3x.png", cols=8, labels=[f"{i} h{hh} s{s}" for i, (hh, s) in enumerate(zip(holds, srcmap))])
        # the learned-tempo copy for the meter only (proofs)
        PROOF.mkdir(parents=True, exist_ok=True)
        Image.fromarray(strip).save(PROOF / f"{name}.png")
        (PROOF / f"{name}.json").write_text(json.dumps({"cell": [w, h], "frames": n, "holds": holds, "events": ev, **extra}))
        out[tempo] = {"drawings": n, "ticks": sum(holds)}
    return out


def meter(cids: list[str]) -> dict[str, str]:
    jobs = []
    for cid in cids:
        kind = SPECS[cid]["kind"]
        mk = "idle" if kind == "idle" else "motion"
        for name in (cid, f"{cid}_learned"):
            args = [sys.executable, str(ROOT / "tools/r46/fluid_meter.py"), str(PROOF / f"{name}.json"), f"--kind={mk}"]
            if "hold" in SPECS[cid]:
                pass
            jobs.append((name, args))

    def run(j: tuple[str, list[str]]) -> tuple[str, str]:
        r = subprocess.run(j[1], capture_output=True, text=True, cwd=ROOT)
        lines = [ln for ln in r.stdout.splitlines() if ln.startswith("| ") and not ln.startswith("| clip") and not ln.startswith("|---")]
        return j[0], (lines[0] if lines else (r.stdout + r.stderr)[-300:])

    with ThreadPoolExecutor(8) as ex:
        return dict(ex.map(run, jobs))


if __name__ == "__main__":
    import os
    if os.environ.get("R46A_DEST"):  # a dry build: the clip goes to that folder, never to assets (e.g. while a gate reads assets)
        M.DEST = Path(os.environ["R46A_DEST"])
        PROOF = Path(os.environ["R46A_DEST"]) / "proof"
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    ids = args or list(SPECS)
    for cid in ids:
        print(cid, build(cid, SPECS[cid]))
    if "--meter" in sys.argv:
        res = meter(ids)
        print("| clip | kind | ticks | shown/distinct | drawings/s | max hold (peak) | diff min/med % | sil med/max | pop | rotated | flicker | result |")
        print("|---|---|---|---|---|---|---|---|---|---|---|---|")
        for k in sorted(res):
            print(res[k])
        (PROOF / "meter.json").write_text(json.dumps(res, indent=1))
