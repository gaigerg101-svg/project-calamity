#!/usr/bin/env python3
"""Run 61 lane S (N19): which players sound on the Music / MusicWorld buses, beat by beat, and how loud the music is that is NOT the
OST director's (a render: Godot Movie Maker, windowed 640x360, the FS slot; tools/r61s/bus_census.gd does the in-game part).

  python tools/r61s/bus_census.py --beats=snow_s1,snow_s2,... --each=25 --name=<clip> [--flags=ship] [--f2.<row>=on|off ...] [--timeout=300]
  python tools/r61s/bus_census.py --table=<dir>     the table again from a finished render

Out: proofs/r61/s/census/<name>/ : census.json (every 0.5 s: the playing players with bus / file / dB, the bus meters, the director's zone,
R53's music state), table.md (one row per beat), music_spec.png / other_spec.png (spectrograms of the Music bus and of the residual).
The residual = the Music bus stem minus the MusicWorld bus stem (both recorded inside the same mix; MusicWorld sends to Music at its fader):
music on the Music bus that is not the director's area / boss voice (a moment such as the Victory is also there: it is on Music by design).
Sound is judged by meters and spectrograms only: nobody listens.
"""
from __future__ import annotations

import json
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
os.environ.setdefault("CALAMITY_RUN_DIR", "r61")
os.environ.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r61s")
os.environ.setdefault("CALAMITY_GODOT_SLOT", "Local\\CalamityGodotR61FS")
from godot_slot import run_godot  # noqa: E402

SR = 48000


def _read(wav: Path):
    import numpy as np
    r = subprocess.run(["ffmpeg", "-v", "error", "-i", str(wav), "-ac", "2", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True)
    return np.frombuffer(r.stdout, dtype=np.float32).reshape(-1, 2).astype(np.float64)


def _write_wav(path: Path, y) -> None:
    import numpy as np
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-", str(path)],
                   input=np.asarray(y, dtype=np.float32).tobytes(), capture_output=True)


def _db(p: float) -> float:
    import math
    return round(10 * math.log10(max(p, 1e-12)), 1)


def _spec(wav: Path, png: Path, title: str) -> None:
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(wav), "-lavfi",
                    "showspectrumpic=s=1200x300:legend=1:scale=log:fscale=log:start=40:stop=16000",
                    str(png)], capture_output=True)


def table(out: Path) -> int:
    import numpy as np
    meta = json.loads((out / "census.json").read_text(encoding="utf-8"))
    marks = [m for m in meta.get("marks", []) if not str(m["beat"]).startswith("_")]
    wstart = next((float(m["t"]) for m in meta.get("marks", []) if m["beat"] == "_world_rec_start"), None)
    mw, ww = out / "music_stem.wav", out / "world_stem.wav"
    m = _read(mw) if mw.exists() else None
    w = None
    world_db = next((float(b["db"]) for b in meta.get("buses", []) if b["name"] == "MusicWorld"), 0.0)
    lag = 0
    if m is not None and ww.exists() and wstart is not None:
        w0 = _read(ww) * (10 ** (world_db / 20.0))
        off = int(round(wstart * SR))
        w = np.zeros_like(m)
        n = min(len(w0), len(m) - off)
        if n > 0:
            w[off:off + n] = w0[:n]
        # refine the offset (both stems come from the same mix; a buffer or two at most)
        best, bl = -1.0, 0
        seg = slice(len(m) // 3, len(m) // 3 + SR * 6)
        a = m[seg, 0]
        for L in range(-4096, 4097, 64):
            b = np.roll(w[:, 0], L)[seg]
            c = float(np.dot(a, b))
            if c > best:
                best, bl = c, L
        for L in range(bl - 64, bl + 65):
            b = np.roll(w[:, 0], L)[seg]
            c = float(np.dot(a, b))
            if c > best:
                best, bl = c, L
        lag = bl
        w = np.roll(w, lag, axis=0)
    rows = []
    other = (m - w) if (m is not None and w is not None) else None
    for i, mk in enumerate(marks):
        t0 = float(mk["t"]) + 4.0  # the first 4 s are the jump's own fade
        t1 = float(marks[i + 1]["t"]) if i + 1 < len(marks) else float(meta["seconds"])
        cen = [c for c in meta["census"] if t0 <= float(c["t"]) < t1]
        files: dict = {}
        for c in cen:
            for p in c["players"]:
                if p["bus"] in ("Music", "MusicWorld") and float(p["db"]) > -60.0:
                    k = f"{p['file']} ({p['bus']}, {p['node'].split('/')[-2] + '/' + p['node'].split('/')[-1]})"
                    files[k] = max(files.get(k, -99.0), float(p["db"]))
        r53 = sorted({c["r53"].split(" file=")[0] for c in cen if c.get("r53")})
        sil = sorted({str(x) for c in cen for x in c.get("silenced", [])})
        zones = sorted({c["zone"] for c in cen})
        scenes = sorted({Path(c["scene"]).name for c in cen})
        row = {"beat": mk["beat"], "from_s": round(t0, 1), "to_s": round(t1, 1), "scene": ",".join(scenes), "zone": ",".join(zones),
               "music_players": {k: v for k, v in files.items()}, "r53": r53, "silenced": sil}
        if m is not None:
            s0, s1 = int(t0 * SR), int(t1 * SR)
            row["music_rms_db"] = _db(float((m[s0:s1] ** 2).mean())) if s1 > s0 else None
            if w is not None:
                row["world_rms_db"] = _db(float((w[s0:s1] ** 2).mean())) if s1 > s0 else None
                row["other_rms_db"] = _db(float((other[s0:s1] ** 2).mean())) if s1 > s0 else None
        rows.append(row)
    res = {"name": out.name, "seconds": meta["seconds"], "flags": {k: meta.get(k) for k in ("ship_flags", "mute_all", "music_off", "r60_music", "r60_sfx")},
           "world_bus_db": world_db, "stem_lag_samples": lag, "rows": rows}
    (out / "table.json").write_text(json.dumps(res, indent=1), encoding="utf-8")
    lines = [f"| beat | s | scene / director zone | players sounding on Music / MusicWorld (file, bus, node: max dB) | R53 music | old sounds skipped (R61S) | Music bus RMS | MusicWorld RMS | OTHER music RMS (Music - MusicWorld) |",
             "|---|---|---|---|---|---|---|---|---|"]
    for r in rows:
        pl = "; ".join(f"{k}: {v}" for k, v in r["music_players"].items()) or "none"
        lines.append(f"| {r['beat']} | {r['from_s']}-{r['to_s']} | {r['scene']} / {r['zone']} | {pl} | {'; '.join(r['r53']) or '-'} | {', '.join(r.get('silenced', [])) or '-'} | {r.get('music_rms_db')} | {r.get('world_rms_db')} | **{r.get('other_rms_db')}** |")
    lines.append("")
    lines.append(f"flags: {res['flags']}; MusicWorld fader {world_db} dB; stem lag {lag} samples. Sound judged by meters and spectrograms only.")
    # the N19 verdict: no music on the Music buses that is not the OST director's (a player outside MusicOst, or the residual above -60 dB RMS)
    foreign = sorted({k for r in rows for k in r["music_players"] if "MusicOst/" not in k})
    worst = max([r.get("other_rms_db") or -120.0 for r in rows] or [-120.0])
    ok = not foreign and worst <= -60.0
    res["verdict"] = {"green": ok, "foreign_players": foreign, "worst_other_rms_db": worst}
    (out / "table.json").write_text(json.dumps(res, indent=1), encoding="utf-8")
    lines.append(f"N19 {'GREEN' if ok else 'RED'}: players outside the OST director: {foreign or 'none'}; the loudest other music {worst} dB RMS (green <= -60)")
    (out / "table.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("\n".join(lines))
    if m is not None:
        _spec(mw, out / "music_spec.png", "Music bus")
    if other is not None:
        _write_wav(out / "other.wav", other)
        _spec(out / "other.wav", out / "other_spec.png", "Music minus MusicWorld")
    return 0


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    if "table" in args:
        return table(Path(args["table"]))
    name = args.get("name", "census")
    out = Path(args.get("out", str(ROOT / "proofs" / "r61" / "s" / "census" / name)))
    out.mkdir(parents=True, exist_ok=True)
    for old in ("out.avi", "music_stem.wav", "world_stem.wav", "census.json", "table.md", "table.json", "other.wav"):
        if (out / old).exists():
            (out / old).unlink()
    f2 = [f"--{k}={v}" for k, v in args.items() if k.startswith("f2.")]
    extra = ["--flags=ship"] if args.get("flags") == "ship" else []
    cmd = ["--resolution", "640x360", "--windowed", "--path", str(ROOT), "--write-movie", str(out / "out.avi"), "--fixed-fps", "60",
           "res://tools/r61s/bus_census.tscn", "--", f"--beats={args.get('beats', 'snow_s1')}", f"--each={args.get('each', '25')}", f"--out={out}"] + f2 + extra
    r = run_godot(cmd, timeout_s=int(args.get("timeout", "300")))
    (out / "godot.txt").write_text(r.stdout or "", encoding="utf-8", errors="replace")
    errs = [ln for ln in (r.stdout or "").splitlines() if "SCRIPT ERROR" in ln or "Parse Error" in ln]
    if (out / "out.avi").exists():
        (out / "out.avi").unlink()  # the disk: the numbers and the stems are the proof
    print(f"rendered {out} (godot exit {r.returncode}, timed out {r.timed_out}); SCRIPT ERRORs: {len(errs)}")
    for e in errs[:5]:
        print("  ", e[:200])
    if not (out / "census.json").exists():
        print("FAIL: no census.json")
        return 1
    table(out)
    if args.get("keep", "0") != "1":
        for big in ("music_stem.wav", "world_stem.wav", "other.wav"):
            if (out / big).exists():
                (out / big).unlink()
    return 0 if not errs else 2


if __name__ == "__main__":
    raise SystemExit(main())
