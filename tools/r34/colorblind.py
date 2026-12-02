#!/usr/bin/env python3
"""Run 34 lane U, item 5 (class playtest 18 Nov: "what about colour-blind players?"): renders walk stills through deuteranopia, protanopia and tritanopia and checks that DANGER
(crimson, ferrum_3 #e0314a / danger_red #ff3b2f) and PARRY (gold, ichor_3 #ffc934 / ichor_4 #fff08a) still read apart by BRIGHTNESS (and the stills show the shape).
Gold stays the parry colour only: a failing pair is fixed by shape (an outline, a ring, a notch), never by adding gold anywhere.

  python tools/r34/colorblind.py --in <stills dir or files...> --out <dir> [--pick 8]

Simulation: Machado, Oliveira and Fernandes 2009, severity 1.0, applied in linear RGB (https://www.inf.ufrgs.br/~oliveira/pubs_files/CVD_Simulation/CVD_Simulation.html).
Writes <out>/cb_<name>.png (original | deuteranopia / protanopia | tritanopia, 2x2 at native size) for the stills that show a tell (most gold + crimson pixels first)
plus a few evenly spaced ones, <out>/palette_pairs.md (the palette pairs under each simulation) and <out>/colorblind_report.json. Exit 0 = every checked pair and still PASSES.
Limits (ours): palette pairs need luminance contrast >= 2.0 (WCAG ratio) AND CIE76 dE >= 25 under every simulation; a still with both a gold and a crimson cluster needs the
clusters' mean L* to differ by >= 15 or dE >= 30.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

MATS: dict[str, np.ndarray] = {
    "deuteranopia": np.array([[0.367322, 0.860646, -0.227968], [0.280085, 0.672501, 0.047413], [-0.011820, 0.042940, 0.968881]]),
    "protanopia": np.array([[0.152286, 1.052583, -0.204868], [0.114503, 0.786281, 0.099216], [-0.003882, -0.048116, 1.051998]]),
    "tritanopia": np.array([[1.255528, -0.076749, -0.178779], [-0.078411, 0.930809, 0.147602], [0.004733, 0.691367, 0.303900]]),
}
DANGER = {"ferrum_3": "#e0314a", "danger_red": "#ff3b2f"}
PARRY = {"ichor_3": "#ffc934", "ichor_4": "#fff08a"}
MIN_RATIO = 2.0
MIN_DE = 25.0
STILL_DL = 15.0
STILL_DE = 30.0


def to_linear(c: np.ndarray) -> np.ndarray:
    c = c / 255.0
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def to_srgb(lin: np.ndarray) -> np.ndarray:
    lin = np.clip(lin, 0.0, 1.0)
    c = np.where(lin <= 0.0031308, lin * 12.92, 1.055 * np.power(lin, 1 / 2.4) - 0.055)
    return np.clip(np.rint(c * 255.0), 0, 255)


def simulate(rgb: np.ndarray, kind: str) -> np.ndarray:
    """rgb: (..., 3) floats 0-255 -> simulated (..., 3) 0-255."""
    return to_srgb(to_linear(rgb) @ MATS[kind].T)


def luminance(rgb: np.ndarray) -> np.ndarray:
    lin = to_linear(rgb)
    return lin @ np.array([0.2126, 0.7152, 0.0722])


def to_lab(rgb: np.ndarray) -> np.ndarray:
    lin = to_linear(rgb)
    m = np.array([[0.4124564, 0.3575761, 0.1804375], [0.2126729, 0.7151522, 0.0721750], [0.0193339, 0.1191920, 0.9503041]])
    xyz = (lin @ m.T) / np.array([0.95047, 1.0, 1.08883])
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16.0 / 116.0)
    return np.stack([116.0 * f[..., 1] - 16.0, 500.0 * (f[..., 0] - f[..., 1]), 200.0 * (f[..., 1] - f[..., 2])], axis=-1)


def hexrgb(h: str) -> np.ndarray:
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], dtype=float)


def palette_pairs() -> tuple[list[str], bool]:
    lines = ["| danger | parry | view | luminance ratio (parry / danger) | dE76 | result |", "|---|---|---|---|---|---|"]
    ok_all = True
    for dn, dh in DANGER.items():
        for pn, ph in PARRY.items():
            for view in ["normal"] + list(MATS):
                d = hexrgb(dh) if view == "normal" else simulate(hexrgb(dh), view)
                p = hexrgb(ph) if view == "normal" else simulate(hexrgb(ph), view)
                yd, yp = float(luminance(d)), float(luminance(p))
                ratio = (max(yd, yp) + 0.05) / (min(yd, yp) + 0.05)
                de = float(np.linalg.norm(to_lab(d) - to_lab(p)))
                ok = ratio >= MIN_RATIO and de >= MIN_DE
                ok_all &= ok
                lines.append(f"| {dn} {dh} | {pn} {ph} | {view} | {ratio:.2f} | {de:.0f} | {'PASS' if ok else 'FAIL'} |")
    return lines, ok_all


def cluster(img: np.ndarray, targets: dict[str, str], tol: float) -> np.ndarray:
    """Boolean mask of pixels within CIE76 `tol` of any target colour (the tell's own colours, lit or in the glow's dither)."""
    lab = to_lab(img)
    mask = np.zeros(img.shape[:2], dtype=bool)
    for h in targets.values():
        mask |= np.linalg.norm(lab - to_lab(hexrgb(h)), axis=-1) <= tol
    return mask


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--in", dest="inp", nargs="+", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--pick", type=int, default=8)
    a = ap.parse_args()
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    files: list[Path] = []
    for s in a.inp:
        p = Path(s)
        files += sorted(list(p.glob("*.jpg")) + list(p.glob("*.png"))) if p.is_dir() else [p]
    pair_lines, pairs_ok = palette_pairs()
    (out / "palette_pairs.md").write_text("\n".join(pair_lines) + "\n", encoding="utf-8")
    scored: list[tuple[int, Path, dict]] = []
    fails: list[str] = []
    for f in files:
        img = np.asarray(Image.open(f).convert("RGB"), dtype=float)
        gold = cluster(img, PARRY, 14.0)
        red = cluster(img, DANGER, 14.0)
        info = {"file": f.name, "gold_px": int(gold.sum()), "crimson_px": int(red.sum())}
        if gold.sum() >= 12 and red.sum() >= 12:
            for kind in MATS:
                sim = simulate(img, kind)
                lg = to_lab(sim[gold]).mean(axis=0)
                lr = to_lab(sim[red]).mean(axis=0)
                dl = abs(float(lg[0] - lr[0]))
                de = float(np.linalg.norm(lg - lr))
                info[kind] = {"dL": round(dl, 1), "dE": round(de, 1)}
                if dl < STILL_DL and de < STILL_DE:
                    fails.append(f"{f.name}: gold vs crimson under {kind}: dL {dl:.1f}, dE {de:.1f}")
        scored.append((min(info["gold_px"], info["crimson_px"]) * 1000 + info["gold_px"] + info["crimson_px"], f, info))
    scored.sort(key=lambda t: -t[0])
    chosen = [t for t in scored if t[0] > 0][: a.pick]
    step = max(1, len(files) // 4)
    for i in range(0, len(files), step):  # a few evenly spaced ones too (the whole walk, not only the tells)
        t = next((x for x in scored if x[1] == files[i]), None)
        if t is not None and t not in chosen:
            chosen.append(t)
    made = []
    for _, f, info in chosen:
        im = Image.open(f).convert("RGB")
        arr = np.asarray(im, dtype=float)
        w, h = im.size
        sheet = Image.new("RGB", (w * 2, h * 2))
        sheet.paste(im, (0, 0))
        for i, kind in enumerate(MATS):
            sheet.paste(Image.fromarray(simulate(arr, kind).astype(np.uint8)), (((i + 1) % 2) * w, ((i + 1) // 2) * h))
        p = out / f"cb_{f.stem}.png"
        sheet.save(p)
        made.append(p.name)
    report = {"palette_pairs_pass": pairs_ok, "stills": len(files), "sheets": made, "still_fails": fails,
              "with_tells": [i for _, _, i in scored if i["gold_px"] >= 12 and i["crimson_px"] >= 12]}
    (out / "colorblind_report.json").write_text(json.dumps(report, indent=1), encoding="utf-8")
    print("palette pairs:", "PASS" if pairs_ok else "FAIL")
    print(f"{len(files)} stills, {len(made)} sheets, {len(report['with_tells'])} show both a gold and a crimson cluster, {len(fails)} still fails")
    for line in fails:
        print("  FAIL", line)
    return 0 if pairs_ok and not fails else 1


if __name__ == "__main__":
    sys.exit(main())
