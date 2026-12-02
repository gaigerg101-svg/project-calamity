#!/usr/bin/env python3
"""Run 14 lane C: ONE command that regenerates every picture the critic needs, from the commit that is checked out.

  python tools/r14/capture_c.py --out <dir>            everything (about 2-3 min of Godot, through tools/godot_slot.py)
  python tools/r14/capture_c.py --out <dir> --pick     also rebuild proofs/aura_pick_r14/ (GG's pick page) from the same frames
  python tools/r14/capture_c.py --out <dir> --shot aura|rooms|grimoire     one part only
  python tools/r14/capture_c.py --out <dir> --no-godot  rebuild sheets and numbers from frames already in <dir>

Writes into <dir> (every sheet is stamped with the git hash):
  aura_sheet_<bg>.png          3 styles x idle / run / dash, 3x, over the Pitch room, the sunset and the wasteland
  aura_strips/<bg>_<style>_<act>.png   looping APNG strips (1x); *_3x.png (3x)
  aura_numbers.json            per style and background: aura pixels, share of the hero's pixels it covers, its size next to him, max chroma
  grimoire_explainer_1..4.png, grimoire_tooltip.png, grimoire_tooltip_2.png, grimoire_plain.png
  room_pitch.png, room_glow.png, room_rain.png, room_mood_sunset.png, room_mood_wasteland.png, room_mood_fiery.png
  room_numbers.json            hero edge contrast and room brightness per room
"""
from __future__ import annotations

import argparse
import json
import shutil
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
BGS = ["pitch", "sunset", "wasteland"]
STYLES = ["PLUME", "TALL", "DENSE"]
ACTS = [("idle", 16, 4), ("run", 12, 2), ("dash", 14, 1)]


def git_hash() -> str:
    h = subprocess.run(["git", "rev-parse", "--short=8", "HEAD"], cwd=ROOT, capture_output=True, text=True).stdout.strip()
    dirty = subprocess.run(["git", "status", "--porcelain", "--untracked-files=no", "--", ".", ":!proofs"], cwd=ROOT, capture_output=True, text=True).stdout.strip()
    return h + ("+dirty" if dirty else "")


def stamp(img: Image.Image, text: str) -> Image.Image:
    out = Image.new("RGB", (img.width, img.height + 12), (11, 9, 18))
    out.paste(img.convert("RGB"), (0, 0))
    ImageDraw.Draw(out).text((3, img.height), text, fill=(181, 180, 208))
    return out


def run_godot(out: Path, shot: str) -> None:
    cmd = [sys.executable, str(ROOT / "tools" / "godot_slot.py"), "--timeout", "280", "--", "--path", ".", "--resolution", "640x360", "--windowed",
           "--audio-driver", "Dummy", "res://tools/r14/c_stills.tscn", "--", f"--shot={shot}", f"--out={out.as_posix()}"]
    r = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace")
    for line in r.stdout.splitlines():
        if "[r14c]" in line or "SCRIPT ERROR" in line or "ERROR:" in line:
            print(line)
    if r.returncode != 0:
        raise SystemExit(f"godot failed ({r.returncode})")


def frames(out: Path, bg: str, style: int, act: str, n: int) -> list[Image.Image]:
    return [Image.open(out / "aura" / f"{bg}_{style}_{act}_{i:02d}.png").convert("RGB") for i in range(n) if (out / "aura" / f"{bg}_{style}_{act}_{i:02d}.png").exists()]


def measure(out: Path, bg: str, style: int, act: str) -> dict:
    p = out / "aura"
    try:
        on = Image.open(p / f"{bg}_{style}_{act}_pair_on.png").convert("RGB")
        off = Image.open(p / f"{bg}_{style}_{act}_pair_off.png").convert("RGB")
        bare = Image.open(p / f"{bg}_{style}_{act}_pair_nohero.png").convert("RGB")
        on2 = Image.open(p / f"{bg}_{style}_{act}_pair_on2.png").convert("RGB")
    except FileNotFoundError:
        return {}
    a, b, c, a2 = on.load(), off.load(), bare.load(), on2.load()
    hero = aura = covered = 0
    chroma = 0
    for y in range(on.height):
        for x in range(on.width):
            is_hero = b[x, y] != c[x, y]
            hero += is_hero
            if a[x, y] != b[x, y] and a[x, y] == a2[x, y]:  # the aura: there in both "on" grabs, gone in "off" (an effect that ticks on, such as foot dust, is not)
                if is_hero:
                    covered += 1
                else:
                    aura += 1
                    chroma = max(chroma, max(a[x, y]) - min(a[x, y]))
    return {"aura_px": aura, "hero_px": hero, "hero_px_covered": covered, "covered_pct": round(100.0 * covered / max(1, hero), 1),
            "aura_vs_hero_pct": round(100.0 * aura / max(1, hero), 1), "max_chroma_0_255": chroma}


def build_aura(out: Path, h: str) -> dict:
    strips = out / "aura_strips"
    strips.mkdir(exist_ok=True)
    numbers: dict = {}
    for bg in BGS:
        cols = []
        for act, n, _ in ACTS:
            cols += [(act, i) for i in (0, n // 3, 2 * n // 3)]
        sheet = Image.new("RGB", (len(cols) * 96 * 3, 3 * 72 * 3), (0, 0, 0))
        for s in range(3):
            for act, n, every in ACTS:
                fr = frames(out, bg, s, act, n)
                if not fr:
                    continue
                dur = int(1000 * every / 60)
                if act == "dash":  # the dash, then a short hold on its last frame so the loop reads
                    fr = fr + [fr[-1]] * 6
                    dur = 50
                fr[0].save(strips / f"{bg}_{s}_{act}.png", save_all=True, append_images=fr[1:], duration=dur, loop=0)
                big = [f.resize((288, 216), Image.NEAREST) for f in fr]
                big[0].save(strips / f"{bg}_{s}_{act}_3x.png", save_all=True, append_images=big[1:], duration=dur, loop=0)
                numbers[f"{bg}_{STYLES[s]}_{act}"] = measure(out, bg, s, act)
            for ci, (act, i) in enumerate(cols):
                f = out / "aura" / f"{bg}_{s}_{act}_{i:02d}.png"
                if f.exists():
                    sheet.paste(Image.open(f).convert("RGB").resize((288, 216), Image.NEAREST), (ci * 288, s * 216))
        stamp(sheet, f"{h}  aura over {bg}: rows PLUME / TALL / DENSE; columns idle x3, run x3, dash x3 (3x)").save(out / f"aura_sheet_{bg}.png")
    (out / "aura_numbers.json").write_text(json.dumps({"commit": h, "numbers": numbers}, indent=1))
    return numbers


def lum(p: tuple) -> float:
    return 0.2126 * p[0] + 0.7152 * p[1] + 0.0722 * p[2]


def build_rooms(out: Path, h: str) -> dict:
    res: dict = {}
    closeups: list = []
    for f in sorted(out.glob("room_*_nohero.png")):
        name = f.name[5:-11]
        on_p = out / f"room_{name}.png"
        if not on_p.exists():
            continue
        on = Image.open(on_p).convert("RGB")
        bare = Image.open(f).convert("RGB")
        a, b = on.load(), bare.load()
        hero = [(x, y) for y in range(60, 340) for x in range(on.width) if a[x, y] != b[x, y]]
        if hero:  # the hero is the biggest changed blob: keep the pixels near the median
            xs = sorted(p[0] for p in hero)
            ys = sorted(p[1] for p in hero)
            mx, my = xs[len(xs) // 2], ys[len(ys) // 2]
            hero = [p for p in hero if abs(p[0] - mx) < 30 and abs(p[1] - my) < 40]
        hs = set(hero)
        edge = []
        for (x, y) in hero:
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                q = (x + dx, y + dy)
                if q not in hs and 0 <= q[0] < on.width and 0 <= q[1] < on.height:
                    edge.append(abs(lum(a[x, y]) - lum(b[q[0], q[1]])))
        tot = sum(lum(b[x, y]) for y in range(0, on.height, 2) for x in range(0, on.width, 2)) / (on.width * on.height / 4)
        res[name] = {"hero_px": len(hero), "hero_mean_lum": round(sum(lum(a[p]) for p in hero) / max(1, len(hero)), 1),
                     "edge_contrast_mean": round(sum(edge) / max(1, len(edge)), 1),
                     "edge_px_under_25_pct": round(100.0 * sum(1 for e in edge if e < 25) / max(1, len(edge)), 1), "room_mean_lum": round(tot, 1)}
        if hero:  # the hero up close, 3x: what the player's eye is on
            cx = min(max(mx - 70, 0), on.width - 140)
            cy = min(max(my - 62, 0), on.height - 96)
            closeups.append((name, on.crop((cx, cy, cx + 140, cy + 96)).resize((420, 288), Image.NEAREST)))
        stamp(on, f"{h}  {name}  {res[name]}").save(on_p)
        f.unlink()
    if closeups:
        sheet = Image.new("RGB", (420 * 3, 288 * ((len(closeups) + 2) // 3)), (0, 0, 0))
        for i, (name, im) in enumerate(closeups):
            sheet.paste(im, ((i % 3) * 420, (i // 3) * 288))
            ImageDraw.Draw(sheet).text(((i % 3) * 420 + 4, (i // 3) * 288 + 4), f"{name}  edge {res[name]['edge_contrast_mean']}  weak {res[name]['edge_px_under_25_pct']}%", fill=(255, 255, 255))
        stamp(sheet, f"{h}  the hero in each room, 3x").save(out / "hero_closeups.png")
    (out / "room_numbers.json").write_text(json.dumps({"commit": h, "rooms": res}, indent=1))
    return res


def stamp_grimoire(out: Path, h: str) -> None:
    for f in sorted(out.glob("grimoire_*.png")):
        im = Image.open(f)
        if im.height == 360:
            stamp(im.resize((1280, 720), Image.NEAREST), f"{h}  {f.stem}").save(f)


def build_pick(out: Path, h: str, numbers: dict) -> None:
    dst = ROOT / "proofs" / "aura_pick_r14"
    (dst / "strips").mkdir(parents=True, exist_ok=True)
    for f in (out / "aura_strips").glob("*.png"):
        shutil.copy(f, dst / "strips" / f.name)
    what = ["Four soft wisps off his shoulders, back and head that rise 12-18 px above him, like breath on a cold night. (The default now.)",
            "Three thinner, longer, slower wisps that climb higher above him.",
            "Six short, thick wisps: a low crown of smoke close to him."]
    rows = []
    for s in range(3):
        cells = ""
        for bg in BGS:
            for act, _, _ in ACTS:
                n = numbers.get(f"{bg}_{STYLES[s]}_{act}", {})
                cap = f"{bg}, {act}" + (f" · smoke {n['aura_vs_hero_pct']}% of his size, covers {n['covered_pct']}% of him" if n else "")
                cells += (f'<figure><img class="big" src="strips/{bg}_{s}_{act}_3x.png" alt=""><img class="one" src="strips/{bg}_{s}_{act}.png" alt="">'
                          f"<figcaption>{cap}</figcaption></figure>")
        rows.append(f'<section><h2>{chr(65 + s)}. {STYLES[s].title()} <small>F2 &gt; FX &gt; AURA STYLE = {s}</small></h2><p>{what[s]}</p><div class="grid">{cells}</div></section>')
    html = f"""<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Aura pick, Run 14</title><style>
body{{background:#0b0912;color:#f8f2e0;font:15px/1.5 system-ui,sans-serif;margin:0;padding:16px}}
h1{{font-size:22px;margin:0 0 4px}}h2{{font-size:18px;margin:26px 0 2px}}small{{color:#8f8aa0;font-weight:400;font-size:13px}}
p{{margin:2px 0 10px;color:#b5b4d0;max-width:70ch}}
.grid{{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:10px;max-width:1240px}}
figure{{margin:0;background:#1a1526;padding:6px;position:relative}}
img{{image-rendering:pixelated;display:block}}.big{{width:100%;height:auto}}.one{{position:absolute;right:8px;top:8px;width:96px;height:72px;outline:1px solid #2e2742}}
figcaption{{font-size:12px;color:#8f8aa0;padding-top:4px}}
@media(max-width:800px){{.grid{{grid-template-columns:1fr}}}}
</style></head><body>
<h1>Pick the aura</h1>
<p>Three takes on one idea, a rising white-silver plume (wisps that lean back and shorten when he runs), each over the dark Pitch room, the sunset and the wasteland, standing, running and dashing. Big picture: 3x.
Small picture in the corner: real size. All captured from the game (commit {h}). In game: wear an accessory (the Veil), then F2 &gt; FX &gt; AURA STYLE
(0, 1, 2; 3 is the old Run 13 flame). Tell the lead a letter, or "none, because ...".</p>
{''.join(rows)}
</body></html>"""
    (dst / "index.html").write_text(html, encoding="utf-8")
    print(f"pick page: {dst / 'index.html'}")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    ap.add_argument("--shot", default="all")
    ap.add_argument("--no-godot", action="store_true")
    ap.add_argument("--pick", action="store_true")
    a = ap.parse_args()
    out = Path(a.out).resolve()
    out.mkdir(parents=True, exist_ok=True)
    h = git_hash()
    if not a.no_godot:
        run_godot(out, a.shot)
    numbers: dict = {}
    if (out / "aura").exists():
        numbers = build_aura(out, h)
        for k, v in numbers.items():
            print(k, v)
    print(json.dumps(build_rooms(out, h), indent=1))
    stamp_grimoire(out, h)
    for f in out.rglob("*.mp4"):
        f.unlink()
    if a.pick:
        build_pick(out, h, numbers)
    print(f"capture_c: {out} at {h}")


if __name__ == "__main__":
    main()
