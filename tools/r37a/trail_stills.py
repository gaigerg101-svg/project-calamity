"""Run 37 lane A: stills of the Trail views in the real engine (tools/boss_art/still.py inside the godot slot). CALAMITY_RUN_DIR / CALAMITY_GODOT_SLOT must be set.
  python tools/r37a/trail_stills.py proofs/r37/a/trail_game [state ...]
"""
import subprocess
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(Path(__file__).resolve().parent))
from make_trail_view import STATES  # noqa: E402


def main() -> int:
    out = Path(sys.argv[1])
    want = sys.argv[2:] or [n for n, _ in STATES]
    out.mkdir(parents=True, exist_ok=True)
    for n in want:
        cmd = [sys.executable, str(ROOT / "tools/boss_art/still.py"), "--scene", "res://tools/r37a/views/trail_%s.tscn" % n, "--frames", "40", "--out", str(out / n), "--scale", "1", "--timeout", "200"]
        r = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True)
        print(n, "ok" if r.returncode == 0 else "FAIL " + r.stdout[-400:] + r.stderr[-300:], flush=True)
        src = out / f"{n}_40.png"
        if src.exists():
            src.replace(out / f"{n}.png")
    ims = [Image.open(out / f"{n}.png") for n in want if (out / f"{n}.png").exists()]
    if ims:
        sheet = Image.new("RGB", (644 * min(3, len(ims)), 364 * ((len(ims) + 2) // 3)), (255, 0, 255))
        for i, im in enumerate(ims):
            sheet.paste(im, ((i % 3) * 644, (i // 3) * 364))
        sheet.save(out / "sheet.png")
    return 0


if __name__ == "__main__":
    sys.exit(main())
