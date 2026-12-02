"""Run 35 lane U (trailer): a contact sheet of a take: one frame per second, 5 per row, 320x180 each.  python tools/r35/u_sheet.py captures/<take>.mp4 [out.png]"""
import subprocess
import sys
from pathlib import Path

src = Path(sys.argv[1])
out = Path(sys.argv[2]) if len(sys.argv) > 2 else src.with_suffix(".sheet.png")
subprocess.run(["ffmpeg", "-y", "-hide_banner", "-loglevel", "error", "-i", str(src), "-vf", "fps=1,scale=320:180:flags=neighbor,tile=5x4", "-frames:v", "1", str(out)], check=True)
print(out)
