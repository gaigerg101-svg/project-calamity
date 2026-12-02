"""Run 61 D (GG live 13:36: "the ring should be bigger where even if your a little off it might snap"; for B, FEEL > R61 FEEL): ONE bigger hook ring,
25 x 25 (centre pixel (12, 12)), about twice SnowHook's 13 px ring: SnowHook's own steel (9aa4c8 / 5f6a96 / 363e66) as a 3 px band lit from the top left,
four cold cyan studs (7fd8e8 / 3f8fa8, never gold: gold is parry only), a 1 px OPAL rim outside the band (the hero's eye cycle: eef4ff / 8fe8ff / b89cff /
ffb3d6 by angle, so it reads "touch this"), a 1 px dark outline (0b0912) inside and out (it reads on the light shafts), an anchor cross at the centre.
Drawn pixel by pixel (no resampling): alpha 0 / 255. lit = studs and rim bright; dim = the rim and studs in steel (a ring out of reach).
python tools/r61d/hook_ring61.py  -> art/ui/r61/hook_ring_lit.png, hook_ring_dim.png (+ proofs/r61/d/look/hook_ring_8x.png)"""
import math
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
C = 12
INK = (0x0b, 0x09, 0x12)
HI, MID, LO = (0x9a, 0xa4, 0xc8), (0x5f, 0x6a, 0x96), (0x36, 0x3e, 0x66)
STUD_A, STUD_B = (0x7f, 0xd8, 0xe8), (0x3f, 0x8f, 0xa8)
OPAL = [(0xee, 0xf4, 0xff), (0x8f, 0xe8, 0xff), (0xb8, 0x9c, 0xff), (0xff, 0xb3, 0xd6)]


def ring(lit: bool) -> Image.Image:
    im = Image.new("RGBA", (25, 25), (0, 0, 0, 0))
    for y in range(25):
        for x in range(25):
            dx, dy = x - C, y - C
            d = math.hypot(dx, dy)
            ang = (math.degrees(math.atan2(dy, dx)) + 360.0) % 360.0
            col = None
            if 11.5 <= d < 12.5:
                col = INK
            elif 10.5 <= d < 11.5:
                col = OPAL[int(((ang + 22.5) % 360) // 90) % 4] if lit else MID
            elif 7.5 <= d < 10.5:
                light = -(dx + dy) / max(1e-6, d)  # top-left lit
                band = d - 7.5
                if light > 0.45 and band > 1.0:
                    col = HI
                elif light < -0.45 or band < 0.8:
                    col = LO
                else:
                    col = MID
            elif 6.5 <= d < 7.5:
                col = INK
            if col is not None:
                im.putpixel((x, y), col + (255,))
    for (sx, sy) in ((C, 3), (21, C), (C, 21), (3, C)):  # four studs on the band (a plus of 5 px)
        for (ox, oy) in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)):
            c = (STUD_A if (ox, oy) in ((0, 0), (0, -1), (-1, 0)) else STUD_B) if lit else (MID if (ox, oy) == (0, 0) else LO)
            im.putpixel((sx + ox, sy + oy), c + (255,))
    for (ox, oy) in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)):  # the anchor cross at the centre
        im.putpixel((C + ox, C + oy), (HI if (ox, oy) == (0, 0) else MID) + (255,))
    return im


def main() -> None:
    out = ROOT / "art/ui/r61"
    out.mkdir(parents=True, exist_ok=True)
    lit, dim = ring(True), ring(False)
    lit.save(out / "hook_ring_lit.png")
    dim.save(out / "hook_ring_dim.png")
    sheet = Image.new("RGBA", (25 * 2 + 6, 25), (40, 44, 60, 255))
    sheet.alpha_composite(lit, (0, 0))
    sheet.alpha_composite(dim, (31, 0))
    sheet.resize((sheet.width * 8, sheet.height * 8), Image.NEAREST).save(ROOT / "proofs/r61/d/look/hook_ring_8x.png")
    print("wrote", out / "hook_ring_lit.png", out / "hook_ring_dim.png")


if __name__ == "__main__":
    main()
