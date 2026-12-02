"""Run 64 R: the v1.1 release, step by step (each step prints its numbers; nothing is pushed or published; GG's folder is never written).

  python tools/r64r/release.py build [--src=<worktree>]
      <src>/tools/export_exe.ps1 -Out builds\\ProjectCalamity_v1.1.exe -NoCheck (the release build, pack inside, through godot_slot), then a
      copy to <main>/builds/ProjectCalamity_v1.1.exe. <src> defaults to this script's checkout (R builds from its own worktree set to the
      final commit, so main's folder is never imported while GG may be playing it: Run 63's rc3 rule).
  python tools/r64r/release.py zip <exe>
      <main>/release/ProjectCalamity_Windows_v1.1.zip = ProjectCalamity/ProjectCalamity.exe + ProjectCalamity/HOW_TO_PLAY.txt (main's
      release/HOW_TO_PLAY.txt), unzipped into a NEW folder C:/Users/gaige/calamity-release-test/v11_<HHMM>; sizes and sha256 printed.
  python tools/r64r/release.py start <exe> <fresh|gg> <outdir> [--still]
      the exe once on its own user folder (a fresh one, or a COPY of C:/Users/gaige/calamity-saves-backup/r64_start), headless 600 ticks:
      the first scene (the title, never the lab), SCRIPT ERRORs; --still: a windowed Movie Maker run of 300 ticks, the last frame kept.
  python tools/r64r/release.py probe [--src=<worktree>]
      that checkout's code launched windowed and silent on a COPY of r64_start: the saved version, SAVE_VERSION, the migrated rows, the R64
      rows' values (tools/r64r/save_probe.tscn).
  python tools/r64r/release.py trailer <mp4>
      a copy into <main>/release/ (keeps the name), its size and sha256 (and its length when ffprobe is on PATH).
Never touches <main>/release/fallback/.
"""
from __future__ import annotations

import hashlib
import os
import re
import shutil
import subprocess
import sys
import time
import zipfile
from pathlib import Path

HERE = Path(__file__).resolve().parents[2]
MAIN = Path(r"C:/Users/gaige/calamity-demo-3")
VERSION = "v1.1"
EXE_NAME = "ProjectCalamity_v1.1.exe"
ZIP = MAIN / "release" / "ProjectCalamity_Windows_v1.1.zip"
TEST = Path(r"C:/Users/gaige/calamity-release-test")
GG_COPY = Path(r"C:/Users/gaige/calamity-saves-backup/r64_start")
PROJ = "Project Calamity (Demo 3)"
FALLBACK = MAIN / "release" / "fallback"

sys.path.insert(0, str(HERE / "tools"))
os.environ.setdefault("CALAMITY_RUN_DIR", "r64")
os.environ.setdefault("CALAMITY_GODOT_SLOT", "Local\\CalamityGodotR64KR")
os.environ.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r64r-release")


def sha(p: Path) -> str:
    h = hashlib.sha256()
    with p.open("rb") as f:
        for b in iter(lambda: f.read(1 << 20), b""):
            h.update(b)
    return h.hexdigest()


def build(src: Path) -> int:
    out_rel = "builds\\" + EXE_NAME
    t0 = time.time()
    r = subprocess.run(["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", str(src / "tools" / "export_exe.ps1"), "-Out", out_rel, "-NoCheck"],
                       capture_output=True, text=True, timeout=900, cwd=str(src))
    print(r.stdout.strip()[-1200:])
    exe = src / "builds" / EXE_NAME
    if r.returncode != 0 or not exe.exists():
        print(f"BUILD FAIL rc={r.returncode} {r.stderr.strip()[-400:]}")
        return 1
    dst = MAIN / "builds" / EXE_NAME
    if exe.resolve() != dst.resolve():
        dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(exe, dst)
    head = subprocess.run(["git", "-C", str(src), "rev-parse", "HEAD"], capture_output=True, text=True).stdout.strip()
    print(f"BUILD {dst} bytes={dst.stat().st_size} sha256={sha(dst)} from {src} at {head} in {time.time() - t0:.0f}s")
    return 0


def make_zip(exe: Path, how: Path = MAIN / "release" / "HOW_TO_PLAY.txt") -> int:
    ZIP.parent.mkdir(parents=True, exist_ok=True)
    tmp = ZIP.with_suffix(".zip.part")
    with zipfile.ZipFile(tmp, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as z:
        z.write(exe, "ProjectCalamity/ProjectCalamity.exe")
        z.write(how, "ProjectCalamity/HOW_TO_PLAY.txt")
    tmp.replace(ZIP)
    dst = TEST / ("v11_" + time.strftime("%H%M%S"))
    dst.mkdir(parents=True, exist_ok=False)
    with zipfile.ZipFile(ZIP) as z:
        names = z.namelist()
        z.extractall(dst)
    ux = dst / "ProjectCalamity" / "ProjectCalamity.exe"
    print(f"ZIP {ZIP} bytes={ZIP.stat().st_size} sha256={sha(ZIP)} entries={names}")
    print(f"EXE {exe} bytes={exe.stat().st_size} sha256={sha(exe)}")
    print(f"UNZIPPED {ux} bytes={ux.stat().st_size} sha256={sha(ux)} same_as_exe={sha(ux) == sha(exe)}")
    return 0


def _home(tag: str, profile: str) -> Path:
    from godot_slot import USER_DIRS_ROOT  # noqa: E402
    home = USER_DIRS_ROOT / tag
    if (home / "Godot").exists():
        shutil.rmtree(home / "Godot")
    home.mkdir(parents=True, exist_ok=True)
    if profile == "gg":
        shutil.copytree(GG_COPY, home / "Godot" / "app_userdata" / PROJ)  # a COPY of the step-0 backup; his real folder is never read or written
    return home


def start(exe: Path, profile: str, out: Path, still: bool) -> int:
    from godot_slot import run_godot  # noqa: E402
    out.mkdir(parents=True, exist_ok=True)
    tag = f"calamity-demo-3-r64r-start-{profile}"
    os.environ["CALAMITY_USER_TAG"] = tag
    home = _home(tag, profile)
    r = run_godot(["--headless", "--verbose", "--audio-driver", "Dummy", "--quit-after", "600"], exe=str(exe), timeout_s=240, cwd=str(exe.parent))
    log = r.stdout
    (out / f"log_{profile}.txt").write_text(log, encoding="utf-8", errors="replace")
    errs = [ln for ln in log.splitlines() if "SCRIPT ERROR" in ln]
    loads = re.findall(r"res://rooms/[^\s']+\.t?scn", log)
    first = loads[0] if loads else "?"
    title = any("rooms/showcase/title" in s for s in loads[:3])
    lab = any("movement_lab" in s for s in loads)
    print(f"START {exe.name} {profile} rc={r.returncode} timed_out={getattr(r, 'timed_out', '?')} first_scene={first} title={title} lab={lab} "
          f"script_errors={len(errs)} log_lines={len(log.splitlines())}")
    for ln in errs[:10]:
        print("  ERR", ln)
    if still:
        frames = out / "frames"
        shutil.rmtree(frames, ignore_errors=True)
        frames.mkdir()
        _home(tag, profile)
        run_godot(["--audio-driver", "Dummy", "--write-movie", str(frames / "f.png"), "--fixed-fps", "60", "--quit-after", "300",
                   "--resolution", "640x360", "--windowed"], exe=str(exe), timeout_s=240, cwd=str(exe.parent))
        pngs = sorted(frames.glob("f*.png"))
        if pngs:
            shutil.copy(pngs[-1], out / f"title_{profile}.png")
            print(f"STILL {out / f'title_{profile}.png'} frames={len(pngs)}")
        shutil.rmtree(frames, ignore_errors=True)
    shutil.rmtree(home / "Godot", ignore_errors=True)
    return 0 if (title and not lab and not errs) else 1


def probe(src: Path) -> int:
    """The code at <src> launched (windowed, silent) on a COPY of his folder: the saved version, the migration, the R64 rows."""
    from godot_slot import run_godot  # noqa: E402
    tag = "calamity-demo-3-r64r-saveprobe"
    os.environ["CALAMITY_USER_TAG"] = tag
    home = _home(tag, "gg")
    r = run_godot(["--path", str(src), "--audio-driver", "Dummy", "--windowed", "--resolution", "640x360", "res://tools/r64r/save_probe.tscn"], timeout_s=180)
    for ln in r.stdout.splitlines():
        if ln.startswith("R64R_SAVE") or "SCRIPT ERROR" in ln:
            print(ln)
    shutil.rmtree(home / "Godot", ignore_errors=True)
    return 0 if "R64R_SAVE loaded_version" in r.stdout and "SCRIPT ERROR" not in r.stdout else 1


def trailer(mp4: Path) -> int:
    dst = MAIN / "release" / mp4.name
    shutil.copy2(mp4, dst)
    secs = "?"
    if shutil.which("ffprobe"):
        p = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "default=nw=1:nk=1", str(dst)], capture_output=True, text=True)
        secs = p.stdout.strip() or "?"
    print(f"TRAILER {dst} bytes={dst.stat().st_size} ({dst.stat().st_size / 1e6:.1f} MB) seconds={secs} sha256={sha(dst)}")
    return 0


def main() -> int:
    a = sys.argv[1:]
    if not a:
        print(__doc__)
        return 2
    cmd = a[0]
    opts = dict(x[2:].split("=", 1) for x in a if x.startswith("--") and "=" in x)
    pos = [x for x in a[1:] if not x.startswith("--")]
    for p in pos:
        if Path(p).resolve().is_relative_to(FALLBACK.resolve()):
            print("REFUSED: release/fallback/ is never touched")
            return 3
    if cmd == "build":
        return build(Path(opts.get("src", str(HERE))))
    if cmd == "zip":
        return make_zip(Path(pos[0]), Path(opts["how"]) if "how" in opts else MAIN / "release" / "HOW_TO_PLAY.txt")  # --how=: a HOW_TO_PLAY not yet on main
    if cmd == "start":
        return start(Path(pos[0]), pos[1], Path(pos[2]), "--still" in a)
    if cmd == "trailer":
        return trailer(Path(pos[0]))
    if cmd == "probe":
        return probe(Path(opts.get("src", str(HERE))))
    print(__doc__)
    return 2


if __name__ == "__main__":
    raise SystemExit(main())
