#!/usr/bin/env python3
"""The Veinwyrm's effects (Run 03, block B4): six pixelfx effects recoloured to the worm's owner colours, imported into data/fx_catalog_world.json.

  python tools/boss_art/worm_fx.py            # every effect below
  python tools/boss_art/worm_fx.py shard      # one

Same pipeline as world_fx.py (game-export.mjs, palette snap, fx_import.py). Colour by owner (brief section 2): the worm is bone, amber crystal and
umber; its effects are amber and gold; ONLY its spit (and the pools it leaves) is sickly gold-green. Afterwards: the shared --import, then
fx_import.gd with --catalog=res://data/fx_catalog_world.json (builds the SpriteFrames .tres).
"""
from __future__ import annotations

import json
import shutil
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import world_fx as W  # noqa: E402  (run(), crop_sheet, paths)

AMBER = ["#3b221f", "#6b4230", "#8a4410", "#e08a14", "#ffc934", "#fff08a", "#ffc890", "#f8f2e0"]
SAND = ["#3b221f", "#6b4230", "#8a4410", "#9c6a42", "#b8a58a", "#e08a14", "#ffc890", "#f8f2e0"]
SICK = ["#1a1526", "#1f4420", "#3f9a2a", "#8a4410", "#86e03a", "#e08a14", "#d4ff86", "#fff08a"]
SICK4 = ["#1f4420", "#3f9a2a", "#86e03a", "#e08a14"]
BONE = ["#1a1526", "#3b221f", "#6b4230", "#9c6a42", "#b8a58a", "#d4c4a8", "#f8f2e0", "#ffffff"]
GLOW = ["#3b221f", "#8a4410", "#e08a14", "#ffc934", "#fff08a"]

SPECS: dict[str, dict] = {
    # ice/ice-lance recoloured gold: the lit segments' shard (16 angles: it flies at any aim)
    "shard": {"effect": "ice/ice-lance", "opts": {"palette": AMBER, "length": 22}, "fps": 10, "keep": 8, "kind": "charged", "radius": 40,
              "snap": "ichor,hero_leather,umbra,white", "ramp": "ichor", "max": 400, "angles": "0,22,45,67,90,112,135,157,180,202,225,247,270,292,315,337"},
    # nature/acid-splash: the spit lands (sickly gold-green: the ONLY green-gold on this boss)
    "spit": {"effect": "nature/acid-splash", "opts": {"palette": SICK}, "fps": 15, "keep": 14, "kind": "boss",
             "snap": "enemy,ichor,hero_leather,white", "ramp": "enemy", "max": 128},
    # nature/toxic-puddle: the pool the spit leaves (a looping puddle that shrinks the safe ground)
    "pool": {"effect": "nature/toxic-puddle", "opts": {"palette": SICK, "sheen": SICK4, "width": 30}, "fps": 10, "keep": 20, "kind": "boss",
             "snap": "enemy,ichor,hero_leather,white", "ramp": "enemy", "max": 128},
    # nature/tornado: gold sand (phase 2)
    "tornado": {"effect": "nature/tornado", "opts": {"palette": SAND, "dust": SAND[:5], "leaves": AMBER, "height": 88}, "fps": 10, "keep": 16, "kind": "boss",
                "snap": "ichor,hero_leather,umbra,bone,white", "ramp": "umbra", "max": 200},
    # nature/quake: the floor shudders where it will burst out (the telegraph mark)
    "quake": {"effect": "nature/quake", "opts": {"palette": BONE, "glow": GLOW, "reach": 56}, "fps": 12, "keep": 14, "kind": "boss",
              "snap": "ichor,hero_leather,bone,white", "ramp": "umbra", "max": 200},
    # nature/earth-spike: spikes of earth and bone break the floor where it will burst out
    "spike": {"effect": "nature/earth-spike", "opts": {"palette": BONE, "glow": GLOW, "height": 40}, "fps": 12, "keep": 10, "kind": "boss",
              "snap": "ichor,hero_leather,bone,white", "ramp": "umbra", "max": 260},
}

UMBER = ["#3b221f", "#6b4230", "#9c6a42", "#b8a58a", "#d4c4a8", "#f8f2e0"]
EARTH = ["#1a1526", "#3b221f", "#6b4230", "#8a4410", "#9c6a42", "#b8a58a", "#d4c4a8", "#f8f2e0"]
THORN = ["#3b221f", "#8a4410", "#e08a14", "#ffc934"]
CAPS = ["#3b221f", "#6b4230", "#8a4410", "#bf5700", "#e8823a", "#ffc890"]
STEM = ["#6b4230", "#9c6a42", "#b8a58a", "#d4c4a8", "#f8f2e0"]
SPARK = ["#fff08a", "#ffc934", "#e08a14", "#bf5700"]

# Run 04B C-s1: the unused pixelfx nature set, recoloured. Bone / umber / amber for the worm's own (roots, thorns, vine, boulder);
# sickly gold-green ONLY for the spore and the cloud (poison).
SPECS.update({
    # nature/root-snare: roots coil up out of the floor and hold (the root wave: one of these at every step of the wave)
    "root": {"effect": "nature/root-snare", "opts": {"palette": EARTH, "glow": THORN}, "fps": 10, "keep": 14, "kind": "boss",
             "snap": "ichor,hero_leather,bone,white", "ramp": "umbra", "max": 200},
    # nature/thorns: a row of thorns bursts out of the floor (the thorn burst)
    "thorns": {"effect": "nature/thorns", "opts": {"palette": EARTH, "glow": THORN, "soil": EARTH, "count": 5}, "fps": 10, "keep": 10, "kind": "boss",
               "snap": "ichor,hero_leather,bone,white", "ramp": "umbra", "max": 260},
    # nature/vine-whip: a vine rises from the ground and whips across (the vine whip)
    "vine": {"effect": "nature/vine-whip", "opts": {"palette": EARTH, "thorn": THORN, "soil": EARTH}, "fps": 12, "keep": 16, "kind": "boss",
             "snap": "ichor,hero_leather,bone,white", "ramp": "umbra", "max": 240},
    # nature/poison-cloud: the poison cloud a spore pod leaves (sickly gold-green: allowed, it is poison)
    "cloud": {"effect": "nature/poison-cloud", "opts": {"palette": SICK, "spread": 0.8}, "fps": 10, "keep": 14, "kind": "boss",
              "snap": "enemy,ichor,hero_leather,white", "ramp": "enemy", "max": 240},
    # nature/spore-burst: a pod swells and bursts into spores (poison again: gold-green; the cap and stem are worm umber and bone)
    "spore": {"effect": "nature/spore-burst", "opts": {"palette": SICK, "cap": CAPS, "stem": STEM}, "fps": 10, "keep": 20, "kind": "boss",
              "snap": "enemy,ichor,hero_leather,bone,white", "ramp": "enemy", "max": 260},
    # nature/boulder: a thrown boulder and its landing (umber and bone stone)
    "boulder": {"effect": "nature/boulder", "opts": {"palette": EARTH, "sparks": SPARK}, "fps": 12, "keep": 11, "kind": "boss",
                "snap": "ichor,hero_leather,bone,white", "ramp": "umbra", "max": 264},
})


def crop_angles(png: Path, js: Path, keep: int, radius: int) -> None:
    """A multi-angle sheet (rows = angles, columns = frames): keep the first `keep` frames and a window of +-radius px around the pivot in every cell
    (the ice lance sheds a 100 px trail that would make every cell 228 px wide), fix the json."""
    from PIL import Image
    data = json.loads(js.read_text(encoding="utf-8"))
    px = data["meta"]["pixelfx"]
    n = int(px["frames"])
    keep = min(keep, n)
    cw, ch = px["frameSize"]
    pv = px["pivot"]
    angles = [int(a) for a in px["angles"]]
    im = Image.open(png).convert("RGBA")
    size = radius * 2
    sheet = Image.new("RGBA", (keep * size, len(angles) * size), (0, 0, 0, 0))
    for r in range(len(angles)):
        for i in range(keep):
            cell = im.crop((i * cw, r * ch, (i + 1) * cw, (r + 1) * ch))
            win = Image.new("RGBA", (size, size), (0, 0, 0, 0))
            win.paste(cell.crop((pv[0] - radius, pv[1] - radius, pv[0] + radius, pv[1] + radius)), (0, 0))
            sheet.paste(win, (i * size, r * size))
    sheet.save(png)
    name = data["meta"]["image"].rsplit(".", 1)[0]
    fps = int(px["fps"])
    frames = []
    tags = []
    for r, a in enumerate(angles):
        tags.append({"name": "a%03d" % (a % 360), "from": r * keep, "to": r * keep + keep - 1, "direction": "forward"})
        for i in range(keep):
            frames.append({"filename": f"{name} a{a % 360:03d} {i}", "frame": {"x": i * size, "y": r * size, "w": size, "h": size}, "rotated": False, "trimmed": False,
                           "spriteSourceSize": {"x": 0, "y": 0, "w": size, "h": size}, "sourceSize": {"w": size, "h": size}, "duration": round(1000 / fps)})
    data["frames"] = frames
    data["meta"]["frameTags"] = tags
    data["meta"]["size"] = {"w": keep * size, "h": len(angles) * size}
    px["frames"] = keep
    px["columns"] = keep
    px["frameSize"] = [size, size]
    px["pivot"] = [radius, radius]
    js.write_text(json.dumps(data, indent=1), encoding="utf-8", newline="\n")
    print(f"  cropped {name}: cell {cw}x{ch} -> {size}x{size}, {len(angles)} angles x {keep} frames")


def build(key: str, spec: dict) -> None:
    gid = f"world_worm_{key}"
    out = W.WIP / gid
    if out.exists():
        shutil.rmtree(out)
    out.mkdir(parents=True)
    cmd = ["node", str(W.EXPORTER), spec["effect"], "--name", gid, "--out", str(out), "--opts", json.dumps(spec["opts"]), "--angles", spec.get("angles", "0"),
           "--snap", spec["snap"], "--ramp", spec["ramp"], "--fps", str(spec["fps"]), "--pad", "1", "--max", str(spec["max"])]
    sys.stdout.write(W.run(cmd, cwd=W.ROOT / "tools" / "pixelfx"))
    png, js = out / f"{gid}.png", out / f"{gid}.json"
    if "angles" in spec:
        crop_angles(png, js, int(spec["keep"]), int(spec.get("radius", 40)))
    else:
        W.crop_sheet(png, js, int(spec["keep"]))
    sys.stdout.write(W.run([sys.executable, str(W.ROOT / "tools" / "fx_import.py"), str(png), str(js), "--id", gid, "--kind", spec["kind"], "--ramp",
                            spec["ramp"], "--catalog", W.CATALOG], cwd=W.ROOT))


def main() -> int:
    keys = sys.argv[1:] or list(SPECS)
    for k in keys:
        if k not in SPECS:
            raise SystemExit(f"unknown effect {k} (known: {', '.join(SPECS)})")
        print(f"== {k}")
        build(k, SPECS[k])
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
