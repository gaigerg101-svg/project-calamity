"""Run 63 R (step 4): the v1.0 zip from a built exe: ProjectCalamity/ProjectCalamity.exe + ProjectCalamity/HOW_TO_PLAY.txt, written to
<main>/release/ProjectCalamity_Windows_v1.0.zip, unzipped into a NEW folder outside the repo and printed with sizes and sha256.
  python tools/r63r/final_zip.py <exe> [<how_to_play.txt>]
"""
from __future__ import annotations

import hashlib
import sys
import time
import zipfile
from pathlib import Path

MAIN = Path(r"C:/Users/gaige/calamity-demo-3")
ZIP = MAIN / "release" / "ProjectCalamity_Windows_v1.0.zip"
TEST = Path(r"C:/Users/gaige/calamity-release-test")


def sha(p: Path) -> str:
    h = hashlib.sha256()
    with p.open("rb") as f:
        for b in iter(lambda: f.read(1 << 20), b""):
            h.update(b)
    return h.hexdigest()


def main() -> int:
    exe = Path(sys.argv[1])
    how = Path(sys.argv[2]) if len(sys.argv) > 2 else Path(__file__).resolve().parents[2] / "release" / "HOW_TO_PLAY.txt"
    ZIP.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(ZIP, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as z:
        z.write(exe, "ProjectCalamity/ProjectCalamity.exe")
        z.write(how, "ProjectCalamity/HOW_TO_PLAY.txt")
    dst = TEST / ("v1_" + time.strftime("%H%M"))
    dst.mkdir(parents=True, exist_ok=False)
    with zipfile.ZipFile(ZIP) as z:
        z.extractall(dst)
    ux = dst / "ProjectCalamity" / "ProjectCalamity.exe"
    print(f"ZIP {ZIP} bytes={ZIP.stat().st_size} sha256={sha(ZIP)}")
    print(f"EXE {exe} bytes={exe.stat().st_size} sha256={sha(exe)}")
    print(f"UNZIPPED {ux} bytes={ux.stat().st_size} sha256={sha(ux)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
