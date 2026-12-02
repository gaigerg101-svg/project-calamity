#!/usr/bin/env python3
"""Run 61 O: one-command repros of the yard's defects (person-paced players), GREEN / RED by exit code.

  python tools/r61o/repro.py n4 [--order=wait|first|mash|fight|still] [--class=sword|magic|bow] [--max=90] [--yard=0|1] [--film=1]
        N4 (GG: "#12 the course room ... wont let you through after you special attack and parry"): JUMP TO > T58 12 THE COURSE clamps to the
        11-room table's last room, THE WEAPON; a person plays it in --order (tools/r61o/person_weapon.gd) for --max game seconds.
        GREEN = its gate opened and no special that landed on the lit iron was refused (exit 0); RED otherwise (exit 1).
  python tools/r61o/repro.py all     every order x every class (12 runs), one line each
  python tools/r61o/repro.py yard --who=skilled|novice|<bot path> [--from=0 --to=8] [--yard=0|1] [--film=1]   a player through the yard's lessons
  python tools/r61o/repro.py shot      lane B's SKIP ROOM SCRIPT ERROR (a thrower reset over a freed shot): RED / GREEN
  python tools/r61o/repro.py spar [--yard=1]   N1: the person-paced spar (tools/r59t/person_spar.gd); GREEN = it ends in 20-35 s

Godot only through tools/godot_slot.py (its own user://; GG's saves untouched), headless, --fixed-fps 60.
Env defaults: CALAMITY_RUN_DIR=r61, CALAMITY_USER_TAG=calamity-demo-3-r61o, CALAMITY_GODOT_SLOT=Local\\CalamityGodotR61O.
"""
from __future__ import annotations

import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
os.environ.setdefault("CALAMITY_RUN_DIR", "r61")
os.environ.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r61o")
os.environ.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR61O")
WEAPON_ROOM = 10  # the 11-room table (R59 TUTORIAL PASS + R60 OPENING): T58 12 -> clamp(11, 0, 10)


def run_n4(order: str, cls: str, max_s: int, extra: list[str]) -> int:
    out_dir = ROOT / "proofs" / "r61" / "o"
    out_dir.mkdir(parents=True, exist_ok=True)
    out = out_dir / f"n4_{order}_{cls}.json"
    film = "--film=1" in extra
    extra = [a for a in extra if a != "--film=1"]
    if order == "fight":
        order = "mash"
    user = [f"--out={out.as_posix()}", f"--from={WEAPON_ROOM}", f"--to={WEAPON_ROOM}", f"--max={max_s}", f"--class={cls}",
            "--bot=res://tools/r61o/person_weapon.gd", f"--order={order}"] + extra
    head = ["--headless", "--fixed-fps", "60", "--audio-driver", "Dummy"]
    if film:  # a real window at real speed, stills as he enters, on every lamp and 20 ticks after (tools/r61o/run_room.gd), sRGB
        shots = out_dir / f"n4_film_{order}_{cls}"
        user.append(f"--shots={shots.as_posix()}")
        head = ["--fixed-fps", "60", "--audio-driver", "Dummy"]
    cmd = [sys.executable, str(ROOT / "tools" / "godot_slot.py"), "--timeout", "300", "--"] + head + [
           "--path", str(ROOT), "res://tools/r61o/run_room.tscn", "--"] + user
    r = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")
    text = r.stdout + r.stderr
    (out_dir / f"n4_{order}_{cls}.log").write_text(text, encoding="utf-8")
    for line in text.splitlines():
        if line.startswith(("R61O ", "CHECK_B", "R58T lesson")) or "SCRIPT ERROR" in line:
            print(line)
    refused = sum(1 for line in text.splitlines() if line.startswith("R61O WEAPON try") and " lit iron " in line and " cast 1 iron 1 lamp 0 " in line)
    verdict = "GREEN" if r.returncode == 0 and refused == 0 else "RED"
    print(f"N4 refused specials (cast while the iron was lit, landed on it, no lamp): {refused}")
    print(f"N4 {verdict} order={order} class={cls} (exit {r.returncode})")
    return 0 if verdict == "GREEN" else 1


def run_spar(extra: list[str]) -> int:
    """N1: the person-paced spar (tools/r59t/person_spar.gd), room 9 alone; prints its R59T SPAR lines and the length."""
    out_dir = ROOT / "proofs" / "r61" / "o"
    out_dir.mkdir(parents=True, exist_ok=True)
    tag = "_".join(a.lstrip("-").replace("=", "") for a in extra) or "default"
    out = out_dir / f"n1_spar_{tag}.json"
    user = [f"--out={out.as_posix()}", "--from=9", "--to=9", "--max=150", "--bot=res://tools/r59t/person_spar.gd"] + extra
    cmd = [sys.executable, str(ROOT / "tools" / "godot_slot.py"), "--timeout", "300", "--", "--headless", "--fixed-fps", "60",
           "--audio-driver", "Dummy", "--path", str(ROOT), "res://tools/r61o/run_room.tscn", "--"] + user
    r = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")
    text = r.stdout + r.stderr
    (out_dir / f"n1_spar_{tag}.log").write_text(text, encoding="utf-8")
    end = None
    for line in text.splitlines():
        if line.startswith(("R59T SPAR", "R61O ", "CHECK_B", "R58T lesson")) or "SCRIPT ERROR" in line:
            print(line)
        if line.startswith("R59T SPAR END"):
            end = float(line.split()[3])
    ok = end is not None and 20.0 <= end <= 35.0
    print(f"N1 SPAR {'GREEN' if ok else 'RED'} person {end} s (band 20-35 s) {' '.join(extra)}")
    return 0 if ok else 1


def run_yard(extra: list[str]) -> int:
    """The yard's lessons for one player: --who=skilled|novice|<res:// bot path> --from=0 --to=8 [--yard=0|1] [--film=1]."""
    who, frm, to = "novice", "0", "8"
    rest: list[str] = []
    film = False
    for a in extra:
        if a.startswith("--who="):
            who = a.split("=", 1)[1]
        elif a.startswith("--from="):
            frm = a.split("=", 1)[1]
        elif a.startswith("--to="):
            to = a.split("=", 1)[1]
        elif a == "--film=1":
            film = True
        else:
            rest.append(a)
    out_dir = ROOT / "proofs" / "r61" / "o"
    out_dir.mkdir(parents=True, exist_ok=True)
    name = who.rsplit("/", 1)[-1].replace(".gd", "")
    tag = f"yard_{name}_{frm}-{to}_" + ("_".join(a.lstrip("-").replace("=", "") for a in rest) or "default")
    user = [f"--out={(out_dir / (tag + '.json')).as_posix()}", f"--from={frm}", f"--to={to}", "--max=600"] + rest
    if who == "skilled":
        user.append("--skilled=1")
    elif who != "novice":
        user.append(f"--bot={who}")
    head = ["--headless", "--fixed-fps", "60", "--audio-driver", "Dummy"]
    if film:
        user.append(f"--shots={(out_dir / ('film_' + tag)).as_posix()}")
        head = ["--fixed-fps", "60", "--audio-driver", "Dummy"]
    cmd = [sys.executable, str(ROOT / "tools" / "godot_slot.py"), "--timeout", "560", "--"] + head + [
           "--path", str(ROOT), "res://tools/r61o/run_room.tscn", "--"] + user
    r = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")
    text = r.stdout + r.stderr
    (out_dir / (tag + ".log")).write_text(text, encoding="utf-8")
    for line in text.splitlines():
        if line.startswith(("R61O ", "CHECK_B", "R58T lesson", "R58T slow")) or "SCRIPT ERROR" in line:
            print(line)
    print(f"YARD {'GREEN' if r.returncode == 0 else 'RED'} who={who} rooms {frm}-{to} {' '.join(rest)} (exit {r.returncode})")
    return r.returncode


def run_stills(extra: list[str]) -> int:
    """One still per yard room for the blind readers (tools/r61o/reader_stills.gd), room_01..11.png in proofs/r61/o/readers[_off]/."""
    yard = "--yard=0" not in extra
    out = ROOT / "proofs" / "r61" / "o" / ("readers" if yard else "readers_off")
    user = [f"--out={out.as_posix()}", "--yard=1" if yard else "--yard=0"]
    cmd = [sys.executable, str(ROOT / "tools" / "godot_slot.py"), "--timeout", "240", "--", "--audio-driver", "Dummy", "--path", str(ROOT),
           "res://tools/r61o/reader_stills.tscn", "--"] + user
    r = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")
    for line in (r.stdout + r.stderr).splitlines():
        if line.startswith("R61O ") or "SCRIPT ERROR" in line:
            print(line)
    print(f"STILLS exit {r.returncode} -> {out}")
    return r.returncode


def run_shot() -> int:
    """Lane B's SKIP ROOM SCRIPT ERROR: a thrower reset with its shot already freed (tests/r61_o_yard_test test_thrower_reset_with_a_freed_shot).
    RED when the run prints the engine's "Attempted to set an invalid (previously freed?) object instance" line, GREEN when it does not."""
    r = subprocess.run([sys.executable, str(ROOT / "tools" / "r61" / "suites.py"), "r61_o_yard_test", "--timeout=400"], capture_output=True, text=True,
                       encoding="utf-8", errors="replace")
    out = ROOT / "proofs" / "r61" / "suites" / "r61_o_yard_test.txt"
    text = out.read_text(encoding="utf-8", errors="replace") if out.exists() else r.stdout
    bad = [ln for ln in text.splitlines() if "Attempted to set an invalid (previously freed?)" in ln]
    lines = r.stdout.strip().splitlines()
    print(lines[-1] if lines else "(no suite output)")
    for ln in bad[:3]:
        print(ln)
    verdict = "RED" if bad else "GREEN"
    print(f"SHOT {verdict}: freed-shot errors {len(bad)}")
    return 1 if bad else 0


def main() -> int:
    if len(sys.argv) >= 2 and sys.argv[1] == "shot":
        return run_shot()
    if len(sys.argv) >= 2 and sys.argv[1] == "stills":
        return run_stills(sys.argv[2:])
    if len(sys.argv) >= 2 and sys.argv[1] == "spar":
        return run_spar(sys.argv[2:])
    if len(sys.argv) >= 2 and sys.argv[1] == "yard":
        return run_yard(sys.argv[2:])
    if len(sys.argv) < 2 or sys.argv[1] not in ("n4", "all"):
        print(__doc__)
        return 2
    args = sys.argv[2:]
    order, cls, max_s = "wait", "sword", 90
    extra: list[str] = []
    for a in args:
        if a.startswith("--order="):
            order = a.split("=", 1)[1]
        elif a.startswith("--class="):
            cls = a.split("=", 1)[1]
        elif a.startswith("--max="):
            max_s = int(a.split("=", 1)[1])
        else:
            extra.append(a)
    if sys.argv[1] == "n4":
        return run_n4(order, cls, max_s, extra)
    worst = 0
    for c in ("sword", "magic", "bow"):
        for o in ("wait", "first", "mash", "still"):
            worst = max(worst, 1 if run_n4(o, c, max_s, extra) != 0 else 0)
    print("N4 ALL", "GREEN" if worst == 0 else "RED")
    return worst


if __name__ == "__main__":
    sys.exit(main())
