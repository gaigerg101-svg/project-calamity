"""Run 52 lane E: hurt (top row) over hurt_back (bottom row) of each named sheet, 3x, aligned on the anchor, a ground line:
  python tools/r52e/hurt_pair.py <out.png> snow/warden forest/rot_crow ..."""
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
S = 3
BOX = (96, 80, 40, 12)  # left, up, right, down of the anchor kept (the box is the same for every drawing of a sheet pair); --box=l,u,r,d overrides


def rows(world: str, name: str) -> dict[str, list[Image.Image]]:
    d = ROOT / "assets" / "enemies_r52" / world / name
    meta = json.loads((d / f"{name}.json").read_text(encoding="utf-8"))
    out: dict[str, list[Image.Image]] = {}
    srcs = [(meta, Image.open(d / f"{name}.png").convert("RGBA"))]
    for ex in meta.get("extra", []) or []:
        srcs.append((ex, Image.open(d / ex["png"]).convert("RGBA")))
    for m, png in srcs:
        cw, ch = m["cell"]
        ax, ay = m["anchor"]
        for n, cd in m["clips"].items():
            if n.startswith("hurt"):
                fr = []
                for i in range(int(cd["frames"])):
                    cell = png.crop((i * cw, int(cd["row"]) * ch, (i + 1) * cw, (int(cd["row"]) + 1) * ch))
                    canvas = Image.new("RGBA", (BOX[0] + BOX[2], BOX[1] + BOX[3]), (0, 0, 0, 0))
                    canvas.alpha_composite(cell, (BOX[0] - ax, BOX[1] - ay))
                    fr.append(canvas)
                out[n] = fr
    return out


def main() -> None:
    global BOX
    out = Path(sys.argv[1])
    keys = [a for a in sys.argv[2:] if not a.startswith("--")]
    for a in sys.argv[2:]:
        if a.startswith("--box="):
            BOX = tuple(int(v) for v in a[6:].split(","))  # type: ignore[assignment]
    w, h = BOX[0] + BOX[2], BOX[1] + BOX[3]
    sheet = Image.new("RGBA", (4 * w * S, len(keys) * 2 * h * S), (58, 56, 76, 255))
    dr = ImageDraw.Draw(sheet)
    for r, key in enumerate(keys):
        world, name = key.split("/")
        rs = rows(world, name)
        names = [n for n in rs if n.startswith("hurt") and n != "hurt_back"]
        names.sort(key=lambda n: n != "hurt_r45")  # the played one: hurt_r45 when the sheet has it
        pair = [rs[names[0]], rs["hurt_back"]]
        for k, fr in enumerate(pair):
            for i, im in enumerate(fr[:4]):
                x, y = i * w * S, (r * 2 + k) * h * S
                sheet.alpha_composite(im.resize((w * S, h * S), Image.NEAREST), (x, y))
                dr.line([(x, y + BOX[1] * S), (x + w * S, y + BOX[1] * S)], fill=(90, 88, 110, 255))
            dr.text((3, (r * 2 + k) * h * S + 3), f"{key} {'hurt' if k == 0 else 'hurt_back'}", fill=(255, 255, 255, 255))
    sheet.convert("RGB").save(out)
    print(out, sheet.size)


main()
