#!/usr/bin/env python3
"""Run 14 lane C: build proofs/desire_pick_r14/index.html from the candidate drawings in proofs/desire_pick_r14/cands/.

  python tools/r14/desire_pick.py

cands/<L>.png            a candidate standing (L = A, B, C ...), facing left, transparent, any canvas (cropped to its pixels here)
cands/<L>_idle_<n>.png   optional idle frames (same canvas as each other)
cands/<L>_antic.png      optional attack anticipation pose
Every drawing is checked: alpha 0 or 255 only (anything else is snapped and reported), colours counted against art/palette.json.
Nothing here is wired into the game.
"""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "proofs" / "desire_pick_r14"
CANDS = OUT / "cands"
NOTES = {
    "A": "Closest to the concept: robed, grounded, the halo behind her head.",
    "B": "The same woman with large ivory-and-wine wings half open (her Ledge form).",
    "C": "More severe: taller, narrower, hair and robe panels flowing.",
}


def palette() -> set:
    p = json.loads((ROOT / "art" / "palette.json").read_text())
    cols = {e["hex"].lower() for e in p["master"]} | {e["hex"].lower() for e in p.get("extended", [])}
    return {tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) for h in cols}


def clean(im: Image.Image, pal: set) -> tuple[Image.Image, dict]:
    im = im.convert("RGBA")
    px = im.load()
    soft = off = n = 0
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a not in (0, 255):
                soft += 1
                a = 255 if a >= 128 else 0
            if a == 0:
                px[x, y] = (0, 0, 0, 0)
                continue
            n += 1
            if (r, g, b) not in pal:
                off += 1
                r, g, b = min(pal, key=lambda c: (c[0] - r) ** 2 + (c[1] - g) ** 2 + (c[2] - b) ** 2)
            px[x, y] = (r, g, b, 255)
    return im, {"pixels": n, "soft_alpha_fixed": soft, "off_palette_snapped": off}


def backdrops() -> dict:
    wall = Image.open(ROOT / "assets" / "finale" / "chamber_wall.png").convert("RGB")
    w, h = 200, 124
    chamber = wall.crop((60, max(0, wall.height - h - 20), 60 + w, max(0, wall.height - h - 20) + h))
    if chamber.size != (w, h):
        chamber = chamber.resize((w, h), Image.NEAREST)
    ledge = Image.new("RGB", (w, h), (26, 21, 38))
    for y in range(h):  # the Ledge's dark band: night above, a darker foot
        for x in range(w):
            if y > h - 14:
                ledge.putpixel((x, y), (11, 9, 18))
            elif y < 40 and (x + y) % 2 == 0:
                ledge.putpixel((x, y), (46, 39, 66))
    return {"chamber": chamber, "ledge": ledge}


def hero() -> Image.Image:
    strip = Image.open(ROOT / "assets" / "approved" / "hero_pl" / "idle.png").convert("RGBA")
    f = strip.crop((0, 0, 64, 64))
    return f.crop(f.getbbox())


def now() -> Image.Image:
    sheet = Image.open(ROOT / "assets" / "approved" / "bosses" / "desire" / "desire.png").convert("RGBA")
    f = sheet.crop((0, 0, 128, 112))
    return f.crop(f.getbbox())


def scene(bg: Image.Image, cand: Image.Image, hero_im: Image.Image, now_im: Image.Image) -> Image.Image:
    s = bg.copy().convert("RGBA")
    floor = s.height - 8
    s.alpha_composite(hero_im, (14, floor - hero_im.height))
    s.alpha_composite(cand, (s.width // 2 - cand.width // 2 + 4, floor - cand.height))
    s.alpha_composite(now_im, (s.width - now_im.width - 10, floor - now_im.height))
    return s.convert("RGB")


def main() -> None:
    pal = palette()
    bgs = backdrops()
    hero_im, now_im = hero(), now()
    (OUT / "img").mkdir(parents=True, exist_ok=True)
    report: dict = {}
    sections = []
    letters = sorted(p.stem for p in CANDS.glob("?.png"))
    for L in letters:
        cand, rep = clean(Image.open(CANDS / f"{L}.png"), pal)
        box = cand.getbbox()
        cand = cand.crop(box)
        rep["height_px"] = cand.height
        rep["width_px"] = cand.width
        report[L] = rep
        figs = ""
        for name, bg in bgs.items():
            sc = scene(bg, cand, hero_im, now_im)
            sc.save(OUT / "img" / f"{L}_{name}.png")
            figs += (f'<figure><img class="big" src="img/{L}_{name}.png" alt=""><img class="one" src="img/{L}_{name}.png" alt="">'
                     f"<figcaption>{name}: the hero (left), candidate {L} (middle), her sprite now (right). Big 3x, small real size.</figcaption></figure>")
        idle = sorted(CANDS.glob(f"{L}_idle_*.png"))
        if idle:
            frames = [clean(Image.open(f), pal)[0] for f in idle]
            ub = None
            for fr in frames:
                b = fr.getbbox()
                ub = b if ub is None else (min(ub[0], b[0]), min(ub[1], b[1]), max(ub[2], b[2]), max(ub[3], b[3]))
            sc_frames = [scene(bgs["chamber"], fr.crop(ub), hero_im, now_im) for fr in frames]
            sc_frames[0].save(OUT / "img" / f"{L}_idle.png", save_all=True, append_images=sc_frames[1:], duration=180, loop=0)
            figs += (f'<figure><img class="big" src="img/{L}_idle.png" alt=""><img class="one" src="img/{L}_idle.png" alt="">'
                     f"<figcaption>idle, {len(frames)} frames, looping</figcaption></figure>")
        antic = CANDS / f"{L}_antic.png"
        if antic.exists():
            an = clean(Image.open(antic), pal)[0]
            an = an.crop(an.getbbox())
            scene(bgs["ledge"], an, hero_im, now_im).save(OUT / "img" / f"{L}_antic.png")
            figs += (f'<figure><img class="big" src="img/{L}_antic.png" alt=""><img class="one" src="img/{L}_antic.png" alt="">'
                     f"<figcaption>attack wind-up (palm drawn back)</figcaption></figure>")
        sections.append(f'<section><h2><label><input type="checkbox" value="{L}"> {L}</label> <small>{cand.height} px tall (the hero is {hero_im.height}; she is {now_im.height} now)</small></h2>'
                        f'<p>{NOTES.get(L, "")}</p><div class="grid">{figs}</div></section>')
    (OUT / "report.json").write_text(json.dumps(report, indent=1))
    html = f"""<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Desire sprite pick</title><style>
body{{background:#0b0912;color:#f8f2e0;font:15px/1.5 system-ui,sans-serif;margin:0;padding:16px}}
h1{{font-size:22px;margin:0 0 4px}}h2{{font-size:18px;margin:26px 0 2px}}small{{color:#8f8aa0;font-weight:400;font-size:13px}}
p{{margin:2px 0 10px;color:#b5b4d0;max-width:70ch}}input[type=checkbox]{{width:18px;height:18px;vertical-align:-3px}}
.grid{{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:10px;max-width:1240px}}
figure{{margin:0;background:#1a1526;padding:6px;position:relative}}
img{{image-rendering:pixelated;display:block}}.big{{width:100%;height:auto}}.one{{position:absolute;right:8px;top:8px;width:200px;height:124px;outline:1px solid #2e2742}}
figcaption{{font-size:12px;color:#8f8aa0;padding-top:4px}}
textarea{{width:100%;max-width:1240px;height:90px;background:#1a1526;color:#f8f2e0;border:1px solid #4a4166;font:inherit;padding:8px;box-sizing:border-box}}
button{{background:#4a4166;color:#f8f2e0;border:0;padding:8px 14px;font:inherit;margin-top:8px}}
@media(max-width:800px){{.grid{{grid-template-columns:1fr}}.one{{display:none}}}}
</style></head><body>
<h1>Pick Desire's new sprite</h1>
<p>Candidates only: nothing here is in the game yet. Each stands next to the hero and her sprite as it is now, at the same scale, over the Chamber wall and over
the Ledge's dark band. Tick the ones you like, write a note, press Copy and paste it to the lead.</p>
{''.join(sections)}
<h2>Notes</h2><textarea id="notes" placeholder="What you like, what to change"></textarea><br><button id="copy">Copy my pick</button> <span id="done"></span>
<script>
const key = "desire_pick_r14";
const boxes = [...document.querySelectorAll("input[type=checkbox]")], notes = document.getElementById("notes");
try {{ const s = JSON.parse(localStorage.getItem(key) || "{{}}"); boxes.forEach(b => b.checked = (s.picks || []).includes(b.value)); notes.value = s.notes || ""; }} catch (e) {{}}
function save() {{ try {{ localStorage.setItem(key, JSON.stringify({{picks: boxes.filter(b => b.checked).map(b => b.value), notes: notes.value}})); }} catch (e) {{}} }}
boxes.forEach(b => b.addEventListener("change", save)); notes.addEventListener("input", save);
document.getElementById("copy").addEventListener("click", () => {{
  const text = "Desire sprite pick: " + (boxes.filter(b => b.checked).map(b => b.value).join(", ") || "none") + "\\nNotes: " + notes.value;
  const done = document.getElementById("done");
  if (navigator.clipboard) navigator.clipboard.writeText(text).then(() => done.textContent = "Copied.", () => done.textContent = text); else done.textContent = text;
}});
</script></body></html>"""
    (OUT / "index.html").write_text(html, encoding="utf-8")
    print(json.dumps(report, indent=1))
    print(OUT / "index.html")


if __name__ == "__main__":
    main()
