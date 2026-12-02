"""Run 47 lane A: the fluidity meter on Desire's TRUE-form atlas (assets/bosses/desire_true, cell 176x168), clip by clip, at the real data ticks.

  python tools/r47/true_meter.py [--ext=DIR (a built extension: desire_r47_true.json/.png)] [--clips=a,b] [--md=out.md]

Reads desire_true/desire.json (drawings 0..71) and, with --ext, the extension's desire_r47_true.json (drawings from 72 up, its own tick maps for the clips it
replaces). Every clip is held to the bar of its kind (loops and *_hold / *_downed / hover / broken / final_pose rows = idle: >= 7.5 d/s, hold <= 12;
the rest = motion: >= 12 d/s, hold <= 5, one named peak <= 12 via the meter's own rule), by tools/r46/fluid_meter.py measure() (norot).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/r46"))
sys.path.insert(0, str(ROOT / "tools/r47lead"))
import fluid_meter as fm  # noqa: E402
from census import is_idle  # noqa: E402

TRUE = ROOT / "assets/bosses/desire_true"
CELL = (176, 168)


class Sheets:
    def __init__(self, ext: Path | None) -> None:
        self.m = json.loads((TRUE / "desire.json").read_text(encoding="utf-8-sig"))
        self.b = np.array(Image.open(TRUE / "desire.png").convert("RGBA"))
        self.base = len(self.m["frames"])
        self.x: dict | None = None
        self.bx: np.ndarray | None = None
        if ext is not None:
            self.x = json.loads((ext / "desire_r47_true.json").read_text(encoding="utf-8-sig"))
            self.bx = np.array(Image.open(ext / "desire_r47_true.png").convert("RGBA"))

    def cell(self, idx: int) -> np.ndarray:
        if idx < self.base:
            f = self.m["frames"][idx]["frame"]
            return self.b[f["y"]:f["y"] + CELL[1], f["x"]:f["x"] + CELL[0]]
        assert self.x is not None and self.bx is not None
        f = self.x["frames"][idx - self.base]["frame"]
        return self.bx[f["y"]:f["y"] + CELL[1], f["x"]:f["x"] + CELL[0]]

    def maps(self) -> dict[str, dict]:
        out = {n: dict(a) for n, a in self.m["animations"].items()}
        if self.x is not None:
            for n, a in self.x["animations"].items():
                out[n] = dict(a)
        return out


def rle(m: list[int]) -> tuple[list[int], list[int]]:
    seq: list[int] = []
    holds: list[int] = []
    for i, x in enumerate(m):
        if i and x == m[i - 1]:
            holds[-1] += 1
        else:
            seq.append(x)
            holds.append(1)
    return seq, holds


def measure(sh: Sheets, name: str, m: list[int], kind: str) -> dict | None:
    seq, holds = rle(m)
    if len(seq) < 2:
        return None
    return fm.measure(name, [sh.cell(i) for i in seq], holds, {"kind": kind, "_seq": ",".join(str(i) for i in seq), "norot": "1"})


def kind_of(name: str, a: dict) -> str:
    return "idle" if (a.get("kind") == "idle" or is_idle(name) or (a.get("loop") and name not in ("true_dive",))) else "motion"


def main(argv: list[str]) -> int:
    o = dict(a[2:].split("=", 1) for a in argv[1:] if a.startswith("--") and "=" in a)
    ext = Path(o["ext"]) if "ext" in o else None
    if ext is not None and not ext.is_absolute():
        ext = ROOT / ext
    sh = Sheets(ext)
    only = set(o["clips"].split(",")) if "clips" in o else None
    lines = ["| clip | kind | ticks | d/s | longest hold | pop | result | fails |", "|---|---|---|---|---|---|---|---|"]
    bad = 0
    for name, a in sh.maps().items():
        if only and name not in only:
            continue
        m = [int(v) for v in a["tick_to_frame"]]
        kind = kind_of(name, a)
        r = measure(sh, name, m, kind)
        if r is None:
            continue
        ok = r["result"] == "PASS"
        bad += 0 if ok else 1
        lines.append(f"| {name} | {kind} | {len(m)} | {r['dps']} | {r['max_hold']} | {r['pop']} | {r['result']} | {','.join(r['fails'])} |")
        ex = [int(v) for v in a.get("ext", [])]
        if ex:
            re_ = measure(sh, name + ".ext", ex, "idle")
            if re_ is not None:
                lines.append(f"| {name}.ext | idle | {len(ex)} | {re_['dps']} | {re_['max_hold']} | {re_['pop']} | {re_['result']} | {','.join(re_['fails'])} |")
                bad += 0 if re_["result"] == "PASS" else 1
    txt = "\n".join(lines)
    print(txt)
    print(f"\nTRUE METER: {bad} failing of {len(lines) - 2} rows")
    if "md" in o:
        Path(o["md"]).write_text(txt + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
