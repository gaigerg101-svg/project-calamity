"""Run 48 M reserve (docs/goal47/NEXT.md 8): the leopard's (Rimefang's) stagger buckle and its rise, and the death's jolts, staged through ONE drawn
in-between each instead of a 1-tick snap. One `animate_image_pixminimax` call per jump (256x176, both ends pinned to the two drawings that snapped),
the frame most central in POSE kept, cleaned with Run 46's chain (tools/r46a/clean.py: the approved body's palette, no parry gold, the 1 px outline,
the paws on the ground row when both ends stand on it), inserted with 1 tick taken from a neighbour INSIDE the same part (tell / strike / recover), so
the part's ticks (the clip's "tempo") and every event keep their meaning; events after an insert shift by one frame index.
The clips land in assets/bosses/rimefang_r48m/ (twins of rimefang_r47 / r46 clips), read only while F2 SNOW BOSS > R48 STAGGER IN-BETWEENS is ON.

  python tools/r48m/leopard.py fetch                       the jobs' frames (tools/r48m/jobs.json "l_*") -> assets/wip/r48m/takes/
  python tools/r48m/leopard.py pick                        per take: every frame's pose step from X / to Y, the central frame; 3x sheet proofs/r48/m/leopard/<take>.png
  python tools/r48m/leopard.py build                       the twins (PLAN below) + a 3x sheet and a 1x per-tick strip beside the old clip"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/r46a"))
sys.path.insert(0, str(Path(__file__).parent))
import clean as c46  # noqa: E402
import inbetween as ib  # noqa: E402

OUT = ROOT / "assets/bosses/rimefang_r48m"
PROOF = ROOT / "proofs/r48/m/leopard"
SRC_DIRS = [ROOT / "assets/bosses/rimefang_r47", ROOT / "assets/bosses/rimefang_r46"]
# clip -> [(take, insert before old frame index, frame of the take or None = most central, old index of the frame that gives a tick)]
PLAN: dict[str, list[tuple[str, int, int | None, int]]] = {
    # the buckle (old 7 -> 8, tell part [0, 9)) and the rise (old 27 -> 28, recover part [27, 36): the buckle played backwards, so the same drawing)
    # frame 1 of the take: the most central in pose (0.21 / 0.29 of a 0.32 step); old 27 / 28 ARE old 8 / 7 (the rise is the buckle backwards)
    "stagger": [("l_stg", 8, 1, 2), ("l_stg", 28, 1, 31)],
    # the death's jolts (0 -> 1, 9 -> 10): dropped, neither take has a frame between the two drawings (l_dth0 holds X then snaps; l_dth f4 0.19 / 0.11 of 0.20)
}


def src_dir(clip: str) -> Path:
    for d in SRC_DIRS:
        if (d / f"{clip}.json").exists():
            return d
    raise FileNotFoundError(clip)


def load(clip: str) -> tuple[dict, list[np.ndarray]]:
    d = src_dir(clip)
    j = json.loads((d / f"{clip}.json").read_text(encoding="utf-8"))
    im = np.array(Image.open(d / f"{clip}.png").convert("RGBA"))
    cw, ch = j["cell"]
    cols = im.shape[1] // cw
    return j, [im[(i // cols) * ch:(i // cols + 1) * ch, (i % cols) * cw:(i % cols + 1) * cw].copy() for i in range(int(j["frames"]))]


def ends(take: str) -> tuple[np.ndarray, np.ndarray]:
    j = ib._jobs()[take]
    out = []
    for ref in j["leopard"]:
        dname, _, k = ref.partition("#")
        clip = dname.split("/")[1]
        _, cells = load(clip)
        out.append(cells[int(k)])
    return out[0], out[1]


def clean_frame(take: str, f: int) -> np.ndarray:
    x, y = ends(take)
    raw = Image.open(ROOT / "assets/wip/r48m/takes" / take / f"f{f}.png").convert("RGBA")
    a = c46.clean(raw)
    lows = [int(np.where(c[..., 3] > 0)[0].max()) for c in (x, y)]
    if all(v == c46.GROUND_ROW for v in lows):
        a = c46.to_ground(a)
    return a


def central(take: str) -> tuple[int, list[tuple[int, float, float]]]:
    x, y = ends(take)
    n = len(list((ROOT / "assets/wip/r48m/takes" / take).glob("f*.png")))
    rows = []
    for f in range(1, n):
        a = clean_frame(take, f)
        rows.append((f, ib.pose(x, a), ib.pose(a, y)))
    best = min(rows, key=lambda r: max(r[1], r[2]))
    return best[0], rows


def sheet(cells: list[np.ndarray], labels: list[str], out: Path, cols: int = 8, sc: int = 3) -> None:
    h, w = cells[0].shape[:2]
    rows = (len(cells) + cols - 1) // cols
    im = Image.new("RGBA", (cols * w * sc, rows * (h * sc + 14)), (38, 46, 74, 255))
    d = ImageDraw.Draw(im)
    for i, c in enumerate(cells):
        x0, y0 = (i % cols) * w * sc, (i // cols) * (h * sc + 14)
        im.alpha_composite(Image.fromarray(np.ascontiguousarray(c)).resize((w * sc, h * sc), Image.NEAREST), (x0, y0 + 14))
        d.text((x0 + 3, y0 + 1), labels[i], fill=(255, 255, 255, 255))
    out.parent.mkdir(parents=True, exist_ok=True)
    im.convert("RGB").save(out)


def strip1x(cells: list[np.ndarray], holds: list[int], out: Path) -> None:
    ticks = [c for c, hh in zip(cells, holds) for _ in range(hh)]
    h, w = cells[0].shape[:2]
    im = Image.new("RGBA", (w * len(ticks), h), (38, 46, 74, 255))
    for t, c in enumerate(ticks):
        im.alpha_composite(Image.fromarray(np.ascontiguousarray(c)), (w * t, 0))
    im.convert("RGB").save(out)


def cmd_pick() -> None:
    for take in sorted(t for t in ib._jobs() if t.startswith("l_")):
        best, rows = central(take)
        x, y = ends(take)
        print(f"{take}: pose step {ib.pose(x, y):.2f}; " + ", ".join(f"f{f} {a:.2f}/{b:.2f}" for f, a, b in rows) + f"; central f{best}")
        cells = [x] + [clean_frame(take, f) for f, _, _ in rows] + [y]
        sheet(cells, ["X"] + [f"f{f} {a:.2f}/{b:.2f}" for f, a, b in rows] + ["Y"], PROOF / f"{take}.png", cols=10)


def part_of(ev: dict, i: int) -> str:
    return "tell" if i < int(ev["tell_end"]) else ("strike" if i < int(ev["strike_off"]) else "recover")


def cmd_build() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    PROOF.mkdir(parents=True, exist_ok=True)
    for clip, plan in PLAN.items():
        j, cells = load(clip)
        holds = [int(v) for v in j["holds"]]
        socks = list(j["sockets"])
        ev = dict(j["events"])
        tempo0 = {p: sum(h for i, h in enumerate(holds) if part_of(ev, i) == p) for p in ("tell", "strike", "recover")}
        old_cells, old_holds = [c.copy() for c in cells], list(holds)
        names = [f"#{i}" for i in range(len(cells))]
        idx = list(range(len(cells)))  # the old index of each entry (-1 = an inserted drawing)
        log = []
        for take, before_old, frame, give_old in plan:
            f = frame if frame is not None else central(take)[0]
            m = clean_frame(take, f)
            give = idx.index(give_old)
            assert part_of(ev, give) == part_of(ev, idx.index(before_old) - 1), f"{clip}: the tick for {take} comes from another part"
            assert holds[give] >= 2, f"{clip}: frame {give_old} holds {holds[give]}: no tick to give"
            holds[give] -= 1
            at = idx.index(before_old)
            prev_s, next_s = socks[at - 1], socks[at]
            s_new = {k: [int(round((prev_s[k][0] + next_s[k][0]) / 2)), int(round((prev_s[k][1] + next_s[k][1]) / 2))] for k in prev_s}
            cells.insert(at, m)
            holds.insert(at, 1)
            socks.insert(at, s_new)
            idx.insert(at, -1)
            names.insert(at, f"NEW {take} f{f}")
            for k in list(ev):
                if int(ev[k]) >= at:
                    ev[k] = int(ev[k]) + 1
            log.append({"take": take, "job": ib._jobs()[take]["job"], "frame": f, "between_old": [before_old - 1, before_old], "tick_from_old": give_old,
                        "tool": "animate_image_pixminimax", "cleanup": "tools/r46a/clean.py (body palette, outline, ground row)"})
        tempo1 = {p: sum(h for i, h in enumerate(holds) if part_of(ev, i) == p) for p in ("tell", "strike", "recover")}
        assert tempo0 == tempo1 and sum(holds) == sum(old_holds), (clip, tempo0, tempo1)
        cw, ch = j["cell"]
        strip = np.zeros((ch, cw * len(cells), 4), np.uint8)
        for i, c in enumerate(cells):
            strip[:, i * cw:(i + 1) * cw] = c
        al = strip[..., 3]
        assert np.isin(al, (0, 255)).all()
        Image.fromarray(strip, "RGBA").save(OUT / f"{clip}.png")
        j2 = dict(j)
        j2.update({"frames": len(cells), "holds": holds, "sockets": socks, "events": ev, "source_frames": len(cells),
                   "source": f"{j.get('source', '')} + Run 48 M: drawn in-betweens (tools/r48m/leopard.py)", "r48_inserts": log})
        (OUT / f"{clip}.json").write_bytes((json.dumps(j2, indent=1) + "\n").encode("utf-8"))
        sheet(cells, [f"{n} x{h}" for n, h in zip(names, holds)], PROOF / f"{clip}_r48_x3.png", cols=10)
        sheet(old_cells, [f"#{i} x{h}" for i, h in enumerate(old_holds)], PROOF / f"{clip}_r47_x3.png", cols=10)
        strip1x(cells, holds, PROOF / f"{clip}_r48_1x.png")
        strip1x(old_cells, old_holds, PROOF / f"{clip}_r47_1x.png")
        print(f"{clip}: {len(old_cells)} -> {len(cells)} drawings, ticks {sum(holds)} (parts {tempo1}), events {j['events']} -> {ev}")


def main(argv: list[str]) -> int:
    c = argv[1] if len(argv) > 1 else ""
    if c == "fetch":
        for t in sorted(t for t in ib._jobs() if t.startswith("l_")):
            print(ib.cmd_fetch(t))
    elif c == "pick":
        cmd_pick()
    elif c == "build":
        cmd_build()
    else:
        print(__doc__)
        return 64
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
