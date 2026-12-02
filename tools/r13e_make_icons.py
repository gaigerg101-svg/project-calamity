"""Run 13 E: the 12 px icons of the five new upgrades, drawn as pixel grids in the same style as assets/skill_icons/r10c (an ink outline round
every shape, each weapon's own three-step ramp: magic violet, bow teal, sword crimson; cream only for a glint).
  python tools/r13e_make_icons.py      writes assets/skill_icons/r10c/<node id>.png
"""
from __future__ import annotations

from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets" / "skill_icons" / "r10c"
INK = (11, 9, 18, 255)
CREAM = (248, 242, 224, 255)
RAMPS = {
    "magic": {"L": (208, 200, 255, 255), "M": (143, 128, 240, 255), "D": (91, 71, 201, 255)},
    "bow": {"L": (154, 245, 220, 255), "M": (46, 208, 190, 255), "D": (20, 128, 138, 255)},
    "sword": {"L": (255, 122, 102, 255), "M": (224, 49, 74, 255), "D": (154, 29, 60, 255)},
}
ICONS: dict[str, tuple[str, list[str]]] = {
    # a bolt that hits, then lightning leaps to a second foe
    "magic_bolt_chain": ("magic", [
        "............",
        ".LL.........",
        ".LD.........",
        "..L.........",
        "...LL.......",
        "....L.......",
        "....LLL.....",
        "......L.....",
        ".......L....",
        "........LD..",
        "........DL..",
        "............"]),
    # a bolt meets a wall and comes back
    "magic_bolt_bounce": ("magic", [
        "..........D.",
        "..........D.",
        "..........D.",
        "LLLLLLLLM.D.",
        "........L.D.",
        ".......L..D.",
        "......L...D.",
        ".....L....D.",
        "..LCL.....D.",
        "..LL......D.",
        "..L.......D.",
        "..........D."]),
    # a bolt curving down onto a target
    "magic_bolt_seek": ("magic", [
        "............",
        "LL..........",
        "..LL........",
        "....L.......",
        ".....L......",
        ".....L......",
        "......L.....",
        "......L.MM..",
        ".......MLLM.",
        ".......MLCM.",
        "........MM..",
        "............"]),
    # the cut, then its echo a step behind
    "sword_echo": ("sword", [
        ".........LL.",
        "........LM..",
        ".......LM...",
        "......LM..D.",
        ".....LM..D..",
        "....LM..D...",
        "...LM..D....",
        "..LM..D.....",
        ".LM..D......",
        ".M..D.......",
        "...D........",
        "............"]),
    # the ice lance breaking into shards
    "bow_ice_shatter": ("bow", [
        "..........L.",
        ".........L..",
        "............",
        "........C.LL",
        ".......LM...",
        "......LM..L.",
        ".....LM....L",
        "....LM......",
        "...LM.......",
        "..LM........",
        ".LM.........",
        ".D.........."]),
}


def draw(ramp_name: str, grid: list[str]) -> Image.Image:
    ramp = RAMPS[ramp_name]
    im = Image.new("RGBA", (12, 12), (0, 0, 0, 0))
    filled: set[tuple[int, int]] = set()
    for y, row in enumerate(grid):
        assert len(row) == 12, (ramp_name, y, row)
        for x, ch in enumerate(row):
            if ch == ".":
                continue
            im.putpixel((x, y), CREAM if ch == "C" else ramp[ch])
            filled.add((x, y))
    for (x, y) in list(filled):  # the ink outline: every empty 4-neighbour of a shape
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = x + dx, y + dy
            if 0 <= nx < 12 and 0 <= ny < 12 and (nx, ny) not in filled:
                im.putpixel((nx, ny), INK)
    return im


def main() -> None:
    for name, (ramp, grid) in ICONS.items():
        p = OUT / f"{name}.png"
        draw(ramp, grid).save(p)
        print(p)


if __name__ == "__main__":
    main()
