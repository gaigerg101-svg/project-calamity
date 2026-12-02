"""Run 47 lane M: build a play sequence from a take (cleaned in-betweens + the r15 pinned ends as refs), then run the meter and the boil number.
  python tools/r47m/evalseq.py <take> --pick=0,1,2,..,12 --holds=2,2,.. [--kind=motion|idle] [--first=103 --last=119] [--phase=fall] [--scale=0.5] [--out=<png>] [--nometer=1]
pick index 0 = the pinned first drawing (r15 ref), index N (= frames) = the pinned last (r15 ref); anything between is the cleaned model drawing.
Writes strip <out> (and <out>_x3.png contact sheet); prints the meter + boil lines."""
from __future__ import annotations
import json, subprocess, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).parent))
import atlas, cleanm

ROOT = atlas.ROOT
JOBS = json.loads((Path(__file__).parent / "jobs.json").read_text())


def seq_cells(take: str, pick: list[int], first: int, last: int, phase: str = "fall") -> list[np.ndarray]:
    d = ROOT / "assets/wip/r47m/takes" / take
    n = JOBS[take]["frames"]
    out: list[np.ndarray] = []
    for p in pick:
        if p == 0:
            out.append(np.array(atlas.cell(first)))
        elif p == n:
            out.append(np.array(atlas.cell(last)))
        else:
            out.append(cleanm.clean(Image.open(d / f"f{p}.png")))
    return out


def strip_of(cells: list[np.ndarray], path: Path) -> None:
    h, w = cells[0].shape[:2]
    st = np.zeros((h, w * len(cells), 4), np.uint8)
    for i, c in enumerate(cells):
        st[:, i * w:(i + 1) * w] = c
    path.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(st).save(path)


def sheet(cells: list[np.ndarray], holds: list[int], path: Path, cols: int = 6, sc: int = 3, labels: list[str] | None = None) -> None:
    h, w = cells[0].shape[:2]
    rows = (len(cells) + cols - 1) // cols
    sh = Image.new("RGBA", (cols * w * sc, rows * (h * sc + 14)), (38, 46, 74, 255))
    d = ImageDraw.Draw(sh)
    for i, c in enumerate(cells):
        x, y = (i % cols) * w * sc, (i // cols) * (h * sc + 14)
        sh.alpha_composite(Image.fromarray(c).resize((w * sc, h * sc), Image.NEAREST), (x, y + 14))
        d.text((x + 3, y + 1), f"#{i} {labels[i] if labels else ''} x{holds[i]}", fill=(255, 255, 255, 255))
    path.parent.mkdir(parents=True, exist_ok=True)
    sh.convert("RGB").save(path)


def main() -> None:
    take = sys.argv[1]
    o = dict(a[2:].split("=", 1) for a in sys.argv[2:] if a.startswith("--"))
    j = JOBS[take]
    first = int(o.get("first", j["first"]))
    last = int(o.get("last", j["last"]))
    n = j["frames"]
    pick = [int(x) for x in o.get("pick", ",".join(str(i) for i in range(n + 1))).split(",")]
    hv = [int(x) for x in o.get("holds", "3").split(",")]
    holds = hv * len(pick) if len(hv) == 1 else hv
    assert len(holds) == len(pick), (len(holds), len(pick))
    cells = seq_cells(take, pick, first, last, o.get("phase", "fall"))
    out = Path(o.get("out", str(ROOT / "proofs/r47/m" / f"seq_{take}.png")))
    strip_of(cells, out)
    labels = [("ref%d" % first if p == 0 else ("ref%d" % last if p == n else "f%d" % p)) for p in pick]
    sheet(cells, holds, out.with_name(out.stem + "_x3.png"), labels=labels)
    print("strip", out, len(cells), "drawings", sum(holds), "ticks")
    if o.get("nometer") == "1":
        return
    kind = o.get("kind", "motion")
    args = [sys.executable, str(ROOT / "tools/r46/fluid_meter.py"), str(out), "--cell=160x128", "--holds=" + ",".join(map(str, holds)), "--kind=" + kind, "--name=" + take]
    if "peak" in o:
        args.append("--peak=" + o["peak"])
    if "scale" in o:
        args.append("--scale=" + o["scale"])
    r = subprocess.run(args, capture_output=True, text=True, timeout=500)
    print(r.stdout[-1800:], r.stderr[-400:])
    sys.path.insert(0, str(ROOT / "tools/r47"))
    import boil_local
    mine = boil_local.clip_number(cells)
    d = ROOT / "assets/wip/r47m/takes" / take
    raw = [np.array(Image.open(d / f"f{i}.png").convert("RGBA")) for i in range(n + 1)]
    rawn = boil_local.clip_number(raw)
    print(f"BOIL {take}: sequence {mine:.2f}  raw take {rawn:.2f}  bar (half raw) {rawn / 2:.2f}")


if __name__ == "__main__":
    main()
