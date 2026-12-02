#!/usr/bin/env python3
"""GG's save guard (Run 14, permanent): nothing but GG's own game may write his Godot user folder.

  python tools/gg_save_guard.py --init     write docs/goal14/gg_save_hashes.json from his folder (Step 0 of a run)
  python tools/gg_save_guard.py            compare; exit 0 = unchanged, 1 = a save file changed, was added or is gone
  python tools/gg_save_guard.py --accept   after the lead has shown the change was GG playing: take the new hashes

Run it after every merge and at the end of a run. On exit 1: STOP, find the cause, and if a tool did it, restore
from C:/Users/gaige/calamity-saves-backup/<run>_start/ and tell GG. Never restore over GG's own play.

Watched: every file except logs/, shader_cache/, vulkan/ and objectdb_snapshots/ (the engine rewrites those on
every launch of his own game). The newest log time is printed: a log newer than a changed save means GG's own
game ran (tool runs go through tools/godot_slot.py, which moves user:// away from this folder).
"""
from __future__ import annotations

import hashlib
import json
import os
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GG_DIR = Path(os.environ.get("CALAMITY_GG_USER_DIR")
              or Path(os.environ.get("CALAMITY_REAL_APPDATA") or os.environ["APPDATA"])
              / "Godot" / "app_userdata" / "Project Calamity (Demo 3)")
HASHES = ROOT / "docs" / "goal14" / "gg_save_hashes.json"
SKIP_DIRS = ("logs", "shader_cache", "vulkan", "objectdb_snapshots")


def _stamp(t: float) -> str:
    return time.strftime("%Y-%m-%d %H:%M:%S", time.localtime(t))


def snapshot() -> dict[str, dict[str, object]]:
    out: dict[str, dict[str, object]] = {}
    for p in sorted(GG_DIR.rglob("*")):
        if not p.is_file():
            continue
        rel = p.relative_to(GG_DIR).as_posix()
        if rel.split("/")[0] in SKIP_DIRS:
            continue
        out[rel] = {"sha256": hashlib.sha256(p.read_bytes()).hexdigest(), "bytes": p.stat().st_size,
                    "modified": _stamp(p.stat().st_mtime)}
    return out


def newest_log() -> str:
    logs = [p for p in (GG_DIR / "logs").glob("*") if p.is_file()] if (GG_DIR / "logs").is_dir() else []
    return _stamp(max(p.stat().st_mtime for p in logs)) if logs else "none"


def main(argv: list[str]) -> int:
    if "isolated" in str(GG_DIR).lower() or "calamity-userdirs" in str(GG_DIR).lower():
        print(f"gg_save_guard: {GG_DIR} is an isolated folder, not GG's. Run this outside godot_slot.")
        return 2
    if not GG_DIR.is_dir():
        print(f"gg_save_guard: GG's user folder is missing: {GG_DIR}")
        return 2
    now = snapshot()
    if "--init" in argv or "--accept" in argv:
        HASHES.parent.mkdir(parents=True, exist_ok=True)
        HASHES.write_text(json.dumps({"folder": str(GG_DIR), "taken": _stamp(time.time()), "files": now}, indent=1),
                          encoding="utf-8")
        print(f"gg_save_guard: {len(now)} files hashed -> {HASHES.relative_to(ROOT).as_posix()}")
        return 0
    if not HASHES.is_file():
        print("gg_save_guard: no hashes yet; run with --init")
        return 2
    old = json.loads(HASHES.read_text(encoding="utf-8"))["files"]
    changed = [k for k in now if k in old and now[k]["sha256"] != old[k]["sha256"]]
    added = [k for k in now if k not in old]
    gone = [k for k in old if k not in now]
    if not (changed or added or gone):
        print(f"gg_save_guard: OK, {len(now)} files unchanged (GG's newest game log: {newest_log()})")
        return 0
    print("gg_save_guard: GG'S SAVE FOLDER CHANGED")
    for k in changed:
        print(f"  changed  {k}  (was {old[k]['modified']}, now {now[k]['modified']})")
    for k in added:
        print(f"  added    {k}  ({now[k]['modified']})")
    for k in gone:
        print(f"  gone     {k}")
    print(f"  GG's newest game log: {newest_log()} (a log at the same time as a change = his own game ran)")
    print("  STOP: find the cause. A tool did it -> restore from calamity-saves-backup and tell GG. "
          "GG played -> --accept.")
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
