"""Run 41 B: the Wasteland's 1x stills, one standard set (6 per sub-area, the rooms' own spots) through the probe, with contact sheets and the pairs beside Run 31's frames.
  CALAMITY_RUN_DIR=r41 CALAMITY_GODOT_SLOT='Local\CalamityGodotR41B' python tools/r41b/wl_stills.py <out_dir>
Writes <out_dir>/at_<x>_<y>.png (640x360, 1x), sheet_w1..w4.png (3 rows x 2) and before_after_1x.png (Run 31's gg6_final frames from the main worktree, left; now, right)."""
import subprocess
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
R31 = Path("C:/Users/gaige/calamity-demo-3/proofs/r31/w/gg6_final")
SETS = {
    "w1": ["300:320", "1000:268", "1380:320", "1760:440", "2060:260", "3000:320"],
    "w2": ["3800:320", "4150:250", "4600:440", "5500:320", "6300:320", "6850:320"],
    "w3": ["7140:430", "7450:320", "8100:170", "8500:170", "9700:430", "10040:299", "10760:320", "11250:145", "11700:165", "12100:320"],
    "w4": ["12700:320", "13000:440", "13500:440", "14100:440", "14450:440", "14900:250"],
}


def main() -> int:
    out = Path(sys.argv[1]).resolve()
    out.mkdir(parents=True, exist_ok=True)
    spots = [s for v in SETS.values() for s in v]
    cmd = [sys.executable, str(ROOT / "tools/godot_slot.py"), "--timeout", "420", "--", "--path", ".", "--resolution", "640x360", "--windowed", "--audio-driver", "Dummy",
           "res://tools/r41b/wl_probe.tscn", "--", "--out=" + out.as_posix(), "--scene=res://rooms/wasteland/place41.tscn", "--at=" + ",".join(spots)]
    r = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True)
    print("probe", "ok" if r.returncode == 0 else "FAIL " + r.stdout[-400:])
    for name, lst in SETS.items():
        ims = []
        for s in lst[:6]:
            x, y = s.split(":")
            p = out / f"at_{x}_{y}.png"
            if p.exists():
                ims.append(Image.open(p).convert("RGB"))
        if ims:
            sh = Image.new("RGB", (644 * 2, 364 * ((len(ims) + 1) // 2)), (255, 0, 255))
            for i, im in enumerate(ims):
                sh.paste(im, ((i % 2) * 644, (i // 2) * 364))
            sh.save(out / f"sheet_{name}.png")
    pairs = [("01_t00200.png", "at_300_320.png"), ("02_t00980.png", "at_4150_250.png"), ("03_t01100.png", "at_1760_440.png"), ("04_t01220.png", "at_7140_430.png"),
             ("05_t01460.png", "at_13000_440.png"), ("06_t01780.png", "at_14450_440.png")]
    rows = []
    for a, b in pairs:
        if (R31 / a).exists() and (out / b).exists():
            rows.append((Image.open(R31 / a).convert("RGB"), Image.open(out / b).convert("RGB")))
    if rows:
        sh = Image.new("RGB", (644 * 2, 364 * len(rows)), (255, 0, 255))
        for i, (l, rr) in enumerate(rows):
            sh.paste(l, (0, i * 364))
            sh.paste(rr, (644, i * 364))
        sh.save(out / "before_after_1x.png")
    return 0


if __name__ == "__main__":
    sys.exit(main())
