"""Run 29 lane F: the pixelfx pass's pick rows (3 candidates next to the hero on proofs/fx_pick/, picked by eye; only picks in
data/fx_picks.json ship). It reuses tools/fx_pick/render.py + compose.py (the same page, the same measures) with:
  - its own rows (ids F01..), appended to the page's ROWS;
  - its own ramps (the Forest's: bark, sap amber, sap crimson, mould, cold teal, forest ground), written into a palette file
    tools/r29/f_palette.json = art/palette.json + these ramps (art/palette.json itself is not touched);
  - a Forest background for its rows (proofs/r28/frames/o_shots_g/forest_left.png, 1x), the lab's for the rest.

  python tools/r29/f_fx_pick.py render [--only F01,F02] [--force]
  python tools/r29/f_fx_pick.py compose [--only F01,F02]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "fx_pick"))
import rows  # noqa: E402

PAL_OUT = ROOT / "tools" / "r29" / "f_palette.json"
FOREST_BG = ROOT / "proofs" / "r28" / "frames" / "o_shots_g" / "forest_left.png"

FOREST_RAMPS = {  # master colours only (the page's zero-mixel check reads art/palette.json "master")
    "f_bark": ["#0b0912", "#3b221f", "#6b4230", "#9c6a42"],
    "f_sap": ["#3b221f", "#8a4410", "#e08a14"],  # the world's dim Ichor amber (below danger)
    "f_danger": ["#5a1e2e", "#9a1d3c", "#e0314a", "#ff7a66"],  # the Sapheart's crimson (the brightest thing)
    "f_mould": ["#0c3f4c", "#4a4e5c", "#14808a"],
    "f_teal": ["#0c3f4c", "#14808a", "#2ed0be", "#9af5dc"],  # the spare: cold teal, never gold
    "f_ground": ["#1a1526", "#23202b", "#3b221f", "#4a4e5c"],  # the Forest floor's own darks (the dash dust)
    "f_dust": ["#9c6a42", "#b8a58a", "#d9cbb0"],  # lifted Forest dirt (the dash dust): a step above the floor
    "f_leaf": ["#1f4420", "#6b4230", "#9c6a42", "#8a4410"],
    "f_light": ["#2e2742", "#4a4166", "#766c98"],  # the shaft: cool, low (never white, never a block)
}

# id, event, ramp, anchor, hero clip, drawing, [A, B, C]
F_ROWS: list[tuple[str, str, str, str, str, int, list[str]]] = [
    ("F01", "crunch: light hit", "steel", "front", "sword_hit1", 4, ["impacts/hit-flash", "impacts/hit-spark", "calamity/hit-spark"]),
    ("F02", "crunch: heavy hit", "ferrum", "front", "sword_hit3", 4, ["impacts/blunt-hit", "calamity/big-hit", "impacts/bullet-impact"]),
    ("F03", "crunch: kill / big boss blow", "steel", "front", "sword_hit3", 5, ["calamity/big-hit", "impacts/crit-hit", "calamity/crit-hit"]),
    ("F04", "fist: punch", "bone", "front", "sword_hit1", 4, ["impacts/blunt-hit", "impacts/hit-spark", "melee/hammer-smash"]),
    ("F05", "fist: rising kick", "bone", "front", "sword_hit3", 4, ["melee/uppercut", "calamity/air-push", "calamity/dash-wind@-90"]),
    ("F06", "fist: air kick landing", "f_ground", "feet", "land_hard", 1, ["impacts/heavy-landing", "moves/earth-stomp", "impacts/ground-slam"]),
    ("F07", "dash dust (ground)", "f_ground", "heels", "dash", 2, ["calamity/dust-puff", "spawn/poof", "nothing"]),
    ("F08", "dash trail", "steel", "behind", "dash", 2, ["calamity/dash-wind", "calamity/dash-thin", "calamity/air-push"]),
    ("F09", "a parried shot", "steel", "hand", "parry_ferrum", 3, ["impacts/ricochet", "impacts/parry", "calamity/parry-flash"]),
    ("F10", "Forest: light shaft", "f_light", "body", "idle", 0, ["weather/god-rays", "calamity/world_god_rays", "weather/fog"]),
    ("F11", "Forest: moss drip", "f_mould", "head", "idle", 0, ["water/drip", "water/rain-splash", "nothing"]),
    ("F12", "Forest: falling leaves", "f_leaf", "body", "idle", 0, ["weather/falling-leaves", "calamity/world_leaf", "nature/leaf-storm"]),
    ("F13", "Sapheart: volley spore burst", "f_danger", "ahead", "idle", 0, ["nature/spore-burst", "nature/poison-cloud", "impacts/hit-spark"]),
    ("F14", "Sapheart: root row", "f_danger", "ground_front", "idle", 0, ["nature/root-snare", "nature/earth-spike", "nature/thorns"]),
    ("F15", "Sapheart: thorn pod burst", "f_danger", "ground_front", "idle", 0, ["nature/thorns", "nature/spore-burst", "explosions/dirt-explosion"]),
    ("F16", "Sapheart: the tear (a root snaps)", "f_bark", "ahead", "idle", 0, ["nature/vine-whip", "melee/whip-crack", "explosions/dirt-explosion"]),
    ("F17", "Sapheart: sap lance", "f_danger", "ahead", "idle", 0, ["arcane/arcane-beam", "calamity/arcane-laser", "water/water-jet"]),
    ("F18", "Sapheart: the kill", "f_bark", "ahead", "idle", 0, ["spawn/shatter-death", "nature/leaf-storm", "spawn/disintegrate"]),
    ("F19", "Sapheart: the spare", "f_teal", "ahead", "idle", 0, ["nature/healing-bloom", "spawn/soul-rise", "nature/root-snare"]),
    ("F20", "Mawroot bite", "f_danger", "front", "hurt", 1, ["melee/claw-swipe", "melee/double-slash", "nature/vine-whip"]),
    ("F21", "Logroller: the log lands", "f_bark", "ground_front", "idle", 0, ["impacts/ground-slam", "moves/ground-pound", "nature/quake"]),
    ("F22", "Rot Crow dive", "f_bark", "ahead", "idle", 0, ["calamity/dash-wind", "calamity/dash-thin", "melee/thrust"]),
    ("F23", "Hanging Husk burst", "f_danger", "head", "idle", 0, ["nature/spore-burst", "nature/poison-cloud", "nature/acid-splash"]),
    ("F24", "Forest enemy death", "f_bark", "ahead", "idle", 0, ["explosions/dirt-explosion", "explosions/small-explosion", "impacts/blunt-hit"]),  # (round 2: shatter-death and disintegrate are actor effects)
]
F_TARGET = {"F01", "F02", "F03", "F04", "F05"}


def write_palette() -> None:
    pal = json.loads((ROOT / "art" / "palette.json").read_text(encoding="utf-8"))
    pal["ramps"].update(FOREST_RAMPS)
    PAL_OUT.write_text(json.dumps(pal, indent=1), encoding="utf-8")


def install(only: set[str] | None) -> None:
    rows.ROWS.extend(F_ROWS)
    rows.TARGET_ROWS.update(F_TARGET)
    for r in F_ROWS:
        rows.CURRENT.setdefault(r[0], None)


def main() -> int:
    if len(sys.argv) < 2 or sys.argv[1] not in ("render", "compose"):
        print(__doc__)
        return 2
    mode = sys.argv[1]
    rest = sys.argv[2:]
    only_s = ""
    for i, a in enumerate(rest):
        if a == "--only" and i + 1 < len(rest):
            only_s = rest[i + 1]
    if not only_s:
        only_s = ",".join(r[0] for r in F_ROWS)
        rest = rest + ["--only", only_s]
    write_palette()
    install(set(only_s.split(",")))
    sys.argv = [sys.argv[0]] + rest
    if mode == "render":
        import render
        render.PALETTE = PAL_OUT
        base_colours = render.ramp_colours
        base_run = render.subprocess.run

        def colours(name: str) -> list[str]:
            # the Forest's ramps get no ivory core (a white pixel in bark dust or a light shaft is the brightest thing on screen)
            return list(FOREST_RAMPS[name]) if name in FOREST_RAMPS else base_colours(name)

        def run(cmd, *a, **k):  # the same for the snap set: "<f_ramp>,white" -> "<f_ramp>"
            if isinstance(cmd, list) and "--snap" in cmd:
                i = cmd.index("--snap") + 1
                ramp = cmd[i].split(",")[0]
                if ramp in FOREST_RAMPS:
                    cmd = cmd[:i] + [ramp] + cmd[i + 1:]
            return base_run(cmd, *a, **k)
        render.ramp_colours = colours
        render.subprocess.run = run
        return render.main()
    import compose
    from PIL import Image
    lab_bg = compose.background

    def bg() -> Image.Image:
        im = Image.open(FOREST_BG).convert("RGBA")
        return im.crop((224, 248, 224 + compose.CW, 248 + compose.CH))
    compose.background = bg if FOREST_BG.exists() else lab_bg
    return compose.main()


if __name__ == "__main__":
    raise SystemExit(main())
