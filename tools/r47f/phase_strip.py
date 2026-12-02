"""Run 47 lane F: a 12 fps strip of one phase of the fight as the PLAYER sees it, rows ON or OFF, for the lead's look beside Run 37.

  python tools/r47f/phase_strip.py <hall|cloister|fall> <on|off> [--seconds=10] [--skip=2] [--dmg=1] [--out=proofs/r47/f/strips]

One walkthrough (windowed, `--still_ticks=5`: a still every 5 ticks = 12 fps; the walk converts its captures to sRGB, Run 46 LEARNED 5) from `--start=desire_N` with
the phase's row on/off, the real-damage walk bot, CALAMITY_R47_AUDIT=1 so the per-tick log says where Desire is on screen; then the stills of seconds
[skip, skip + seconds) are cropped around Desire (256 x 160 px, 1x, no scaling) and tiled 6 across with their tick, 60 frames (5 s) to a sheet:
  <out>/<phase>_<arm>_a_12fps_1x.png, _b_ (the second 5 s)  +  <out>/<phase>_<arm>_zoom_NN.png (every 12th frame x2 nearest, 6 per sheet).
The capture is capped at 5 minutes of wall time (Run 19). Writes nothing outside --out and the walk's own proofs folder.
"""
from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
START = {"hall": "desire_1", "cloister": "desire_2", "fall": "desire_3"}
STAGE = {"hall": "chamber", "cloister": "ledge", "fall": "fall"}


def main() -> int:
    pos = [a for a in sys.argv[1:] if not a.startswith("--")]
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    if len(pos) < 2 or pos[0] not in START or pos[1] not in ("on", "off"):
        print(__doc__)
        return 64
    phase, arm = pos[0], pos[1]
    secs = int(args.get("seconds", "10"))
    skip = int(args.get("skip", "2"))
    out = ROOT / args.get("out", "proofs/r47/f/strips")
    out.mkdir(parents=True, exist_ok=True)
    os.environ.setdefault("CALAMITY_RUN_DIR", "r47")
    os.environ.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR47F")
    os.environ["CALAMITY_R47_AUDIT"] = "1"
    build = f"strip_{phase}_{arm}"
    for old in (ROOT / "proofs" / "r47").glob(f"walk_{build}_*"):
        shutil.rmtree(old, ignore_errors=True)
    row = f"--f2.r47f_fluid_{phase}=on"
    cmd = [sys.executable, str(ROOT / "tools/bots/walkthrough.py"), f"--build={build}", f"--start={START[phase]}", "--class=sword", f"--dmg={args.get('dmg', '1')}",
           f"--max={skip + secs + 2}", "--still_ticks=5", "--timeout=300", "--r47census"] + ([row] if arm == "on" else [])
    subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=400)
    walks = sorted((ROOT / "proofs" / "r47").glob(f"walk_{build}_*"), key=lambda q: q.stat().st_mtime)
    if not walks:
        print("no walk folder")
        return 1
    stills = sorted((walks[-1] / START[phase] / "stills").glob("*.png"))
    if not stills:
        print("no stills in", walks[-1])
        return 1
    sys.path.insert(0, str(ROOT / "tools"))
    from godot_slot import USER_DIRS_ROOT  # noqa: E402
    log = USER_DIRS_ROOT / "".join(c if c.isalnum() or c in "-_." else "_" for c in ROOT.name) / "Godot" / "app_userdata" / "Project Calamity (Demo 3)" / "tests" / "r47_audit.jsonl"
    rows: dict[int, dict] = {}
    if log.exists():
        for ln in log.read_text(encoding="utf-8").splitlines():
            if ln.startswith("{"):
                d = json.loads(ln)
                rows[int(d["t"])] = d
    t_first = min(rows) if rows else 0
    picks: list[tuple[int, Path]] = []
    for p in stills:
        t = int(p.name.split("_")[0])
        if skip * 60 <= t < (skip + secs) * 60:
            picks.append((t, p))
    CW, CH = 256, 160
    frames: list[tuple[int, Image.Image]] = []
    for t, p in picks:
        im = Image.open(p).convert("RGB")
        r = rows.get(t + t_first - 1) or rows.get(t + t_first) or {}
        # Desire's screen position: drawn body minus the camera's centre, plus the screen's centre; its feet are at the body origin, its body is above it
        sx = int(r.get("bx", 320.0) - r.get("cx", 320.0) + 320.0) if r else 320
        sy = int(r.get("by", 250.0) - r.get("cy", 184.0) + 184.0) if r else 250
        x0 = max(0, min(640 - CW, sx - CW // 2))
        y0 = max(0, min(360 - CH, sy - 110))
        frames.append((t, im.crop((x0, y0, x0 + CW, y0 + CH))))
    if not frames:
        print("no frames in the window", len(stills), "stills")
        return 1
    cols, per = 6, 60
    for si, s in enumerate(range(0, len(frames), per)):
        chunk = frames[s:s + per]
        rws = (len(chunk) + cols - 1) // cols
        sheet = Image.new("RGB", (cols * (CW + 2), rws * (CH + 12) + 12), (12, 12, 16))
        d = ImageDraw.Draw(sheet)
        for i, (t, im) in enumerate(chunk):
            cx, cy = (i % cols) * (CW + 2), (i // cols) * (CH + 12)
            sheet.paste(im, (cx, cy + 10))
            d.text((cx + 2, cy), f"t{t}", fill=(200, 200, 210))
        d.text((2, sheet.height - 11), f"{phase} rows {arm.upper()}  12 fps 1x  window {skip + si * 5}-{skip + si * 5 + len(chunk) // 12} s", fill=(150, 150, 160))
        sheet.save(out / f"{phase}_{arm}_{'ab'[min(si, 1)]}_12fps_1x.png")
    big = frames[::12]
    for si, s in enumerate(range(0, len(big), 6)):
        chunk = big[s:s + 6]
        sheet = Image.new("RGB", (3 * (CW * 2 + 2), 2 * (CH * 2 + 12) + 12), (12, 12, 16))
        d = ImageDraw.Draw(sheet)
        for i, (t, im) in enumerate(chunk):
            cx, cy = (i % 3) * (CW * 2 + 2), (i // 3) * (CH * 2 + 12)
            sheet.paste(im.resize((CW * 2, CH * 2), Image.NEAREST), (cx, cy + 10))
            d.text((cx + 2, cy), f"t{t}", fill=(200, 200, 210))
        sheet.save(out / f"{phase}_{arm}_zoom_{si:02d}.png")
    print(f"{phase} {arm}: {len(frames)} frames at 12 fps -> {out.relative_to(ROOT).as_posix()}/{phase}_{arm}_*")
    return 0


if __name__ == "__main__":
    sys.exit(main())
