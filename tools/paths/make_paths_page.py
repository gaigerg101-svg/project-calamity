#!/usr/bin/env python3
"""make_paths_page: writes proofs/r5/paths.html (GG's review page for the upgrade paths) from the captured grids, the sheets and data/upgrade_paths.json.

Run after tools/paths/capture_paths.py:   python tools/paths/make_paths_page.py
Also writes the finisher size ladders (proofs/r5/paths/ladder_<path>.png) and the status strip (status_strip.png): one still per size, taken from the
frame of each sheet with the most pixels, nearest-neighbour 3x.
"""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "proofs" / "r5" / "paths"
UP = json.loads((ROOT / "data" / "upgrade_paths.json").read_text(encoding="utf-8"))
CAT = json.loads((ROOT / "data" / "fx_catalog_proj.json").read_text(encoding="utf-8"))
META = json.loads((OUT / "paths_meta.json").read_text(encoding="utf-8"))
BG = (26, 21, 38)
# status defs mirrored from game/combat/status_effects.gd DEFS
STATUS = {"bleeding": (150, 15, 24, 1), "burning": (120, 12, 18, 1), "shocked": (90, 9, 30, 1)}

PATHS = [
    ("sword_blood", "Sword, Blood", "ferrum", "a", "A crimson crescent is torn off the blade, drops fall and splat, red motes fly back into the hero (life steal). Bleeding on the hit."),
    ("sword_ember", "Sword, Ember", "ferrum", "b", "A ring of fire erupts in front of the hero and sinks to embers. Tier 8: a flame pillar stands in the middle. Burning on the hit."),
    ("magic_storm", "Magic, Storm", "arcanum", "a", "Shots become chain lightning (2 jumps, 3 at tier 6, 4 at tier 8). Three hits in a row raise a lightning strike with arcs along the ground. Shocked on the hit."),
    ("magic_starfall", "Magic, Starfall", "arcanum", "b", "Shots become arcane missiles that curl onto bodies (3, 4 at tier 6, 5 at tier 8). Three hits raise a fall of stars (3 to 5 stars)."),
]
LADDER = {
    "sword_blood": ["path_blood", "path_blood_g1", "path_blood_g2", "path_blood_g3", "path_blood_t8"],
    "sword_ember": ["path_ember", "path_ember_g1", "path_ember_g2", "path_ember_g3", "path_ember_pillar"],
    "magic_storm": ["path_storm", "path_storm_g1", "path_storm_g2", "path_storm_g3", "path_storm_t8"],
    "magic_starfall": ["path_starfall", "path_starfall_g1", "path_starfall_g2", "path_starfall_g3", "path_starfall_t8"],
}


def by_tier(tbl: dict, t: int):
    best = -1
    for k in tbl:
        if int(k) <= t and int(k) > best:
            best = int(k)
    return tbl.get(str(best)) if best >= 0 else None


def peak_frame(gid: str) -> Image.Image:
    e = CAT[gid]
    sheet = Image.open(ROOT / e["sheet"].replace("res://", "")).convert("RGBA")
    js = json.loads((ROOT / e["json"].replace("res://", "")).read_text(encoding="utf-8"))
    frames = js["frames"] if isinstance(js["frames"], list) else list(js["frames"].values())
    best, best_n = None, -1
    for f in frames:
        r = f["frame"]
        cell = sheet.crop((r["x"], r["y"], r["x"] + r["w"], r["y"] + r["h"]))
        n = sum(1 for a in cell.getchannel("A").getdata() if a > 0)
        if n > best_n:
            best, best_n = cell, n
    return best


def ladder(key: str) -> str:
    ids = LADDER[key]
    cells = [peak_frame(i) for i in ids]
    w = sum(c.width for c in cells) + 8 * (len(cells) + 1)
    h = max(c.height for c in cells) + 24
    sheet = Image.new("RGB", (w, h), BG)
    d = ImageDraw.Draw(sheet)
    x = 8
    labels = ["T4", "T5", "T6", "T7", "T8 gold"]
    for c, lab in zip(cells, labels):
        base = Image.new("RGBA", c.size, BG + (255,))
        base.alpha_composite(c)
        sheet.paste(base.convert("RGB"), (x, 16 + (h - 24 - c.height)))
        d.text((x, 2), f"{lab} {c.width}x{c.height}", fill=(248, 242, 224))
        x += c.width + 8
    sheet = sheet.resize((sheet.width * 3, sheet.height * 3), Image.NEAREST)
    fn = f"ladder_{key}.png"
    sheet.save(OUT / fn)
    return fn


def status_strip() -> str:
    cells = [(k, Image.open(ROOT / CAT[f"status_{k}"]["sheet"].replace("res://", "")).convert("RGBA")) for k in STATUS]
    rows = []
    for k, sh in cells:
        e = CAT[f"status_{k}"]
        w, h = e["size"]
        n = e["frames"]
        js = json.loads((ROOT / e["json"].replace("res://", "")).read_text(encoding="utf-8"))
        frames = js["frames"] if isinstance(js["frames"], list) else list(js["frames"].values())
        row = Image.new("RGB", (n * (w + 2) + 70, h + 4), BG)
        ImageDraw.Draw(row).text((2, 2), k, fill=(248, 242, 224))
        for i, f in enumerate(frames[:n]):
            r = f["frame"]
            cell = sh.crop((r["x"], r["y"], r["x"] + r["w"], r["y"] + r["h"]))
            base = Image.new("RGBA", cell.size, BG + (255,))
            base.alpha_composite(cell)
            row.paste(base.convert("RGB"), (70 + i * (w + 2), 2))
        rows.append(row)
    out = Image.new("RGB", (max(r.width for r in rows), sum(r.height for r in rows)), BG)
    y = 0
    for r in rows:
        out.paste(r, (0, y))
        y += r.height
    out = out.resize((out.width * 3, out.height * 3), Image.NEAREST)
    out.save(OUT / "status_strip.png")
    return "status_strip.png"


def tier_rows(weapon: str, p: str) -> str:
    row = UP["weapons"][weapon][p]
    html = []
    for t in range(1, 9):
        if t < 4:
            html.append(f"<tr><td>{t}</td><td colspan=\"5\" class=\"dim\">the base weapon: no path yet (base finisher, no status)</td></tr>")
            continue
        fin = by_tier(row["finisher"], t)
        grow = by_tier(row["grow"], t)
        hits = by_tier(row["status_hits"], t) or []
        st = row["status"]
        extra = []
        if t == 8:
            extra.append("gold Ichor look + holy smite column")
        if "chain_jumps" in row:
            extra.append(f"chain jumps {by_tier(row['chain_jumps'], t)}")
        if "missile_count" in row:
            extra.append(f"{by_tier(row['missile_count'], t)} missiles")
        if st in STATUS and hits:
            base_f, per_tier, interval, dmg = STATUS[st]
            frames = base_f + per_tier * (t - 4)
            every = max(6, round(interval * (0.75 if t >= 6 else 1.0)))
            dmg_t = dmg * (2 if t >= 8 else 1)
            stat = f"{st} on hit {', '.join(str(h) for h in hits)}: {frames / 60:.1f} s, {dmg_t} damage every {every / 60:.2f} s"
        else:
            stat = "no status" if not st else f"{st} (no art or rule yet)"
        cell = peak_frame(fin)
        html.append(f"<tr><td>{t}</td><td><code>{fin}</code> ({cell.width}x{cell.height})</td><td>x{grow}</td><td>{stat}</td><td>{'; '.join(extra) or '-'}</td><td>{'pick' if t == 4 else 'grows' if t < 8 else 'Ichor'}</td></tr>")
    return "\n".join(html)


def main() -> int:
    timing = META["timing"]
    diffs = timing.get("tick_diffs_sword_part", timing.get("tick_diffs_vs_tier1", {}))
    all_diffs = timing.get("tick_diffs_vs_tier1", {})
    dmg = timing.get("damage_per_segment", {})
    ladders = {k: ladder(k) for k, *_ in PATHS}
    strip = status_strip()
    sections = []
    for key, title, weapon, p, words in PATHS:
        dm = dmg.get(key, {})
        dmg_row = "".join(f"<td>{dm.get(str(t), '?')}</td>" for t in range(1, 9))
        sections.append(f"""
<section>
<h2>{title}</h2>
<p>{words}</p>
<p class="small">Eight tiers side by side, the same inputs on the same frames. Top row tiers 1 to 4, bottom row 5 to 8. Same swing, same timing.</p>
<img class="gif" src="paths/paths_{key}_1x.gif" alt="{title} tiers 1 to 8, native pixels" width="{META['grids'][key]['tile'][0] * 4 * 2}">
<p class="small"><a href="paths/paths_{key}_3x.gif">same GIF at 3x</a> &middot; <a href="paths/paths_{key}_1x.gif">1x</a></p>
<h3>The finisher at each size (one still each, 3x)</h3>
<img class="still" src="paths/{ladders[key]}" alt="finisher sizes">
<h3>What changes at each tier</h3>
<table><tr><th>Tier</th><th>Finisher sheet</th><th>Size</th><th>Status</th><th>Also</th><th></th></tr>
{tier_rows(weapon, p)}
</table>
<p class="small">Damage the bodies took in this segment (same 4 seconds of input), tiers 1 to 8:</p>
<table class="num"><tr>{''.join(f'<th>T{t}</th>' for t in range(1, 9))}</tr><tr>{dmg_row}</tr></table>
</section>""")
    same = all(v == 0 for v in diffs.values()) if diffs else False
    magic_ok = all(v == 0 for v in all_diffs.values()) if all_diffs else False
    verdict = ("The hero's position, speed, state, attack and drawing were compared tick by tick in the eight runs. <b>Sword segments (ticks 0 to 469): 0 ticks differ</b> between tier 1 and tiers 2 to 8. The body and its timing never change; only the sword sprite, the arc colour, the finisher and the status do." if same else "SWORD TIMING DIFFERS: see paths_meta.json")
    verdict += (" Magic segments: also 0 ticks differ." if magic_ok else " <b>Magic segments: NOT a clean proof.</b> In this capture the tape's run-right press was lost in some of the eight runs (the hero stayed too far from the bodies, so damage reads 0 there). The window probably lost focus while another lane worked. Re-capture with <code>python tools/paths/capture_paths.py</code> when the machine is quiet.")
    html = f"""<!doctype html>
<html lang="en"><head><meta charset="utf-8"><title>Run 05 lane C: upgrade paths, tiers 1 to 8</title>
<style>
body{{background:#1a1526;color:#f8f2e0;font:16px/1.5 system-ui,sans-serif;margin:0 auto;max-width:1040px;padding:16px}}
h1{{font-size:26px;margin:8px 0}} h2{{font-size:21px;margin:30px 0 4px;border-top:2px solid #4a4166;padding-top:14px}} h3{{font-size:15px;color:#b5b4d0;margin:14px 0 4px}}
a{{color:#ffc934}} .small{{color:#b5b4d0;font-size:14px;margin:4px 0}} .dim{{color:#766c98}}
img.gif,img.still{{image-rendering:pixelated;max-width:100%;border:1px solid #4a4166;display:block}}
table{{border-collapse:collapse;font-size:14px;margin:6px 0;width:100%}} td,th{{border:1px solid #4a4166;padding:3px 7px;text-align:left;vertical-align:top}}
th{{background:#2e2742}} table.num td{{text-align:center}} code{{color:#9af5dc}}
.box{{background:#2e2742;border-left:4px solid #ffc934;padding:8px 12px;margin:12px 0}}
</style></head><body>
<h1>Upgrade paths, tier 1 to 8 (Run 05, lane C)</h1>
<p class="small">8 Nov 2026. Look at the GIFs and judge the motion yourself: I only checked stills and numbers.</p>
<div class="box"><b>Same swing, same timing.</b> {verdict}</div>
<p>From tier 4 each weapon follows a path you pick (here the default pick: Blood and Starfall are A or B as named). Tiers 5 to 7 grow it (a bigger finisher, status on more hits, longer and sharper status). Tier 8 is the Ichor version: gold, and a holy smite column next to the finisher. Tiers 1 to 3 are the plain weapon. The sword sprite gets its bigger look at tier 4 (older work, not part of this).</p>
<p><b>Statuses</b> ride on the body that was hit and hurt it a little over time. They never kill and never take the last hit point, so a boss still dies only to a real blow.</p>
<img class="still" src="paths/{strip}" alt="the three status loops">
<p class="small">The three status loops, every frame, 3x: bleeding, burning, shocked.</p>
{''.join(sections)}
<section>
<h2>Not checked, for GG</h2>
<ul>
<li>How the motion feels. Judge the GIFs.</li>
<li>Tier 4 magic does about three times the damage of tier 3 in the same four seconds (chain or missiles hit more bodies, plus the finisher). That is the path doing its job, but it may be too big a step. Say if you want it lower.</li>
<li>The Daggers and the Bow paths have data only here (Spirit arrows work). No art for them yet.</li>
<li>The finisher art is new and had a few look passes (contact sheets and 3x filmstrips), not a long polish. Tell me which one looks weakest.</li>
</ul>
<p class="small">Files: <code>tools/paths/capture_paths.py</code> (tapes, capture, grids), <code>tools/paths/make_paths_page.py</code> (this page), tapes <code>tests/tapes/r5/paths_t1..8.json</code>, proof scene <code>tools/r5c_proof.tscn</code>.</p>
</section>
</body></html>"""
    (ROOT / "proofs" / "r5" / "paths.html").write_text(html, encoding="utf-8")
    print("wrote proofs/r5/paths.html", len(html), "bytes")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
