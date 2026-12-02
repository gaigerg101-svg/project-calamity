"""Run 63 H: the kit bug's one-command repro on a FRESH profile and on a COPY of his folder.

    python tools/r63h/kit_repro.py [--profile=fresh|gg|both]

Each profile gets its own user folder under calamity-userdirs (fresh: wiped; gg: a fresh copy of
calamity-saves-backup/r63_start, itself a copy: his live folder is never read). The scene tools/r63h/kit_repro.tscn
prints one line per case (the card, JUMP TO > THE HALL, a SKIP ROOM past the card, CONTINUE past the card) and a RESULT.
Exit 0 only when every case of every profile is GREEN. Silent: headless.
"""
from __future__ import annotations

import os
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from godot_slot import USER_DIRS_ROOT  # noqa: E402

GG_COPY = Path(r"C:/Users/gaige/calamity-saves-backup/r63_start")
PROJECT_DIR_NAME = "Project Calamity (Demo 3)"


def profile_tag(profile: str) -> str:
    tag = f"calamity-demo-3-r63h-kit-{profile}"
    home = USER_DIRS_ROOT / tag
    proj = home / "Godot" / "app_userdata" / PROJECT_DIR_NAME
    if (home / "Godot").exists():
        shutil.rmtree(home / "Godot")
    home.mkdir(parents=True, exist_ok=True)
    if profile == "gg":
        shutil.copytree(GG_COPY, proj, ignore=shutil.ignore_patterns("shader_cache", "vulkan", "logs", "tapes", "playtest", "objectdb_snapshots"))
    else:
        proj.mkdir(parents=True, exist_ok=True)
    return tag


def run(profile: str) -> tuple[int, list[str]]:
    env = dict(os.environ)
    env["CALAMITY_USER_TAG"] = profile_tag(profile)
    env.setdefault("CALAMITY_RUN_DIR", "r63")
    env.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR63BH")
    cmd = [sys.executable, str(ROOT / "tools" / "godot_slot.py"), "--timeout", "240", "--", "--headless", "--audio-driver", "Dummy",
           "--path", str(ROOT), "res://tools/r63h/kit_repro.tscn"]
    p = subprocess.run(cmd, env=env, cwd=str(ROOT), capture_output=True, text=True, errors="replace")
    out = p.stdout + p.stderr
    keep = [ln for ln in out.splitlines() if ln.startswith("R63H KIT") or "SCRIPT ERROR" in ln or "Parse Error" in ln]
    ok = any(ln.startswith("R63H KIT RESULT GREEN") for ln in keep)
    return (0 if ok else 1), keep


def main() -> int:
    which = "both"
    for a in sys.argv[1:]:
        if a.startswith("--profile="):
            which = a.split("=", 1)[1]
    profiles = ["fresh", "gg"] if which == "both" else [which]
    code = 0
    for pr in profiles:
        c, keep = run(pr)
        print(f"== profile {pr}")
        for ln in keep:
            print("  " + ln)
        if not keep:
            print("  (no R63H KIT line: the run did not reach the scene)")
        code = code or c
    print("R63H KIT ALL " + ("GREEN" if code == 0 else "RED"))
    return code


if __name__ == "__main__":
    sys.exit(main())
