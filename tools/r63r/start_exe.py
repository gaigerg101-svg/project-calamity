"""Lane R: start an exported exe once on its own user folder (fresh, or a COPY of GG's backup) and read its log.
python start_exe.py <exe> <tag> <fresh|gg> <outdir> [--still]
"""
import os, re, shutil, sys
from pathlib import Path
sys.path.insert(0, r"C:/Users/gaige/calamity-demo-3/tools")
os.environ.setdefault("CALAMITY_GODOT_SLOT", "Local\\CalamityGodotR63ZR")
from godot_slot import USER_DIRS_ROOT, run_godot  # noqa: E402

GG_COPY = Path(r"C:/Users/gaige/calamity-saves-backup/r63_start")
PROJ = "Project Calamity (Demo 3)"


def home_for(tag: str, profile: str) -> Path:
    home = USER_DIRS_ROOT / tag
    if (home / "Godot").exists():
        shutil.rmtree(home / "Godot")
    home.mkdir(parents=True, exist_ok=True)
    if profile == "gg":
        shutil.copytree(GG_COPY, home / "Godot" / "app_userdata" / PROJ)
    return home


def main() -> int:
    exe, tag, profile, out = sys.argv[1], sys.argv[2], sys.argv[3], Path(sys.argv[4])
    still = "--still" in sys.argv
    out.mkdir(parents=True, exist_ok=True)
    os.environ["CALAMITY_USER_TAG"] = tag
    home = home_for(tag, profile)
    r = run_godot(["--headless", "--verbose", "--audio-driver", "Dummy", "--quit-after", "600"], exe=exe, timeout_s=240,
                  cwd=str(Path(exe).parent))
    log = r.stdout
    (out / f"log_{profile}.txt").write_text(log, encoding="utf-8", errors="replace")
    errs = [ln for ln in log.splitlines() if "SCRIPT ERROR" in ln]
    loads = re.findall(r"res://rooms/[^\s']+\.t?scn", log)
    first = loads[0] if loads else "?"
    title = any("rooms/showcase/title" in s for s in loads[:3])
    lab = any("movement_lab" in s for s in loads)
    print(f"START {profile} rc={r.returncode} timed_out={getattr(r, 'timed_out', '?')} first_scene={first} title={title} lab={lab} "
          f"script_errors={len(errs)} log_lines={len(log.splitlines())}")
    for ln in errs[:10]:
        print("  ERR", ln)
    for ln in [x for x in log.splitlines() if "ERROR" in x][:10]:
        print("  E", ln[:200])
    if still:
        frames = out / "frames"
        if frames.exists():
            shutil.rmtree(frames)
        frames.mkdir()
        home_for(tag, profile)
        run_godot(["--audio-driver", "Dummy", "--write-movie", str(frames / "f.png"), "--fixed-fps", "60", "--quit-after", "300",
                   "--resolution", "640x360", "--windowed"], exe=exe, timeout_s=240, cwd=str(Path(exe).parent))
        pngs = sorted(frames.glob("f*.png"))
        if pngs:
            shutil.copy(pngs[-1], out / f"title_{profile}.png")
            print(f"STILL {out / f'title_{profile}.png'} frames={len(pngs)}")
        shutil.rmtree(frames, ignore_errors=True)
    shutil.rmtree(home / "Godot", ignore_errors=True)
    return 0 if (title and not errs) else 1


if __name__ == "__main__":
    raise SystemExit(main())
