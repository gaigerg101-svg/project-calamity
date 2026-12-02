#!/usr/bin/env python3
"""Run 61 lane S (N6): the title's tune, heard how long after the title is drawn (tools/r61s/title_probe.gd under Movie Maker, the FS slot).

  python tools/r61s/title_probe.py --profile=fresh|gg [--secs=8] [--name=<dir>] [--timeout=200]
fresh = an empty user folder (a new CALAMITY_USER_TAG each run); gg = a COPY of GG's settings.cfg + f2_tunables.cfg from
C:/Users/gaige/calamity-saves-backup/r61_start/ (read only) placed in this run's own user folder. GG's live folder is never read or written.
Prints: the frame the title was drawn, the first 50 ms window after it where the Music bus and the Master mix pass -40 dBFS RMS, the gap in
seconds (green <= 2.0), the sliders and flags the game applied. Sound judged by meters only.
"""
from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
os.environ.setdefault("CALAMITY_RUN_DIR", "r61")
os.environ.setdefault("CALAMITY_GODOT_SLOT", "Local\\CalamityGodotR61FS")
from godot_slot import run_godot, USER_DIRS_ROOT  # noqa: E402

GG_COPY = Path("C:/Users/gaige/calamity-saves-backup/r61_start")
PROJECT_DIR = "Project Calamity (Demo 3)"
SR = 48000


def _read(wav: Path):
    import numpy as np
    r = subprocess.run(["ffmpeg", "-v", "error", "-i", str(wav), "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True)
    return np.frombuffer(r.stdout, dtype=np.float32).astype(np.float64)


def first_audible(x, start_s: float, thr_db: float = -40.0) -> float | None:
    import numpy as np
    w = int(SR * 0.05)
    i0 = max(0, int(start_s * SR))
    for i in range(i0, len(x) - w, w // 2):
        rms = float(np.sqrt(np.mean(x[i:i + w] ** 2)))
        if rms > 0 and 20 * np.log10(rms) > thr_db:
            return i / SR
    return None


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    prof = args.get("profile", "fresh")
    tag = f"calamity-demo-3-r61s-title-{prof}-{int(time.time())}"
    os.environ["CALAMITY_USER_TAG"] = tag
    udir = USER_DIRS_ROOT / tag / "Godot" / "app_userdata" / PROJECT_DIR
    udir.mkdir(parents=True, exist_ok=True)
    if prof == "gg":
        for f in ("settings.cfg", "f2_tunables.cfg"):
            shutil.copy2(GG_COPY / f, udir / f)  # a copy of the copy, in this run's own folder
    out = Path(args.get("out", str(ROOT / "proofs" / "r61" / "s" / "title" / args.get("name", prof))))
    out.mkdir(parents=True, exist_ok=True)
    secs = float(args.get("secs", "8"))
    cmd = ["--resolution", "640x360", "--windowed", "--path", str(ROOT), "--write-movie", str(out / "out.avi"), "--fixed-fps", "60",
           "res://tools/r61s/title_probe.tscn", "--", f"--secs={secs}", f"--out={out}"]
    r = run_godot(cmd, timeout_s=int(args.get("timeout", "200")))
    (out / "godot.txt").write_text(r.stdout or "", encoding="utf-8", errors="replace")
    if (out / "out.avi").exists():
        (out / "out.avi").unlink()
    meta = json.loads((out / "title.json").read_text(encoding="utf-8"))
    title_s = (int(meta["title_f"]) - int(meta["rec_f"])) / 60.0 if int(meta["title_f"]) >= 0 else None
    res = {"profile": prof, "title_drawn_s": title_s, "flags": {"mute_all": meta["mute_all"], "music_off": meta["music_off"], "r60_music": meta["r60_music"]},
           "sliders": {"master": meta["master_slider"], "music": meta["music_slider"], "sfx": meta["sfx_slider"]}}
    # the faders and mutes the game set (a stem is recorded before its bus fader): read 1 s after the title
    after = [m for m in meta.get("meters", []) if title_s is not None and (int(m["f"]) - int(meta["rec_f"])) / 60.0 >= title_s + 1.0]
    m0 = after[0] if after else {}
    master_db = float((m0.get("Master") or {}).get("db", 0.0))
    music_db = float((m0.get("Music") or {}).get("db", 0.0))
    res["buses_1s_after"] = {k: m0.get(k) for k in ("Master", "Music", "MusicWorld")}
    muted = bool((m0.get("Master") or {}).get("mute", False)) or bool((m0.get("Music") or {}).get("mute", False))
    for stem in ("music", "master"):
        p = out / f"{stem}.wav"
        if p.exists() and title_s is not None:
            x = _read(p) * (10 ** ((master_db + (music_db if stem == "music" else 0.0)) / 20.0))  # as heard: after the faders
            if muted:
                x = x * 0.0
            t = first_audible(x, title_s)
            res[f"{stem}_audible_s"] = round(t, 3) if t is not None else None
            res[f"{stem}_after_title_s"] = round(t - title_s, 3) if t is not None else None
            import numpy as np
            seg = x[int(title_s * SR): int((title_s + 6) * SR)]
            res[f"{stem}_rms_6s_db"] = round(float(20 * np.log10(max(np.sqrt(np.mean(seg ** 2)), 1e-9))), 1) if len(seg) else None
            p.unlink()
    gap = res.get("master_after_title_s")
    res["green"] = gap is not None and gap <= 2.0
    (out / "title_result.json").write_text(json.dumps(res, indent=1), encoding="utf-8")
    print(json.dumps(res))
    print(f"N6 {'GREEN' if res['green'] else 'RED'} ({prof}): the title drawn at {title_s} s, its tune heard {gap} s after (Master > -40 dBFS RMS)")
    shutil.rmtree(USER_DIRS_ROOT / tag, ignore_errors=True)
    return 0 if res["green"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
