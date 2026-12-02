#!/usr/bin/env python3
"""Run 11 lane A: proofs/sfx_pick_sword/index.html from proofs/sfx_pick_sword/report.json (tools/sound/r11_sword_build.py).
Per job: A = the sound the game plays now (the old set), B and C = the new candidates, each file with its loudness, peak and low end."""
from __future__ import annotations

import html
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DIR = ROOT / "proofs" / "sfx_pick_sword"
JOBS = {
    "whoosh_light": "Whoosh, light: hit 1, air slash, pogo",
    "whoosh_medium": "Whoosh, medium: hit 2, up slash, Spin Slash",
    "whoosh_heavy": "Whoosh, heavy: hit 3, Dash Slash, Charged Cleave, Reaper",
    "hit_light": "Hit, light: hits 1 and 2, air, up, pogo, Spin Slash",
    "hit_heavy": "Hit, heavy: hit 3, Dash Slash, Reaper",
    "hit_crit": "Hit, critical (sword crits)",
    "cleave_slam": "Charged Cleave slam: the biggest",
}


def cell(files: list[dict]) -> str:
    out = []
    for f in files:
        src = "../../" + f["file"]
        out.append(f'<div class="f"><audio controls preload="none" src="{html.escape(src)}"></audio>'
                   f'<span>{f["lufs"]} LUFS, peak {f["peak"]} dB, low end {f["low"]}%</span></div>')
    return "".join(out)


def main() -> None:
    rep = json.loads((DIR / "report.json").read_text(encoding="utf-8"))
    rows = []
    for kind, label in JOBS.items():
        k = rep["kinds"][kind]
        rows.append(f"<tr><th>{html.escape(label)}<br><small>A {k['a_lufs']} LUFS, B / C matched to {k['target_lufs']}</small></th>"
                    f"<td>{cell(k['a_files'][:4])}</td><td>{cell(k['b'])}</td><td>{cell(k['c'])}</td></tr>")
    page = f"""<!doctype html><html><head><meta charset="utf-8"><title>Sword Sound Pick</title>
<style>
:root{{--bg:#14121c;--fg:#e8e4f0;--mut:#9a94ad;--line:#2c2838;--acc:#ffc934}}
body{{background:var(--bg);color:var(--fg);font:14px/1.4 system-ui,sans-serif;margin:16px}}
table{{border-collapse:collapse;width:100%}}th,td{{border:1px solid var(--line);padding:8px;vertical-align:top;text-align:left}}
th small{{color:var(--mut);font-weight:normal}}.f{{display:flex;gap:8px;align-items:center;margin:4px 0}}.f span{{color:var(--mut);font-size:12px}}
audio{{height:28px;width:220px}}h1{{font-size:18px}}.def{{color:var(--acc)}}
</style></head><body>
<h1>Sword sound pick (Run 11, lane A)</h1>
<p>GG: "The sword doesn't feel threatening or powerful." Only the sword's sounds change. <b>A</b> = what the game plays now.
<b class="def">B = in the game now (lead's guess, GG to confirm)</b>: {html.escape(rep['words']['b'])}.
<b>C</b>: {html.escape(rep['words']['c'])}.</p>
<p>Switch in game: F2 &gt; SOUND &gt; SWORD SOUND NEW (OFF = A) and SWORD SOUND SET (1 = B, 2 = C). Each new file is loudness-matched to A of the
same job; heavy jobs (hit 3, the Cleave) are 1.5-2.5 dB louder on purpose. Louder still with the sword's tier (+0.4 dB a tier, at most +2.8).</p>
<table><tr><th>Job</th><th>A (now)</th><th>B (default)</th><th>C</th></tr>{''.join(rows)}</table>
<p>Tell the lead: "sword B" or "sword C" (or per job, e.g. "hits C, whooshes B").</p>
</body></html>"""
    (DIR / "index.html").write_text(page, encoding="utf-8")
    print(DIR / "index.html")


if __name__ == "__main__":
    main()
