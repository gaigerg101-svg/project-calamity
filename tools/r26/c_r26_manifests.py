#!/usr/bin/env python3
"""Run 26 lane C: a manifests root for tools/r26/detect.py --manifests=<root> when the frames were taken with F2 WORLD > R26 ROOM POLISH on:
<root>/art/arenas/trials/<room>/props.json = the room's props_r26.json (or its props.json where it has no polished take).
    python tools/r26/c_r26_manifests.py   -> proofs/r26/c/manifests_r26/
"""
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TR = ROOT / "art" / "arenas" / "trials"
OUT = ROOT / "proofs" / "r26" / "c" / "manifests_r26"
for d in sorted(TR.iterdir()):
    src = d / "props_r26.json"
    if not src.exists():
        src = d / "props.json"
    if src.exists():
        dst = OUT / "art" / "arenas" / "trials" / d.name / "props.json"
        dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(src, dst)
        print(d.name, "<-", src.name)
print("root:", OUT)
