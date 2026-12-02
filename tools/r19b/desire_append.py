#!/usr/bin/env python3
"""Run 19 lane B: more in-betweens in the transformation's FOLD and UNFOLD (the brief, section 4: "More in-betweens in the fold and unfold").

  python -I tools/r19b/desire_append.py     (idempotent; then python -I tools/r19b/forms.py; then a Godot import)

PixelLab animate_image pinned at both ends between the clip's own drawings (docs/pixellab_log_r19.md: crack2 -> tf_3 for the fold, 3
in-betweens; tf_keyb -> tu_key for the unfold, 5), snapped to the sheet's colours, written into free cells of the shared sheet
(assets/bosses/desire_r15/desire.png; the glow sheet's cells stay empty), with the sockets of the key each one is nearest to.
p1_transform keeps its 232 ticks: the fold's crack2 + tf_1 + tf_2 (16 ticks) become crack2 + 3 in-betweens; the unfold's one smear +
tu_key hold (14 ticks) become 5 in-betweens of 2 ticks (a burst) + tu_key.
"""
from __future__ import annotations

import json
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SHEET = ROOT / "assets" / "bosses" / "desire_r15"
RAW = ROOT / "assets" / "wip" / "r19b" / "tr"
NEW = [("r19_tf_in_1", "fold_1.png", "r16_tj_crack2"), ("r19_tf_in_2", "fold_2.png", "r16_tj_crack2"), ("r19_tf_in_3", "fold_3.png", "r16_tf_3"),
       ("r19_tu_1", "unf_1.png", "r16_tf_keyb"), ("r19_tu_2", "unf_2.png", "r16_tf_keyb"), ("r19_tu_3", "unf_3.png", "r16_tu_key"),
       ("r19_tu_4", "unf_4.png", "r16_tu_key"), ("r19_tu_5", "unf_5.png", "r16_tu_key")]


def main() -> None:
    meta = json.loads((SHEET / "desire.json").read_text(encoding="utf-8"))
    sheet = Image.open(SHEET / "desire.png").convert("RGBA")
    cw, ch = meta["cell"]
    cols = meta["atlas_cols"]
    a = np.array(sheet)
    op = a[..., 3] > 127
    pal_c, cnt = np.unique(a[op][:, :3], axis=0, return_counts=True)
    pal = pal_c[cnt >= 8].astype(np.int32)
    names = meta["frame_names"]
    idx = {n: i for i, n in enumerate(names)}
    for name, raw, sock_from in NEW:
        if name in idx:
            i = idx[name]
        else:
            i = len(names)
            names.append(name)
            meta["frames"].append({"filename": name, "frame": {"x": (i % cols) * cw, "y": (i // cols) * ch, "w": cw, "h": ch}})
            idx[name] = i
        need_h = (i // cols + 1) * ch
        if need_h > sheet.height:
            grown = Image.new("RGBA", (sheet.width, need_h), (0, 0, 0, 0))
            grown.paste(sheet, (0, 0))
            sheet = grown
        f = np.array(Image.open(RAW / raw).convert("RGBA"))
        fo = f[..., 3] > 127
        rgb = f[..., :3].astype(np.int32)
        d = ((rgb[..., None, :] - pal[None, None]) ** 2).sum(-1)
        out = np.zeros_like(f)
        out[fo, :3] = pal[np.argmin(d, -1)][fo]
        out[fo, 3] = 255
        sheet.paste(Image.fromarray(out.astype(np.uint8), "RGBA"), ((i % cols) * cw, (i // cols) * ch))
        meta["sockets"][name] = dict(meta["sockets"][sock_from])
    sheet.save(SHEET / "desire.png")
    glow = Image.open(SHEET / "desire_glow.png").convert("RGBA")
    if glow.height < sheet.height:
        g2 = Image.new("RGBA", (glow.width, sheet.height), (0, 0, 0, 0))
        g2.paste(glow, (0, 0))
        g2.save(SHEET / "desire_glow.png")
    meta["sheet"] = [sheet.width, sheet.height] if isinstance(meta.get("sheet"), list) else meta.get("sheet")
    # the transformation's tick map
    seq = [(idx["r16_p1hurt1"], 6), (idx["r16_tc_in_1"], 4), (idx["r16_tc_in_2"], 4), (idx["r16_tc_in_3"], 4), (idx["r16_t_convulse0"], 6)]
    t2f = meta["animations"]["p1_transform"]["tick_to_frame"]
    runs: list[list[int]] = []
    for v in t2f:
        if runs and runs[-1][0] == v:
            runs[-1][1] += 1
        else:
            runs.append([v, 1])
    out_runs: list[list[int]] = []
    crack2, tf1, tf2 = idx["r16_tj_crack2"], idx["r16_tf_1"], idx["r16_tf_2"]
    smc, tukey = idx["r16_tu_smc"], idx["r16_tu_key"]
    i = 0
    while i < len(runs):
        v, n = runs[i]
        if v == crack2 and i + 2 < len(runs) and runs[i + 1][0] == tf1 and runs[i + 2][0] == tf2:
            out_runs += [[crack2, 4], [idx["r19_tf_in_1"], 4], [idx["r19_tf_in_2"], 4], [idx["r19_tf_in_3"], 4]]
            i += 3
            continue
        if v == smc and i + 1 < len(runs) and runs[i + 1][0] == tukey:
            out_runs += [[idx["r19_tu_%d" % k], 2] for k in range(1, 6)] + [[tukey, 4]]
            i += 2
            continue
        out_runs.append([v, n])
        i += 1
    new_map = [v for v, n in out_runs for _ in range(n)]
    assert len(new_map) == len(t2f), (len(new_map), len(t2f))
    meta["animations"]["p1_transform"]["tick_to_frame"] = new_map
    (SHEET / "desire.json").write_bytes(json.dumps(meta, indent=1).encode("utf-8"))
    print("cells", len(names), "sheet", sheet.size, "p1_transform drawings", len(set(new_map)))


if __name__ == "__main__":
    main()
