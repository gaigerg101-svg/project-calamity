"""Run 50 R: re-time a Run 49 rig clip on the spacing rule WITHOUT changing its acting: every held drawing whose next drawing jumps more than the bar
(a hold-and-pop) is split into one-tick in-betweens, read from the clip's OWN motion: a standing-rig drawing re-samples Run 46's tracks at each tick
of its hold, a second-drawing (rear, slam, wall, prone, leap) drawing interpolates its part transforms toward the next drawing. Holds whose next jump
is small (the slow parts, the key poses) stay held; crossings between rigs stay cuts. Events, hold / recock ranges, arcs, smears and per-drawing extras
follow their drawings. A clip strip stays <= 64 drawings (16384 px): the largest jumps split first.

  python tools/r50r/retime.py slam roar climb [--stage]      -> assets/bosses/rimefang_r50/<name>{,_red,...} (tags as Run 49's)
"""
from __future__ import annotations

import copy
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tools/r49r"))
sys.path.insert(0, str(HERE))
import clip50  # noqa: E402
import spacing  # noqa: E402
import tracks49  # noqa: E402

MAX_DRAWINGS = 64
BAR = 6.0


def _lerp_pose(a: dict, b: dict, u: float) -> dict:
    out: dict = {}
    for k in set(a) | set(b):
        pa, pb = a.get(k, {}), b.get(k, {})
        d = dict(pa if pa else pb)
        for f in ("rot", "dx", "dy", "sx", "sy"):
            if f in pa or f in pb:
                base = 1.0 if f in ("sx", "sy") else 0.0
                va, vb = float(pa.get(f, base)), float(pb.get(f, base))
                d[f] = va + (vb - va) * u
        out[k] = d
    return out


def slam_fall_spec() -> dict:
    """Run 49's slam with its FALL drawn out: the reared slam drawing fell to the landing in one 2-tick drawing (an 88 px pop in game, tools/r50r/pop_finder.py);
    now the fall plus three more slam-rig drawings (the body turning forward and dropping, the arms coming down) on ones before the cut to the landing
    (worst step 88 -> 38 px). The strike stays 6 ticks: the landing keeps 2 of its 4."""
    sp = tracks49.slam_spec()
    nT = len(tracks49.SLAM_HOLDS["tell"])

    def pz(torso: float, head: float, arm: float, dy: float) -> dict:
        return {"torso": {"rot": torso}, "head": {"rot": head}, "jaw": {"rot": 4.0}, "narm": {"rot": arm}, "farm": {"rot": arm}, "tail": {"rot": -8.0},
                "__root": {"dx": 0, "dy": dy, "pivot": [105, 186]}}

    extra = [pz(30, 12, 30, 12), pz(40, 16, 40, 22), pz(50, 20, 48, 34)]
    k = len(extra)
    strike = sp["segments"][1]
    sp["segments"][1] = [1] + [1] * k + [strike[0] + strike[1] - 1 - k]
    sec = {(i if i <= nT else i + k): v for i, v in sp["second_poses"].items()}
    for j, e in enumerate(extra):
        sec[nT + 1 + j] = e
    sp["second_poses"] = sec
    sp["rig_of"] = {i: "slam" for i in sec}
    ev = sp["events"]
    ev["strike_off"] += k
    ev["recover_end"] += k
    return sp


def _rise_in(sp: dict, first: int, extra: list[dict], rig: str, take_from: int) -> dict:
    """Insert second-drawing poses (1 tick each) before the clip's first second-drawing drawing `first` (the rear-up cut), taking their ticks from the
    hold of drawing `take_from` (in the same segment), so the segment keeps its length."""
    k = len(extra)
    flat = [h for seg in sp["segments"] for h in seg]
    flat[take_from] -= k
    assert flat[take_from] >= 1
    flat = flat[:first] + [1] * k + flat[first:]
    lens = [len(s) for s in sp["segments"]]
    lens[0] += k
    segs, o = [], 0
    for L in lens:
        segs.append(flat[o:o + L])
        o += L
    sp["segments"] = segs
    sec = {(i if i < first else i + k): v for i, v in sp["second_poses"].items()}
    for j, e in enumerate(extra):
        sec[first + j] = e
    sp["second_poses"] = sec
    sp["rig_of"] = {i: rig for i in sec}
    ev = sp["events"]
    for key in ev:
        if int(ev[key]) >= first:
            ev[key] = int(ev[key]) + k
    if "hold" in sp:
        sp["hold"] = [h + k if h >= first else h for h in sp["hold"]]
    # the standing drawings after the cut sample the tracks at their own start ticks, which did not move (the segment keeps its length)
    return sp


def roar_rise_spec() -> dict:
    """Run 49's roar with the rear-up drawn: the standing rig's lifted front CUT straight to the upright rear drawing (53 px in game); now two rear-rig
    drawings first, the body still leaning forward and low (torso +30, +12; 1 tick each), taken from the next drawing's hold."""
    sp = tracks49.roar_spec()

    def rp(torso: float, head: float, dy: float) -> dict:
        return {"torso": {"rot": torso}, "head": {"rot": head}, "jaw": {"rot": 6.0}, "arm": {"rot": 30.0}, "crest": {"rot": 0.0}, "tail": {"rot": 12.0},
                "__root": {"dx": 0, "dy": dy, "pivot": [120, 168]}}

    return _rise_in(sp, 5, [rp(30, 6, 16), rp(12, 0, 7)], "rear", 6)


def slam_rise_spec() -> dict:
    """The slam: the same rear-up cut (69 px in game) bridged by two slam-rig drawings leaning forward and low before its wind-up, then the drawn-out fall."""
    sp = slam_fall_spec()

    def pz(torso: float, head: float, dy: float) -> dict:
        return {"torso": {"rot": torso}, "head": {"rot": head}, "jaw": {"rot": 6.0}, "narm": {"rot": 10.0}, "farm": {"rot": 10.0}, "tail": {"rot": 10.0},
                "__root": {"dx": 0, "dy": dy, "pivot": [105, 186]}}

    return _rise_in(sp, 5, [pz(28, 8, 16), pz(12, 2, 7)], "slam", 6)


def stagger_sway_spec() -> dict:
    """Run 49's stagger with its dazed sway (the hold loop) drawn on twos: 36 drawings x 2 ticks over the same 72-tick sway (Run 49: 16 drawings of 4-5,
    the meter's last 5-tick holds in motion); the same prone part poses, sampled every 2 ticks."""
    import math
    _pp = tracks49._pp
    n_sw = 36
    segs = [[3, 4, 4, 5, 4], [2] * n_sw, [5, 4, 3, 4]]
    r0 = 5 + n_sw  # the first recover drawing
    stand = {0: {"pitch": -6, "drop": 0, "head_p": -10, "jaw": 14}, 1: {"pitch": 8, "drop": 8, "nf": (20, 0), "head_p": 0, "jaw": 4},
             2: {"pitch": 14, "drop": 16, "nf": (36, 0), "ff": (30, 0), "head_p": 8},
             r0 + 1: {"pitch": 12, "drop": 12, "nf": (30, 0), "head_p": 6}, r0 + 2: {"pitch": 5, "drop": 5, "nf": (12, 0)}, r0 + 3: {"pitch": 0, "drop": 0}}
    prone = {3: _pp(head=-4, torso=-2, dy=-3), 4: _pp(dy=1)}
    for j in range(n_sw):
        a = 2 * math.pi * (2 * j) / 72.0
        prone[5 + j] = _pp(torso=5 * math.sin(a), head=5 * math.sin(a - 0.8) - 2, jaw=6 + 6 * math.sin(2 * a), nf=8 * math.sin(a - 1.2), crest=5 * math.sin(a + 0.5),
                           tail=16 * math.sin(a + 1.0), dy=2.0 * math.sin(a))
    prone[r0] = _pp(head=-10, torso=-4, dy=-2, nf=-8)
    return tracks49._spec_prone(segs, stand, prone, {"tell_end": 5, "strike_on": 5, "strike_off": r0, "recover_end": r0 + 3},
                                {"first": [20, 72, 16], "learned": [14, 72, 16]}, hold=[5, r0 - 1])


OVERRIDES = {"slam": slam_rise_spec, "roar": roar_rise_spec, "stagger": stagger_sway_spec}


def retime(name: str) -> tuple[dict, list[str], dict]:
    fn, tags, extra_meta = tracks49.SPECS[name]
    spec = OVERRIDES[name]() if name in OVERRIDES else getattr(tracks49, fn)()
    poses, rigs, shifts, rnames = spacing.poses_of(spec, False)
    n = len(poses)
    holds = [h for seg in spec["segments"] for h in seg]
    seg_len = [len(s) for s in spec["segments"]]
    starts = [sum(holds[:i]) for i in range(n)]
    sshift = spec.get("sample_shift", {})
    loop = spec.get("kind") in ("loop", "idle")
    wp = [spacing.world_points(rigs[i], poses[i], shifts[i]) for i in range(n)]
    # which drawings to split: a hold >= 2 followed (same rig) by a jump over the bar
    cand = []
    for i in range(n):
        j = (i + 1) % n if loop else i + 1
        if j >= n or rnames[i] != rnames[j] or holds[i] < 2:
            continue
        jump, _ = spacing.part_jump(wp[i], wp[j], rigs[i])
        if jump > BAR or (holds[i] >= 3 and jump >= spacing.MOVE_PX):  # a pop, or a long hold in motion (3+ ticks then a visible move)
            cand.append((jump, i, j))
    cand.sort(reverse=True)
    split: dict[int, int] = {}
    total = n
    for jump, i, j in cand:
        add = holds[i] - 1
        if total + add > MAX_DRAWINGS:
            continue
        split[i] = j
        total += add
    # the new drawing list: (source index, fraction toward the next drawing, hold)
    new: list[tuple[int, float, int]] = []
    first_of: dict[int, int] = {}
    last_of: dict[int, int] = {}
    for i in range(n):
        first_of[i] = len(new)
        if i in split:
            h = holds[i]
            for m in range(h):
                new.append((i, m / h, 1))
        else:
            new.append((i, 0.0, holds[i]))
        last_of[i] = len(new) - 1
    # a cut between rigs on two held drawings: the new drawing's first tick becomes its own drawing carrying a CROSS smear (the old rig's silhouette at
    # its last pose, dithered pale, behind the new drawing): the 1-tick drawing at each cut the brief asks for, never a duplicate without a smear
    cross: dict[int, int] = {}
    q = 0
    while q < len(new) - 1:
        i0, i1 = new[q][0], new[q + 1][0]
        if rnames[i0] != rnames[i1] and new[q][2] >= 2 and new[q + 1][2] >= 2 and len(new) < MAX_DRAWINGS:
            src, u, h = new[q + 1]
            new[q + 1:q + 2] = [(src, u, 1), (src, u, h - 1)]
            cross[q + 1] = i0
            for k in list(first_of):
                if first_of[k] > q + 1:
                    first_of[k] += 1
                if last_of[k] >= q + 1:
                    last_of[k] += 1
            q += 2
            continue
        if rnames[i0] != rnames[i1] and new[q + 1][2] == 1:
            cross[q + 1] = i0  # the cut already lands on a 1-tick drawing: it gets the old silhouette's ghost too (the roar's rear-up popped 55 px in game)
        q += 1
    out = {k: v for k, v in spec.items() if k not in ("segments", "second_poses", "sample_shift", "rig_of", "arc", "smear", "extra", "events", "hold")}
    # segments: the same three (or one) segments, re-counted
    segs: list[list[int]] = []
    k0 = 0
    for L in seg_len:
        lo, hi = first_of[k0], last_of[k0 + L - 1]
        segs.append([new[q][2] for q in range(lo, hi + 1)])
        k0 += L
    out["segments"] = segs
    new_starts = [sum(x[2] for x in new[:q]) for q in range(len(new))]
    rig_of, second, shift = {}, {}, {}
    for q, (i, u, h) in enumerate(new):
        if rnames[i] != "stand":
            rig_of[q] = rnames[i]
            if u > 0.0:
                second[q] = _lerp_pose(poses[i], poses[split[i]], u)
            else:
                second[q] = copy.deepcopy(spec["second_poses"][i])
        else:
            want = starts[i] + float(sshift.get(i, 0.0)) + u * holds[i]  # the tick this drawing samples on the clip's own tracks
            shift[q] = want - new_starts[q]
    out["rig_of"], out["second_poses"], out["sample_shift"] = rig_of, second, shift
    if "pose_list" in spec:  # hand pose lists (the walk): not re-timed here
        raise SystemExit(f"{name}: pose_list clips are not re-timed")
    for key in ("arc", "smear"):
        if key in spec:
            out[key] = {first_of[i]: v for i, v in spec[key].items()}
    if "extra" in spec:
        out["extra"] = {q: spec["extra"][i] for q, (i, u, h) in enumerate(new) if i in spec["extra"]}
    ev = spec["events"]
    out["events"] = {k: (last_of[v] if k == "recover_end" else (first_of[v] if v < n else len(new))) for k, v in ev.items()}
    meta = dict(extra_meta or {})
    for key in ("hold", "recock"):
        rng = spec.get(key) or meta.get(key)
        if rng:
            val = [first_of[int(rng[0])], last_of[int(rng[1])]]
            if key in spec:
                out[key] = val
            meta[key] = val
    smears = [first_of[i] for i in spec.get("arc", {})] + [first_of[i] for i in spec.get("smear", {})]
    if cross:
        out["smear50"] = {q: {"from": [poses[i0]], "parts": [p["name"] for p in rigs[i0].parts], "rig": rnames[i0]} for q, i0 in cross.items()}
        smears += list(cross)
    if smears:
        out["smears"] = sorted(smears)
    if loop:
        out["loop"] = True
    return out, tags, meta


ONES_BAR = 9.0


def add_smears(spec: dict) -> dict:
    """A swing still faster than the on-ones bar after the split (a slam's arms, a roar's head thrown up) gets a 1-tick smear: the moving parts at the
    previous drawing's pose, dithered pale, behind the drawing (clip50.smear50); the pair is then a smear pair, as an animator would draw it."""
    frames, info, poses = clip50.build(spec)
    names = clip50.rig_names(spec, len(poses))
    rigs, shifts = info["rigs"], info["shifts"]
    holds = info["holds"]
    sm = dict(spec.get("smear50", {}))
    smears = set(spec.get("smears", []))
    for q in range(len(poses) - 1):
        if names[q] != names[q + 1] or q + 1 in smears or q in smears:
            continue
        a = spacing.world_points(rigs[q], poses[q], shifts[q])
        b = spacing.world_points(rigs[q + 1], poses[q + 1], shifts[q + 1])
        bar = ONES_BAR if holds[q] == 1 and holds[q + 1] == 1 else BAR
        fast = []
        for pi, p in enumerate(rigs[q].parts):
            if a[pi].shape[1] and float(((a[pi] - b[pi]) ** 2).sum(0).max() ** 0.5) > bar:
                fast.append(p["name"])
        if fast:
            sm[q + 1] = {"from": [poses[q]], "parts": fast}
            smears.add(q + 1)
    if sm:
        spec["smear50"] = sm
        spec["smears"] = sorted(smears)
    ev = spec["events"]
    te = int(ev.get("tell_end", 0))
    if te - 1 in smears and len(spec["segments"]) == 3 and len(spec["segments"][0]) > 1:
        # the tell's last drawing is the strike's smear: it opens the STRIKE segment instead (a learned tempo squeezes the tell and would skip it)
        segs = spec["segments"]
        h = segs[0].pop()
        segs[1].insert(0, h)
        big = max(range(1, len(segs[1])), key=lambda q: segs[1][q], default=None)
        if big is not None and segs[1][big] > 1:  # the strike keeps its own tick count when it can (else the table squeezes out one in-between, not the smear)
            segs[1][big] -= 1
            segs[0][-1] += 1
        for k in ("tell_end", "strike_on"):
            if k in ev:
                ev[k] = int(ev[k]) - 1
    return spec


def main() -> None:
    stage = "--stage" in sys.argv
    for name in [a for a in sys.argv[1:] if not a.startswith("--")]:
        spec, tags, meta = retime(name)
        spec = add_smears(spec)
        frames, info, poses = clip50.build(spec)
        for k, v in meta.items():
            spec.setdefault(k, v)
        spec["meta_extra"] = {k: v for k, v in meta.items() if k in ("origin", "ground_y", "anchor_x")}
        out = clip50.write(name, spec, frames, info, poses, tags, stage)
        print(name, len(frames), "drawings", info["holds"], "->", out)


if __name__ == "__main__":
    main()
