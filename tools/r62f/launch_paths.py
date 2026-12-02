"""Run 62 F (D4): which scene does each way of starting the game open, on a FRESH profile and on a COPY of GG's folder?

GG, 1 Dec ~16:00: "remember when you open game up it hsould bring you to mian menu not lab".

Every launch runs through tools/godot_slot.py (one slot, a hard timeout, user:// moved to calamity-userdirs/<tag>: never his folder).
His folder is never read: the "gg" profile is a fresh COPY of calamity-saves-backup/r62_start (itself a copy) put in our own user folder.

Launch paths (what each one really starts):
  pm_run   the Project Manager's Run button and the editor's Play (F5): `Godot --path <project>` with NO scene, so Godot opens
           project.godot's run/main_scene. (The Project Manager has been open on his PC since 30 Nov 08:05: the Downloads Godot exe, no args.)
  init     init.ps1 -NoCheck, run for real with GODOT_BIN = a stub that writes down its arguments; the arguments its Start-Process line
           gave are then launched with the real Godot (init.ps1 reads <APPDATA>/Godot/app_userdata/<project>/f2_tunables.cfg itself).
  exe      an exported exe with no arguments (--exe; default builds/ProjectCalamity_showcase.exe).
  f5 / cwd the editor's Play (--path + a debugger address) / Godot.exe started inside the project folder with no arguments.
  init_lab init.ps1 -NoCheck -Lab: the one launch that SHOULD open the lab.
  f6       the editor's "Run current scene" with a route room open (the Forest): it plays that room (no title; 0 script errors).
Profiles: fresh (an empty user folder), gg (a copy of the copy of his folder).

The scene is read from Godot's own --verbose log: the first `Completed load for: 'res://rooms/...tscn'` is the scene the launch opened.
--stills also films each launch (Movie Maker PNGs, ~2 s, silent) and keeps the last frame: <out>/<path>_<profile>.png (1x, 640x360).

  python tools/r62f/launch_paths.py --project C:/Users/gaige/calamity-demo-3-r60f [--paths pm_run,init,exe] [--profiles fresh,gg]
         [--exe builds/ProjectCalamity_showcase.exe] [--stills --out proofs/r62/f/d4]
Prints one line per (path, profile): LAUNCH <path> <profile> -> <scene> [TITLE|LAB|OTHER] and exits 1 if any launch is not the title.
"""
from __future__ import annotations

import argparse
import os
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
sys.path.insert(0, str(ROOT / "tools"))
from godot_slot import USER_DIRS_ROOT, run_godot  # noqa: E402

GG_COPY = Path(r"C:/Users/gaige/calamity-saves-backup/r62_start")
PROJECT_DIR_NAME = "Project Calamity (Demo 3)"
TITLE = "res://rooms/showcase/title.tscn"
LAB = "res://rooms/test/movement_lab.tscn"
SCRATCH = Path(os.environ.get("TEMP", "C:/Windows/Temp")) / "r62f_launch"
LOAD_RE = re.compile(r"(?:Loading resource: |Completed load for: ')(res://rooms/\S+?\.tscn)")  # the first one wins; an exe names the exported .scn in the first form


def profile_home(profile: str) -> tuple[str, Path]:
    """(the CALAMITY_USER_TAG, the APPDATA folder it maps to), made fresh: a wiped folder, or a fresh copy of the copy of his."""
    tag = f"calamity-demo-3-r62f-{profile}"
    home = USER_DIRS_ROOT / tag
    proj = home / "Godot" / "app_userdata" / PROJECT_DIR_NAME
    if (home / "Godot").exists():
        shutil.rmtree(home / "Godot")
    home.mkdir(parents=True, exist_ok=True)
    if profile == "gg":
        shutil.copytree(GG_COPY, proj)
    return tag, home


def init_args(project: Path, home: Path, extra: list[str] | None = None) -> list[str]:
    """Runs init.ps1 -NoCheck for real with a stub Godot; returns the arguments of its Start-Process line (the game launch)."""
    SCRATCH.mkdir(parents=True, exist_ok=True)
    log = SCRATCH / "stub_args.txt"
    log.write_text("", encoding="utf-8")
    stub = SCRATCH / "godot_stub.cmd"
    stub.write_text('@echo off\r\necho %*>>"%R62F_STUB_LOG%"\r\nexit /b 0\r\n', encoding="utf-8")
    env = dict(os.environ)
    env["APPDATA"] = str(home)
    env["GODOT_BIN"] = str(stub)
    env["R62F_STUB_LOG"] = str(log)
    subprocess.run(["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", str(project / "init.ps1"), "-NoCheck"] + (extra or []),
                   env=env, cwd=str(project), stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=180)
    lines: list[str] = []
    game: list[str] = []
    for _ in range(60):  # Start-Process does not wait: the stub writes its line a moment after init.ps1 returns
        lines = [ln.strip() for ln in log.read_text(encoding="utf-8", errors="replace").splitlines() if ln.strip()]
        game = [ln for ln in lines if "--import" not in ln]
        if game:
            break
        time.sleep(0.25)
    if not game:
        raise RuntimeError(f"init.ps1 started no game (stub saw: {lines})")
    # Start-Process joins the list with spaces; the project path has none, so a split is exact
    return game[-1].split()


def scene_of(log: str) -> str:
    m = LOAD_RE.search(log)
    return m.group(1) if m else "?"


def kind(scene: str) -> str:
    return "TITLE" if scene == TITLE else ("LAB" if scene == LAB else ("ROOM" if scene == F6_SCENE else "OTHER"))


EXPECT = {"pm_run": "TITLE", "f5": "TITLE", "cwd": "TITLE", "init": "TITLE", "init_lab": "LAB", "exe": "TITLE", "f6": "ROOM"}
F6_SCENE = "res://rooms/forest/forest.tscn"  # the editor's "Run current scene" with a route room open: it plays that room


def path_args(path: str, project: Path, home: Path, exe: Path) -> tuple[str, list[str], list[str], str | None]:
    """(godot exe, args before "--", user args from "--" on, cwd) for one launch path."""
    godot = r"C:\Godot\Godot.exe"
    cwd: str | None = None
    if path == "pm_run":  # the Project Manager's Run button: --path and nothing else
        args = ["--path", str(project)]
    elif path == "f5":  # the editor's Play: --path + the debugger address (a closed port here: nothing listens)
        args = ["--path", str(project), "--remote-debug", "tcp://127.0.0.1:6079"]
    elif path == "cwd":  # Godot.exe started inside the project folder with no arguments at all
        args = []
        cwd = str(project)
    elif path == "init":
        args = init_args(project, home)
    elif path == "init_lab":
        args = init_args(project, home, ["-Lab"])
    elif path == "exe":
        godot = str(exe)
        args = []
    elif path == "f6":  # the editor's Run current scene (F6) with a route room open
        args = ["--path", str(project), F6_SCENE, "--remote-debug", "tcp://127.0.0.1:6079"]
    else:
        raise SystemExit(f"unknown path {path}")
    if "--" in args:  # the user args (after "--") stay last
        i = args.index("--")
        return godot, args[:i], args[i:], cwd
    return godot, args, [], cwd


def launch(path: str, profile: str, project: Path, exe: Path, stills: bool, out: Path) -> tuple[str, str]:
    tag, home = profile_home(profile)
    os.environ["CALAMITY_USER_TAG"] = tag
    godot, head, tail, cwd = path_args(path, project, home, exe)
    r = run_godot(["--headless", "--verbose", "--audio-driver", "Dummy", "--quit-after", "180"] + head + tail, exe=godot, timeout_s=150, cwd=cwd)
    scene = scene_of(r.stdout)
    errs = sum(1 for ln in r.stdout.splitlines() if "SCRIPT ERROR" in ln)
    if stills:
        frames = SCRATCH / f"frames_{path}_{profile}"
        if frames.exists():
            shutil.rmtree(frames)
        frames.mkdir(parents=True)
        tag2, home2 = profile_home(profile)  # the same profile again, fresh, for the filmed launch
        os.environ["CALAMITY_USER_TAG"] = tag2
        godot, head, tail, cwd = path_args(path, project, home2, exe)
        run_godot(["--audio-driver", "Dummy", "--write-movie", str(frames / "f.png"), "--fixed-fps", "60", "--quit-after", "240",
                   "--resolution", "640x360", "--windowed"] + head + tail, exe=godot, timeout_s=150, cwd=cwd)
        pngs = sorted(frames.glob("f*.png"))
        if pngs:
            out.mkdir(parents=True, exist_ok=True)
            shutil.copy(pngs[-1], out / f"{path}_{profile}.png")
        shutil.rmtree(frames, ignore_errors=True)
    return scene, f"script_errors={errs} rc={r.returncode}"


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--project", default=str(ROOT))
    ap.add_argument("--paths", default="pm_run,f5,cwd,init,init_lab,exe,f6")
    ap.add_argument("--profiles", default="fresh,gg")
    ap.add_argument("--exe", default=str(Path(r"C:/Users/gaige/calamity-demo-3/builds/ProjectCalamity_showcase.exe")))
    ap.add_argument("--stills", action="store_true")
    ap.add_argument("--out", default=str(ROOT / "proofs" / "r62" / "f" / "d4"))
    a = ap.parse_args()
    project = Path(a.project).resolve()
    bad = 0
    for path in a.paths.split(","):
        for profile in a.profiles.split(","):
            scene, info = launch(path, profile, project, Path(a.exe), a.stills, Path(a.out))
            k = kind(scene)
            ok = k == EXPECT[path] and "script_errors=0 " in info + " "
            bad += not ok
            print(f"LAUNCH {path:8s} {profile:6s} -> {scene} [{k}] {'ok' if ok else 'WRONG (want ' + EXPECT[path] + ')'} {info}", flush=True)
    print(f"LAUNCH_SUMMARY {'PASS' if bad == 0 else 'FAIL'} wrong={bad}")
    return 1 if bad else 0


if __name__ == "__main__":
    raise SystemExit(main())
