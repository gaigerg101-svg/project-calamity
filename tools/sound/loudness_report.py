"""Run 10 lane D: how loud every sound id plays, by category (the brief: all effects at one loudness, +/- 3 LU by category).

  python tools/sound/loudness_report.py              print the table, write docs/reports/run10/D_loudness.json
  python tools/sound/loudness_report.py --fix        also write per-id gain trims into data/sfx_map.json "trims" so every id
                                                     in a category lands within +/- 3 LU of the category target (locked ids never)

Measure: pyloudnorm (BS.1770 K-weighting) with 100 ms gating blocks on each file (game sounds are short; 400 ms blocks would skip
most of them), the id's level = the power sum of its layers (each layer = the mean of its files + the layer dB). Files shorter than
100 ms are padded with silence. Nobody on the team can hear: this is a measurement, not a judgement of taste.
"""
from __future__ import annotations

import json
import math
import re
import sys
from pathlib import Path

import numpy as np
import pyloudnorm as pyln
import soundfile as sf

ROOT = Path(__file__).resolve().parents[2]
MAP = ROOT / "data" / "sfx_map.json"
REG = ROOT / "data" / "attack_sounds.json"
LOCKS = ROOT / "data" / "gg_locks.json"
OUT = ROOT / "docs" / "reports" / "run10" / "D_loudness.json"

# category -> (prefixes, target LUFS). The targets are ANCHORED on the sounds GG approved by ear (data/gg_locks.json): the bow's
# quick / heavy release (-31.4 / -29.6) set the shots and casts at -30, its arrow hit (-22.5) sets the hits at -20 (hits are the
# loudest family, as in Run 05's recipe: about 8 dB over the swing). The others sit at their measured median.
CATS: list[tuple[str, tuple[str, ...], float]] = [
    ("steps", ("foot_", "cloth_"), -35.0),
    ("hits", ("hit_", "proj_impact_", "arrow_hit", "parry", "fin_"), -20.0),
    ("swings", ("whoosh_",), -31.0),
    ("shots_casts", ("cast_", "alt_", "bow_", "proj_flight_"), -30.0),
    ("movement", ("dash_", "grapple_", "loco_", "land_", "fast_fall", "acc_", "greaves_", "warp_", "wing_"), -29.0),
    ("ui_rewards", ("menu_", "equip", "cant_afford", "buy_", "ichor_", "tier_up"), -19.0),
]
## Never trimmed: the tier-up bands grow on purpose (Run 09 C5: each band about 1.5 LU louder than the last).
EXEMPT = {"tier_up_b2", "tier_up_b3", "tier_up_b4"}
_files: dict[str, Path] = {}
_cache: dict[str, float] = {}


def find(stem: str) -> Path | None:
    if not _files:
        for p in (ROOT / "audio").rglob("*"):
            if p.suffix.lower() in (".wav", ".ogg", ".mp3") and "_source" not in p.parts and "source" not in p.parts:
                _files.setdefault(p.stem, p)
    return _files.get(stem)


def file_lufs(stem: str) -> float | None:
    if stem in _cache:
        return _cache[stem]
    p = find(stem)
    if p is None:
        return None
    try:
        data, rate = sf.read(str(p), always_2d=True)
    except Exception:
        return None
    if data.shape[0] < int(rate * 0.1):
        data = np.vstack([data, np.zeros((int(rate * 0.1) - data.shape[0] + 1, data.shape[1]))])
    meter = pyln.Meter(rate, block_size=0.100)
    v = float(meter.integrated_loudness(data))
    _cache[stem] = v if math.isfinite(v) else -70.0
    return _cache[stem]


def id_level(layers: list) -> float | None:
    power = 0.0
    any_file = False
    for l in layers:
        vals = [file_lufs(f) for f in l.get("files", [])]
        vals = [v for v in vals if v is not None]
        if not vals:
            continue
        any_file = True
        lv = sum(vals) / len(vals) + float(l.get("db", 0.0))
        power += 10 ** (lv / 10.0)
    return 10 * math.log10(power) if any_file and power > 0 else None


def cat_of(k: str) -> tuple[str, float] | None:
    for name, pre, tgt in CATS:
        if k.startswith(pre) or k == pre:
            return name, tgt
    return None


def ids() -> dict[str, list]:
    reg = json.loads(REG.read_text(encoding="utf-8"))["sounds"]
    smap = json.loads(MAP.read_text(encoding="utf-8"))
    out = {k: v.get("layers", []) for k, v in reg.items()}
    for k, v in smap.get("events", {}).items():
        if any(l.get("files") for l in v.get("layers", [])):
            out[k] = v["layers"]
    return out


def main() -> int:
    locked = {k for k in json.loads(LOCKS.read_text(encoding="utf-8")).get("sounds", {}) if not k.startswith("_")}
    smap = json.loads(MAP.read_text(encoding="utf-8"))
    trims_old: dict = smap.get("trims", {})
    rows = []
    for k, layers in sorted(ids().items()):
        c = cat_of(k)
        lv = id_level(layers)
        if c is None or lv is None:
            continue
        trim = float(trims_old.get(k, {}).get("db", 0.0)) if isinstance(trims_old.get(k), dict) else 0.0
        rows.append({"id": k, "cat": c[0], "target": c[1], "lufs": round(lv, 1), "trim_db": trim, "now": round(lv + trim, 1), "locked": k in locked or k in EXEMPT})
    fix = "--fix" in sys.argv
    trims: dict = {"_about": "Run 10 lane D: per-id gain trims (dB) added on top of the layer dB so each id sits within +/- 3 LU of its category target (tools/sound/loudness_report.py --fix). Locked ids never get a trim."}
    for r in rows:
        off = r["lufs"] - r["target"]
        if fix and not r["locked"] and abs(off) > 3.0:
            t = round(-(off - math.copysign(2.0, off)), 1)  # land 2 LU inside the band, not on its edge
            t = max(-12.0, min(6.0, t))
            trims[r["id"]] = {"db": t, "was_lufs": r["lufs"], "target": r["target"]}
            r["trim_db"] = t
        elif not fix and r["trim_db"] != 0.0:
            trims[r["id"]] = trims_old[r["id"]]
        r["now"] = round(r["lufs"] + r["trim_db"], 1)
    if fix:
        smap["trims"] = trims
        with open(MAP, "w", encoding="utf-8", newline="\n") as f:
            f.write(json.dumps(smap, indent=1, ensure_ascii=False) + "\n")
    summary = {}
    for name, _, tgt in CATS:
        rs = [r for r in rows if r["cat"] == name]
        if not rs:
            continue
        before = [r["lufs"] for r in rs]
        after = [r["now"] for r in rs]
        out_band = [r["id"] for r in rs if abs(r["now"] - tgt) > 3.0 and r["id"] not in EXEMPT]
        summary[name] = {"target": tgt, "n": len(rs), "before_min": min(before), "before_max": max(before), "after_min": min(after),
                         "after_max": max(after), "outside_3lu": out_band}
        print(f"{name:12s} target {tgt:6.1f}  n={len(rs):3d}  before {min(before):6.1f}..{max(before):6.1f}  after {min(after):6.1f}..{max(after):6.1f}  outside: {out_band}")
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps({"summary": summary, "rows": rows}, indent=1) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
