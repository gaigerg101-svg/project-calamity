#!/usr/bin/env python3
"""Run 15 lane C: build proofs/desire_pick_r15/ (GG's pick page: three new Desire directions that differ in silhouette).

  python tools/r15/desire_pick.py

Reads proofs/desire_pick_r15/raw/ (PixelLab output, logged in docs/pixellab_log_r15_c.md), snaps every frame to art/palette.json and alpha 0/255,
and writes 1x / 3x stills and looping APNGs next to the hero in a plain dark room (no painted background), plus a 3x contact sheet per direction.
"""
from __future__ import annotations

import json
import subprocess
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "proofs" / "desire_pick_r15"
RAW = OUT / "raw"
DIRS = {  # letter: (still file, title, one line)
    "A": ("A0", "THE REACH", "She floats with no legs; her body pours down into a tail of dripping Ichor, and one arm far too long reaches for you. Beautiful face, a hand that is wrong."),
    "B": ("B3", "THE EMBRACE", "Where wings should be, two fans of golden arms and open hands curl forward to hold you. From afar a winged saint; up close every feather is a hand."),
    "C": ("C1", "THE HUNGER", "A long, starved body swims low through the air like a stalking animal; only the serene, haloed face is human. Wide and low, nothing like a robed woman."),
}
ATK_LAST = {"A": 7, "B": 6, "C": 8}
KEYS = {"A": ["A_wu2", "A_st2"], "B": ["B_wu2", "B_st0"]}  # lead 13:58: key frames only for A's and B's strike (still -> wind-up -> strike -> still)
SCENE = (260, 160)
FLOOR = 136


def git_hash() -> str:
    h = subprocess.run(["git", "rev-parse", "--short=8", "HEAD"], cwd=ROOT, capture_output=True, text=True).stdout.strip()
    return h


def palette() -> list:
    p = json.loads((ROOT / "art" / "palette.json").read_text())
    cols = {e["hex"].lower() for e in p["master"]}
    return [tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) for h in sorted(cols)]


def clean(im: Image.Image, pal: list, stats: dict) -> Image.Image:
    im = im.convert("RGBA")
    px = im.load()
    cache: dict = {}
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a not in (0, 255):
                stats["soft_alpha_fixed"] = stats.get("soft_alpha_fixed", 0) + 1
                a = 255 if a >= 128 else 0
            if a == 0:
                px[x, y] = (0, 0, 0, 0)
                continue
            c = (r, g, b)
            if c not in cache:
                cache[c] = min(pal, key=lambda q: (q[0] - r) ** 2 + (q[1] - g) ** 2 + (q[2] - b) ** 2)
            if cache[c] != c:
                stats["off_palette_snapped"] = stats.get("off_palette_snapped", 0) + 1
            px[x, y] = cache[c] + (255,)
    return im


def hero() -> Image.Image:
    strip = Image.open(ROOT / "assets" / "approved" / "hero" / "hero_v2_strips" / "idle.png").convert("RGBA")
    f = strip.crop((0, 0, 48, 64))
    return f.crop(f.getbbox())


def room() -> Image.Image:
    """The plain dark Chamber: a dark wall, a floor line. No painting."""
    w, h = SCENE
    im = Image.new("RGBA", (w, h), (26, 21, 38, 255))
    d = ImageDraw.Draw(im)
    d.rectangle((0, FLOOR, w, h), fill=(11, 9, 18, 255))
    d.line((0, FLOOR, w, FLOOR), fill=(74, 65, 102, 255))
    d.line((0, FLOOR + 1, w, FLOOR + 1), fill=(46, 39, 66, 255))
    return im


def scene(her: Image.Image, hero_im: Image.Image, lift: int) -> Image.Image:
    s = room()
    s.alpha_composite(hero_im, (26, FLOOR - hero_im.height))
    x = SCENE[0] - her.width - 6
    s.alpha_composite(her, (x, max(0, FLOOR - lift - her.height)))
    return s


def save_apng(frames: list, path: Path, dur: list) -> None:
    frames[0].save(path, save_all=True, append_images=frames[1:], duration=dur, loop=0, disposal=1)


def main() -> None:
    pal = palette()
    hero_im = hero()
    h = git_hash()
    (OUT / "img").mkdir(parents=True, exist_ok=True)
    report: dict = {"commit": h, "hero_height_px": hero_im.height, "directions": {}}
    sections = []
    for L, (still_id, title, line) in DIRS.items():
        stats: dict = {}
        still = clean(Image.open(RAW / f"{still_id}.png"), pal, stats)
        idle = [clean(Image.open(RAW / f"{L}_idle_{i}.png"), pal, stats) for i in range(1, 9)]
        atk = [clean(Image.open(RAW / f"{L}_atk_{i}.png"), pal, stats) for i in range(0, ATK_LAST[L] + 1)]  # the last PixelLab frames melt (A: a burst, B: a gold blob): cut
        box = still.getbbox()
        for f in idle + atk:
            b = f.getbbox()
            if b:
                box = (min(box[0], b[0]), min(box[1], b[1]), max(box[2], b[2]), max(box[3], b[3]))
        crop = lambda im: im.crop(box)
        sb = still.getbbox()
        tall = sb[3] - sb[1]
        wide = sb[2] - sb[0]
        lift = 6
        st = scene(crop(still), hero_im, lift)
        st.save(OUT / "img" / f"{L}_still_1x.png")
        st.resize((SCENE[0] * 3, SCENE[1] * 3), Image.NEAREST).save(OUT / "img" / f"{L}_still_3x.png")
        idle_sc = [scene(crop(f), hero_im, lift) for f in idle]
        save_apng(idle_sc, OUT / "img" / f"{L}_idle_1x.png", [140] * len(idle_sc))
        save_apng([f.resize((SCENE[0] * 3, SCENE[1] * 3), Image.NEAREST) for f in idle_sc], OUT / "img" / f"{L}_idle_3x.png", [140] * len(idle_sc))
        atk_sc = [scene(crop(f), hero_im, lift) for f in atk]
        durs = ([160, 140, 140, 260, 70, 70, 120, 200, 500][:len(atk_sc) - 1]) + [600]  # the wind-up held, the strike fast, a hold on the end
        save_apng(atk_sc, OUT / "img" / f"{L}_atk_1x.png", durs[:len(atk_sc)])
        save_apng([f.resize((SCENE[0] * 3, SCENE[1] * 3), Image.NEAREST) for f in atk_sc], OUT / "img" / f"{L}_atk_3x.png", durs[:len(atk_sc)])
        keys_html = ""
        if L in KEYS:
            ks = [still] + [clean(Image.open(RAW / f"{k}.png"), pal, stats) for k in KEYS[L]]
            kb = ks[0].getbbox()
            for f in ks[1:]:
                b = f.getbbox()
                kb = (min(kb[0], b[0]), min(kb[1], b[1]), max(kb[2], b[2]), max(kb[3], b[3]))
            seq = [ks[0], ks[1], ks[2], ks[0]]
            ksc = [scene(f.crop(kb), hero_im, lift) for f in seq]
            kd = [500, 700, 450, 500]  # rest, the wind-up held (the tell), the strike, back
            save_apng(ksc, OUT / "img" / f"{L}_keys_1x.png", kd)
            save_apng([f.resize((SCENE[0] * 3, SCENE[1] * 3), Image.NEAREST) for f in ksc], OUT / "img" / f"{L}_keys_3x.png", kd)
            kw, kh = (kb[2] - kb[0]) * 3, (kb[3] - kb[1]) * 3
            ksheet = Image.new("RGB", (kw * 3, kh + 12), (26, 21, 38))
            for i, f in enumerate(ks):
                big = f.crop(kb).resize((kw, kh), Image.NEAREST)
                ksheet.paste(big, (i * kw, 0), big)
            ImageDraw.Draw(ksheet).text((3, kh), f"{h}  {L} key frames: rest, wind-up, strike (3x)", fill=(181, 180, 208))
            ksheet.save(OUT / "img" / f"{L}_keys_sheet_3x.png")
            keys_html = f'<div class="row"><figure><img class="s3" src="img/{L}_keys_3x.png"><figcaption><b>new:</b> the strike as drawn key frames (rest, wind-up held, strike), 3x. Cleaner than the generated motion below; the in-betweens come after the pick.</figcaption></figure><figure><img src="img/{L}_keys_1x.png"><figcaption>1x</figcaption></figure></div>'
        # 3x contact sheet of every frame (the lead's look)
        cw, ch = (box[2] - box[0]) * 3, (box[3] - box[1]) * 3
        sheet = Image.new("RGB", (cw * 9, ch * 2 + 12), (26, 21, 38))
        for i, f in enumerate(idle):
            sheet.paste(crop(f).resize((cw, ch), Image.NEAREST), (i * cw, 0), crop(f).resize((cw, ch), Image.NEAREST))
        for i, f in enumerate(atk):
            sheet.paste(crop(f).resize((cw, ch), Image.NEAREST), (i * cw, ch), crop(f).resize((cw, ch), Image.NEAREST))
        ImageDraw.Draw(sheet).text((3, ch * 2), f"{h}  {L} {title}: top idle 1-8, bottom wind-up and strike 0-8 (3x)", fill=(181, 180, 208))
        sheet.save(OUT / "img" / f"{L}_contact_3x.png")
        report["directions"][L] = {"title": title, "still": still_id, "height_px": tall, "width_px": wide, "x_hero_height": round(tall / hero_im.height, 2), **stats}
        sections.append(f"""<section><h2><label><input type="radio" name="pick" value="{L}"> {L}: {title}</label></h2>
<p class="line">{line}</p>
<p class="num">{tall} px tall, {wide} px wide ({tall / hero_im.height:.1f}x the hero's {hero_im.height} px). Snapped to the palette, alpha 0/255.{" <b>Under the 96 px bar:</b> she is long, not tall; the build-out draws her at 100+ px." if tall < 96 else ""}</p>
<div class="row"><figure><img class="s3" src="img/{L}_still_3x.png"><figcaption>still, 3x</figcaption></figure></div>
{keys_html}<div class="row"><figure><img class="s3" src="img/{L}_idle_3x.png"><figcaption>idle loop, 3x</figcaption></figure>
<figure><img class="s3" src="img/{L}_atk_3x.png"><figcaption>wind-up and strike, generated motion (rough), 3x</figcaption></figure></div>
<div class="row"><figure><img src="img/{L}_still_1x.png"><figcaption>1x (real size)</figcaption></figure>
<figure><img src="img/{L}_idle_1x.png"><figcaption>idle 1x</figcaption></figure>
<figure><img src="img/{L}_atk_1x.png"><figcaption>strike 1x</figcaption></figure></div>
<p><a href="img/{L}_contact_3x.png">every frame, 3x</a> &middot; other tries of this direction: {" ".join(f'<a href="raw/{L}{i}.png">{L}{i}</a>' for i in range(4))}</p></section>""")
    (OUT / "report.json").write_text(json.dumps(report, indent=1))
    html = f"""<!doctype html><html><head><meta charset="utf-8"><title>Desire pick (Run 15)</title>
<style>body{{background:#0b0912;color:#e2e3e4;font:14px/1.45 system-ui,sans-serif;margin:16px;max-width:1700px}}h1{{font-size:20px}}h2{{font-size:18px;margin:26px 0 4px}}
img{{image-rendering:pixelated;display:block;max-width:100%}}.s3{{width:780px}}.row{{display:flex;flex-wrap:wrap;gap:14px;margin:8px 0}}figure{{margin:0}}
figcaption{{color:#9a9bb0;font-size:12px}}.line{{font-size:15px}}.num{{color:#9a9bb0;font-size:12px}}section{{background:#1a1526;padding:12px;border-radius:6px;margin-bottom:18px}}a{{color:#ffc934}}</style></head><body>
<h1>Desire, Run 15: three new directions</h1>
<p>Run 14's three read as calm standing saints. These three differ in <b>silhouette</b>: a falling pour (A), a wide embrace (B), a low hunting animal (C).
All keep the only Desire art in the repo, <code>docs/ref/ref_desire.png</code> (white hair, a gold halo, wine and ivory cloth, gold veins in the skin), and change the body.
Each is shown in a plain dark room (no painting) next to the hero at the same scale: a still, an idle loop and one wind-up and strike.
These are first passes from PixelLab (commit <code>{h}</code>): the motion is rough; the pick is about the body. The chosen one gets the full set, drawn key frames first.</p>
<p><b>Pick one: A, B or C</b> (or say "B's arms on A", etc.).</p>
{"".join(sections)}
</body></html>"""
    (OUT / "index.html").write_text(html, encoding="utf-8")
    print(json.dumps(report, indent=1))


if __name__ == "__main__":
    main()

