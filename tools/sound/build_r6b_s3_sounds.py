#!/usr/bin/env python3
"""build_r6b_s3_sounds: Run 06 lane B, session 3 (B3). The sounds of lane A's new locomotion clips: the skid scrape, the push-off of the run start, the air flip of
the double jump. New wav files are copied (same onset trim as every other pick) from the Helton Yan Pixel Combat pack (CC BY 4.0, credited in CREDITS.md; the
pack lives in calamity-assets/vetted_8nov, outside the repo), registry ids are appended to data/attack_sounds.json and the sheet -> sound map is extended.

    python tools/sound/build_r6b_s3_sounds.py        (to re-run: git checkout data/attack_sounds.json data/fx_sounds_r6b.json first)

NOBODY LISTENED. Picked by file name and length: "Sand Swipe" is a grainy scrape (a boot dragging on stone), "Wind Sweep Swish" a soft air pass (the somersault).
There is NO rope or creak sound in any vetted pack, so the rope hang and swing have no creak. The grapple's throw, latch, pull and release get whooshes and a crack from existing files.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
import soundfile as sf

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_sword_picks as bsp  # noqa: E402

ROOT = bsp.ROOT
SFX = ROOT / "audio" / "sfx" / "move"
REG = ROOT / "data" / "attack_sounds.json"
OUT_MAP = ROOT / "data" / "fx_sounds_r6b.json"

# pool -> (role, max seconds, [source file names in the pack])
POOLS: dict[str, tuple[str, float, list[str]]] = {
    "loco_skid": ("whoosh", 0.45, [f"WHSH_MOVEMENT-Sand Swipe_HY_PC-{i:03d}.wav" for i in range(1, 7)]),
    "loco_air": ("whoosh", 0.40, [f"WHSH_MOVEMENT-Wind Sweep Swish_HY_PC-{i:03d}.wav" for i in range(1, 7)]),
}

FOOT = [f"fx_foot_stone_{i:02d}" for i in range(1, 6)]
CLOTH_J = [f"fx_cloth_jump_{i:02d}" for i in range(1, 4)]
CLOTH_L = [f"fx_cloth_land_{i:02d}" for i in range(1, 4)]
JUMP_DBL = ["sfx_move_jump_double_01"]
DAGGER_W = [f"fx_whoosh_dagger_light_{i:02d}" for i in range(1, 4)]
CRACK = [f"fx_hit_sword_crack_{i:02d}" for i in range(1, 5)]
THUMP = ["layer_body_thump_01"]


def layer(files: list[str], db: float) -> dict:
    return {"files": files, "db": db}


def main() -> int:
    SFX.mkdir(parents=True, exist_ok=True)
    pool_files: dict[str, list[str]] = {}
    rows: list[str] = []
    for pool, (role, max_dur, srcs) in POOLS.items():
        names: list[str] = []
        for rel in srcs:
            mono, sr = bsp._read("PC", rel)
            seg, _capped = bsp._process(mono, sr, role, max_dur)
            st = bsp._stats(seg, role)
            if st["dur"] < 0.08 or st["onset_ms"] > bsp.ONSET_MAX_MS:
                print(f"   skip {rel}: {st['dur'] * 1000:.0f} ms long, onset {st['onset_ms']:.0f} ms")
                continue
            name = f"fx_{pool}_{len(names) + 1:02d}"
            sf.write(str(SFX / f"{name}.wav"), seg.astype(np.float32), bsp.OUT_SR, subtype="PCM_16")
            names.append(name)
            rows.append(f"| `move/{name}.wav` | Helton Yan Pixel Combat | `{rel}` | {st['dur']:.2f} | {st['peak_db']:.1f} | {st['onset_ms']:.0f} | {pool} |")
        pool_files[pool] = names
        print(f"{pool}: {len(names)} files")
        if len(names) < 2:
            print(f"   WARN: pool {pool} has {len(names)} file(s)")
    skid, air = pool_files["loco_skid"], pool_files["loco_air"]
    sounds = {
        "loco_skid": [layer(skid, -7.0), layer(FOOT, -11.0), layer(CLOTH_L, -15.0)],
        "loco_runstart": [layer(FOOT, -10.0), layer(CLOTH_J, -15.0)],
        "loco_dj_air": [layer(air, -9.0), layer(CLOTH_J, -12.0), layer(JUMP_DBL, -14.0)],
        # the Leviathan Line (lane C's grapple has no sound at all): LocoFx plays these on the phase changes of hero.grapple_phase
        "grapple_throw": [layer(DAGGER_W, -9.0), layer(CLOTH_J, -14.0)],
        "grapple_latch": [layer(CRACK, -8.0), layer(THUMP, -12.0)],
        "grapple_pull": [layer(air, -12.0), layer(CLOTH_J, -14.0)],
        "grapple_release": [layer(CLOTH_J, -10.0), layer(air, -15.0)],
    }
    text = REG.read_text(encoding="utf-8")
    base = json.loads(text)
    clash = [k for k in sounds if k in base["sounds"]]
    if clash:
        raise SystemExit("ids already in the registry (git checkout data/attack_sounds.json first): " + ", ".join(clash))
    parts = []
    for sid, layers in sounds.items():
        body = json.dumps({"layers": layers}, indent=2).replace("\n", "\n    ")
        parts.append('    "%s": %s' % (sid, body))
    tail = "\n  }\n}"
    stripped = text.rstrip()
    assert stripped.endswith(tail), "unexpected registry ending"
    REG.write_text(stripped[: -len(tail)] + ",\n" + ",\n".join(parts) + tail + "\n", encoding="utf-8", newline="\n")
    json.loads(REG.read_text(encoding="utf-8"))
    fm = json.loads(OUT_MAP.read_text(encoding="utf-8"))
    fm.update({"loco_skid_dust": "loco_skid", "loco_start_dust": "loco_runstart", "loco_dj_puff": "loco_dj_air"})
    OUT_MAP.write_text(json.dumps(fm, indent=1) + "\n", encoding="utf-8", newline="\n")
    picks = ROOT / "audio" / "sfx" / "PICKS.md"
    pt = picks.read_text(encoding="utf-8").rstrip("\n")
    pt += "\n\n## Run 06 lane B, session 3: the locomotion sounds\n\nBuilt by `tools/sound/build_r6b_s3_sounds.py`. Same trim as the others. **Nobody listened.** Licence CC BY 4.0 Helton Yan.\n\n"
    pt += "| New file | Source | Original | Dur s | Peak dBFS | Onset ms | Pool |\n|---|---|---|---|---|---|---|\n" + "\n".join(rows) + "\n"
    picks.write_text(pt, encoding="utf-8", newline="\n")
    print(f"{len(sounds)} sound ids -> {REG.name}; sheet sounds -> {OUT_MAP.name}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
