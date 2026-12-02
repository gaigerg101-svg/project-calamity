"""Run 52 lane E: every clip a sheet had in git HEAD is pixel-identical in the working copy (aligned on the anchor; a trimmed cell may be wider now):
  python tools/r52e/same_clips.py snow/warden [forest/rot_crow ...]
Prints per sheet: clips compared, clips changed, the NEW clip names."""
import io
import json
import subprocess
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]


BASE = "HEAD"
for _a in sys.argv[1:]:
    if _a.startswith("--base="):
        BASE = _a[7:]


def git_show(rel: str) -> bytes:
    return subprocess.run(["git", "-C", str(ROOT), "show", f"{BASE}:{rel}"], check=True, capture_output=True).stdout


def frames(png: Image.Image, meta: dict, name: str, cd: dict) -> list[Image.Image]:
    cw, ch = meta["cell"]
    ax, ay = meta["anchor"]
    out = []
    for i in range(int(cd["frames"])):
        cell = png.crop((i * cw, int(cd["row"]) * ch, (i + 1) * cw, (int(cd["row"]) + 1) * ch))
        canvas = Image.new("RGBA", (400, 400), (0, 0, 0, 0))
        canvas.alpha_composite(cell, (200 - ax, 200 - ay))
        out.append(canvas)
    return out


def sheets(meta: dict, png: Image.Image, extras: dict[str, Image.Image]) -> dict[str, list[Image.Image]]:
    res = {n: frames(png, meta, n, cd) for n, cd in meta["clips"].items()}
    for ex in meta.get("extra", []) or []:
        im = extras[ex["file"]] if "file" in ex else None
        em = {"cell": ex["cell"], "anchor": ex["anchor"]}
        for n, cd in ex["clips"].items():
            res[n] = frames(im, em, n, cd)
    return res


def load(rel_dir: str, name: str, head: bool) -> dict[str, list[Image.Image]]:
    def rd(rel: str) -> bytes:
        return git_show(rel) if head else (ROOT / rel).read_bytes()
    meta = json.loads(rd(f"{rel_dir}/{name}.json"))
    png = Image.open(io.BytesIO(rd(f"{rel_dir}/{name}.png"))).convert("RGBA")
    extras = {}
    for ex in meta.get("extra", []) or []:
        f = ex.get("file") or ex.get("sheet") or ex.get("png")
        ex["file"] = f
        extras[f] = Image.open(io.BytesIO(rd(f"{rel_dir}/{f}"))).convert("RGBA")
    return sheets(meta, png, extras)


for key in [a for a in sys.argv[1:] if not a.startswith("--")]:
    world, name = key.split("/")
    rel = f"assets/enemies_r52/{world}/{name}"
    old = load(rel, name, True)
    new = load(rel, name, False)
    changed = [n for n in old if n not in new or len(old[n]) != len(new[n]) or any(a.tobytes() != b.tobytes() for a, b in zip(old[n], new[n]))]
    print(f"{key:16s} compared {len(old)} clips, changed {changed or 'none'}, new {[n for n in new if n not in old]}")
