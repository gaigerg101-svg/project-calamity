#!/usr/bin/env python3
"""Run 15 lane C: build proofs/aura_pick_r15/ (GG's pick page) from the frames tools/r15/c_aura.tscn captured.

  python tools/r15/aura_pick.py --frames proofs/r15/c_aura [--godot]

--godot first runs the capture (through tools/godot_slot.py; set CALAMITY_GODOT_SLOT). Every image is stamped with the git hash.
"""
from __future__ import annotations

import argparse
import colorsys
import json
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
BGS = [("pitch", "the dark room"), ("sunset", "the sunset"), ("wasteland", "the wasteland")]
ACTS = [("idle", 16, 4), ("run", 12, 2), ("dash", 14, 1)]
SHEENS = [1, 2, 3, 4]
DST = ROOT / "proofs" / "aura_pick_r15"


def git_hash() -> str:
    h = subprocess.run(["git", "rev-parse", "--short=8", "HEAD"], cwd=ROOT, capture_output=True, text=True).stdout.strip()
    dirty = subprocess.run(["git", "status", "--porcelain", "--untracked-files=no", "--", ".", ":!proofs"], cwd=ROOT, capture_output=True, text=True).stdout.strip()
    return h + ("+dirty" if dirty else "")


def stamp(img: Image.Image, text: str) -> Image.Image:
    out = Image.new("RGB", (img.width, img.height + 12), (11, 9, 18))
    out.paste(img.convert("RGB"), (0, 0))
    ImageDraw.Draw(out).text((3, img.height), text, fill=(181, 180, 208))
    return out


def frames(src: Path, bg: str, s: int, act: str, n: int) -> list[Image.Image]:
    return [Image.open(src / "aura" / f"{bg}_{s}_{act}_{i:02d}.png").convert("RGB") for i in range(n) if (src / "aura" / f"{bg}_{s}_{act}_{i:02d}.png").exists()]


def measure(src: Path, bg: str, s: int, act: str) -> dict:
    p = src / "aura"
    try:
        on = Image.open(p / f"{bg}_{s}_{act}_pair_on.png").convert("RGB")
        off = Image.open(p / f"{bg}_{s}_{act}_pair_off.png").convert("RGB")
        bare = Image.open(p / f"{bg}_{s}_{act}_pair_nohero.png").convert("RGB")
        on2 = Image.open(p / f"{bg}_{s}_{act}_pair_on2.png").convert("RGB")
    except FileNotFoundError:
        return {}
    a, b, c, a2 = on.load(), off.load(), bare.load(), on2.load()
    hero = aura = covered = 0
    sats: list[float] = []
    hero_top = 999
    aura_top = 999
    for y in range(on.height):
        for x in range(on.width):
            is_hero = b[x, y] != c[x, y]
            hero += is_hero
            if is_hero:
                hero_top = min(hero_top, y)
            if a[x, y] != b[x, y] and a[x, y] == a2[x, y]:
                if is_hero:
                    covered += 1
                else:
                    aura += 1
                    aura_top = min(aura_top, y)
                    r, g, bl = (v / 255.0 for v in a[x, y])
                    sats.append(colorsys.rgb_to_hsv(r, g, bl)[1])
    sats.sort()
    return {"aura_px": aura, "hero_px": hero, "covered_pct": round(100.0 * covered / max(1, hero), 1),
            "aura_vs_hero_pct": round(100.0 * aura / max(1, hero), 1),
            "mean_saturation": round(sum(sats) / max(1, len(sats)), 3), "max_saturation": round(sats[-1] if sats else 0.0, 3),
            "px_above_head": max(0, hero_top - aura_top) if aura_top < 999 else 0}


def build(src: Path) -> None:
    h = git_hash()
    (DST / "strips").mkdir(parents=True, exist_ok=True)
    numbers: dict = {}
    for bg, _ in BGS:
        cols = []
        for act, n, _e in ACTS:
            cols += [(act, i) for i in (0, n // 3, 2 * n // 3)]
        sheet = Image.new("RGB", (len(cols) * 288, len(SHEENS) * 216), (0, 0, 0))
        for si, s in enumerate(SHEENS):
            for act, n, every in ACTS:
                fr = frames(src, bg, s, act, n)
                if not fr:
                    continue
                dur = int(1000 * every / 60)
                if act == "dash":
                    fr = fr + [fr[-1]] * 6
                    dur = 50
                fr[0].save(DST / "strips" / f"{bg}_{s}_{act}.png", save_all=True, append_images=fr[1:], duration=dur, loop=0)
                big = [f.resize((288, 216), Image.NEAREST) for f in fr]
                big[0].save(DST / "strips" / f"{bg}_{s}_{act}_3x.png", save_all=True, append_images=big[1:], duration=dur, loop=0)
                numbers[f"{bg}_S{s}_{act}"] = measure(src, bg, s, act)
            for ci, (act, i) in enumerate(cols):
                f = src / "aura" / f"{bg}_{s}_{act}_{i:02d}.png"
                if f.exists():
                    sheet.paste(Image.open(f).convert("RGB").resize((288, 216), Image.NEAREST), (ci * 288, si * 216))
        stamp(sheet, f"{h}  opal aura over {bg}: rows SHEEN 1 / 2 / 3 / 4; columns idle x3, run x3, dash x3 (3x)").save(DST / f"sheet_{bg}.png")
    (DST / "numbers.json").write_text(json.dumps({"commit": h, "numbers": numbers}, indent=1))
    what = {1: "Barely there: the sheen only shows when you look for it.",
            2: "Soft (the default now): white from a distance, a faint opal shimmer on the edge up close.",
            3: "Clear: you see pink, gold, mint and sky drift along the edge.",
            4: "Strongest: still pale, but the edge reads as a soap bubble."}
    rows = []
    for bg, bgname in BGS:
        cells = []
        for s in SHEENS:
            nm = numbers.get(f"{bg}_S{s}_idle", {})
            acts = "".join(
                f'<figure><img class="x3" src="strips/{bg}_{s}_{act}_3x.png" alt="{act} 3x"><img class="x1" src="strips/{bg}_{s}_{act}.png" alt="{act} 1x"><figcaption>{act}</figcaption></figure>'
                for act, _n, _e in ACTS)
            tag = " <b>(default)</b>" if s == 2 else ""
            cells.append(f'<div class="cell"><h3>SHEEN {s}{tag}</h3><p>{what[s]}</p><div class="acts">{acts}</div>'
                         f'<p class="num">aura {nm.get("aura_px", "?")} px next to his {nm.get("hero_px", "?")}; covers {nm.get("covered_pct", "?")}% of him; '
                         f'mean saturation {nm.get("mean_saturation", "?")} (max {nm.get("max_saturation", "?")}); {nm.get("px_above_head", "?")} px above his head</p></div>')
        rows.append(f'<section><h2>Over {bgname}</h2><div class="grid">{"".join(cells)}</div><p><a href="sheet_{bg}.png">contact sheet (3x, every row)</a></p></section>')
    html = f"""<!doctype html><html><head><meta charset="utf-8"><title>Aura pick (Run 15)</title>
<style>body{{background:#0b0912;color:#e2e3e4;font:14px/1.45 system-ui,sans-serif;margin:16px}}h1{{font-size:20px}}h2{{font-size:17px;margin-top:28px}}
.grid{{display:grid;grid-template-columns:repeat(auto-fit,minmax(330px,1fr));gap:14px}}.cell{{background:#1a1526;padding:10px;border-radius:6px}}
.acts{{display:flex;flex-wrap:wrap;gap:6px}}figure{{margin:0;text-align:center}}img{{image-rendering:pixelated;display:block}}.x3{{width:288px}}.x1{{width:96px;margin-top:4px}}
.num{{color:#9a9bb0;font-size:12px}}h3{{margin:0 0 4px;font-size:15px}}</style></head><body>
<h1>The aura, Run 15: white-silver with an opal sheen</h1>
<p>Taken in the real game at commit <code>{h}</code> (wear any accessory). One look, four sheen strengths. It hugs him 2-3 px wide, never rises off his head (one ring over it),
trails wisps behind him when he moves and streams on a dash. The sheen (pale pink, gold, mint, sky) sits only on the outer edge and drifts slowly round him (about 40 s a turn): no flashing, no rainbow, no colour split.
Each strength shows idle, run and dash at 3x with the 1x size under it.</p>
<p><b>Pick one:</b> 1, 2, 3 or 4. In the game: F2 &gt; FX &gt; <b>AURA SHEEN</b> (1-4, default 2). <b>AURA LOOK</b> 1 brings back Run 14's smoke.</p>
{"".join(rows)}
</body></html>"""
    (DST / "index.html").write_text(html, encoding="utf-8")
    print("wrote", DST / "index.html", "commit", h)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--frames", default="proofs/r15/c_aura")
    ap.add_argument("--godot", action="store_true")
    a = ap.parse_args()
    src = (ROOT / a.frames).resolve()
    if a.godot:
        cmd = [sys.executable, str(ROOT / "tools" / "godot_slot.py"), "--timeout", "290", "--", "--path", ".", "--resolution", "640x360", "--windowed",
               "--audio-driver", "Dummy", "res://tools/r15/c_aura.tscn", "--", f"--out={src.as_posix()}"]
        r = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace")
        for line in r.stdout.splitlines():
            if "[r15c]" in line or "SCRIPT ERROR" in line:
                print(line)
    build(src)


if __name__ == "__main__":
    main()
