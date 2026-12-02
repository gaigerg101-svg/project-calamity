"""Run 52 lane E: shrink an EXTRA sheet's cell to the union bounding box of everything drawn in it (+ a margin), keeping the feet where they were (the anchor moves with the crop; include_anchor=False lets a flier's anchor lie outside the cell).
EnemyArt builds three textures per drawing and walks every pixel twice in GDScript (_flash_of, _aura_of): its first-use cost follows the cell area, and the authoring canvases were generous.
trim_sheet(clips, anchor, margin=1) -> (clips cropped to one common box, new cell (w, h), new anchor (x, y))."""
from PIL import Image


def trim_sheet(clips: dict, anchor: tuple[int, int], margin: int = 1, include_anchor: bool = True):
    x0 = y0 = 10 ** 6
    x1 = y1 = -1
    for frs in clips.values():
        for f in frs:
            b = f.getchannel("A").getbbox()
            if b:
                x0, y0, x1, y1 = min(x0, b[0]), min(y0, b[1]), max(x1, b[2]), max(y1, b[3])
    cw, ch = next(iter(clips.values()))[0].size
    x0, y0 = max(0, x0 - margin), max(0, y0 - margin)
    x1, y1 = min(cw, x1 + margin), min(ch, y1 + margin)
    # the anchor (the feet) must stay inside the box
    if include_anchor:  # a flier's anchor may lie below everything drawn: it stays outside the cell (the sprite offset still uses it)
        y1 = max(y1, anchor[1] + 1)
    box = (x0, y0, x1, y1)
    out = {k: [f.crop(box) for f in frs] for k, frs in clips.items()}
    return out, (x1 - x0, y1 - y0), (anchor[0] - x0, anchor[1] - y0)
