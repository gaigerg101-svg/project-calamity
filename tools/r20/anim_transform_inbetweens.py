"""Run 20 C (GG 11:05: "more polish ... cutscene animations"): in-betweens for the transformation's two pops (measured silhouette overlap):
  the curl's start   r16_p1hurt1 -> r16_tc_in_1 -> r16_tc_in_2   (0.45, 0.52)
  the unfold landing r16_tl_2 -> r16_tl_3 -> r16_th_key          (0.59, 0.62)
PixelLab animate_image pinned at both ends (114 -> 531, 748 -> 753), snapped to the sheet's colours, appended as cells >= 900 of the shared
sheet (the lead: lane B stays below 900; the gap is padded with empty cells). Only p1_transform's tick map changes; it keeps 232 ticks.
  python -I tools/r20/anim_transform_inbetweens.py   (idempotent)
"""
from __future__ import annotations

import json
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SHEET = ROOT / "assets" / "bosses" / "desire_r15"
RAW = ROOT / "assets" / "wip" / "r20c" / "tr"
FIRST = 900
NEW = [("r20_tc_in_a", "curl_1.png", "r16_tc_in_1"), ("r20_tc_in_b", "curl_2.png", "r16_tc_in_1"),
       ("r20_tl_in_a", "land_1.png", "r16_tl_3"), ("r20_tl_in_b", "land_2.png", "r16_th_key")]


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
    while len(names) < FIRST and not any(n in idx for n, _, _ in NEW):
        i = len(names)
        nm = "r20_pad_%d" % i
        names.append(nm)
        meta["frames"].append({"filename": nm, "frame": {"x": (i % cols) * cw, "y": (i // cols) * ch, "w": cw, "h": ch}})
        idx[nm] = i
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
        if sock_from in meta["sockets"]:
            meta["sockets"][name] = dict(meta["sockets"][sock_from])
    sheet.save(SHEET / "desire.png")
    glow = Image.open(SHEET / "desire_glow.png").convert("RGBA")
    if glow.height < sheet.height:
        g2 = Image.new("RGBA", (glow.width, sheet.height), (0, 0, 0, 0))
        g2.paste(glow, (0, 0))
        g2.save(SHEET / "desire_glow.png")
    if isinstance(meta.get("sheet"), list):
        meta["sheet"] = [sheet.width, sheet.height]
    t2f = meta["animations"]["p1_transform"]["tick_to_frame"]
    runs: list[list[int]] = []
    for v in t2f:
        if runs and runs[-1][0] == v:
            runs[-1][1] += 1
        else:
            runs.append([v, 1])
    hurt, in1, in2 = idx["r16_p1hurt1"], idx["r16_tc_in_1"], idx["r16_tc_in_2"]
    tl2, tl3, thk = idx["r16_tl_2"], idx["r16_tl_3"], idx["r16_th_key"]
    out_runs: list[list[int]] = []
    i = 0
    done_curl = False
    done_land = False
    while i < len(runs):
        v, n = runs[i]
        if not done_curl and v == hurt and i + 2 < len(runs) and runs[i + 1][0] == in1 and runs[i + 2][0] == in2:
            # 6 + 4 + 4 ticks -> hurt 3, a 3, b 3, in_1 3, in_2 2 (14)
            out_runs += [[hurt, 3], [idx["r20_tc_in_a"], 3], [idx["r20_tc_in_b"], 3], [in1, 3], [in2, n + runs[i + 1][1] + runs[i + 2][1] - 12]]
            i += 3
            done_curl = True
            continue
        if not done_land and v == tl2 and i + 2 < len(runs) and runs[i + 1][0] == tl3 and runs[i + 2][0] == thk:
            # tl_2 n, tl_3 m -> tl_2 n-1, in_a 2, tl_3 m-2, in_b rest of the first key's run share
            m = runs[i + 1][1]
            out_runs += [[tl2, n - 2], [idx["r20_tl_in_a"], 2], [tl3, m - 2], [idx["r20_tl_in_b"], 2]]
            i += 2
            done_land = True
            continue
        out_runs.append([v, n])
        i += 1
    new_map = [v for v, n in out_runs for _ in range(n)]
    assert len(new_map) == len(t2f), (len(new_map), len(t2f))
    assert done_curl and done_land, (done_curl, done_land)
    meta["animations"]["p1_transform"]["tick_to_frame"] = new_map
    (SHEET / "desire.json").write_bytes(json.dumps(meta, indent=1).encode("utf-8"))
    print("cells", len(names), "sheet", sheet.size, "p1_transform drawings", len(set(new_map)))


if __name__ == "__main__":
    main()
