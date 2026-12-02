#!/usr/bin/env python3
"""move_proof: onion-skin filmstrips for animation review (night 01 section 11 and 12.2).

  from move_proof import onion_skin
  onion_skin(anim, attack_dict_or_None, Path("proofs/n1/x/onion_slash_1.png"))

One PNG per move, built so a reviewer can see ARCS, which a single still cannot show:
  * top panel (x4): every drawing overlaid. Earlier drawings are dithered ghosts (checkerboard,
    one colour per drawing from cool to warm), strike/contact drawings are drawn solid, the last
    drawing sits on top. The weapon tip trail is a bright polyline with a dot on every drawing,
    hand_r is a cyan dot, feet a green tick, hit rects (active frames) magenta outlines, the
    anchor a white cross on the ground line.
  * bottom panel (x2): the drawings in playback order with their tick range and tags.
Proof images only: they are never imported into the game, so the x4 / x2 nearest-neighbour scale
does not touch the zero-mixel rules.

CLI: python tools/move_proof.py SPRITE.json [--anim NAME] [--attacks data/attacks] [--out DIR]
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))

BG = (24, 20, 36, 255)
GROUND = (70, 62, 96, 255)
STRIKE_TAGS = {"strike", "smear", "contact"}


def _ramp(n: int) -> list[tuple[int, int, int]]:
    """cool -> warm ghost colours, one per drawing."""
    out = []
    for i in range(max(n, 1)):
        t = i / max(n - 1, 1)
        out.append((int(90 + 160 * t), int(150 + 40 * (1 - abs(t - 0.5) * 2)), int(255 - 190 * t)))
    return out


def _edge(mask: np.ndarray) -> np.ndarray:
    p = np.pad(mask, 1)
    inner = p[1:-1, 1:-1] & p[:-2, 1:-1] & p[2:, 1:-1] & p[1:-1, :-2] & p[1:-1, 2:]
    return mask & ~inner


def _compose(body: np.ndarray, weapon: np.ndarray | None, weapon_front: bool) -> np.ndarray:
    if weapon is None:
        return body
    top, bot = (weapon, body) if weapon_front else (body, weapon)
    out = bot.copy()
    m = top[..., 3] > 0
    out[m] = top[m]
    return out


def _paste(canvas: np.ndarray, img: np.ndarray, ox: int, oy: int, mask: np.ndarray | None = None) -> None:
    h, w = img.shape[:2]
    m = (img[..., 3] > 0) if mask is None else (mask & (img[..., 3] > 0))
    ys, xs = np.nonzero(m)
    for y, x in zip(ys.tolist(), xs.tolist()):
        yy, xx = oy + y, ox + x
        if 0 <= yy < canvas.shape[0] and 0 <= xx < canvas.shape[1]:
            canvas[yy, xx] = img[y, x]


def onion_skin(anim: Any, attack: dict[str, Any] | None, out: Path, tier: str | None = None,
               catalog: dict[str, Any] | None = None, scale: int = 4) -> Path:
    """Write the onion-skin PNG for one move and return its path."""
    cw, ch = anim.cell
    ax, ay = anim.anchor
    n = len(anim.drawings)
    wk = None
    if anim.weapon_strips:
        wk = anim.weapon_strips.get(tier or "") or next(iter(anim.weapon_strips.values()))
    cols = _ramp(n)
    # panel A: onion skin at native size, then x scale
    base = np.zeros((ch, cw, 4), np.uint8)
    base[:] = BG
    base[int(round(ay)):, :] = GROUND
    yy, xx = np.mgrid[0:ch, 0:cw]
    checker = ((xx + yy) % 2) == 0
    order = [i for i in range(n)]
    solid = [i for i in order if anim.drawings[i].tags & STRIKE_TAGS]
    for i in order:
        d = anim.drawings[i]
        comp = _compose(d.img, wk[i] if wk else None, d.weapon_front)
        if i in solid:
            continue
        if i == n - 1 and not solid:
            continue
        m = _edge(comp[..., 3] > 0) & (checker if i % 2 == 0 else ~checker)
        col = np.zeros_like(comp)
        col[..., :3] = cols[i]
        col[..., 3] = 255
        _paste(base, col, 0, 0, m)
    for i in solid:
        d = anim.drawings[i]
        comp = _compose(d.img, wk[i] if wk else None, d.weapon_front)
        tinted = comp.copy()
        m = comp[..., 3] > 0
        tinted[m, :3] = (tinted[m, :3].astype(np.int32) * 0.55 + np.array(cols[i]) * 0.45).astype(np.uint8)
        _paste(base, tinted, 0, 0, checker | _edge(m))
    last = anim.drawings[-1] if not solid else anim.drawings[solid[-1]]
    li = n - 1 if not solid else solid[-1]
    _paste(base, _compose(last.img, wk[li] if wk else None, last.weapon_front), 0, 0)
    big = Image.fromarray(base, "RGBA").resize((cw * scale, ch * scale), Image.NEAREST)
    dr = ImageDraw.Draw(big)

    def P(p: tuple[float, float]) -> tuple[float, float]:
        return ((ax + p[0]) * scale + scale / 2, (ay + p[1]) * scale + scale / 2)

    # hit rects of the active frames (local to the anchor, facing right, y up negative)
    if attack:
        for r in (attack.get("hit_rects") or []):
            x0, y0 = P((r[0], r[1]))
            x1, y1 = P((r[0] + r[2], r[1] + r[3]))
            dr.rectangle([x0 - scale / 2, y0 - scale / 2, x1 - scale / 2, y1 - scale / 2], outline=(255, 60, 200, 255))
    tip_name = str((attack or {}).get("tip_socket", "weapon_tip"))
    tips = [d.sockets.get(tip_name) for d in anim.drawings]
    pts = [P(t) for t in tips if t is not None]
    if len(pts) >= 2:
        dr.line(pts, fill=(255, 230, 120, 255), width=2)
    for i, t in enumerate(tips):
        if t is not None:
            x, y = P(t)
            r = 4 if (anim.drawings[i].tags & STRIKE_TAGS) else 2
            dr.ellipse([x - r, y - r, x + r, y + r], outline=(255, 255, 255, 255), fill=cols[i] + (255,))
    for i, d in enumerate(anim.drawings):
        h = d.sockets.get("hand_r")
        if h is not None:
            x, y = P(h)
            dr.ellipse([x - 2, y - 2, x + 2, y + 2], fill=(80, 240, 255, 255))
        for fn in ("foot_l", "foot_r"):
            f = d.sockets.get(fn)
            if f is not None:
                x, y = P(f)
                dr.line([x - 3, y, x + 3, y], fill=(120, 255, 120, 255), width=1)
    x, y = P((0, 0))
    dr.line([x - 6, y, x + 6, y], fill=(255, 255, 255, 255), width=1)
    dr.line([x, y - 6, x, y + 6], fill=(255, 255, 255, 255), width=1)
    # panel B: drawings in playback order, x2, with tick ranges and tags
    s2 = 2
    cell_w, cell_h = cw * s2, ch * s2 + 14
    per_row = max(1, (cw * scale) // cell_w) if cw * scale >= cell_w else 1
    per_row = max(per_row, min(n, 8))
    rows = (n + per_row - 1) // per_row
    strip = Image.new("RGBA", (max(cw * scale, per_row * cell_w), rows * cell_h), BG)
    sd = ImageDraw.Draw(strip)
    t = 0
    first_tick: dict[int, tuple[int, int]] = {}
    for tk, f in enumerate(anim.tick_to_frame):
        a, _ = first_tick.get(f, (tk, tk))
        first_tick[f] = (a, tk)
    for i, d in enumerate(anim.drawings):
        r, c = divmod(i, per_row)
        comp = _compose(d.img, wk[i] if wk else None, d.weapon_front)
        im = Image.fromarray(comp, "RGBA").resize((cw * s2, ch * s2), Image.NEAREST)
        strip.paste(im, (c * cell_w, r * cell_h + 12), im)
        a, b = first_tick.get(i, (0, 0))
        tag = ",".join(sorted(d.tags))
        sd.text((c * cell_w + 2, r * cell_h), f"{i} t{a}-{b} {tag}"[:22], fill=(220, 220, 240, 255))
        t += 1
    w = max(big.width, strip.width)
    title_h = 14
    sheet = Image.new("RGBA", (w, title_h + big.height + strip.height), BG)
    ImageDraw.Draw(sheet).text((2, 1), f"{anim.name}  {n} drawings  {anim.ticks} ticks  (onion x{scale}, strip x{s2})", fill=(255, 255, 255, 255))
    sheet.paste(big, (0, title_h))
    sheet.paste(strip, (0, title_h + big.height))
    out = Path(out)
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.convert("RGB").save(out)
    return out


def fx_fit_strip(anim: Any, attack: dict[str, Any], catalog: dict[str, Any], out: Path, tier: str | None = None,
                 scale: int = 4, base: Path | None = None) -> Path:
    """Day 01 (d1.fx_fit): one panel per tick from the effect's spawn to the last active frame, x`scale`: the hero drawing shown on
    that tick, the effect frame shown on that tick (it stays where it spawned: the chest socket of the spawn drawing + fx_offset),
    the hit rect of that tick (magenta) and the weapon tip (yellow dot). If the strip's tick count is not the AttackData total
    (art not re-timed yet) ticks are mapped proportionally and the title says so."""
    import motion_check as mc  # type: ignore[import-not-found]
    cw, ch = anim.cell
    ax, ay = anim.anchor
    wk = None
    if anim.weapon_strips:
        wk = anim.weapon_strips.get(tier or "") or next(iter(anim.weapon_strips.values()))
    total = int(attack["startup_f"]) + int(attack["active_f"]) + int(attack["recovery_f"])
    mapped = len(anim.tick_to_frame) != total

    def drawing_at(t: int) -> int:
        if not mapped:
            return anim.tick_to_frame[t]
        return anim.tick_to_frame[min(len(anim.tick_to_frame) - 1, int(t * len(anim.tick_to_frame) / total))]

    entry = catalog.get(str(attack.get("fx_id", "")))
    frames = mc.fx_frames(entry, base or mc.ROOT) if entry else None
    spawn_f = int(attack.get("fx_spawn_f", -1))
    if spawn_f < 0:
        hh = list(attack.get("fx_hit_f") or [])
        spawn_f = max(0, int(attack["startup_f"]) - (int(hh[0]) if hh else 0))
    s0, s1 = int(attack["startup_f"]), int(attack["startup_f"]) + int(attack["active_f"]) - 1
    ticks = list(range(min(spawn_f, s0), s1 + 1))
    pad = 24
    pw, ph = cw + 2 * pad, ch + pad
    panels = []
    sock = str(attack.get("fx_socket", "chest"))
    sp = anim.sock(drawing_at(spawn_f), sock)
    off = attack.get("fx_offset") or [0.0, 0.0]
    for t in ticks:
        canvas = np.zeros((ph, pw, 4), np.uint8)
        canvas[:] = BG
        canvas[pad + int(round(ay)):, :] = GROUND
        di = drawing_at(t)
        d = anim.drawings[di]
        _paste(canvas, _compose(d.img, wk[di] if wk else None, d.weapon_front), pad, pad)
        if frames is not None and sp is not None and t >= spawn_f:
            row = frames[0]
            fi = max(0, min(int((t - spawn_f) * float(entry.get("fps", 30)) / 60.0), len(row) - 1))  # AnimatedSprite2D: a new frame every 60/fps ticks
            fr = row[fi]
            px, py = int(entry["pivot"][0]), int(entry["pivot"][1])
            ox = int(round(pad + ax + sp[0] + float(off[0]))) - px
            oy = int(round(pad + ay + sp[1] + float(off[1]))) - py
            _paste(canvas, fr, ox, oy)
        im = Image.fromarray(canvas, "RGBA").resize((pw * scale, ph * scale), Image.NEAREST)
        dr = ImageDraw.Draw(im)

        def P(q: tuple[float, float]) -> tuple[float, float]:
            return ((pad + ax + q[0]) * scale + scale / 2, (pad + ay + q[1]) * scale + scale / 2)

        r = mc.hit_rect_at(attack, t - s0) if s0 <= t <= s1 else None
        if r is not None:
            x0, y0 = P((r[0], r[1]))
            x1, y1 = P((r[0] + r[2], r[1] + r[3]))
            dr.rectangle([x0 - scale / 2, y0 - scale / 2, x1 - scale / 2, y1 - scale / 2], outline=(255, 60, 200, 255), width=2)
        tip = d.sockets.get(str(attack.get("tip_socket", "weapon_tip")))
        if tip is not None:
            x, y = P(tip)
            dr.ellipse([x - 5, y - 5, x + 5, y + 5], outline=(255, 255, 255, 255), fill=(255, 230, 120, 255))
        label = f"t{t}" + (" spawn" if t == spawn_f else "") + (" ACTIVE" if s0 <= t <= s1 else "") + f"  dr{di}"
        dr.text((6, 4), label, fill=(255, 255, 255, 255))
        panels.append(im)
    per_row = 5
    rows = (len(panels) + per_row - 1) // per_row
    W, H = panels[0].width, panels[0].height
    title_h = 18
    sheet = Image.new("RGBA", (W * min(per_row, len(panels)), title_h + rows * H), BG)
    for k, im in enumerate(panels):
        sheet.paste(im, ((k % per_row) * W, title_h + (k // per_row) * H))
    note = "  (strip not re-timed yet: ticks mapped proportionally)" if mapped else ""
    ImageDraw.Draw(sheet).text((4, 3), f"{attack['id']}: effect {attack.get('fx_id')} over the blade, spawn t{spawn_f}, active t{s0}-{s1}, x{scale}{note}",
                               fill=(255, 255, 255, 255))
    out = Path(out)
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.convert("RGB").save(out)
    return out


ARC_RECIPES = ROOT / "tools" / "pixelfx" / "calamity-recipes.json"
# Ferrum move id -> (strip, arc recipe id): the per-move arcs fitted to the blade (Day 01, d1.fx_fit)
ARC_MOVES = {"ferrum_slash_1": ("slash_1", "ferrum_arc_s1"), "ferrum_slash_2": ("slash_2", "ferrum_arc_s2"),
             "ferrum_slash_3": ("slash_3", "ferrum_arc_s3"), "ferrum_air_slash": ("air_slash", "ferrum_arc_air"),
             "ferrum_up_slash": ("up_slash", "ferrum_arc_up"), "ferrum_pogo": ("pogo_slash", "ferrum_arc_pogo")}


def fit_arc(anim: Any, attack: dict[str, Any], max_r: float = 42.0) -> tuple[float, float, float] | None:
    """The blade path of one move as an arc around the chest the effect spawns on: (a0, a1, radius). a0 = the furthest-back tip
    angle from the last wind-up tick through the active ticks, a1 = the furthest angle the tip reaches in the swing direction during the active ticks (unwrapped, so a
    sweep over the top is not cut at +-180), radius = the median tip distance, capped so the sheet stays inside the 96 px arc
    budget. Angles in degrees from the chest, 0 = ahead, + = clockwise on screen. None = no sockets."""
    import math
    s0, act = int(attack["startup_f"]), int(attack["active_f"])
    spawn = int(attack.get("fx_spawn_f", -1))
    spawn = max(0, s0 - 2) if spawn < 0 else spawn
    if len(anim.tick_to_frame) < s0 + act:
        return None
    c0 = anim.sock(anim.tick_to_frame[spawn], str(attack.get("fx_socket", "chest")))
    if c0 is None:
        return None
    tip = str(attack.get("tip_socket", "weapon_tip"))
    angs: list[float] = []
    rads: list[float] = []
    for t in range(max(0, s0 - 1), s0 + act):
        p = anim.sock(anim.tick_to_frame[t], tip)
        if p is None:
            return None
        a = math.degrees(math.atan2(p[1] - c0[1], p[0] - c0[0]))
        if angs:  # unwrap toward the swing direction
            sd = 1 if int(attack.get("swing_dir", 1)) >= 0 else -1
            while sd * (a - angs[-1]) < -180.0:
                a += 360.0 * sd
            while sd * (a - angs[-1]) > 180.0:
                a -= 360.0 * sd
        angs.append(a)
        rads.append(math.hypot(p[0] - c0[0], p[1] - c0[1]))
    sd = 1 if int(attack.get("swing_dir", 1)) >= 0 else -1
    a1 = max(angs) if sd > 0 else min(angs)
    a0 = min(angs) if sd > 0 else max(angs)  # a strike drawing may pull the blade further back than the last wind-up drawing
    rads.sort()
    return round(a0, 1), round(a1, 1), round(min(max_r, rads[len(rads) // 2]), 1)


def fit_arcs(sprite: Path, write: bool = False) -> list[str]:
    """Fit every Ferrum arc recipe to the current strips; with write=True update a0/a1/radius in calamity-recipes.json (then:
    python tools/fx_import.py --recipe <id> for each, the Godot import + tools/fx_import.gd, python data/attacks/make_attacks.py)."""
    import json
    import motion_check as mc  # type: ignore[import-not-found]
    anims = mc.load_sprite(sprite)
    rec = json.loads(ARC_RECIPES.read_text(encoding="utf-8"))
    out = []
    for mid, (strip, rid) in ARC_MOVES.items():
        atk = mc.load_attack(ROOT / "data" / "attacks" / f"{mid}.tres")
        f = fit_arc(anims[strip], atk) if strip in anims else None
        o = rec[rid]["opts"]
        if f is None:
            out.append(f"{mid}: no fit (strip {strip} missing, too short or without sockets)")
            continue
        out.append(f"{mid}: blade {f[0]} -> {f[1]} deg, r {f[2]} (recipe now {o['a0']} -> {o['a1']}, r {o['radius']})")
        if write:
            o["a0"], o["a1"], o["radius"] = f
    if write:
        ARC_RECIPES.write_bytes((json.dumps(rec, indent=1, ensure_ascii=False) + "\n").encode("utf-8"))
    return out


def main(argv: list[str] | None = None) -> int:
    import motion_check as mc  # type: ignore[import-not-found]

    ap = argparse.ArgumentParser(description="Onion-skin proof images for sprite animations.")
    ap.add_argument("sprite", type=Path)
    ap.add_argument("--anim", default=None)
    ap.add_argument("--attacks", type=Path, default=None)
    ap.add_argument("--out", type=Path, default=None)
    ap.add_argument("--tier", default=None)
    ap.add_argument("--fit-arcs", action="store_true", help="print the Ferrum blade arcs measured on the strips (Day 01 fx fit)")
    ap.add_argument("--write", action="store_true", help="with --fit-arcs: write them into tools/pixelfx/calamity-recipes.json")
    args = ap.parse_args(argv)
    if args.fit_arcs:
        for line in fit_arcs(args.sprite, args.write):
            print(line)
        return 0
    anims = mc.load_sprite(args.sprite)
    atks = {str(a.get("sprite_anim")): a for a in mc.collect_attacks(args.attacks)}
    out_dir = args.out or ROOT / "proofs" / "n1" / args.sprite.stem
    cat = mc.load_catalog()
    for name, anim in anims.items():
        if args.anim and name != args.anim:
            continue
        p = onion_skin(anim, atks.get(name), out_dir / f"onion_{name}.png", args.tier, cat)
        print(p)
    return 0


if __name__ == "__main__":
    sys.exit(main())
