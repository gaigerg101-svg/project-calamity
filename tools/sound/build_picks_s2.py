"""Run 05 lane B, session 2: the sound picks for every other weapon, the movement foley, the projectile loops and the finishers.

One command rebuilds ALL picks (the sword ones from build_sword_picks.py first, then these) and rewrites
  audio/sfx/PICKS.md          (table of every picked file, with onset)
  data/attack_sounds.json     (the registry the code reads: sword + these)
Sources are read-only: the ElevenLabs stems in audio/_source/elevenlabs (git-ignored) and the Pixel Combat pack (CC BY 4.0, CREDITS.md).
Every copy goes through the same onset trim as the sword (the transient lands within a frame of the event; tools/sound/check_picks.py
and tests/r5_b4_test.gd fail when it does not). Picked by file name, length and level: **nobody listened**.

  python tools/sound/build_picks_s2.py
"""
from __future__ import annotations

import json
import re
from pathlib import Path

import numpy as np
import soundfile as sf

import build_sword_picks as bsp

ROOT = bsp.ROOT
SFX = ROOT / "audio" / "sfx"
EL = bsp.EL_ROOT
PC = bsp.PC_ROOT
SR = bsp.OUT_SR

# pool name -> (dest dir under audio/sfx, role for the trim "whoosh"|"hit", max seconds, [(source root, relative dir or file glob, max files)])
# The pool's files are fx_<pool>_01.wav, _02 ... in the order found.
POOLS: dict[str, tuple[str, str, float, list[tuple[str, str, int]]]] = {
    # ---- daggers ----
    "whoosh_dagger_light": ("dagger", "whoosh", 0.22, [("EL", "impacts/dagger_whoosh", 4)]),
    "whoosh_dagger_heavy": ("dagger", "whoosh", 0.34, [("EL", "umbra_daggers/dagger_slash_b", 4)]),
    "whoosh_dagger_dash": ("dagger", "whoosh", 0.50, [("EL", "umbra_daggers/dagger_dash_through", 4)]),
    "hit_dagger_light": ("dagger", "hit", 0.30, [("EL", "impacts/dagger_stab_hit", 4)]),
    "hit_dagger_heavy": ("dagger", "hit", 0.50, [("EL", "impacts/dagger_finisher_hit", 4)]),
    "hit_dagger_crit": ("dagger", "hit", 0.45, [("EL", "umbra_daggers/backstab_crit", 4)]),
    # ---- magic (cast on the release frame; the bolt's own impact is lane C's proj_impact_*) ----
    "cast_magic_bolt": ("magic", "whoosh", 0.40, [("EL", "stems/sweeteners/magic_cast_whoosh", 4), ("EL", "arcanum_magic/bolt_cast", 1)]),
    "cast_magic_air": ("magic", "whoosh", 0.45, [("EL", "arcanum_magic/air_cast", 4)]),
    "cast_magic_beam": ("magic", "whoosh", 0.80, [("EL", "impacts/magic_beam", 4)]),
    "cast_magic_burst": ("magic", "hit", 0.80, [("EL", "arcanum_magic/sigil_burst", 1), ("EL", "stems/sweeteners/violet_pop", 3)]),
    "cast_magic_fizzle": ("magic", "whoosh", 0.40, [("EL", "arcanum_magic/mana_fizzle", 1), ("EL", "stems/tails/sparks", 2)]),
    "hit_magic_bolt": ("magic", "hit", 0.40, [("EL", "impacts/magic_bolt_hit", 4), ("EL", "arcanum_magic/bolt_impact", 1)]),
    "hit_magic_zap": ("magic", "hit", 0.30, [("EL", "stems/sweeteners/violet_zap", 4)]),
    # ---- bow ----
    "cast_bow_quick": ("ranged", "whoosh", 0.30, [("EL", "sagitta_bow/bow_quick_shot", 4)]),
    "cast_bow_heavy": ("ranged", "whoosh", 0.40, [("EL", "sagitta_bow/bow_release", 1), ("EL", "movement/slingshot_release", 1), ("EL", "impacts/charged_shot_hit", 2)]),
    "hit_bow_arrow": ("ranged", "hit", 0.30, [("EL", "sagitta_bow/arrow_hit", 1), ("EL", "impacts/arrow_body_hit", 4)]),
    "hit_bow_charged": ("ranged", "hit", 0.60, [("EL", "impacts/charged_shot_hit", 4)]),
    # ---- movement foley ----
    "foot_stone": ("move", "hit", 0.25, [("EL", "stems/foley/footstep_stone", 4), ("EL", "movement/footstep_stone", 1)]),
    "cloth_jump": ("move", "whoosh", 0.30, [("EL", "stems/sweeteners/dash_whoosh_cloth", 3)]),
    "cloth_land": ("move", "hit", 0.30, [("EL", "stems/foley/landing_stone", 3)]),
    # ---- finishers: one sound per sheet hit frame (a thorn rises, the whip cracks, the spore pops, the root snaps, the spike rises) ----
    "tick_thorns": ("impact", "hit", 0.14, [("EL", "stems/transients/stone_snap", 4)]),
    "hit_vine": ("impact", "hit", 0.28, [("EL", "stems/transients/crack_bright", 4)]),
    "hit_spore": ("impact", "hit", 0.35, [("EL", "stems/sweeteners/violet_pop", 4)]),
    "hit_snare": ("impact", "hit", 0.40, [("EL", "stems/bodies/crunch_hit", 3), ("EL", "stems/transients/stone_snap", 1)]),
    "hit_spike": ("impact", "hit", 0.50, [("EL", "stems/bodies/stone_hit", 4)]),
    "tail_spike": ("impact", "hit", 0.50, [("EL", "stems/tails/stone_debris", 4)]),
}

# projectile flight loops: kind -> (source root, dir, files). The segment is the steady middle, crossfaded into a seamless loop.
LOOPS: dict[str, list[tuple[str, str, int]]] = {
    "bolt": [("EL", "stems/sweeteners/violet_aura_hum", 2)],
    "missile": [("EL", "relics/wings_glide", 2)],
    "chain": [("EL", "stems/sweeteners/violet_zap", 2)],
    "arrow": [("PC", "WHSH_MOVEMENT-Windy Swipy_HY_PC-00", 2)],  # prefix: -001, -002 ...
    "plasma": [("EL", "impacts/magic_beam", 2)],
}
LOOP_XFADE_S = 0.06
LOOP_TARGET_DB = -14.0

# attack id -> (whoosh pool, whoosh db, [(hit pool, db)...]) for melee moves; projectile moves get a cast event
MELEE: dict[str, tuple[str, float, list[tuple[str, float]]]] = {
    "umbra_flurry_l": ("whoosh_dagger_light", -10.0, [("hit_dagger_light", -3.0)]),
    "umbra_flurry_r": ("whoosh_dagger_light", -10.0, [("hit_dagger_light", -3.0)]),
    "umbra_air_l": ("whoosh_dagger_light", -10.0, [("hit_dagger_light", -3.0)]),
    "umbra_air_r": ("whoosh_dagger_light", -10.0, [("hit_dagger_light", -3.0)]),
    "umbra_up": ("whoosh_dagger_light", -9.0, [("hit_dagger_light", -2.0)]),
    "umbra_dive": ("whoosh_dagger_light", -9.0, [("hit_dagger_light", -2.0)]),
    "umbra_flurry_3": ("whoosh_dagger_heavy", -8.0, [("hit_dagger_heavy", -1.0), ("hit_dagger_crit", -9.0)]),
    "umbra_air_3": ("whoosh_dagger_heavy", -8.0, [("hit_dagger_heavy", -1.0), ("hit_dagger_crit", -9.0)]),
    "umbra_dash": ("whoosh_dagger_dash", -8.0, [("hit_dagger_heavy", -1.0), ("hit_dagger_crit", -9.0)]),
    "umbra_blink": ("whoosh_dagger_dash", -8.0, [("hit_dagger_heavy", -2.0)]),
    "arcanum_burst": ("cast_magic_burst", -6.0, [("hit_magic_bolt", -3.0)]),
}
CASTS: dict[str, tuple[str, float]] = {
    "arcanum_bolt_l": ("cast_magic_bolt", -8.0), "arcanum_bolt_r": ("cast_magic_bolt", -8.0),
    "arcanum_air_l": ("cast_magic_air", -8.0), "arcanum_air_r": ("cast_magic_air", -8.0),
    "arcanum_down": ("cast_magic_air", -6.0), "arcanum_fizzle": ("cast_magic_fizzle", -10.0),
    "arcanum_beam": ("cast_magic_beam", -6.0), "arcanum_beam_small": ("cast_magic_beam", -9.0),
    "arcanum_beam_air": ("cast_magic_beam", -6.0), "arcanum_beam_small_air": ("cast_magic_beam", -9.0),
    "sagitta_quick": ("cast_bow_quick", -8.0), "sagitta_quick_air": ("cast_bow_quick", -8.0),
    "sagitta_down": ("cast_bow_quick", -8.0), "sagitta_backstep": ("cast_bow_quick", -8.0),
    "sagitta_heavy": ("cast_bow_heavy", -6.0), "sagitta_heavy_air": ("cast_bow_heavy", -6.0),
    "sagitta_plasma": ("cast_bow_heavy", -4.0), "sagitta_plasma_air": ("cast_bow_heavy", -4.0),
    "sagitta_plasma_small": ("cast_bow_quick", -6.0), "sagitta_plasma_small_air": ("cast_bow_quick", -6.0),
}
# plain ids: id -> [(pool, db)]
PLAIN: dict[str, list[tuple[str, float]]] = {
    "foot_stone": [("foot_stone", -9.0)],
    "cloth_jump": [("cloth_jump", -8.0)],
    "cloth_land": [("cloth_land", -8.0)],
    "proj_impact_bolt": [("hit_magic_bolt", -3.0)],
    "proj_impact_missile": [("hit_magic_bolt", -2.0), ("hit_dagger_light", -12.0)],
    "proj_impact_chain": [("hit_magic_zap", -3.0)],
    "proj_impact_arrow": [("hit_bow_arrow", -2.0)],
    "proj_impact_plasma": [("hit_bow_charged", -2.0)],
    "fin_thorns_tick": [("tick_thorns", -7.0)],
    "fin_vine_whip_hit": [("hit_vine", -3.0)],
    "fin_spore_burst_hit": [("hit_spore", -4.0)],
    "fin_root_snare_hit": [("hit_snare", -3.0)],
    "fin_earth_spike_hit": [("hit_spike", -2.0), ("tail_spike", -9.0)],
}


def _files(root: str, rel: str, n: int) -> list[tuple[str, str]]:
    """The first n audio files of a source dir (or, for PC, of a name prefix), as (source tag, path relative to its root)."""
    base = EL if root == "EL" else PC
    if root == "EL":
        d = base / rel
        found = sorted(d.glob("*.wav")) if d.is_dir() else ([d.with_suffix(".wav")] if d.with_suffix(".wav").exists() else [])
        return [("EL", str(p.relative_to(base)).replace("\\", "/")) for p in found[:n]]
    found = sorted(base.glob(rel + "*.wav"))
    return [("PC", p.name) for p in found[:n]]


def _loop_from(mono: np.ndarray, sr: int) -> np.ndarray:
    """A seamless loop from the steady middle of a sound: the tail is crossfaded (equal power) into the head."""
    if sr != SR:
        from math import gcd

        from scipy.signal import resample_poly

        g = gcd(sr, SR)
        mono = resample_poly(mono, SR // g, sr // g)
    n = len(mono)
    a, b = int(n * 0.10), int(n * 0.90)
    seg = mono[a:b].copy()
    xf = int(LOOP_XFADE_S * SR)
    if len(seg) < xf * 4:
        seg = mono.copy()
        xf = max(8, len(seg) // 6)
    t = np.linspace(0.0, np.pi / 2, xf)
    head = seg[:xf] * np.sin(t) + seg[-xf:] * np.cos(t)  # equal power: the tail fades out under the head fading in
    loop = np.concatenate([head, seg[xf:-xf]])
    pk = float(np.max(np.abs(loop)))
    return loop * (10 ** (LOOP_TARGET_DB / 20) / pk)


def main() -> None:
    bsp.main()  # the sword picks, registry and PICKS.md first
    info: dict[str, dict] = {}
    rows: list[str] = []
    pool_files: dict[str, list[str]] = {}
    for pool, (dest, role, max_dur, srcs) in POOLS.items():
        out_dir = SFX / dest
        out_dir.mkdir(parents=True, exist_ok=True)
        for stale in out_dir.glob(f"fx_{pool}_[0-9][0-9].wav*"):
            stale.unlink()
        files: list[tuple[str, str]] = []
        for root, rel, n in srcs:
            files += _files(root, rel, n)
        names: list[str] = []
        i = 0
        for tag, rel in files:
            mono, sr = bsp._read(tag, rel)
            seg, capped = bsp._process(mono, sr, role, max_dur)
            st = bsp._stats(seg, role)
            if st["dur"] < 0.08 or st["onset_ms"] > bsp.ONSET_MAX_MS:
                print(f"   skip {rel}: after the onset trim it is {st['dur'] * 1000:.0f} ms long with its onset at {st['onset_ms']:.0f} ms (a swell that cannot land on a frame)")
                continue
            i += 1
            name = f"fx_{pool}_{i:02d}"
            sf.write(str(out_dir / f"{name}.wav"), seg.astype(np.float32), SR, subtype="PCM_16")
            info[name] = st
            names.append(name)
            rows.append(f"| `{dest}/{name}.wav` | {'ElevenLabs stem' if tag == 'EL' else 'Helton Yan Pixel Combat'} | `{rel}` | {st['dur']:.2f} | {st['peak_db']:.1f} | {st['onset_ms']:.0f} | {st['peak_ms']:.0f} | {pool} |")
        pool_files[pool] = names
        print(f"{pool:22s} {len(names)} files -> audio/sfx/{dest}/")
        if len(names) < 2:
            print(f"   WARN: pool {pool} has {len(names)} file(s): round robin is weak")

    # flight loops
    loop_ids: dict[str, list[str]] = {}
    out_dir = SFX / "ranged"
    for kind, srcs in LOOPS.items():
        names = []
        files = []
        for root, rel, n in srcs:
            files += _files(root, rel, n)
        for i, (tag, rel) in enumerate(files, start=1):
            mono, sr = bsp._read(tag, rel)
            loop = _loop_from(mono, sr)
            name = f"fx_loop_{kind}_{i:02d}"
            sf.write(str(out_dir / f"{name}.wav"), loop.astype(np.float32), SR, subtype="PCM_16")
            names.append(name)
            rows.append(f"| `ranged/{name}.wav` | {'ElevenLabs stem' if tag == 'EL' else 'Helton Yan Pixel Combat'} | `{rel}` | {len(loop) / SR:.2f} | {LOOP_TARGET_DB:.1f} | loop | loop | proj_flight_{kind} (seamless loop, {LOOP_XFADE_S * 1000:.0f} ms equal-power crossfade) |")
        loop_ids[kind] = names
        print(f"loop {kind:8s} {len(names)} files")

    # registry
    reg_path = ROOT / "data" / "attack_sounds.json"
    reg = json.loads(reg_path.read_text(encoding="utf-8"))
    sounds: dict[str, dict] = reg["sounds"]
    for aid, (wp, wdb, hits) in MELEE.items():
        sounds["whoosh_" + aid] = {"layers": [{"files": pool_files[wp], "db": wdb}]}
        sounds["hit_" + aid] = {"layers": [{"files": pool_files[p], "db": db} for p, db in hits]}
    for aid, (cp, cdb) in CASTS.items():
        sounds["cast_" + aid] = {"layers": [{"files": pool_files[cp], "db": cdb}]}
    for sid, layers in PLAIN.items():
        sounds[sid] = {"layers": [{"files": pool_files[p], "db": db} for p, db in layers]}
    for kind, names in loop_ids.items():
        sounds["proj_flight_" + kind] = {"layers": [{"files": names, "db": 0.0, "loop": True}]}
    text = json.dumps(reg, indent=2)
    text = re.sub(r'\[\s+("[^"\]]*"(?:,\s+"[^"\]]*")*)\s+\]', lambda m: "[" + re.sub(r"\s*\n\s*", " ", m.group(1)) + "]", text)
    reg_path.write_text(text + "\n", encoding="utf-8")

    # PICKS.md: the S2 section
    picks = ROOT / "audio" / "sfx" / "PICKS.md"
    L = [picks.read_text(encoding="utf-8").rstrip("\n"), "", "## Session 2: daggers, magic, bow, movement, finishers, flight loops", ""]
    L.append("Built by `tools/sound/build_picks_s2.py` (it runs the sword builder first). Same trim as the sword: onset about 5 ms in, never later than 17 ms. "
             "**Nobody listened.** Licences as above (ElevenLabs in-game only; Pixel Combat CC BY 4.0). Flight loops: the steady middle of a source, 60 ms equal-power crossfade, -14 dBFS peak; "
             "`loop: true` in the registry; lane C's `ProjectileMotion.play_flight()` plays the first file of the first layer.\n")
    L.append("| New file | Source | Original | Dur s | Peak dBFS | Onset ms | Peak at ms | Pool / role |")
    L.append("|---|---|---|---|---|---|---|---|")
    L += rows
    L.append("\n### Registry ids added\n")
    L.append("- melee tables (`whoosh_<id>` on the smear frame, `hit_<id>` on the contact frame): " + ", ".join(f"`{a}`" for a in MELEE))
    L.append("- cast tables (`cast_<id>` on the release frame): " + ", ".join(f"`{a}`" for a in CASTS))
    L.append("- plain ids: " + ", ".join(f"`{a}`" for a in PLAIN) + ", " + ", ".join(f"`proj_flight_{k}`" for k in LOOPS))
    L.append("- not picked (no source in the vetted packs, they stay silent and logged): `foot_dirt`, `foot_wood`, `foot_metal`, `foot_grass`, `foot_water`.")
    picks.write_text("\n".join(L) + "\n", encoding="utf-8")
    print(f"s2: {len(info)} wavs, {sum(len(v) for v in loop_ids.values())} loops, registry now {len(sounds)} ids")


if __name__ == "__main__":
    main()
