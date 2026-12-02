#!/usr/bin/env python3
"""Run 37 W: the built StorySlot positions (data/snow/*.json "slots"): the table the lead copies into docs/reports/V3_RUN_37.md and docs/goal37/STORY_SLOTS.md."""
import json
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
rows = []
for piece in ("trail", "falls", "ridge", "mountain", "join"):
    p = ROOT / "data" / "snow" / f"{piece}.json"
    if not p.exists():
        continue
    d = json.loads(p.read_text())
    for s in d.get("slots", []):
        rows.append((s["id"], piece, s.get("sub", ""), s["x"], s["y"], "lore cairn (optional ledge)" if s.get("lore") else "story beat"))
print("| id | piece | sub-area | world x | world y | kind |\n|---|---|---|---|---|---|")
for r in sorted(rows):
    print("| %s | %s | %s | %d | %d | %s |" % r)
