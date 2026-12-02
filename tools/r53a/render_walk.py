#!/usr/bin/env python3
"""Run 53 lane A: render a beat walk's SOUND to a WAV with Godot's Movie Maker, the game muted everywhere else (tools/r53a/render_walk.gd
unmutes the buses in its own process only). One windowed Godot through tools/godot_slot.py (<= 5 min wall: the capture rule).

  python tools/r53a/render_walk.py --start=snow_s1 --secs=60 --row=on|off [--life=on|off] [--out=<abs dir>] [--timeout=300] [--dmg=10]

Writes <out>/out.wav (16-bit, the mix), <out>/voices.json (the game's own voice log) and <out>/loudness.json; the AVI's video is deleted.
Default out: proofs/r53/a/render_<start>_<row>/. Exit 0 = the WAV is written.
"""
from __future__ import annotations

import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from godot_slot import run_godot  # noqa: E402


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    start = args.get("start", "snow_s1")
    secs = float(args.get("secs", "60"))
    row = args.get("row", "on")
    life = args.get("life", "off")
    out = Path(args.get("out", str(ROOT / "proofs" / "r53" / "a" / f"render_{start}_{row}")))
    out.mkdir(parents=True, exist_ok=True)
    for old in ("out.avi", "out.wav", "voices.json"):
        if (out / old).exists():
            (out / old).unlink()
    os.environ.setdefault("CALAMITY_RUN_DIR", "r53")
    os.environ.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r53a")
    os.environ.setdefault("CALAMITY_GODOT_SLOT", "Local\\CalamityGodotR53A")
    cmd = ["--path", str(ROOT), "--resolution", "640x360", "--windowed", "--write-movie", str(out / "out.avi"), "--fixed-fps", "60",
           "res://tools/r53a/render_walk.tscn", "--", f"--start={start}", f"--max={secs + 10}", f"--dmg={args.get('dmg', '10')}", "--nocap",
           f"--secs={secs}", f"--out={out}", f"--f2.r53_audio={row}", f"--f2.r53_world_anim={life}"]
    r = run_godot(cmd, timeout_s=int(args.get("timeout", "300")))
    log = out / "godot.txt"
    log.write_text(r.stdout or "", encoding="utf-8", errors="replace")
    errs = [ln for ln in (r.stdout or "").splitlines() if "SCRIPT ERROR" in ln or "Parse Error" in ln]
    avi = out / "out.avi"
    if not avi.exists():
        print(f"FAIL: no movie written (exit {r.returncode}, timed out {r.timed_out}); see {log}")
        return 1
    wav = out / "out.wav"
    x = subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(avi), "-vn", "-acodec", "pcm_s16le", str(wav)], capture_output=True, text=True)
    if x.returncode != 0:
        print("FAIL: ffmpeg", x.stderr[:300])
        return 1
    avi.unlink()
    print(f"rendered {wav} (godot exit {r.returncode}); SCRIPT ERRORs: {len(errs)}")
    for e in errs[:5]:
        print("  ", e[:200])
    subprocess.run([sys.executable, str(ROOT / "tools" / "r53a" / "loudness.py"), str(wav), f"--voices={out / 'voices.json'}",
                    f"--json={out / 'loudness.json'}"], cwd=ROOT)
    return 0 if not errs else 2


if __name__ == "__main__":
    raise SystemExit(main())
