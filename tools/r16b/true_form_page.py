#!/usr/bin/env python3
"""Run 16 lane B: the true-form pick page, proofs/desire_true_form_r16/index.html.

  python -I tools/r16b/true_form_page.py

Stills of the true-form candidates beside the opening catch and look C, all at the same scale (3x, nearest), the hero for scale in every
tile. Candidates are PixelLab drawings (docs/pixellab_log_r16_b.md) snapped to art/palette.json, alpha 0/255, with the halo redrawn as the
thin broken arc (tools/r15/desire_build.py's break_halo). Gold means parry only, so the cracks PixelLab drew in gold are shown in dark wine
by default; the gold version is a second row for GG to overrule.
"""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r15"))
import desire_build as b15  # noqa: E402

RAW = ROOT / "assets" / "wip" / "desire_r16" / "raw"
OUT = ROOT / "proofs" / "desire_true_form_r16"
SC = 3
BG = (26, 21, 38, 255)
# bright gold -> the body's own dark reds (ichor_2 -> ferrum_1, ichor_3 -> desire_wine, ichor_4 -> skin_shade): cracks that read as wounds, not as a parry tell
NO_GOLD = {(224, 138, 20): (78, 16, 48), (255, 201, 52): (90, 30, 46), (255, 240, 138): (122, 63, 72)}

CANDS = [
    ("A", "tfa3", "The Catch, grown",
     "From the opening catch: the upright body, both arms reaching down with open hands, the wings open behind it, the long pale hair. "
     "From look C: the starved body, the rags instead of legs, the porcelain face, the long claws, the thin halo arc. "
     "New: the wings at full span (twice the catch's), the hair streaming up as it falls, the cracks."),
    ("B", "tfb2", "Broken open",
     "From the opening catch: the two reaching hands, the wings behind it, the hair. From look C: the starved body, the rags, the claws, the arc. "
     "New: the wings stripped to bone fingers, the ribs and spine showing, cracks all over. The most horrific of the three."),
    ("C", "tfc1", "The dive after him",
     "From the opening catch: the two reaching hands and the pale hair. From look C: the long, low stalking body, now pointed down. "
     "New: a head-first dive with the wings swept back: the shape of the last dive after him."),
]
OTHERS = ["tfa0", "tfa1", "tfa2", "tfb0", "tfb1", "tfb3", "tfc0", "tfc2", "tfc3"]


def git_hash() -> str:
    return subprocess.run(["git", "rev-parse", "--short=8", "HEAD"], cwd=ROOT, capture_output=True, text=True).stdout.strip()


def prep(name: str, pal: list, gold: bool) -> Image.Image:
    """Snapped to the palette, alpha 0/255; every bright gold pixel (cracks, and the ring the generator drew) goes dark red unless `gold`.
    The ring is NOT redrawn here: break_halo (made for look C's 128 px keys) takes the gold cracks for the halo on these bigger drawings; the
    build-out places the arc by hand."""
    im = b15.clean(Image.open(RAW / f"{name}.png"), pal)
    px = im.load()
    if not gold:
        for y in range(im.height):
            for x in range(im.width):
                c = px[x, y][:3]
                if px[x, y][3] and c in NO_GOLD:
                    px[x, y] = NO_GOLD[c] + (255,)
    return im.transpose(Image.Transpose.FLIP_LEFT_RIGHT)  # the game's Desire faces +x


def tile(im: Image.Image, hero: Image.Image, w: int, h: int) -> Image.Image:
    t = Image.new("RGBA", (w, h), BG)
    b = im.getbbox()
    body = im.crop(b)
    floor = h - 6
    t.alpha_composite(hero, (4, floor - hero.height))
    t.alpha_composite(body, (4 + hero.width + 6, floor - body.height))
    ImageDraw.Draw(t).line((0, floor, w, floor), fill=(74, 65, 102, 255))
    return t.resize((w * SC, h * SC), Image.NEAREST).convert("RGB")


def main() -> int:
    pal = b15.palette()
    (OUT / "img").mkdir(parents=True, exist_ok=True)
    h8 = git_hash()
    meta = json.loads((ROOT / "assets" / "bosses" / "desire_r15" / "desire.json").read_text())
    sheet = Image.open(ROOT / "assets" / "bosses" / "desire_r15" / "desire.png").convert("RGBA")
    cw, ch = meta["cell"]

    def cell(n: str) -> Image.Image:
        f = meta["frames"][meta["frame_names"].index(n)]["frame"]
        return sheet.crop((f["x"], f["y"], f["x"] + cw, f["y"] + ch))

    hero = Image.open(ROOT / "assets" / "approved" / "hero_pl" / "idle.png").convert("RGBA").crop((0, 0, 64, 64))
    hero = hero.crop(hero.getbbox())
    W, H = 64 + 170, 170
    rows = []
    stills = [("catch", "The opening catch", "In the game now (press: New Game, fall to the end of the opening). Look C's catch drawing: it rises under him, "
               "wings up behind it, both hands open.", cell("catch")),
              ("lookc", "Look C, The Hunger", "The fight now: low, long, on all fours in the air, the starved god that stalks him. It stays the body for every attack "
               "in the Chamber, on the Ledge and in the Fall.", cell("rest")),
              ("broken", "The broken form (what the true form replaces)", "The end of the Fall now: kneeling, gold cracks, a torn wing, head hanging. "
               "The true form takes its place.", cell("broken"))]
    for key, title, text, im in stills:
        tile(im, hero, W, H).save(OUT / "img" / f"{key}.png")
        b = im.getbbox()
        rows.append((f"{key}.png", title, text, b[2] - b[0], b[3] - b[1], ""))
    for letter, src, title, text in CANDS:
        for gold in (False, True):
            im = prep(src, pal, gold)
            tile(im, hero, W, H).save(OUT / "img" / f"{letter}{'_gold' if gold else ''}.png")
        b = im.getbbox()
        rows.append((f"{letter}.png", f"{letter}. {title}", text, b[2] - b[0], b[3] - b[1], f"{letter}_gold.png"))
    for src in OTHERS:
        im = prep(src, pal, False)
        t = Image.new("RGBA", (160, 160), BG)
        t.alpha_composite(im)
        t.resize((320, 320), Image.NEAREST).convert("RGB").save(OUT / "img" / f"other_{src}.png")
    cards = ""
    for png, title, text, w, h, _g in rows:
        cards += f'<figure><img src="img/{png}" width="{W * SC}" height="{H * SC}" alt="{title}"><figcaption><b>{title}</b> <span class="num">{w} x {h} px ({h / hero.height:.1f}x his height)</span><br>{text}</figcaption></figure>\n'
    golds = "".join(f'<figure><img src="img/{g}" width="{W * SC}" height="{H * SC}" alt="{t} with gold cracks"><figcaption><b>{t}</b>, cracks in gold as first drawn</figcaption></figure>\n'
                    for _p, t, _x, _w, _h, g in rows if g)
    others = "".join(f'<img src="img/other_{s}.png" width="320" height="320" alt="{s}" title="{s}">' for s in OTHERS)
    html = f"""<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Desire's true form: pick one</title>
<style>
:root {{ --bg:#1a1526; --panel:#2e2742; --ink:#f8f2e0; --dim:#b5b4d0; --line:#4a4166; --mark:#ffc934; }}
body {{ background:var(--bg); color:var(--ink); font:15px/1.5 system-ui, sans-serif; margin:0; padding:16px; }}
h1 {{ font-size:22px; margin:0 0 4px; }} h2 {{ font-size:17px; margin:28px 0 8px; border-top:1px solid var(--line); padding-top:14px; }}
p {{ max-width:900px; margin:6px 0; color:var(--dim); }} p b, li b {{ color:var(--ink); }}
.row {{ display:flex; flex-wrap:wrap; gap:14px; }}
figure {{ margin:0; background:var(--panel); padding:8px; width:{W * SC}px; max-width:100%; box-sizing:border-box; }}
img {{ image-rendering:pixelated; max-width:100%; height:auto; display:block; }}
figcaption {{ padding-top:6px; font-size:14px; color:var(--dim); }} figcaption b {{ color:var(--ink); font-size:15px; }}
.num {{ font-variant-numeric:tabular-nums; color:var(--mark); font-size:13px; }}
.others {{ display:flex; flex-wrap:wrap; gap:6px; }} .others img {{ background:var(--panel); }}
code {{ color:var(--mark); }}
</style></head><body>
<h1>Desire's true form: pick A, B or C</h1>
<p>Run 16, lane B, commit <code>{h8}</code>. Your words: its true form, shown in the final phase, is the design that catches him in the opening fall:
<b>wings, long pale hair, the reaching hands</b>. It must read as the same creature as the opening catch and as look C, transformed.
Every picture is at the same scale (3x), with him beside it for size.</p>
<p><b>Where it appears:</b> only at the very end of the Fall. When it is spent (below about a tenth of its health) look C changes into the true form
in a short transformation, and the true form is what dives after him, hangs there for the choice, and is in the spare and the catch. It replaces
today's broken form. Every attack in the fight stays look C.</p>
<p><b>What to say:</b> "A", "B" or "C" (or "A's body with B's wings", and so on). <b>If you say nothing, I build A</b>: it is the catch itself, grown.</p>

<h2>What it is now</h2>
<div class="row">
{''.join(cards.splitlines(keepends=True)[:3])}</div>

<h2>The three candidates</h2>
<div class="row">
{''.join(cards.splitlines(keepends=True)[3:])}</div>
<p>The cracks are drawn in dark red here, because your rule is that <b>gold means parry and nothing else</b>. The halo on every candidate becomes
look C's thin broken arc when it is built (these stills still show the ring the generator drew, in dark red). No ball, bubble or shield shape anywhere.</p>

<h2>The same three with gold cracks (only if you want to bend the gold rule)</h2>
<div class="row">
{golds}</div>

<h2>Other tries (2x), in case one of these is closer</h2>
<div class="others">{others}</div>
<p>Top row: three more of A (tfa0, tfa1, tfa2: tfa2 cups its hands exactly like the catch). Then three more of B and three more of C.
Say a name (for example "tfa2") to pick one of these.</p>
</body></html>
"""
    (OUT / "index.html").write_text(html, encoding="utf-8")
    print("wrote", OUT / "index.html", h8)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
