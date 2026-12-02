"""Run 42 L: the 3-candidates-at-1x pick page of one place: python tools/r42l/pick_page.py <place> <spec.json>
spec: {"title", "notes": [..], "pick": "<label>", "why": "..", "rows": [{"label": "..", "cands": [["A  before", "<png>"], ...]}]}
Writes proofs/fx_pick/r42_light_<place>.html (+ proofs/fx_pick/r42_light_<place>/<copies>); every picture is native 640x360, shown at 1x."""
import html
import json
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def main() -> int:
    place = sys.argv[1]
    spec = json.loads(Path(sys.argv[2]).read_text(encoding="utf-8"))
    out = ROOT / "proofs" / "fx_pick"
    img_dir = out / f"r42_light_{place}"
    img_dir.mkdir(parents=True, exist_ok=True)
    parts = [f"<!doctype html><meta charset=utf-8><title>R42 LIGHT {html.escape(place)}</title>",
             "<style>body{background:#14121c;color:#cfc9e0;font:14px/1.4 Consolas,monospace;margin:16px}h1{font-size:18px}h2{font-size:15px;margin:22px 0 4px}"
             ".row{display:flex;flex-wrap:wrap;gap:8px}.c{width:640px}.c img{width:640px;height:360px;image-rendering:pixelated;display:block;border:1px solid #3a3550}"
             ".c b{display:block;margin:2px 0}.pick{color:#7fd1b0}</style>",
             f"<h1>{html.escape(spec['title'])}</h1>"]
    for n in spec.get("notes", []):
        parts.append(f"<p>{html.escape(n)}</p>")
    parts.append(f"<p class=pick>MY PICK: {html.escape(spec.get('pick', ''))}. {html.escape(spec.get('why', ''))}</p>")
    for row in spec["rows"]:
        parts.append(f"<h2>{html.escape(row['label'])}</h2><div class=row>")
        for label, src in row["cands"]:
            name = Path(src).name
            shutil.copyfile(ROOT / src, img_dir / name)
            parts.append(f"<div class=c><b>{html.escape(label)}</b><img src='r42_light_{place}/{name}'></div>")
        parts.append("</div>")
    dest = out / f"r42_light_{place}.html"
    dest.write_text("\n".join(parts), encoding="utf-8")
    print(dest)
    return 0


if __name__ == "__main__":
    sys.exit(main())
