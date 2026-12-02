"""Compose a take from pieces of others (in-betweens spliced in): python tools/r46a/compose_take.py <new_take> <take>:<a>-<b> <take>:<a>-<b> ...
(inclusive source frame ranges; written as f0..fn into assets/bosses/rimefang_r46/src/takes/<new_take>/, with a pieces.json)."""
import json, shutil, sys
from pathlib import Path
T = Path(__file__).resolve().parents[2] / "assets/bosses/rimefang_r46/src/takes"
dst = T / sys.argv[1]
dst.mkdir(parents=True, exist_ok=True)
for old in dst.glob("f*.png"):
    old.unlink()
k = 0
pieces = []
for spec in sys.argv[2:]:
    take, rng = spec.split(":")
    a, b = (int(x) for x in rng.split("-"))
    for i in range(a, b + 1):
        shutil.copy(T / take / f"f{i}.png", dst / f"f{k}.png")
        pieces.append(f"{take}:{i}")
        k += 1
(dst / "pieces.json").write_text(json.dumps(pieces))
print(sys.argv[1], k, "frames")
