"""Run 47 lane M: build the Fall family's segment folders + clip files (F's format) from the picked takes, with A's chain (tools/r47/clean_desire.py).
Deterministic: edit SEGS / CLIPS, re-run. `python tools/r47m/build_fall.py [seg_id ...]` (default: all) writes assets/bosses/desire_r47/src/fall/.
A segment = a take (assets/wip/r47m/takes/<take>/f0..fN) + the frames kept (1-based f indices, in play order; f0 and fN are the pinned ends) + pins + holds.
`pp` = play the kept frames forward then back (a ping-pong breath: same drawings, no new texture)."""
from __future__ import annotations
import json, shutil, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/r47"))
import clean_desire as cd  # noqa: E402

TAKES = ROOT / "assets/wip/r47m/takes"
OUT = ROOT / "assets/bosses/desire_r47/src"
FORM = "winged"
JOBS = json.loads((ROOT / "tools/r47m/jobs.json").read_text())

R = lambda a, b: list(range(a, b + 1))  # noqa: E731

# id: take, frames kept, pin_first, pin_last, holds (per sequence entry: ref, new..., ref; for pp the expanded sequence), clip, kind, hold_range, pp
SEGS: dict[str, dict] = {
    "fall_co_w":  dict(take="co_w2", keep=R(1, 8), pins=(103, 119), holds=[2] + [2] * 8 + [2], clip="p3_cast_open"),
    "fall_co_h":  dict(take="co_h1", keep=R(1, 7), pins=(119, 119), holds=[2] + [2] * 7 + [2], ticks=20, clip="p3_cast_open", hold_range=[0, 9]),
    "fall_co_hl": dict(take="co_h1", keep=R(1, 7), pins=(119, 119), pp=True, ticks=32, ends=(1, 1), clip="p3_cast_open_hold", kind="idle", hold_range=[0, 15]),
    "fall_co_r":  dict(take="co_r2", keep=[1, 2, 3, 4, 6, 7, 8, 9, 10], pins=(119, 103), holds=[3] + [2] * 9 + [3], clip="p3_cast_open_recover"),
    "fall_pw_w":  dict(take="pw_w2", keep=R(1, 7), pins=(103, 117), holds=[3] + [2] * 7 + [3], clip="p3_plunge_windup", glow=True),
    "fall_pw_h":  dict(take="pw_h2", keep=R(1, 7), pins=(117, 117), holds=[2] + [3] * 7 + [1], ticks=24, clip="p3_plunge_windup", hold_range=[0, 9], glow=True),
    "fall_pl_s":  dict(take="pl_s2", keep=[1, 2], pins=(117, 118), holds=[2, 3, 4, 3], clip="p3_plunge", glow=True),
    "fall_pl_r":  dict(take="pl_r1", keep=[1, 2, 3, 4, 5, 6, 7, 9, 11], pins=(118, 103), holds=[2] + [2] * 9 + [2], ticks=24, clip="p3_plunge_recover", glow=True, droparc=[0, 1, 2, 3, 4, 5, 6]),
    "fall_ey_w":  dict(take="ey_w1", keep=R(1, 5), pins=(103, 120), holds=[3] + [2] * 5 + [3], ticks=20, clip="p3_eyes"),
    # p3_eyes windup as SHORT calls between r15's own in-between drawings (103 -> 613 -> 614 -> 615 -> 120): each call changes the pose a little, so the pairs are small
    "fall_ey_a":  dict(take="es1a", keep=[2, 4, 6], pins=(103, 613), holds=[1, 0, 0, 0, 1], ticks=6, clip="p3_eyes"),
    "fall_ey_b":  dict(take="es2a", keep=[2, 4, 6], pins=(613, 614), holds=[1, 0, 0, 0, 1], ticks=5, clip="p3_eyes"),
    "fall_ey_c":  dict(take="es3b", keep=[2, 3, 4], pins=(614, 615), holds=[1, 0, 0, 0, 1], ticks=5, clip="p3_eyes"),
    "fall_ey_d":  dict(take="es4a", keep=[1], pins=(615, 120), holds=[1, 0, 2], ticks=4, clip="p3_eyes"),
    "fall_ey_h":  dict(take="ey_h1", even=6, keep=[1, 2, 3, 5, 6, 7], pins=(120, 120), holds=[2, 0, 0, 0, 0, 0, 0, 2], ticks=20, clip="p3_eyes", hold_range=[0, 8]),
    "fall_ey_r":  dict(take="ey_r1", keep=[4, 5, 6, 7, 8], pins=(120, 103), holds=[3] + [3] * 5 + [5], ticks=24, clip="p3_eyes_recover"),
    "fall_st_in": dict(take="st_in1", keep=R(1, 7), pins=(114, 115), holds=[3] + [2] * 7 + [3], ticks=24, clip="p3_stagger"),
    "fall_st_h":  dict(take="st_h1", keep=R(1, 7), pins=(115, 115), pp=True, ticks=56, ends=(2, 2), clip="p3_stagger", hold_range=[0, 15]),
    "fall_ey_hl": dict(take="ey_h1", keep=[1, 2, 3, 5, 6, 7], pins=(120, 120), pp=True, ticks=28, ends=(1, 1), clip="p3_eyes", kind="idle"),
    "fall_pw_hl": dict(take="pw_h2", keep=R(1, 7), pins=(117, 117), pp=True, ticks=28, ends=(1, 1), clip="p3_plunge_windup", kind="idle", glow=True),
    "fall_hv":    dict(take="hv3", keep=R(1, 15), pins=(103, 103), holds=[2] + [0] * 15 + [2], ticks=40, clip="p3_cast_open_recover", kind="idle"),
    # p3_lance (44): arm up in 8, the held pose breathes 30, back to the hover in 6 (r15 ends on 600/599 the same way)
    "fall_la_w":  dict(take="la_w2", keep=[1, 2, 3], pins=(103, 92), holds=[2, 0, 0, 0, 2], ticks=8, clip="p3_lance"),
    "fall_la_h":  dict(take="la_h1", keep=R(1, 7), pins=(92, 92), holds=[1] + [0] * 7 + [2], ticks=30, clip="p3_lance", hold_range=[0, 9]),
    "fall_la_r":  dict(take="la_r1", keep=[2, 3, 5, 7], pins=(92, 103), holds=[1, 0, 0, 0, 0, 1], ticks=6, clip="p3_lance"),
    # p3_curtain (40): the wings sweep up in 12, the held spread breathes 28
    "fall_cu_w":  dict(take="cu_w2", keep=[1, 3, 5, 7, 9], pins=(103, 273), holds=[2] + [0] * 5 + [1], ticks=12, clip="p3_curtain"),
    "fall_cu_h":  dict(take="cu_h2", keep=R(1, 7), pins=(273, 273), holds=[1] + [0] * 7 + [1], ticks=28, clip="p3_curtain", hold_range=[0, 9]),
    # STAGED clips (the lead 16:15, A's p1_cast_c method): one SHORT call per hop through r15's own in-between drawings, 2 new drawings per hop at equal pose steps
    "fall_cw_1": dict(take="ch1", even=2, pins=(103, 607), holds=[1, 0, 0, 1], ticks=5, clip="p3_cast_open"),
    "fall_cw_2": dict(take="ch2", even=2, pins=(607, 608), holds=[1, 0, 0, 1], ticks=5, clip="p3_cast_open"),
    "fall_cw_3": dict(take="ch3", even=2, pins=(608, 609), holds=[1, 0, 0, 1], ticks=5, clip="p3_cast_open"),
    "fall_cw_4": dict(take="ch4", even=2, pins=(609, 119), holds=[1, 0, 0, 1], ticks=5, clip="p3_cast_open"),
    "fall_cr_1": dict(take="cr1", even=2, pins=(119, 610), holds=[1, 0, 0, 1], ticks=5, clip="p3_cast_open_recover"),
    "fall_cr_2": dict(take="cr2", even=2, pins=(610, 611), holds=[1, 0, 0, 1], ticks=5, clip="p3_cast_open_recover"),
    "fall_cr_3": dict(take="cr3", even=2, pins=(611, 617), holds=[1, 0, 0, 1], ticks=5, clip="p3_cast_open_recover"),
    "fall_cr_4": dict(take="cr4", even=2, pins=(617, 612), holds=[1, 0, 0, 1], ticks=5, clip="p3_cast_open_recover"),
    "fall_cr_5": dict(take="cr5", even=2, pins=(612, 103), holds=[1, 0, 0, 1], ticks=4, clip="p3_cast_open_recover"),
    "fall_er_1": dict(take="er1", even=2, pins=(120, 616), holds=[1, 0, 0, 1], ticks=5, clip="p3_eyes_recover"),
    "fall_er_2": dict(take="er2", even=2, pins=(616, 617), holds=[1, 0, 0, 1], ticks=5, clip="p3_eyes_recover"),
    "fall_er_3": dict(take="er3", even=2, pins=(617, 618), holds=[1, 0, 0, 1], ticks=5, clip="p3_eyes_recover"),
    "fall_er_4": dict(take="er4", even=2, pins=(618, 592), holds=[1, 0, 0, 1], ticks=5, clip="p3_eyes_recover"),
    "fall_er_5": dict(take="er5", even=2, pins=(592, 103), holds=[1, 0, 0, 1], ticks=4, clip="p3_eyes_recover"),
    "fall_sh_1": dict(take="sh1", even=2, pins=(114, 587), holds=[1, 0, 0, 1], ticks=6, clip="p3_stagger"),
    "fall_sh_2": dict(take="sh2", even=2, pins=(587, 588), holds=[1, 0, 0, 1], ticks=6, clip="p3_stagger"),
    "fall_sh_3": dict(take="sh3", even=2, pins=(588, 589), holds=[1, 0, 0, 1], ticks=6, clip="p3_stagger"),
    "fall_sh_4": dict(take="sh4", even=2, pins=(589, 115), holds=[1, 0, 0, 1], ticks=6, clip="p3_stagger"),
    "fall_pk_1": dict(take="pk1", even=2, pins=(103, 599), holds=[1, 0, 0, 1], ticks=5, clip="p3_plunge_windup", glow=True),
    "fall_pk_2": dict(take="pk2", even=2, pins=(599, 600), holds=[1, 0, 0, 1], ticks=5, clip="p3_plunge_windup", glow=True),
    "fall_pk_3": dict(take="pk3", even=2, pins=(600, 601), holds=[1, 0, 0, 1], ticks=5, clip="p3_plunge_windup", glow=True),
    "fall_pk_4": dict(take="pk4", even=2, pins=(601, 117), holds=[1, 0, 0, 1], ticks=5, clip="p3_plunge_windup", glow=True),
    "fall_pr_1": dict(take="pr1", even=2, pins=(118, 604), holds=[1, 0, 0, 1], ticks=6, clip="p3_plunge_recover"),
    "fall_pr_2": dict(take="pr2", even=2, pins=(604, 605), holds=[1, 0, 0, 1], ticks=6, clip="p3_plunge_recover"),
    "fall_pr_3": dict(take="pr3", even=2, pins=(605, 606), holds=[1, 0, 0, 1], ticks=6, clip="p3_plunge_recover"),
    "fall_pr_4": dict(take="pr4", even=2, pins=(606, 103), holds=[1, 0, 0, 1], ticks=6, clip="p3_plunge_recover"),
    # STAGED lance windup (103 > 240 > 241 > 92: r15's own reach and stretch drawings) and stagger_out (115 > 590 > 591 > 592 > 103)
    "fall_lw_1": dict(take="lw1", even=2, pins=(103, 240), holds=[1, 0, 0, 1], ticks=4, clip="p3_lance"),
    "fall_lw_3": dict(take="lw3", even=1, pins=(241, 92), holds=[1, 0, 2], ticks=4, clip="p3_lance"),
    "fall_so_1": dict(take="so1", even=1, pins=(115, 590), holds=[1, 0, 1], ticks=3, clip="p3_stagger"),
    "fall_so_2": dict(refs=[590, 591, 592], holds=[1, 2, 1], clip="p3_stagger"),
    "fall_so_3": dict(take="er5", even=1, pins=(592, 103), holds=[1, 0, 1], ticks=3, clip="p3_stagger"),
    # Block B 2: r15's p3_hurt (3 drawings, 10 ticks, played 35 times) ended on 583 held 7-9 ticks; a ping-pong breath on 583 turns when a hit outlasts the clip
    "fall_hu_hl": dict(take="hu2", keep=[1, 2, 3, 4], pins=(583, 583), pp=True, ticks=28, ends=(1, 1), clip="p3_hurt", kind="idle"),
    "fall_st_out": dict(take="st_out1", keep=[2, 4, 6, 9], pins=(115, 103), holds=[1, 2, 2, 2, 2, 1], clip="p3_stagger"),
}
# F's checker: a seg.json belongs to exactly ONE clip (its own segment or its ext loop): shared loops are cloned per clip (identical pixels dedupe in the builder)
def clone(old: str, new: str, clip: str) -> None:
    SEGS[new] = {**SEGS[old], "clip": clip}


clone("fall_hv", "fall_hv_cor", "p3_cast_open_recover")
clone("fall_hv", "fall_hv_eyr", "p3_eyes_recover")
clone("fall_hv", "fall_hv_plr", "p3_plunge_recover")
clone("fall_hv", "fall_hv_st", "p3_stagger")
del SEGS["fall_hv"]
clone("fall_co_hl", "fall_co_hx", "p3_cast_open")
clone("fall_hv_st", "fall_hv_la", "p3_lance")
clone("fall_cu_h", "fall_cu_hl", "p3_curtain")
SEGS["fall_cu_hl"].update(kind="idle", pp=True, ticks=28, ends=(1, 1))
SEGS["fall_cu_hl"].pop("hold_range", None)
# clip: segments in order, ticks (the r15 clip's own), loop, kind, r16 extras
CLIPS: dict[str, dict] = {
    "p3_cast_open": dict(segs=["fall_cw_1", "fall_cw_2", "fall_cw_3", "fall_cw_4", "fall_co_h"], ext="fall_co_hx"),
    "p3_cast_open_hold": dict(segs=["fall_co_hl"], loop=True, kind="idle"),
    "p3_cast_open_recover": dict(segs=["fall_cr_1", "fall_cr_2", "fall_cr_3", "fall_cr_4", "fall_cr_5"], ext="fall_hv_cor"),
    "p3_plunge_windup": dict(segs=["fall_pk_1", "fall_pk_2", "fall_pk_3", "fall_pk_4", "fall_pw_h"], ext="fall_pw_hl"),
    "p3_plunge": dict(segs=["fall_pl_s"], r16={"contact": [2, 12]}),
    "p3_plunge_recover": dict(segs=["fall_pl_r"], ext="fall_hv_plr"),  # staged hops (fall_pr_*) tried: r15 draws no halo on 605/606, so those hops carry no glow (F's glow rule) -> single call kept
    "p3_eyes": dict(segs=["fall_ey_a", "fall_ey_b", "fall_ey_c", "fall_ey_d", "fall_ey_h"], ext="fall_ey_hl"),
    "p3_eyes_recover": dict(segs=["fall_er_1", "fall_er_2", "fall_er_3", "fall_er_4", "fall_er_5"], ext="fall_hv_eyr"),
    "p3_hurt": dict(segs=[], ext="fall_hu_hl"),
    "p3_lance": dict(segs=["fall_lw_1", "fall_lw_3", "fall_la_h", "fall_la_r"], ext="fall_hv_la"),
    "p3_curtain": dict(segs=["fall_cu_w", "fall_cu_h"], ext="fall_cu_hl"),
    "p3_stagger": dict(segs=["fall_sh_1", "fall_sh_2", "fall_sh_3", "fall_sh_4", "fall_st_h", "fall_so_1", "fall_so_2", "fall_so_3"], ext="fall_hv_st"),
}


def spread(total: int, n: int) -> list[int]:
    b, r = divmod(total, n)
    return [b + (1 if i < r else 0) for i in range(n)]


def even_keep(take: str, k: int) -> list[int]:
    """K model frames (1..N-1) at EQUAL steps of cumulative change along the take (arc length of the pose path), so no pair spikes against the median and a static
    tail (the model reaches the end pose early and holds) is skipped."""
    import numpy as np
    from PIL import Image
    n = JOBS[take]["frames"]
    fr = [np.array(Image.open(TAKES / take / f"f{i}.png").convert("RGBA")).astype(int) for i in range(n + 1)]

    def d(a, b) -> float:
        m = (a[..., 3] > 127) | (b[..., 3] > 127)
        if not m.any():
            return 0.0
        dd = ((a[..., 3] > 127) != (b[..., 3] > 127)) | ((np.abs(a[..., :3] - b[..., :3]).sum(-1) > 60) & (a[..., 3] > 127) & (b[..., 3] > 127))
        return float((dd & m).sum()) / float(m.sum())

    cum = [0.0]
    for i in range(n):
        cum.append(cum[-1] + d(fr[i], fr[i + 1]))
    total = cum[-1]
    out: list[int] = []
    for j in range(1, k + 1):
        target = total * j / (k + 1)
        best = min(range(1, n), key=lambda i: abs(cum[i] - target))
        if best not in out:
            out.append(best)
    return sorted(out)


def subset(take: str, keep: list[int], name: str) -> Path:
    src = TAKES / take
    n = JOBS[take]["frames"]
    d = TAKES / "_sub" / name
    if d.exists():
        shutil.rmtree(d)
    d.mkdir(parents=True)
    shutil.copy(src / "f0.png", d / "f0.png")
    for i, k in enumerate(keep):
        shutil.copy(src / f"f{k}.png", d / f"f{i + 1}.png")
    shutil.copy(src / f"f{n}.png", d / f"f{len(keep) + 1}.png")
    return d


def _erase_halo(sd: Path, from_k: int) -> None:
    """Erase the stamped halo arc (floating pixels near the halo socket) and its glow from new frames >= from_k (the pinned end there shows no halo in r15)."""
    import numpy as np
    from PIL import Image
    m = json.loads((sd / "seg.json").read_text(encoding="utf-8"))
    fr = np.array(Image.open(sd / "frames.png").convert("RGBA"))
    gl = np.array(Image.open(sd / "glow.png").convert("RGBA"))
    for k in range(from_k, m["n"]):
        c = fr[:, k * 160:(k + 1) * 160].copy()
        hx, hy = m["sockets"][k]["halo"]
        box = np.zeros(c.shape[:2], bool)
        box[max(0, hy - 18):hy + 19, max(0, hx - 26):hx + 27] = True
        fl = cd.floating_pixels(c) & box
        c[fl] = 0
        fr[:, k * 160:(k + 1) * 160] = c
        gl[:, k * 160:(k + 1) * 160] = 0
        mask = c[..., 3] > 0
        for key in ("head", "halo"):  # no arc any more: these sockets sit on the head's own pixels (F's checker wants them on the silhouette)
            pt, _ = cd.snap_on(mask, int(m["sockets"][k][key][0]), int(m["sockets"][k][key][1]))
            m["sockets"][k][key] = [int(pt[0]), int(pt[1])]
    (sd / "seg.json").write_text(json.dumps(m, separators=(",", ":")), encoding="utf-8")
    Image.fromarray(fr).save(sd / "frames.png")
    Image.fromarray(gl).save(sd / "glow.png")


GLOWCOLS = {(244, 238, 224), (184, 165, 138), (217, 203, 176), (176, 141, 87), (248, 242, 224)}


def _claw_pixels(pin: int):
    """r15's glow pixels that are NOT the halo (the claws a parry tell tints) as an (N, 2) array of (x, y), or None."""
    import numpy as np
    at = cd.atlas()
    g = at.glow_cell(pin)[..., 3] > 0
    hx, hy = at.sockets(pin)["halo"]
    box = np.zeros(g.shape, bool)
    box[max(0, hy - 18):hy + 19, max(0, hx - 26):hx + 27] = True
    cl = g & ~box
    if int(cl.sum()) < 4:
        return None
    ys, xs = np.where(cl)
    return np.stack([xs, ys], 1)


def _tidy(sd: Path, pins: tuple[int, int]) -> dict:
    """Block B 2 (the 3x re-read): the model's halo ring and specks left on the new drawings. (1) A's chain stamps the pinned ring on every frame, but a ring bigger than its 45 px arc
    detector (r15's 120, 616, 617: 46-48 px) is not erased first, so the model's own dirty ring (black blobs under it) stays beside the stamp: find the stamp (exact colour match of the
    pin's ring pixels, searched over +-45 px), erase every small (<= 40 px) component that is not the body and touches the stamp's box + 3 px. (2) Specks: floating components of <= 6 px with
    no glow, when neither pin has such a speck itself (r15's 605, 606, 599, 118, 612, 592 are single clean components)."""
    import numpy as np
    from PIL import Image
    at = cd.atlas()
    m = json.loads((sd / "seg.json").read_text(encoding="utf-8"))
    fr = np.array(Image.open(sd / "frames.png").convert("RGBA"))
    gl = np.array(Image.open(sd / "glow.png").convert("RGBA"))
    tpls = []
    pin_specks = 0
    for p in pins:
        a = cd.r15_arc(int(p))
        if a is not None and 40 <= len(a[0]) <= 60 and not any(q[3] for q in a[0]):  # the body-drawn rings (120, 616, 617: 46-48 px, no glow); the glow arcs are A's and fine
            tpls.append(a)
        c0 = at.cell(int(p))
        lab0, n0 = cd.components(cd.floating_pixels(c0))
        pin_specks += sum(1 for k in range(1, n0 + 1) if int((lab0 == k).sum()) <= 3)
    stat = {"stamped": 0, "junk_px": 0, "specks": 0}
    for k in range(m["n"]):
        c = fr[:, k * 160:(k + 1) * 160].copy()
        g = gl[:, k * 160:(k + 1) * 160].copy()
        op = c[..., 3] > 0
        stamp = np.zeros(op.shape, bool)
        best = (0.0, None)
        for pts, sock in tpls:
            sc = np.zeros((91, 91), np.int32)
            for dx, dy, col, _gl in pts:
                eq = op & np.all(c[..., :3] == np.array(col), -1)
                x0, y0 = sock[0] + dx, sock[1] + dy
                for sy in range(-45, 46):
                    yy = y0 + sy
                    if yy < 0 or yy >= 128:
                        continue
                    xs = np.arange(-45, 46) + x0
                    ok = (xs >= 0) & (xs < 160)
                    row = np.zeros(91, np.int32)
                    row[ok] = eq[yy, xs[ok]]
                    sc[sy + 45] += row
            iy, ix = np.unravel_index(int(sc.argmax()), sc.shape)
            frac = float(sc[iy, ix]) / len(pts)
            if frac > best[0]:
                best = (frac, (pts, sock, ix - 45, iy - 45))
        if best[1] is not None and best[0] >= 0.4:
            pts, sock, sx, sy = best[1]
            for dx, dy, col, _gl in pts:
                x, y = sock[0] + dx + sx, sock[1] + dy + sy
                if 0 <= x < 160 and 0 <= y < 128:
                    stamp[y, x] = True
            ys, xs = np.where(stamp)
            win = np.zeros(op.shape, bool)
            win[max(0, ys.min() - 3):ys.max() + 4, max(0, xs.min() - 3):xs.max() + 4] = True
            rgb = c[..., :3].astype(np.int32)
            lum = rgb.sum(-1) // 3
            wing = op & (rgb[..., 0] > rgb[..., 1] + 25) & (rgb[..., 0] > rgb[..., 2] + 25) & (lum < 110)
            wing_near = np.zeros(op.shape, bool)
            for ddy in (-1, 0, 1):
                for ddx in (-1, 0, 1):
                    wing_near |= np.roll(np.roll(wing, ddy, 0), ddx, 1)
            junk = win & op & ~stamp & ~wing & ~((lum < 45) & wing_near)
            stat["junk_px"] += int(junk.sum())
            c[junk] = 0
            for dx, dy, col, _gl in pts:  # the pinned ring, whole, on the cleaned window
                x, y = sock[0] + dx + sx, sock[1] + dy + sy
                if 0 <= x < 160 and 0 <= y < 128 and not wing[y, x]:
                    c[y, x, :3] = col
                    c[y, x, 3] = 255
            stat["stamped"] += 1
            stat.setdefault("fracs", []).append(round(best[0], 2))
        if True:
            op = c[..., 3] > 0
            lab, n = cd.components(op & ~stamp)
            sizes = np.bincount(lab.ravel(), minlength=n + 1)
            sizes[0] = 0
            body = int(sizes.argmax())
            for kk in range(1, n + 1):
                comp = lab == kk
                glows = bool((comp & (g[..., 3] > 0)).any())
                lumk = c[..., :3].astype(np.int32).sum(-1) // 3
                dark = float((comp & (lumk < 45)).sum()) / float(sizes[kk])
                if kk != body and ((sizes[kk] <= 10 and not glows) or (sizes[kk] <= 3 and pin_specks == 0) or (sizes[kk] <= 30 and dark >= 0.8 and not glows)):  # + an outline remnant without its fill (a black dash above the head)  # a 1-3 px glow dot is a claw tip / arc crumb off the body (pins 103 and 273 have tiny arc pieces of their own: kept)
                    c[comp] = 0
                    stat["specks"] += 1
        g[c[..., 3] == 0] = 0
        fr[:, k * 160:(k + 1) * 160] = c
        gl[:, k * 160:(k + 1) * 160] = g
        _fix_sockets(m, k, c)
    (sd / "seg.json").write_text(json.dumps(m, separators=(",", ":")), encoding="utf-8")
    Image.fromarray(fr).save(sd / "frames.png")
    Image.fromarray(gl).save(sd / "glow.png")
    return stat


def _fix_sockets(m: dict, k: int, c) -> None:
    """After pixels were removed from frame k: any socket now more than 2 px from the body is re-derived from the cleaned silhouette with r15's own formulas (the halo snapped onto the body)."""
    import numpy as np
    mask = c[..., 3] > 0
    ys, xs = np.where(mask)
    sk = m["sockets"][k]
    bad = False
    for key, v in sk.items():
        if key == "feet":
            continue
        if float(np.hypot(xs - v[0], ys - v[1]).min()) > 2.0:
            bad = True
    if not bad:
        return
    hp, _ = cd.snap_on(mask, int(sk["halo"][0]), int(sk["halo"][1]))
    new = cd.silhouette_sockets(c, (int(hp[0]), int(hp[1])))
    for key, v in sk.items():
        if key == "feet":
            continue
        if float(np.hypot(xs - v[0], ys - v[1]).min()) > 2.0:
            sk[key] = [int(new[key][0]), int(new[key][1])]


def _drop_arc(sd: Path, frames: list[int]) -> None:
    """The chain stamped the pinned arc where the head is not (plunge recover 0-6: a floating 11 px cluster right of the face, tracker snap 51 px): drop every small floating component and
    its glow on those frames (the arc comes back on the frames where it sits over the head) and snap the head / halo sockets onto the body."""
    import numpy as np
    from PIL import Image
    m = json.loads((sd / "seg.json").read_text(encoding="utf-8"))
    fr = np.array(Image.open(sd / "frames.png").convert("RGBA"))
    gl = np.array(Image.open(sd / "glow.png").convert("RGBA"))
    for k in frames:
        c = fr[:, k * 160:(k + 1) * 160].copy()
        fl = cd.floating_pixels(c)
        lab, n = cd.components(fl)
        for kk in range(1, n + 1):
            if int((lab == kk).sum()) <= 30:
                c[lab == kk] = 0
        fr[:, k * 160:(k + 1) * 160] = c
        g = gl[:, k * 160:(k + 1) * 160]
        g[c[..., 3] == 0] = 0
        gl[:, k * 160:(k + 1) * 160] = g
        _fix_sockets(m, k, c)
    (sd / "seg.json").write_text(json.dumps(m, separators=(",", ":")), encoding="utf-8")
    Image.fromarray(fr).save(sd / "frames.png")
    Image.fromarray(gl).save(sd / "glow.png")


def _flag_glow(sd: Path, pins: tuple[int, int]) -> None:
    """Glow = what r15's glow sheet holds on a drawing: the halo arc (A's chain stamps it and flags it) and, where the pinned ends carry them, the CLAWS (the parry tell
    tints the glow layer: claws gold from tick 14 of the plunge coil). The claw pixels are carried from the nearest pinned drawing by DIS optical flow (each glow
    pixel moves with the flow of the body part it sits on); A's own glow stays, these are ADDED."""
    import cv2
    import numpy as np
    from PIL import Image
    at = cd.atlas()
    m = json.loads((sd / "seg.json").read_text(encoding="utf-8"))
    fr = np.array(Image.open(sd / "frames.png").convert("RGBA"))
    gl = np.array(Image.open(sd / "glow.png").convert("RGBA"))
    px = [_claw_pixels(pins[0]), _claw_pixels(pins[1])]
    cells = [at.cell(pins[0]), at.cell(pins[1])]
    n = m["n"]
    dis = cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_MEDIUM)

    def gray(c):
        lum = (c[..., :3].astype(np.float32) @ np.array([0.299, 0.587, 0.114], np.float32))
        return np.where(c[..., 3] > 0, lum + 20.0, 0.0).clip(0, 255).astype(np.uint8)

    for k in range(n):
        c = fr[:, k * 160:(k + 1) * 160]
        t = (k + 1) / (n + 1)
        src = 0 if (t <= 0.5 and px[0] is not None) or px[1] is None else 1
        if px[src] is None:
            continue
        flow = dis.calc(gray(cells[src]), gray(c), None)
        a = c[..., 3] > 0
        mask = np.zeros(a.shape, bool)
        for x, y in px[src]:
            fx, fy = flow[y, x]
            tx, ty = int(round(x + fx)), int(round(y + fy))
            if 0 <= ty < a.shape[0] and 0 <= tx < a.shape[1] and a[ty, tx] and tuple(int(v) for v in c[ty, tx, :3]) in GLOWCOLS:
                mask[ty, tx] = True  # one pixel per carried pixel (a 2x2 splat made 2 px runs: the pixel-step lint reads those as a resample)
        z = gl[:, k * 160:(k + 1) * 160].copy()
        z[mask] = c[mask]
        if int((z[..., 3] > 0).sum()) < 5:  # no pinned halo to follow (r15 has none on this pose): the arc the model drew itself, floating near the halo socket
            hx, hy = m["sockets"][k]["halo"]
            box = np.zeros(a.shape, bool)
            box[max(0, hy - 18):hy + 19, max(0, hx - 26):hx + 27] = True
            col = np.zeros(a.shape, bool)
            for cc in GLOWCOLS:
                col |= (c[..., 0] == cc[0]) & (c[..., 1] == cc[1]) & (c[..., 2] == cc[2])
            fl = cd.floating_pixels(c) & box & col
            z[fl] = c[fl]
        gl[:, k * 160:(k + 1) * 160] = z
    Image.fromarray(gl).save(sd / "glow.png")


def _refs_seg(sid: str, spec: dict, phase: str, form: str) -> dict:
    """A segment of r15 drawings only (n = 0, no frames.png / glow.png: F's builder allows it): r15's own consecutive drawings between two new hops."""
    refs, holds = spec["refs"], spec["holds"]
    assert len(refs) == len(holds)
    d = OUT / phase / sid
    d.mkdir(parents=True, exist_ok=True)
    for f in ("frames.png", "glow.png", "sheet3x.png", "sequence_strip.png"):
        (d / f).unlink(missing_ok=True)
    meta = {"id": sid, "clip": spec["clip"], "form": form, "cell": [160, 128], "anchor": [79, 122], "n": 0, "pin_first": refs[0], "pin_last": refs[-1],
            "sequence": [{"ref": r} for r in refs], "holds": holds, "hold_range": spec.get("hold_range"), "sockets": [], "kind": spec.get("kind", "motion"),
            "source": {"tool": "r15 drawings", "cleanup": "none (the r15 atlas's own drawings)"}}
    (d / "seg.json").write_text(json.dumps(meta, separators=(",", ":")), encoding="utf-8")
    return meta


def build_seg(sid: str, spec: dict, phase: str = "fall", form: str = FORM) -> dict:
    if spec.get("refs"):
        return _refs_seg(sid, spec, phase, form)
    j = JOBS[spec["take"]]
    if spec.get("even"):
        spec = {**spec, "keep": even_keep(spec["take"], int(spec["even"]))}
        print(sid, "even keep", spec["keep"])
    d = subset(spec["take"], spec["keep"], sid)
    n = len(spec["keep"])
    pp = spec.get("pp", False)
    opts: dict[str, str] = {"take-name": spec["take"], "seed": str(j["seed"]), "job": j["job"], "kind": spec.get("kind", "motion")}
    if not pp:
        holds = spec["holds"]  # the two ends' holds + the total; the new drawings share the rest (A's chain may merge identical neighbours)
        opts["end-holds"] = f"{holds[0]},{holds[-1]}"
        opts["ticks"] = str(spec.get("ticks", sum(holds)))
    else:
        opts["ticks"] = str(spec["ticks"])
    if spec.get("hold_range"):
        opts["hold-range"] = ",".join(map(str, spec["hold_range"]))
    meta = cd.build_segment(d, sid, spec["clip"], form, spec["pins"][0], spec["pins"][1], opts, OUT)
    sd = OUT / phase / sid
    if pp:  # forward then back: ref, n0..n(k-1), n(k-2)..n0, ref
        k = meta["n"]
        seq = [{"ref": spec["pins"][0]}] + [{"new": i} for i in range(k)] + [{"new": i} for i in range(k - 2, -1, -1)] + [{"ref": spec["pins"][1]}]
        meta["sequence"] = seq
        e0, e1 = spec.get("ends", (0, 0))
        meta["holds"] = ([e0] + spread(int(spec["ticks"]) - e0 - e1, len(seq) - 2) + [e1]) if e0 else spread(int(spec["ticks"]), len(seq))
        (sd / "seg.json").write_text(json.dumps(meta, separators=(",", ":")), encoding="utf-8")
    if spec.get("glow", phase == "fall"):  # every Fall pin has its halo arc; the plunge pins also carry the claws
        _flag_glow(sd, tuple(spec["pins"]))
    if spec.get("nohalo_from") is not None:  # the far pin has no halo (r15 draws none on the rear): erase the stamped arc from this new frame on
        _erase_halo(sd, int(spec["nohalo_from"]))
    if spec.get("droparc"):
        _drop_arc(sd, list(spec["droparc"]))
    st = _tidy(sd, tuple(spec["pins"]))
    if st["junk_px"] or st["specks"]:
        print(f"  tidy {sid}: ring stamps {st['stamped']} (match {st.get('fracs')}), junk px {st['junk_px']}, specks {st['specks']}")
    cd.sheet(sd)
    cd.strip_png(sd)
    return meta


def build_clip(clip: str, spec: dict, phase: str = "fall", form: str = FORM) -> None:
    if not spec["segs"]:  # an ext-only clip: r15's own tick map + the loop (F's builder)
        d = OUT / phase
        d.mkdir(parents=True, exist_ok=True)
        cj = {"clip": clip, "form": form, "segments": [], "ext": spec["ext"]}
        (d / f"{clip}.clip.json").write_text(json.dumps(cj, separators=(",", ":")), encoding="utf-8")
        return
    p = cd.write_clip(clip, form, spec["segs"], None, spec.get("loop", False), spec.get("kind", "motion"), OUT)
    cj = json.loads(p.read_text())
    starts, cum = [0], 0
    prev = None
    for sid in spec["segs"]:  # a key pose shared at a join (merged entry) starts at the PREVIOUS segment's last entry, not at the nominal segment start
        sj = json.loads((OUT / phase / sid / "seg.json").read_text(encoding="utf-8"))
        if prev is not None:
            starts.append(cum - (prev["holds"][-1] if prev["sequence"][-1] == sj["sequence"][0] else 0))
        cum += sum(sj["holds"])
        prev = sj
    cj.setdefault("r16", {})["starts"] = starts
    if spec.get("r16"):
        cj["r16"].update(spec["r16"])
    if spec.get("ext"):
        cj["ext"] = spec["ext"]
    p.write_text(json.dumps(cj, separators=(",", ":")), encoding="utf-8")


if __name__ == "__main__":
    referenced = {x for c in CLIPS.values() for x in c["segs"] + ([c["ext"]] if c.get("ext") else [])}
    want = sys.argv[1:] or [x for x in SEGS if x in referenced]
    for sid in want:
        m = build_seg(sid, SEGS[sid])
        print(sid, "n", m["n"], "ticks", sum(m["holds"]), "seq", len(m["sequence"]))
    for c, s in CLIPS.items():
        if all((OUT / "fall" / x / "seg.json").exists() for x in s["segs"] + ([s["ext"]] if s.get("ext") else [])):
            build_clip(c, s)
    if not sys.argv[1:]:  # drop folders no clip references any more (F's checker owns a clean src)
        import shutil
        for d in (OUT / "fall").iterdir():
            if d.is_dir() and d.name not in referenced and d.name.startswith(("fall_", "cl_")):  # only M's own folders (A's glide_loop / crawl_loop live beside them)
                shutil.rmtree(d)
