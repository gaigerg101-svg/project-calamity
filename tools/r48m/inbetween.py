"""Run 48 M item 2: stage a big adjacent-drawing jump (X -> Y, both drawings already in the game: r15 or the Run 47 extension) through ONE more
in-between: one `animate_image_pixminimax` call pinned on X (first frame) and Y (last frame), the frame at the middle of the pose change kept,
cleaned with Run 47's chain (A's tools/r47/clean_desire.py helpers: look C's ramp of the segment, alpha 0/255, specks, debris, X's halo arc stamped
at the mid-point of X's and Y's halo sockets = the glow layer, the 1 px outline) and inserted into the segment folder between X and Y.

  python tools/r48m/inbetween.py pins <take> <X> <Y>                       the two drawings as PNGs to upload (assets/wip/r48m/pins/<take>_a|b.png)
  python tools/r48m/inbetween.py add <take> <job> <X> <Y> <seed> "<what>"  record the job in tools/r48m/jobs.json
  python tools/r48m/inbetween.py fetch <take> [...]                         download the job's frames (no key) to assets/wip/r48m/takes/<take>/f<i>.png
  python tools/r48m/inbetween.py pick <take>                               every model frame's meter step from X and to Y + a 3x sheet (proofs/r48/m/takes/<take>.png)
  python tools/r48m/inbetween.py insert <take> <phase>/<seg> <pos> <holds> [--frame=i]
        the cleaned frame (default: the most central) appended to the segment as new drawing n, sequence entry inserted before index <pos>,
        the segment's holds replaced by <holds> (a,b,c,...; the sum must not change: timing never changes; --delta=1 when a neighbour segment gives the tick)
  python tools/r48m/inbetween.py holds <phase>/<seg> <old holds> <new holds>   re-time the neighbour that gave the tick (asserts the old holds)
  python tools/r48m/inbetween.py repick <take> <phase>/<seg> <k,k> <frame,frame>    a hop's in-betweens re-drawn from a take pinned on the hop's ends
        (no tick to spare for one more drawing: the same count, closer to equal pose steps; timing unchanged)
Atlas indices are read from the BUILT extension (python tools/r47f/extend_atlas.py build first)."""
from __future__ import annotations

import json
import sys
import urllib.request
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/r47"))
sys.path.insert(0, str(ROOT / "tools/r47f"))
sys.path.insert(0, str(ROOT / "tools/r46"))
import clean_desire as cd  # noqa: E402
import fluid_meter as fm  # noqa: E402
from clip_check import Sheets  # noqa: E402

WIP = ROOT / "assets/wip/r48m"
SRC = ROOT / "assets/bosses/desire_r47/src"
JOBS = Path(__file__).parent / "jobs.json"
CW, CH = 160, 128


def _jobs() -> dict:
    return json.loads(JOBS.read_text(encoding="utf-8")) if JOBS.exists() else {}


def _sheets() -> Sheets:
    return Sheets(ROOT / "assets/bosses/desire_r47")


def sockets_of(sh: Sheets, idx: int) -> dict:
    return {k: [int(v[0]), int(v[1])] for k, v in sh.sockets(idx).items() if isinstance(v, (list, tuple)) and len(v) == 2}


def cmd_pins(take: str, x: int, y: int) -> None:
    sh = _sheets()
    d = WIP / "pins"
    d.mkdir(parents=True, exist_ok=True)
    for tag, i in (("a", x), ("b", y)):
        Image.fromarray(sh.cell(i)).save(d / f"{take}_{tag}.png")
    print(d / f"{take}_a.png", d / f"{take}_b.png")


def cmd_add(take: str, job: str, x: int, y: int, seed: int, what: str) -> None:
    j = _jobs()
    j[take] = {"job": job, "frames": 8, "tool": "animate_image_pixminimax", "first": x, "last": y, "seed": seed, "what": what}
    JOBS.write_bytes((json.dumps(j, indent=1) + "\n").encode("utf-8"))


def _get(url: str, dst: Path) -> int:
    try:
        with urllib.request.urlopen(url, timeout=40) as r:
            dst.write_bytes(r.read())
            return 200
    except Exception as e:  # 423 = not ready
        return getattr(e, "code", 0) or 0


def cmd_fetch(take: str) -> str:
    j = _jobs()[take]
    n = j["frames"] + 1
    d = WIP / "takes" / take
    d.mkdir(parents=True, exist_ok=True)
    got = 0
    for i in range(n):
        if _get(f"https://api.pixellab.ai/mcp/images/{j['job']}/download?index={i}", d / f"f{i}.png") == 200:
            got += 1
        elif i == 0:
            return f"{take}: not ready"
    return f"{take}: {got}/{n} frames"


def _frames(take: str) -> list[np.ndarray]:
    d = WIP / "takes" / take
    out = []
    i = 0
    while (d / f"f{i}.png").exists():
        out.append(cd.place(Image.open(d / f"f{i}.png"), (0, 0)))
        i += 1
    return out


def _ramp_for(seg_dir: Path | None, sh: Sheets, x: int, y: int) -> np.ndarray:
    if seg_dir is not None:
        r = json.loads((seg_dir / "seg.json").read_text(encoding="utf-8")).get("source", {}).get("ramp")
        if r:
            return np.array(r, np.int32)
    return cd.ramp_from([sh.cell(x), sh.cell(y)])


def clean(a: np.ndarray, sh: Sheets, x: int, y: int, ramp: np.ndarray, t: float = 0.5) -> tuple[np.ndarray, np.ndarray, dict, list[str]]:
    """One model frame -> (cell, glow, sockets, notes), Run 47's chain on look C's ramp. `t` = where the frame sits between X (0) and Y (1): the halo
    and the sockets are placed there (0.5 for one in-between; 1/3 and 2/3 for a hop re-picked with two)."""
    notes: list[str] = []
    a = cd.snap_frame(a, ramp)
    a = cd.specks_and_holes(a)
    a, dropped = cd.drop_debris(a, 16)
    if dropped:
        notes.append(f"debris {dropped} px dropped")
    sx, sy = sockets_of(sh, x), sockets_of(sh, y)
    for k in cd.SOCKET_KEYS:  # an r15 drawing without a socket (the r20b rear set has fewer): take the other end's
        if k not in sx and k in sy:
            sx[k] = sy[k]
        if k not in sy and k in sx:
            sy[k] = sx[k]
    mid = (sx["halo"][0] + (sy["halo"][0] - sx["halo"][0]) * t, sx["halo"][1] + (sy["halo"][1] - sx["halo"][1]) * t)
    glow = np.zeros_like(a)

    def arc_of(i: int) -> np.ndarray:
        """The drawing's halo: A's find_arc (an arc <= 45 px), else the arc-coloured components centred within 14 px of its halo socket
        (r15's body-drawn RINGS are 46-48 px: find_arc misses them), each <= 80 px."""
        c = sh.cell(i)
        h0 = sockets_of(sh, i).get("halo")
        if h0 is None:
            return np.zeros(c.shape[:2], bool)
        f = cd.find_arc(c, (float(h0[0]), float(h0[1])), 22.0)
        if f is not None:
            return f
        lab, n, near_other = cd._arc_components(c)
        out = np.zeros(c.shape[:2], bool)
        for k in range(1, n + 1):
            comp = lab == k
            yy, xx = np.where(comp)
            if 6 <= len(xx) <= 80 and np.hypot(xx.mean() - h0[0], yy.mean() - h0[1]) <= 14 and float((comp & near_other).sum()) / len(xx) <= 0.55:
                out |= comp  # a ring clear of the hair and skin, never a lock of hair the same colour
        return out

    ax, ay = arc_of(x), arc_of(y)
    src = x if ax.sum() >= ay.sum() else y  # the end with the fuller halo is stamped
    if ax.any() or ay.any():
        # the model's own halo arc goes; the pinned drawing's arc is stamped at the mid-point (below)
        arc = cd.find_arc(a, mid, 22.0)
        if arc is not None:
            a[arc] = 0
            notes.append(f"model arc erased ({int(arc.sum())} px)")
        fl = cd.floating_pixels(a)
        if fl.any():
            ys, xs = np.where(fl)
            near = np.hypot(xs - mid[0], ys - mid[1]) <= 24
            a[ys[near], xs[near]] = 0
    else:
        notes.append("no arc found on either end (a ring off the halo socket): the model's own ring kept, snapped to the ramp")
    keep_ring = np.zeros(a.shape[:2], bool)
    if not (ax.any() or ay.any()):
        # the model's ring is 1 px thick: the outline pass would turn all of it dark; its arc-coloured floating pixels near the head are kept as drawn
        lab_r, n_r, _ = cd._arc_components(a)
        fl_r = cd.floating_pixels(a)
        for k in range(1, n_r + 1):
            comp = lab_r == k
            yy, xx = np.where(comp)
            if 4 <= len(xx) <= 90 and (comp & fl_r).sum() >= 0.5 * len(xx) and np.hypot(xx.mean() - mid[0], yy.mean() - mid[1]) <= 34:
                keep_ring |= comp
    g = sh.cell(src, True)
    body_src = sh.cell(src)
    hs = sockets_of(sh, src)["halo"]
    dx, dy = int(round(mid[0] - hs[0])), int(round(mid[1] - hs[1]))
    gy, gx = np.where(g[..., 3] > 0)
    inbox = (np.abs(gx - hs[0]) <= cd.HALO_BOX[0] + 2) & (np.abs(gy - hs[1]) <= cd.HALO_BOX[1] + 2)
    if (~inbox).any():
        notes.append(f"{int((~inbox).sum())} glow px outside the halo box not stamped (claws?)")
    stamp = (ax if src == x else ay).copy()
    stamp[gy[inbox], gx[inbox]] = True
    arcmask = np.zeros(g.shape[:2], bool)
    for yy, xx in zip(*np.where(stamp)):
        ty, tx = yy + dy, xx + dx
        if 0 <= ty < CH and 0 <= tx < CW:
            a[ty, tx, :3] = body_src[yy, xx, :3]
            a[ty, tx, 3] = 255
            arcmask[ty, tx] = True
            if g[yy, xx, 3] > 0:
                glow[ty, tx] = a[ty, tx]
    fl = cd.floating_pixels(a) & ~arcmask  # after the stamp: a remnant of the model's own ring beside it goes (floating, near the halo)
    if fl.any():
        lab2, n2 = cd.components(fl)
        for k in range(1, n2 + 1):
            comp = lab2 == k
            yy, xx = np.where(comp)
            if len(xx) <= 12 and np.hypot(xx.mean() - mid[0], yy.mean() - mid[1]) <= 34:
                a[comp] = 0
    claw_ref = np.zeros(a.shape[:2], bool)
    for i in (x, y):
        gi = sh.cell(i, True)[..., 3] > 0
        hi = sockets_of(sh, i).get("halo") or sockets_of(sh, src)["halo"]
        yy, xx = np.where(gi)
        far = (np.abs(xx - hi[0]) > cd.HALO_BOX[0] + 2) | (np.abs(yy - hi[1]) > cd.HALO_BOX[1] + 2)
        claw_ref[yy[far], xx[far]] = True
    if claw_ref.any():
        # the ends' glow outside the halo box = the CLAWS' gold tell (the plunge family): this drawing's glow-colour pixels on its silhouette edge within
        # 2 px of the ends' claw glow (the tips), as Run 47's _flag_glow did
        isg = np.zeros(a.shape[:2], bool)
        for c in cd.GLOW_COLS:
            isg |= np.all(a[..., :3] == np.array(c), -1)
        isg &= (a[..., 3] > 0) & ~arcmask
        ys, xs = np.where(claw_ref)
        win = np.zeros_like(isg)
        win[max(0, ys.min() - 3):ys.max() + 4, max(0, xs.min() - 3):xs.max() + 4] = True
        op = np.pad(a[..., 3] > 0, 1)
        edge = (a[..., 3] > 0) & (~op[:-2, 1:-1] | ~op[2:, 1:-1] | ~op[1:-1, :-2] | ~op[1:-1, 2:])
        want = 5  # the clip check's rule: >= half the smaller pinned end's glow (Run 47's plunge recover ends: 11 -> 5)
        sel = np.zeros_like(isg)
        for d in (2, 3):  # the tips only (glow colour on the silhouette edge, near where the ends glow): never a lock of ivory hair inside the body
            near = claw_ref.copy()
            for _ in range(d):
                near = cd._dil8(near)
            sel = isg & near & win & edge
            if sel.sum() >= want:
                break
        if sel.sum() < want:
            # too few tips: the end with more out-of-box glow is STAMPED onto this drawing at the shift that best lays its silhouette on this one (+-6 px),
            # its glow pixels' own colours, only onto opaque pixels (a stamp, as the halo is; Run 47's plunge recover glows 7 px at the head ornament)
            ends = []
            for i in (x, y):
                gi = sh.cell(i, True)[..., 3] > 0
                ends.append((int((gi & claw_ref).sum()), i))
            _, e = max(ends)
            ce, ge = sh.cell(e), sh.cell(e, True)
            me, ma = ce[..., 3] > 0, a[..., 3] > 0
            best, bd = -1, (0, 0)
            for oy in range(-6, 7):
                for ox in range(-6, 7):
                    sh_m = np.zeros_like(me)
                    sh_m[max(0, oy):CH + min(0, oy), max(0, ox):CW + min(0, ox)] = me[max(0, -oy):CH - max(0, oy), max(0, -ox):CW - max(0, ox)]
                    sc = int((sh_m & ma).sum())
                    if sc > best:
                        best, bd = sc, (ox, oy)
            yy, xx = np.where((ge[..., 3] > 0) & claw_ref)
            sel = np.zeros_like(isg)
            ma1 = cd._dil8(ma)  # on the body or touching it (the ornament's tip may sit 1 px past this drawing's edge)
            for y0, x0 in zip(yy, xx):
                ty, tx = y0 + bd[1], x0 + bd[0]
                if 0 <= ty < CH and 0 <= tx < CW and ma1[ty, tx]:
                    a[ty, tx, :3] = ge[y0, x0, :3]
                    a[ty, tx, 3] = 255
                    sel[ty, tx] = True
            notes.append(f"glow stamped from {sh.names[e]} at shift {bd}")
        glow[sel] = a[sel]
        notes.append(f"{int(sel.sum())} claw glow px flagged")
    prot = glow[..., 3] > 0
    a = cd.outline_pass(a, cd.OUTLINE, protect=arcmask | prot | keep_ring)  # never outline the arc, a glowing claw tip or the model's own ring
    glow[prot] = a[prot]
    m = a[..., 3] > 0
    sk: dict = {}
    for k in cd.SOCKET_KEYS:
        px = sx[k][0] + (sy[k][0] - sx[k][0]) * t
        py = sx[k][1] + (sy[k][1] - sx[k][1]) * t
        if k == "halo":
            sk[k] = [int(round(mid[0])), int(round(mid[1]))]
            sk[k], _ = cd.snap_on(arcmask if arcmask.any() else m, sk[k][0], sk[k][1])
            continue
        sk[k], _ = cd.snap_on(m, int(round(px)), int(round(py)))
    sk["feet"] = [int(round(sx["feet"][0] + (sy["feet"][0] - sx["feet"][0]) * t)), int(round(sx["feet"][1] + (sy["feet"][1] - sx["feet"][1]) * t))]
    return a, glow, sk, notes


def _xy(j: dict, sh: Sheets) -> tuple[int, int]:
    """The take's two pinned drawings: by NAME when the job records one (atlas indices shift when an earlier segment gains a drawing)."""
    out = []
    for k in ("first", "last"):
        nm = j.get(k + "_name")
        out.append(sh.names.index(nm) if nm else int(j[k]))
    return out[0], out[1]


def pose(a: np.ndarray, b: np.ndarray) -> float:
    """The POSE part of a step: 1 - IoU of the two silhouettes at the best +-4 px shift (the meter's % also counts every re-drawn texture pixel)."""
    ma, mb = fm._mask(a), fm._mask(b)
    h, w = ma.shape
    best = 1.0
    for dy in range(-4, 5):
        for dx in range(-4, 5):
            t = np.zeros_like(mb)
            t[max(0, dy):min(h, h + dy), max(0, dx):min(w, w + dx)] = mb[max(0, -dy):min(h, h - dy), max(0, -dx):min(w, w - dx)]
            u = (ma | t).sum()
            best = min(best, 1 - (ma & t).sum() / u if u else 0.0)
    return float(best)


def _score(sh: Sheets, x: int, y: int, cells: list[np.ndarray]) -> list[tuple[int, float, float]]:
    """(frame, pose step from X, pose step to Y): the pick is the frame with the smallest larger half (the most central POSE)."""
    cx, cy = sh.cell(x), sh.cell(y)
    return [(i, pose(cx, c), pose(c, cy)) for i, c in enumerate(cells)]


def cmd_pick(take: str) -> int:
    j = _jobs()[take]
    sh = _sheets()
    x, y = _xy(j, sh)
    ramp = _ramp_for(None, sh, x, y)
    raw = _frames(take)
    cells = [clean(f, sh, x, y, ramp)[0] for f in raw[1:]]
    rows = _score(sh, x, y, cells)
    dxy = pose(sh.cell(x), sh.cell(y))
    best = min(rows, key=lambda r: max(r[1], r[2]))
    print(f"{take}: {x} -> {y} pose step {dxy:.2f}")
    for i, a, b in rows:
        print(f"  frame {i + 1}: from X {a:.2f}  to Y {b:.2f}{'   <- most central' if i == best[0] else ''}")
    # a 3x sheet: X, every cleaned frame, Y
    seq = [sh.cell(x)] + cells + [sh.cell(y)]
    lab = [f"X {x}"] + [f"f{i + 1} {a:.2f}/{b:.2f}" for i, a, b in rows] + [f"Y {y}"]
    sc = 3
    im = Image.new("RGBA", (len(seq) * CW * sc, CH * sc + 14), (38, 46, 74, 255))
    dr = ImageDraw.Draw(im)
    for k, c in enumerate(seq):
        im.alpha_composite(Image.fromarray(c).resize((CW * sc, CH * sc), Image.NEAREST), (k * CW * sc, 14))
        dr.text((k * CW * sc + 3, 1), lab[k], fill=(255, 255, 255, 255))
    out = ROOT / "proofs/r48/m/takes" / f"{take}.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    im.convert("RGB").save(out)
    print("  sheet", out)
    return best[0] + 1


def cmd_holds(seg: str, old: list[int], new: list[int]) -> None:
    """Re-time one segment (the tick an insert took from a neighbour segment): asserts the old holds (one site)."""
    sd = SRC / seg
    m = json.loads((sd / "seg.json").read_text(encoding="utf-8"))
    if m["holds"] == new:
        print(f"{seg}: holds already {new}")
        return
    assert m["holds"] == old, f"{seg}: holds {m['holds']} are not {old}"
    assert len(new) == len(old) and min(new) >= 1
    m["holds"] = new
    (sd / "seg.json").write_bytes(json.dumps(m, separators=(",", ":")).encode("utf-8"))
    print(f"{seg}: holds {old} -> {new}")


def cmd_insert(take: str, seg: str, pos: int, holds: list[int], frame: int | None, delta: int = 0) -> None:
    j = _jobs()[take]
    sh = _sheets()
    x, y = _xy(j, sh)
    sd = SRC / seg
    m = json.loads((sd / "seg.json").read_text(encoding="utf-8"))
    raw = _frames(take)
    ramp = _ramp_for(sd, sh, x, y)
    if frame is None:
        cells = [clean(f, sh, x, y, ramp)[0] for f in raw[1:]]
        rows = _score(sh, x, y, cells)
        frame = min(rows, key=lambda r: max(r[1], r[2]))[0] + 1
    cell, glow, sk, notes = clean(raw[frame], sh, x, y, ramp)
    assert sum(holds) == sum(m["holds"]) + delta, f"holds {holds} sum {sum(holds)}, the segment holds {sum(m['holds'])} + {delta} (timing never changes)"
    assert len(holds) == len(m["sequence"]) + 1, f"{len(holds)} holds for {len(m['sequence']) + 1} entries"
    assert min(holds) >= 1
    n = int(m["n"])
    for name, arr in (("frames.png", cell), ("glow.png", glow)):
        p = sd / name
        old = np.array(Image.open(p).convert("RGBA")) if p.exists() and n > 0 else np.zeros((CH, 0, 4), np.uint8)
        assert old.shape[1] == CW * n, f"{p}: {old.shape[1]} px wide for n={n}"
        Image.fromarray(np.concatenate([old, arr], axis=1), "RGBA").save(p)
    m["n"] = n + 1
    m["sequence"].insert(pos, {"new": n})
    m["holds"] = holds
    m.setdefault("sockets", []).append(sk)
    m.setdefault("r48_inserts", []).append({"new": n, "between": [x, y], "take": take, "job": j["job"], "frame": frame, "seed": j["seed"],
                                           "tool": "animate_image_pixminimax", "cleanup": "tools/r48m/inbetween.py (clean_desire helpers)", "notes": notes})
    (sd / "seg.json").write_bytes(json.dumps(m, separators=(",", ":")).encode("utf-8"))
    print(f"{seg}: new drawing {n} (take {take} frame {frame}) inserted at {pos}; holds {holds}; {'; '.join(notes) or 'clean'}")


def cmd_repick(take: str, seg: str, ks: list[int], frames: list[int]) -> None:
    """A HOP re-picked: the segment's new drawings ks (in sequence order, the hop's in-betweens) are replaced by the take's frames (pinned on the hop's two
    ends), each cleaned at its own t = its pose position between the ends; timing, sequence and holds unchanged."""
    j = _jobs()[take]
    sh = _sheets()
    x, y = _xy(j, sh)
    sd = SRC / seg
    m = json.loads((sd / "seg.json").read_text(encoding="utf-8"))
    raw = _frames(take)
    ramp = _ramp_for(sd, sh, x, y)
    body = np.array(Image.open(sd / "frames.png").convert("RGBA"))
    glw = np.array(Image.open(sd / "glow.png").convert("RGBA"))
    cx, cy = sh.cell(x), sh.cell(y)
    assert len(ks) == len(frames)
    for k, f in zip(ks, frames):
        c0 = clean(raw[f], sh, x, y, ramp)[0]
        a_, b_ = pose(cx, c0), pose(c0, cy)
        t = a_ / (a_ + b_) if a_ + b_ > 0 else 0.5
        cell, glow, sk, notes = clean(raw[f], sh, x, y, ramp, t)
        body[:, k * CW:(k + 1) * CW] = cell
        glw[:, k * CW:(k + 1) * CW] = glow
        m["sockets"][k] = sk
        m.setdefault("r48_repicks", []).append({"new": k, "hop": [x, y], "take": take, "job": j["job"], "frame": f, "t": round(t, 2), "seed": j["seed"],
                                               "tool": "animate_image_pixminimax", "cleanup": "tools/r48m/inbetween.py (clean_desire helpers)", "notes": notes})
        print(f"{seg}: new drawing {k} <- take {take} frame {f} (t {t:.2f}); {'; '.join(notes) or 'clean'}")
    Image.fromarray(body, "RGBA").save(sd / "frames.png")
    Image.fromarray(glw, "RGBA").save(sd / "glow.png")
    (sd / "seg.json").write_bytes(json.dumps(m, separators=(",", ":")).encode("utf-8"))


def main(argv: list[str]) -> int:
    if len(argv) < 3:
        print(__doc__)
        return 64
    c = argv[1]
    opts = dict(a[2:].split("=", 1) for a in argv[2:] if a.startswith("--") and "=" in a)
    pos = [a for a in argv[2:] if not a.startswith("--")]
    if c == "pins":
        cmd_pins(pos[0], int(pos[1]), int(pos[2]))
    elif c == "add":
        cmd_add(pos[0], pos[1], int(pos[2]), int(pos[3]), int(pos[4]), pos[5])
    elif c == "fetch":
        for t in pos:
            print(cmd_fetch(t))
    elif c == "pick":
        for t in pos:
            cmd_pick(t)
    elif c == "insert":
        cmd_insert(pos[0], pos[1], int(pos[2]), [int(v) for v in pos[3].split(",")], int(opts["frame"]) if "frame" in opts else None, int(opts.get("delta", "0")))
    elif c == "repick":
        cmd_repick(pos[0], pos[1], [int(v) for v in pos[2].split(",")], [int(v) for v in pos[3].split(",")])
    elif c == "holds":
        cmd_holds(pos[0], [int(v) for v in pos[1].split(",")], [int(v) for v in pos[2].split(",")])
    else:
        print(__doc__)
        return 64
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
