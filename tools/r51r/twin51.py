"""Run 51 R: TEMPO TWINS. A move's shorter tempo (tempo index 1 the middle, 2 learned: RimefangR46.learned_ticks) gets its own re-time of the clip
instead of the game time-warping one clip into fewer ticks (which skips in-betweens: roar learned showed 49 of 63 drawings, a 24 px jump; slam
learned 25.8 px on ones). Each segment of the Run 50 clip (tools/r50r/retime.py's spec, the same part poses the bake used) is re-sampled at
ONE drawing a tick over the tempo's own ticks: the drawing at tick t is the clip's motion at u = t * H / T (H the segment's ticks as built), a real
in-between where two neighbouring drawings are on the same rig (their part poses interpolated), the drawing itself across a rig cut or on a smear.
Smears of fast parts are re-made on the new pairs (retime.add_smears). Holds come back where the motion stands still (identical samples merge).

  python tools/r51r/twin51.py slam roar stagger [--stage]   -> assets/bosses/rimefang_r51/<clip>{,_t1,_t2}{,_red}.{png,json} + index.json "twins"
  python tools/r51r/twin51.py --meter slam                    the part-jump meter on the twins (as built: every drawing shown, holds as written)

slam also gets a tempo-0 re-bake on ones (Run 50's cap left holds of 4 in its recovery: "slam first" failed the meter); roar and stagger keep their
Run 50 clip at tempo 0 (they pass there).
"""
from __future__ import annotations

import copy
import json
import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tools/r49r"))
sys.path.insert(0, str(ROOT / "tools/r50r"))
sys.path.insert(0, str(HERE))
import clip50  # noqa: E402
import retime  # noqa: E402
import spacing  # noqa: E402
import bridge51  # noqa: E402

OUT = ROOT / "assets/bosses/rimefang_r51"
STAGE = HERE / "wip_twins"
# the move tables' tell ticks [first, learned] (lane T's table, as the Run 50 clips' json "tempo" records them); strike / recover stay
# the game's own segment ticks (data/bosses/rimefang_r46.json + the drawing code): ground_slam tell [40, 24], draw_seg(slam, strike, t / slam_f 6),
# recover_f 30; ice_lances tell [36, 20], its strike drawn over 20 ticks (r46_moves.gd: t / 20.0), the recover stretched; the stagger (open_tick) a fixed
# 16-tick buckle, its sway looped by its own holds, a 16-tick rise, whatever the tempo (ONE re-time, served at every tempo: no twins row)
TEMPO = {"slam": ([40, 24], 6, 30), "roar": ([36, 20], 20, 14), "stagger": ([16, 16], 72, 16)}
TEMPO0 = {"slam"}  # every segment re-sampled at every tempo (Run 50's cap left holds of 4 in its recovery)
TEMPOS = {"slam": (0, 2), "roar": (0, 2), "stagger": (0,)}  # which versions: 0 = <clip> itself in rimefang_r51 (every tempo when it has no twins); the middle
# tempo plays the learned twin stretched (R3: stretching never skips a drawing; one twin less per clip)
MAX_DRAWINGS = 64  # one sheet row at 256 px cells (R3)


def tell_ticks(name: str, t: int) -> int:
    a, b = TEMPO[name][0]
    return a if t <= 0 else (int(round((a + b) * 0.5 + 1e-9)) if t == 1 else b)  # RimefangR46.learned_ticks (roundi of the mean)


_BASE: dict[str, dict] = {}


def base_spec(name: str) -> dict:
    if name in _BASE:
        return copy.deepcopy(_BASE[name])
    S, tags, meta = retime.retime(name)
    S = retime.add_smears(S)
    for k, v in meta.items():
        S.setdefault(k, v)
    S["_tags"] = tags
    _BASE[name] = copy.deepcopy(S)
    return S


GREEDY_DROP = False  # more drawings than ticks: even-time samples (each phase keeps its share of the tell), not the motion-greedy drop
KEY_HOLD = 3  # a Run 50 drawing held this long is a key pose (the bar: 3-5 on keys): the twin holds it as long
MOTION_BLEND = 0.0  # 0 = even time (the acting's own timing: a tell's held key pose keeps its share; 0.5 shortened the slam's reared pose 15 -> 10 ticks), 1 = even motion a tick
RESAMPLE_ALL = False  # slam's tempo-0 re-bake sets it (its recovery's holds of 4 need in-betweens at the same ticks)


def resample(S: dict, targets: list[int]) -> dict:
    poses, rigs, shifts, rnames = spacing.poses_of(S, True)
    n = len(poses)
    holds = [h for seg in S["segments"] for h in seg]
    starts = [sum(holds[:i]) for i in range(n)]
    seg_len = [len(s) for s in S["segments"]]
    smears = set(S.get("smears", []))
    sm50 = S.get("smear50", {})
    wp = [spacing.world_points(rigs[i], poses[i], shifts[i]) for i in range(n)]
    new: list[tuple[int, float]] = []  # (source drawing, fraction toward the next)
    new_seg: list[int] = []
    k0 = 0
    for si_k, (L, T) in enumerate(zip(seg_len, targets)):
        a, b = k0, k0 + L
        H = sum(holds[a:b])
        s0 = starts[a]
        cnt = 0
        if T == H and not RESAMPLE_ALL:  # a segment whose ticks do not change keeps its drawings and holds (no new texture for nothing)
            for i in range(a, b):
                for _ in range(holds[i]):
                    new.append((i, 0.0))
                    cnt += 1
            new_seg.append(cnt)
            k0 = b
            continue
        # T drawings for T ticks (one a tick). The game draws most segments at k = t / T with t from 1 (the first drawing never shown, the last twice):
        # R46Look.pick normalizes that behind R51 TRANSITIONS (k' = (k - k0) / (1 - k0) from the run's first k), so drawing t shows at tick t + 1.
        if T < L and GREEDY_DROP:  # (off: it dropped the SLOW drawings first: the slam's reared pose lost 5 of its ticks at learned; even time keeps each phase's share)
            keys_g = {i for i in range(a, b) if holds[i] >= KEY_HOLD}
            extra = sum(holds[i] - 1 for i in keys_g)  # a key pose keeps its held ticks (the lead, 01:00): the in-betweens give them up
            if T - extra < (L - len(keys_g)) * 0.5:
                keys_g, extra = set(), 0
            keep = list(range(a, b))
            while len(keep) > T - extra:
                best = None
                for k in range(1, len(keep)):
                    i = keep[k]
                    if i in smears or i in keys_g:
                        continue
                    nb = keep[k + 1] if k + 1 < len(keep) else (b if b < n else None)
                    if nb is None or rnames[keep[k - 1]] != rnames[nb]:
                        cost = 0.0 if nb is None else 999.0
                    else:
                        cost = spacing.part_jump(wp[keep[k - 1]], wp[nb], rigs[keep[k - 1]])[0]
                    if best is None or cost < best[0]:
                        best = (cost, k)
                if best is None:
                    break
                keep.pop(best[1])
            for i in keep[:T - extra]:
                for _ in range(holds[i] if i in keys_g else 1):
                    new.append((i, 0.0))
                    cnt += 1
            new_seg.append(cnt)
            k0 = b
            continue
        # where the samples fall: a compressed segment (T < H) blends even TIME with even MOTION (MOTION_BLEND): the slow parts give up more ticks than
        # the fast ones, so the fastest step shrinks (slam learned: 48.5 px a tick in its rear-up at even time); the acting's order and keys stay
        cum = [0.0]
        for i in range(a, b):
            j = i + 1
            m = spacing.part_jump(wp[i], wp[j], rigs[i])[0] if j < n and rnames[j] == rnames[i] else 0.0
            cum.append(cum[-1] + m)
        M = cum[-1]

        def u_of_motion(mm: float) -> float:
            for q in range(b - a):
                if cum[q + 1] >= mm - 1e-9 and cum[q + 1] > cum[q]:
                    return starts[a + q] + holds[a + q] * (mm - cum[q]) / (cum[q + 1] - cum[q])
            return s0 + H
        # KEY POSES keep their held ticks (the lead, 01:00: the slam's held poses are its tell's read): a drawing held >= KEY_HOLD ticks in the Run 50
        # clip is held as long in the twin; only the in-betweens are compressed (evenly in time) into the ticks left
        keyset = {i for i in range(a, b) if holds[i] >= KEY_HOLD}
        HK = sum(holds[i] for i in keyset)
        Tn, Hn = T - HK, H - HK
        if T < H and keyset and Tn >= (b - a - len(keyset)) * 0.5 and Hn > 0:
            dur = [float(holds[i]) if i in keyset else holds[i] * Tn / Hn for i in range(a, b)]
        else:
            keyset = set()
            dur = [holds[i] * T / H for i in range(a, b)]
        nst = [sum(dur[:q]) for q in range(b - a)]
        for t in range(T):
            q = 0
            while q + 1 < b - a and nst[q + 1] <= t + 1e-9:
                q += 1
            i = a + q
            u = starts[i] + (t - nst[q]) * holds[i] / max(1e-9, dur[q])
            if T < H and M > 0.0 and MOTION_BLEND > 0.0:
                u = (1.0 - MOTION_BLEND) * u + MOTION_BLEND * min(s0 + H - 1e-6, u_of_motion(t * M / T))
                i = a
                while i + 1 < b and starts[i + 1] <= u + 1e-9:
                    i += 1
            f = min(1.0, (u - starts[i]) / holds[i])
            j = i + 1
            if f < 1e-6 or j >= n or rnames[j] != rnames[i] or i in smears or j in smears or i in keyset:
                f = 0.0
            new.append((i, round(f, 4)))
            cnt += 1
        new_seg.append(cnt)
        k0 = b
    # merge identical neighbours (the motion stands still) into holds, never across a segment boundary
    items: list[list] = []  # [source, f, hold, segment]
    q = 0
    for si, cnt in enumerate(new_seg):
        for _ in range(cnt):
            i, f = new[q]
            if items and items[-1][3] == si and items[-1][0] == i and items[-1][1] == f:
                items[-1][2] += 1
            else:
                items.append([i, f, 1, si])
            q += 1
    # ONE SHEET ROW (R3, Q's frame times: a two-row sheet loads cold in 50-72 ms, one row in 8-9): at most MAX_DRAWINGS drawings; the two neighbours
    # (same segment, same rig, no smear) whose poses stay closest merge into one drawing held for both (Run 50's way: holds of 2 on the slow parts)
    def _pose(it: list) -> dict:
        i, f = int(it[0]), float(it[1])
        return retime._lerp_pose(poses[i], poses[i + 1], f) if f > 0.0 else poses[i]

    while len(items) > MAX_DRAWINGS:
        best = None
        for q in range(len(items) - 1):
            a1, b1 = items[q], items[q + 1]
            if a1[3] != b1[3] or rnames[int(a1[0])] != rnames[int(b1[0])] or int(a1[0]) in smears or int(b1[0]) in smears or a1[2] + b1[2] > 2:
                continue
            rg = rigs[int(a1[0])]
            jmp = spacing.part_jump(spacing.world_points(rg, _pose(a1), shifts[int(a1[0])]), spacing.world_points(rg, _pose(b1), shifts[int(b1[0])]), rg)[0]
            if best is None or jmp < best[0]:
                best = (jmp, q)
        if best is None:
            break
        q = best[1]
        items[q][2] += items[q + 1][2]
        items.pop(q + 1)
    out = {k: v for k, v in S.items() if k in ("canvas", "offsets", "kind", "loop", "no_ground", "ground")}
    segs: list[list[int]] = [[] for _ in seg_len]
    rig_of, second, part = {}, {}, {}
    first_of: dict[int, int] = {}
    last_of: dict[int, int] = {}
    new_sm50 = {}
    for q, (i, f, h, si) in enumerate(items):
        segs[si].append(h)
        first_of.setdefault(i, q)
        last_of[i] = q
        pz = retime._lerp_pose(poses[i], poses[i + 1], f) if f > 0.0 else copy.deepcopy(poses[i])
        if rnames[i] != "stand":
            rig_of[q] = rnames[i]
            second[q] = pz
        else:
            part[q] = pz
        if f == 0.0 and i in sm50 and first_of[i] == q:
            new_sm50[q] = sm50[i]
    # a drawing no sample landed on keeps its index's place for the ranges (the next one shown)
    for i in range(n):
        if i not in first_of:
            nxt = next((first_of[j] for j in range(i + 1, n) if j in first_of), len(items) - 1)
            first_of[i] = nxt
            last_of[i] = max(0, nxt - 1)
    out["segments"] = segs
    out["rig_of"], out["second_poses"], out["part_poses"] = rig_of, second, part
    out["tracks"] = S.get("tracks", {})
    nt, ns = len(segs[0]), len(segs[1]) if len(segs) > 1 else 0
    nn = len(items)
    out["events"] = {"tell_end": nt, "strike_on": nt, "strike_off": nt + ns, "recover_end": nn - 1}
    if S.get("hold"):
        out["hold"] = [first_of[int(S["hold"][0])], last_of[int(S["hold"][1])]]
    if new_sm50:
        out["smear50"] = new_sm50
        out["smears"] = sorted(new_sm50)
    out["tempo"] = {"first": list(targets), "learned": list(targets)}
    return out


def smears_only(spec: dict) -> dict:
    """retime.add_smears' 1-tick smears on fast parts, WITHOUT its segment shuffle (a twin's segments keep the tempo's ticks exactly)."""
    segs = copy.deepcopy(spec["segments"])
    ev = dict(spec["events"])
    out = retime.add_smears(spec)
    out["segments"], out["events"] = segs, ev
    return out


def build(name: str, t: int) -> tuple[dict, list, dict, list]:
    S = base_spec(name)
    _, strike, recover = TEMPO[name]
    targets = [tell_ticks(name, t), strike, recover]  # the table's ticks per segment: the game's warp then plays every drawing at its hold
    global RESAMPLE_ALL
    RESAMPLE_ALL = name in TEMPO0  # slam: every segment re-sampled at every tempo (Run 50's cap left holds of 4 in its recovery)
    sp = resample(S, targets)
    RESAMPLE_ALL = False
    sp = smears_only(sp)
    frames, info, poses = clip50.build(sp)
    # a rig cut's ghost (the old rig's whole silhouette dithered on the cut drawing, Run 50's method) counts as silhouette at game speed: when the cut
    # reads smaller WITHOUT it (the slam's rear-up: 48.5 px with the ghost vanishing, 32.9 without), the ghost goes
    cross = [q for q, v in sp.get("smear50", {}).items() if isinstance(v, dict) and v.get("rig")]
    if cross:
        sp2 = copy.deepcopy(sp)
        for q in cross:
            sp2["smear50"].pop(q, None)
        f2, _, _ = clip50.build(sp2)
        drop = []
        for q in cross:
            if 0 < q < len(frames) - 1:
                with_g = max(bridge51.hd(frames[q - 1], (0, 0), frames[q], (0, 0)), bridge51.hd(frames[q], (0, 0), frames[q + 1], (0, 0)))
                no_g = max(bridge51.hd(f2[q - 1], (0, 0), f2[q], (0, 0)), bridge51.hd(f2[q], (0, 0), f2[q + 1], (0, 0)))
                if no_g + 2.0 < with_g:
                    drop.append(q)
        if drop:
            for q in drop:
                sp["smear50"].pop(q, None)
            sp["smears"] = sorted(set(sp.get("smears", [])) - set(drop) | set(sp["smear50"]))
            print(f"  cross ghosts dropped at {drop}")
            sp = smears_only(sp)  # the fast parts right after the cut get their own (smaller) 1-tick smear: both meters pass (slam: 32.9 -> 31.0 px, ones 43.6 -> 8.2)
            frames, info, poses = clip50.build(sp)
    return sp, frames, info, poses


def write(name: str, out_name: str, sp: dict, frames: list, info: dict, poses: list, stage: bool) -> Path:
    S = base_spec(name)
    tags = S["_tags"]
    tmp = STAGE / "tmp"
    tmp.mkdir(parents=True, exist_ok=True)
    clip50.STAGE = tmp
    sp = dict(sp)  # the twin's own "hold" range (resample maps it onto its drawings; the base's indices would loop the wrong drawings: roar_t2 d50 -> d33, 77 px)
    clip50.write(out_name, sp, frames, info, poses, tags, True)
    dest = STAGE if stage else OUT
    dest.mkdir(parents=True, exist_ok=True)
    for suf in [""] + [f"_{t}" for t in tags]:
        src_png = tmp / f"{out_name}{suf}.png"
        d = json.loads((tmp / f"{out_name}{suf}.json").read_text(encoding="utf-8"))
        a = np.array(Image.open(src_png).convert("RGBA"))
        cw, ch = d["cell"]
        cells = [a[:, i * cw:(i + 1) * cw] for i in range(int(d["frames"]))]
        Image.fromarray(bridge51.sheet(cells)).save(dest / f"{out_name}{suf}.png")
        d["spec"] = f"tools/r51r/twin51.py:{name}"
        d["source"] = "rig bake of the approved drawings re-sampled for one tempo (tools/r51r/twin51.py, Run 51 R): one drawing a tick, none skipped"
        (dest / f"{out_name}{suf}.json").write_text(json.dumps(d, separators=(",", ":")), encoding="utf-8", newline="\n")
    shutil.rmtree(tmp, ignore_errors=True)
    return dest


def meter(sp: dict, info: dict, poses: list) -> dict:
    """The part-jump meter on the clip as written (every drawing shown at its hold): the largest jump between neighbours (smear pairs apart), the
    largest on-ones jump, the longest hold followed by a move."""
    rigs, shifts = info["rigs"], info["shifts"]
    holds = info["holds"]
    names = clip50.rig_names(sp, len(poses))
    smears = set(sp.get("smears", []))
    wp = [spacing.world_points(rigs[i], poses[i], shifts[i]) for i in range(len(poses))]
    jump = ones = 0.0
    hold = 0
    for q in range(len(poses) - 1):
        if names[q] != names[q + 1]:
            continue
        j, _ = spacing.part_jump(wp[q], wp[q + 1], rigs[q])
        if j >= spacing.MOVE_PX:
            hold = max(hold, holds[q])
        if q in smears or q + 1 in smears:
            continue
        jump = max(jump, j) if not (holds[q] == 1 and holds[q + 1] == 1) else jump
        if holds[q] == 1 and holds[q + 1] == 1:
            ones = max(ones, j)
    return {"drawings": len(poses), "ticks": sum(holds), "moving_hold": hold, "held_jump": round(jump, 1), "ones": round(ones, 1)}


def main() -> None:
    stage = "--stage" in sys.argv
    names = [a for a in sys.argv[1:] if not a.startswith("--")]
    ix_p = OUT / "index.json"
    ix = json.loads(ix_p.read_text(encoding="utf-8")) if ix_p.exists() else {"clips": {}, "twins": {}}
    for name in names:
        row = [name]
        for t in TEMPOS[name]:
            sp, frames, info, poses = build(name, t)
            out_name = name if t == 0 else f"{name}_t{t}"
            m = meter(sp, info, poses)
            print(f"{out_name}: tell {tell_ticks(name, t)} ticks, {m}")
            if "--meter" not in sys.argv:
                write(name, out_name, sp, frames, info, poses, stage)
            if t > 0:
                row += [out_name] * (2 if len(row) == 1 else 1)  # [base, middle = learned twin, learned twin]
        if len(row) > 1:
            ix.setdefault("twins", {})[name] = row
    if not stage and "--meter" not in sys.argv:
        ix_p.write_text(json.dumps(ix, indent=1) + "\n", encoding="utf-8", newline="\n")


if __name__ == "__main__":
    main()
