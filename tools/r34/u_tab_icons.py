#!/usr/bin/env python3
"""Run 34 lane U: the simple Tab's missing power icons, 16x16, drawn by hand from art/palette.json colours (ASCII maps; no AI, no mock-up).
Legend: . clear, # ink, w white f8f2e0, s steel b5b4d0, l lavender 766c98, v arcanum_3 8f80f0, g ichor_3 ffc934 (parry only: gold is the parry colour), h ichor_4 fff08a,
t sagitta_3 2ed0be, c cloth_mid 4a4166.  Run: python tools/r34/u_tab_icons.py  -> assets/ui/icons/tab/*.png and a 4x sheet in proofs/r34/u/tab_icons_sheet.png"""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
COL = {"#": "0b0912", "w": "f8f2e0", "s": "b5b4d0", "l": "766c98", "v": "8f80f0", "g": "ffc934", "h": "fff08a", "t": "2ed0be", "c": "4a4166"}
ICONS = {
    "jump": [
        "................",
        ".......##.......",
        "......#ww#......",
        ".....#wwss#.....",
        "....#wwsssl#....",
        "...#wwwssssl#...",
        "..######ss#####.",
        "......#ssl#.....",
        "......#ssl#.....",
        "......#sll#.....",
        ".....########...",
        "....#cccccccc#..",
        "....##########..",
        "................",
        "................",
        "................",
    ],
    "double_jump": [
        "................",
        ".......##.......",
        "......#ww#......",
        ".....#wssw#.....",
        "....#ws##sw#....",
        ".....##..##.....",
        "................",
        ".......##.......",
        "......#ww#......",
        ".....#wssw#.....",
        "....#wssssw#....",
        "...#wss##ssw#...",
        "..#ws##..##sw#..",
        "...##......##...",
        "................",
        "................",
    ],
    "dash": [
        "................",
        "................",
        "......##........",
        "......#w#.......",
        ".##...#ww#......",
        "#ww#..#wsw#.....",
        ".##...#wssw#....",
        "......#wsssw#...",
        "......#wsssw#...",
        ".##...#wssw#....",
        "#ww#..#wsw#.....",
        ".##...#ww#......",
        "......#w#.......",
        "......##........",
        "................",
        "................",
    ],
    "parry": [
        "................",
        ".......##.......",
        "......#hh#......",
        "......#hg#......",
        ".....#hggg#.....",
        "..####hggg####..",
        ".#hhhhhgggggggg#",
        "..####hggg####..",
        ".....#hggg#.....",
        "......#gg#......",
        "......#gg#......",
        ".......##.......",
        "................",
        "................",
        "................",
        "................",
    ],
    "grapple": [
        ".........##.....",
        ".........#w#....",
        ".........#w#....",
        ".........#w#....",
        ".........#w#....",
        ".........#w#....",
        ".........#w#....",
        "..##.....#w#....",
        ".#ww#....#w#....",
        "#ww#w#..#ww#....",
        "#w#.#w####w#....",
        "#ww##wwwwww#....",
        ".#wwwwwwww#.....",
        "..########......",
        "................",
        "................",
    ],
    "fist": [
        "................",
        "..#.....#.....#.",
        "...#...#.....#..",
        "....#.#.....#...",
        "....#####.......",
        "...#wwwwww#.....",
        "..#wwwwwwwss#...",
        "..#wwwwwwwss#...",
        "..#wwwwwwssll#..",
        "..#wwwwwsslll#..",
        "...#sssssllll#..",
        "....#lllllll#...",
        ".....#######....",
        "................",
        "................",
        "................",
    ],
    "float": [
        "................",
        ".......###......",
        "......#www#.....",
        ".....#wwwss#....",
        "....#wwwsssl#...",
        "....#wwsslsl#...",
        "...#wwssllsl#...",
        "...#wsslllsl#...",
        "....#sslll#.....",
        ".....#sll#......",
        "......#l#.......",
        ".....#l#........",
        "....##..........",
        "................",
        "................",
        "................",
    ],
}


def main() -> None:
    out = ROOT / "assets" / "ui" / "icons" / "tab"
    out.mkdir(parents=True, exist_ok=True)
    names = list(ICONS)
    sheet = Image.new("RGB", (len(names) * 72 + 8, 80), (26, 21, 38))
    for i, n in enumerate(names):
        rows = ICONS[n]
        assert len(rows) == 16 and all(len(r) == 16 for r in rows), n
        im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
        for y, r in enumerate(rows):
            for x, ch in enumerate(r):
                if ch != ".":
                    h = COL[ch]
                    im.putpixel((x, y), (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255))
        im.save(out / f"{n}.png")
        big = im.resize((64, 64), Image.NEAREST)
        sheet.paste(big, (8 + i * 72, 8), big)
    p = ROOT / "proofs" / "r34" / "u"
    p.mkdir(parents=True, exist_ok=True)
    sheet.save(p / "tab_icons_sheet.png")
    print("icons:", names)


if __name__ == "__main__":
    main()
