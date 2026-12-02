"""Run 51 lane Q: the move spans of a capture (position .. recover end of each move, from tools/r51q/audit_rec.gd's log) and their strips.
  python tools/r51q/audit_spans.py <capture dir> [--move=<id>] [--every=2] [--chunk=72] [--first=1]
Writes <dir>/span_<move>_<a>_<b>_e<every>.png through tools/r51q/audit_strip.py (follow crop), one per chunk of `chunk` ticks."""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def spans(d: Path) -> list[tuple[str, int, int]]:
    rows = [json.loads(ln) for ln in (d / "log.jsonl").read_text(encoding="utf-8").splitlines() if ln.strip()]
    out: list[tuple[str, int, int]] = []
    cur, a = "", -1
    for r in rows:
        mv = r.get("mv", "") if r.get("br") in ("position", "tell", "strike", "recover") else ""
        if mv != cur:
            if cur:
                out.append((cur, a, int(r["k"])))
            cur, a = mv, int(r["k"])
    if cur and rows:
        out.append((cur, a, int(rows[-1]["k"]) + 1))
    return out


def main() -> int:
    d = Path([a for a in sys.argv[1:] if not a.startswith("--")][0])
    opt = {a.split("=", 1)[0][2:]: (a.split("=", 1)[1] if "=" in a else "1") for a in sys.argv[1:] if a.startswith("--")}
    every = int(opt.get("every", "2"))
    chunk = int(opt.get("chunk", "72"))
    sp = spans(d)
    print(d.name, sp)
    want = opt.get("move")
    done = 0
    for mv, a, b in sp:
        if want and mv != want:
            continue
        if opt.get("first") == "1" and done:
            break
        done += 1
        for c0 in range(a, b + 6, chunk):
            c1 = min(b + 6, c0 + chunk)
            out = d / f"span_{mv}_{c0}_{c1}_e{every}.png"
            subprocess.run([sys.executable, str(ROOT / "tools/r51q/audit_strip.py"), str(d), f"--ticks={c0}:{c1}", f"--every={every}", "--wrap=12",
                            "--follow=1", f"--out={out}"], check=False)
    return 0


if __name__ == "__main__":
    sys.exit(main())
