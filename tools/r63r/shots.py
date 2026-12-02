"""Run 63 R (L2): the release screenshots, IN GAME: each a JUMP TO beat played by its route tape (as tools/record.ps1 does: Movie Maker,
--fixed-fps 60, silent, its own user folder through godot_slot), one frame kept at a chosen second, scaled x2 with Nearest (1280 x 720).
  python tools/r63r/shots.py <out_dir> [beat:second[:class] ...]
Default set: the five places of the route. Prints one line per shot; frames are deleted after.
"""
from __future__ import annotations

import os
import re
import shutil
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
os.environ.setdefault("CALAMITY_RUN_DIR", "r63")
os.environ.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r63r-shots")
os.environ.setdefault("CALAMITY_GODOT_SLOT", "Local\\CalamityGodotR63ZR")
from godot_slot import run_godot  # noqa: E402

DEFAULT = ["forest_bloom:4", "deep_mid:4", "snow_s3:4", "wasteland_r57:9", "cairnspire_r59_hall:12"]


def shot(beat: str, sec: float, cls: str, out: Path, n: int) -> str:
    frames = Path(os.environ.get("TEMP", "C:/Windows/Temp")) / f"r63r_shot_{beat}"
    shutil.rmtree(frames, ignore_errors=True)
    frames.mkdir(parents=True)
    take = int(sec) + 2
    user = [f"--jump={beat}", f"--take={take}"]
    if (ROOT / "data" / "test" / "routes" / f"{beat}.json").exists():
        user.append(f"--route={beat}")
    if cls:
        user.append(f"--class={cls}")
    r = run_godot(["--path", str(ROOT), "--write-movie", str(frames / "f.png"), "--fixed-fps", "60", "--resolution", "640x360", "--windowed",
                   "--audio-driver", "Dummy", "--quit-after", str((take + 40) * 60), "res://rooms/showcase/title.tscn", "--"] + user,
                  timeout_s=300)
    m = re.search(r"RECORD_START (\d+)", r.stdout)
    errs = r.stdout.count("SCRIPT ERROR")
    if not m:
        shutil.rmtree(frames, ignore_errors=True)
        return f"SHOT {beat} FAIL no RECORD_START script_errors={errs}"
    idx = int(m.group(1)) + int(sec * 60)
    f = frames / ("f%08d.png" % idx)
    if not f.exists():
        pngs = sorted(frames.glob("f*.png"))
        f = pngs[-1] if pngs else f
    if not f.exists():
        return f"SHOT {beat} FAIL no frames"
    im = Image.open(f).convert("RGB")
    im = im.resize((im.width * 2, im.height * 2), Image.NEAREST)
    dst = out / ("%02d_%s.png" % (n, beat))
    im.save(dst)
    shutil.rmtree(frames, ignore_errors=True)
    return f"SHOT {beat} ok {dst} script_errors={errs}"


def main() -> int:
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "release" / "screenshots"
    out.mkdir(parents=True, exist_ok=True)
    specs = sys.argv[2:] or DEFAULT
    for n, s in enumerate(specs, 1):
        parts = s.split(":")
        print(shot(parts[0], float(parts[1]) if len(parts) > 1 else 4.0, parts[2] if len(parts) > 2 else "", out, n), flush=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
