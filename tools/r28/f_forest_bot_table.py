"""Run 28 lane F: the Forest balance bot's runs as one table (proofs/r28/f/forest_bot/<class>.json).
    python tools/r28/f_forest_bot_table.py
"""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
D = ROOT / "proofs/r28/f/forest_bot"
rows = []
for f in sorted(D.glob("*.json")):
    r = json.loads(f.read_text())
    sc = r["screens"]
    cells = " | ".join(f"{sc[k]['ticks'] / 60:.0f}s h{sc[k]['hits']} d{sc[k]['deaths']} k{sc[k]['kills']}" if k in sc else "-" for k in [f"s{i}" for i in range(7)])
    rows.append(f"| {r['class']} | {r['seconds']} s | {r['deaths']} | {r['kills']} | {r['reached_end']} | {cells} |")
print("| Class | Time | Deaths | Kills | Reached the arena | s0 | s1 | s2 | s3 | s4 | s5 | s6 |")
print("|---|---|---|---|---|---|---|---|---|---|---|---|")
print("\n".join(rows))
