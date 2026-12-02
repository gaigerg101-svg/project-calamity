"""Run 47 lane F: a synthetic extension for the loader / golden / clip-check tests (NOT art): for three r15 clips (one a phase) it writes segment folders whose
new drawings are 1-px shifted copies of r15's own drawings, same ticks, so every consumer can be exercised without a generated drawing.

  python tools/r47f/make_fixture.py            -> tests/fixtures/r47f/src/<phase>/...  then build it:
  python tools/r47f/extend_atlas.py build --src=tests/fixtures/r47f/src --out=tests/fixtures/r47f/built
"""
from __future__ import annotations

import json
import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
R15 = ROOT / "assets/bosses/desire_r15"
DEST = ROOT / "tests/fixtures/r47f"
CLIPS = [("hall", "p1_cast_a"), ("hall", "rake_strike"), ("cloister", "m_idle"), ("fall", "p3_cast_open")]
CELL = (160, 128)
COLS = 16


def cell_of(sheet: np.ndarray, idx: int) -> np.ndarray:
    x, y = (idx % COLS) * CELL[0], (idx // COLS) * CELL[1]
    return sheet[y:y + CELL[1], x:x + CELL[0]].copy()


def shifted(c: np.ndarray, dx: int) -> np.ndarray:
    out = np.zeros_like(c)
    if dx > 0:
        out[:, dx:] = c[:, :-dx]
    elif dx < 0:
        out[:, :dx] = c[:, -dx:]
    else:
        out[:] = c
    return out


def true_fixture() -> None:
    """A true-form clip (desire_true's own atlas: cell 176x168, anchor [73, 156], 8 columns): true_hover as three new drawings between its pinned ends."""
    T = ROOT / "assets/bosses/desire_true"
    tmeta = json.loads((T / "desire.json").read_text(encoding="utf-8-sig"))
    tbody = np.array(Image.open(T / "desire.png").convert("RGBA"))
    tglow = np.array(Image.open(T / "desire_glow.png").convert("RGBA"))
    tnames = tmeta["frame_names"]

    def tcell(sheet: np.ndarray, idx: int) -> np.ndarray:
        x, y = (idx % 8) * 176, (idx // 8) * 168
        return sheet[y:y + 168, x:x + 176].copy()

    clip = "true_hover"
    a15 = tmeta["animations"][clip]
    m = a15["tick_to_frame"]
    total = len(m)
    sid = "fx_true_hover_0"
    d = DEST / "src" / "true" / sid
    d.mkdir(parents=True, exist_ok=True)
    picks = [m[total // 4], m[total // 2], m[3 * total // 4]]
    cells = [shifted(tcell(tbody, b), -(k + 1)) for k, b in enumerate(picks)]
    glows = [shifted(tcell(tglow, b), -(k + 1)) for k, b in enumerate(picks)]
    socks = [{s: [int(v[0]) - (k + 1), int(v[1])] for s, v in tmeta["sockets"].get(tnames[b], {}).items()} for k, b in enumerate(picks)]
    Image.fromarray(np.concatenate(cells, axis=1), "RGBA").save(d / "frames.png")
    Image.fromarray(np.concatenate(glows, axis=1), "RGBA").save(d / "glow.png")
    first, last = m[0], m[-1]
    seq = [{"ref": first}, {"new": 0}, {"new": 1}, {"new": 2}, {"ref": last}]
    holds = [total // 5] * 5
    holds[-1] += total - sum(holds)
    (d / "seg.json").write_text(json.dumps({"id": sid, "clip": clip, "form": "true", "cell": [176, 168], "anchor": [73, 156], "n": 3, "pin_first": first, "pin_last": last,
        "sequence": seq, "holds": holds, "hold_range": None, "sockets": socks, "kind": "idle", "source": {"tool": "tools/r47f/make_fixture.py", "take": "synthetic"}}, indent=1) + "\n", encoding="utf-8")
    (DEST / "src" / "true" / f"{clip}.clip.json").write_text(json.dumps({"clip": clip, "form": "true", "ticks": total, "loop": bool(a15.get("loop", False)), "kind": "idle",
        "segments": [sid]}, indent=1) + "\n", encoding="utf-8")
    print("true", clip, total, "ticks")


def main() -> int:
    meta = json.loads((R15 / "desire.json").read_text(encoding="utf-8-sig"))
    body = np.array(Image.open(R15 / "desire.png").convert("RGBA"))
    glow = np.array(Image.open(R15 / "desire_glow.png").convert("RGBA"))
    names = meta["frame_names"]
    if DEST.exists():
        shutil.rmtree(DEST / "src", ignore_errors=True)
    # an ext-only clip (r15's own tick map + a loop on its last drawing): the Cloister's m_hurt
    a15h = meta["animations"]["m_hurt"]
    hl = a15h["tick_to_frame"][-1]
    dh = DEST / "src" / "cloister" / "fx_m_hurt_ext"
    dh.mkdir(parents=True, exist_ok=True)
    dxs = (-1, -2, -1)
    Image.fromarray(np.concatenate([shifted(cell_of(body, hl), dx) for dx in dxs], axis=1), "RGBA").save(dh / "frames.png")
    Image.fromarray(np.concatenate([shifted(cell_of(glow, hl), dx) for dx in dxs], axis=1), "RGBA").save(dh / "glow.png")
    (dh / "seg.json").write_text(json.dumps({
        "id": "fx_m_hurt_ext", "clip": "m_hurt", "form": "monster", "cell": list(CELL), "anchor": [79, 122], "n": 3, "pin_first": None, "pin_last": None,
        "sequence": [{"last": True}, {"new": 0}, {"new": 1}, {"new": 2}, {"last": True}], "holds": [2, 7, 7, 7, 2], "hold_range": None,
        "sockets": [{s: [int(v[0]) + dx, int(v[1])] for s, v in meta["sockets"].get(names[hl], {}).items()} for dx in dxs],
        "kind": "idle", "source": {"tool": "tools/r47f/make_fixture.py", "take": "synthetic"}}, indent=1) + "\n", encoding="utf-8")
    (DEST / "src" / "cloister" / "m_hurt.clip.json").write_text(json.dumps({
        "clip": "m_hurt", "form": "monster", "ticks": len(a15h["tick_to_frame"]), "loop": False, "kind": "motion", "segments": [], "ext": "fx_m_hurt_ext"}, indent=1) + "\n", encoding="utf-8")
    for phase, clip in CLIPS:
        a15 = meta["animations"][clip]
        m = a15["tick_to_frame"]
        total = len(m)
        hold = (a15.get("r16") or {}).get("hold")
        h0 = int(hold[0]) if hold else total // 2
        bounds = [(0, h0), (h0, total)] if total >= 12 else [(0, total)]
        seg_ids = []
        for si, (a, b) in enumerate(bounds):
            sid = f"fx_{clip}_{si}"
            seg_ids.append(sid)
            d = DEST / "src" / phase / sid
            d.mkdir(parents=True, exist_ok=True)
            n_new = 3 if total >= 12 else 2
            first, last = m[a], m[b - 1]
            cells, glows, socks = [], [], []
            for k in range(n_new):
                base = m[a + (k + 1) * (b - a) // (n_new + 1)]
                dx = -(k + 1)
                cells.append(shifted(cell_of(body, base), dx))
                glows.append(shifted(cell_of(glow, base), dx))
                sk = {s: [int(v[0]) + dx, int(v[1])] for s, v in meta["sockets"].get(names[base], {}).items()}
                socks.append(sk)
            Image.fromarray(np.concatenate(cells, axis=1), "RGBA").save(d / "frames.png")
            Image.fromarray(np.concatenate(glows, axis=1), "RGBA").save(d / "glow.png")
            seq = [{"ref": first}] + [{"new": k} for k in range(n_new)] + [{"ref": last}]
            span = b - a
            holds = [span // len(seq)] * len(seq)
            holds[-1] += span - sum(holds)
            (d / "seg.json").write_text(json.dumps({
                "id": sid, "clip": clip, "form": "tall" if clip.startswith("p1_") else ("monster" if phase == "cloister" else "winged"),
                "cell": list(CELL), "anchor": [79, 122], "n": n_new, "pin_first": first, "pin_last": last,
                "sequence": seq, "holds": holds, "hold_range": [0, len(seq)] if si == 1 else None,
                "sockets": socks, "kind": "motion", "source": {"tool": "tools/r47f/make_fixture.py", "take": "synthetic"}}, indent=1) + "\n", encoding="utf-8")
        ext_id = None
        if clip == "p1_cast_a":  # an ext loop (the move outlasts the clip): pinned on the clip's last drawing at both ends
            ext_id = f"fx_{clip}_ext"
            d = DEST / "src" / phase / ext_id
            d.mkdir(parents=True, exist_ok=True)
            last = m[-1]
            cells = [shifted(cell_of(body, last), dx) for dx in (-1, -2, -1)]
            glows = [shifted(cell_of(glow, last), dx) for dx in (-1, -2, -1)]
            socks = [{s: [int(v[0]) + dx, int(v[1])] for s, v in meta["sockets"].get(names[last], {}).items()} for dx in (-1, -2, -1)]
            Image.fromarray(np.concatenate(cells, axis=1), "RGBA").save(d / "frames.png")
            Image.fromarray(np.concatenate(glows, axis=1), "RGBA").save(d / "glow.png")
            (d / "seg.json").write_text(json.dumps({
                "id": ext_id, "clip": clip, "form": "tall", "cell": list(CELL), "anchor": [79, 122], "n": 3, "pin_first": None, "pin_last": None,
                "sequence": [{"last": True}, {"new": 0}, {"new": 1}, {"new": 2}, {"last": True}], "holds": [2, 7, 7, 7, 2], "hold_range": None,
                "sockets": socks, "kind": "idle", "source": {"tool": "tools/r47f/make_fixture.py", "take": "synthetic"}}, indent=1) + "\n", encoding="utf-8")
        cj = {"clip": clip, "form": "tall" if clip.startswith("p1_") else ("monster" if phase == "cloister" else "winged"),
              "ticks": total, "loop": bool(a15.get("loop", False)), "kind": "motion", "segments": seg_ids}
        if ext_id:
            cj["ext"] = ext_id
        (DEST / "src" / phase / f"{clip}.clip.json").write_text(json.dumps(cj, indent=1) + "\n", encoding="utf-8")
        print(phase, clip, total, "ticks, hold from", h0)
    true_fixture()
    return 0


if __name__ == "__main__":
    sys.exit(main())
