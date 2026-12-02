"""Run 48 M item 2: every staged in-between at 3x beside its two neighbours (X | NEW | Y | NEW's glow layer in magenta over the drawing).
python tools/r48m/newsheet.py <out_prefix> [rows per sheet]  -> <out_prefix>_1.png, _2.png ..."""
import json, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/r47f"))
from clip_check import Sheets  # noqa: E402


def main(argv: list[str]) -> int:
    out = argv[1]
    per = int(argv[2]) if len(argv) > 2 else 6
    sh = Sheets(ROOT / "assets/bosses/desire_r47")
    rows = []
    for sd in sorted((ROOT / "assets/bosses/desire_r47/src").glob("*/*/seg.json")):
        m = json.loads(sd.read_text(encoding="utf-8"))
        if m["id"].startswith("cl_kh") and m["id"].endswith("s") or m["id"] == "cl_rc164_sh":
            continue  # clones: the same drawings as cl_kh_N / cl_rc164_rn
        for ins in m.get("r48_inserts", []):
            seq = m["sequence"]
            k = next(i for i, e in enumerate(seq) if e.get("new") == ins["new"])
            idx = lambda e: int(e["ref"]) if "ref" in e else sh.names.index(f"r47_{m['id']}_{e['new']}")  # noqa: E731
            rows.append((m["clip"], [idx(seq[k - 1]), idx(seq[k]), idx(seq[k + 1])]))
    sc = 3
    for p in range(0, len(rows), per):
        chunk = rows[p:p + per]
        im = Image.new("RGBA", (4 * 160 * sc, len(chunk) * (128 * sc + 14)), (38, 46, 74, 255))
        d = ImageDraw.Draw(im)
        for r, (clip, ids) in enumerate(chunk):
            y0 = r * (128 * sc + 14)
            for c, i in enumerate(ids + [ids[1]]):
                cell = np.ascontiguousarray(sh.cell(i)).copy()
                if c == 3:
                    g = sh.cell(i, True)[..., 3] > 0
                    cell[g] = (255, 0, 255, 255)
                im.alpha_composite(Image.fromarray(cell).resize((160 * sc, 128 * sc), Image.NEAREST), (c * 160 * sc, y0 + 14))
                lab = ["X", "NEW", "Y", "NEW glow"][c]
                d.text((c * 160 * sc + 3, y0 + 1), f"{clip} {lab} [{i}] {sh.names[i]}", fill=(255, 255, 255, 255))
        f = f"{out}_{p // per + 1}.png"
        im.convert("RGB").save(f)
        print(f, len(chunk), "rows")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
