#!/usr/bin/env python3
"""Check class / method / property / signal / constant names against the real
Godot 4.7.2 API before using them (kickoff 10.5: stops invented APIs).

The API dump is made once with `Godot --headless --dump-extension-api` and cached in
.godot/api/extension_api.json (git-ignored; re-made automatically when missing).

Run:  python tools/godot_api.py TileMapLayer.get_cell_source_id CharacterBody2D.floor_snap_length
      python tools/godot_api.py --members AnimatableBody2D       (list a class's own members)
Exit 1 if any name is unknown.
"""
from __future__ import annotations

import argparse
import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CACHE = ROOT / ".godot/api/extension_api.json"
GODOT = r"C:\Godot\Godot.exe"


def load_api() -> dict:
    if not CACHE.exists():
        CACHE.parent.mkdir(parents=True, exist_ok=True)
        from godot_slot import run_godot
        r = run_godot(["--headless", "--dump-extension-api"], exe=GODOT, cwd=CACHE.parent, timeout_s=300)  # THE one Godot slot
        if r.returncode != 0:
            raise SystemExit(f"godot --dump-extension-api failed ({r.returncode}){' (timeout)' if r.timed_out else ''}")
    return json.loads(CACHE.read_text(encoding="utf-8"))


def index(api: dict) -> dict[str, dict]:
    classes: dict[str, dict] = {}
    for c in api["classes"]:
        classes[c["name"]] = {
            "inherits": c.get("inherits", ""),
            "methods": {m["name"] for m in c.get("methods", [])},
            "properties": {p["name"] for p in c.get("properties", [])},
            "signals": {s["name"] for s in c.get("signals", [])},
            "constants": {k["name"] for k in c.get("constants", [])} | {
                v["name"] for e in c.get("enums", []) for v in e.get("values", [])} | {
                e["name"] for e in c.get("enums", [])},
        }
    for b in api.get("builtin_classes", []):
        classes[b["name"]] = {
            "inherits": "",
            "methods": {m["name"] for m in b.get("methods", [])},
            "properties": {m["name"] for m in b.get("members", [])},
            "signals": set(),
            "constants": {k["name"] for k in b.get("constants", [])},
        }
    return classes


def lookup(classes: dict[str, dict], cls: str, member: str) -> str | None:
    c = cls
    while c:
        info = classes.get(c)
        if info is None:
            return None
        for kind, label in (("methods", "method"), ("properties", "property"), ("signals", "signal"), ("constants", "constant")):
            if member in info[kind]:
                return f"{label} of {c}"
        c = info["inherits"]
    return None


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("names", nargs="*")
    ap.add_argument("--members")
    a = ap.parse_args()
    api = load_api()
    classes = index(api)
    print(f"Godot API {api['header']['version_full_name']}")
    if a.members:
        info = classes.get(a.members)
        if not info:
            print(f"unknown class {a.members}")
            return 1
        for kind in ("methods", "properties", "signals", "constants"):
            print(f"{kind}: {', '.join(sorted(info[kind]))}")
        print(f"inherits: {info['inherits']}")
        return 0
    bad = 0
    for n in a.names:
        cls, _, member = n.partition(".")
        if cls not in classes:
            print(f"UNKNOWN class  {cls}")
            bad += 1
            continue
        if not member:
            print(f"ok    class {cls}")
            continue
        where = lookup(classes, cls, member)
        if where:
            print(f"ok    {n}  ({where})")
        else:
            print(f"UNKNOWN  {n}")
            bad += 1
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
