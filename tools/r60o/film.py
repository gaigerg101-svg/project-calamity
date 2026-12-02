#!/usr/bin/env python3
"""Run 60 O (M11): ONE person-paced film of the first minutes from NEW GAME, then the stopwatch table.

  python tools/r60o/film.py --opening=on|off [--secs=330] [--reader=1] [--label=<name>] [--nocap=1] [--timeout=290]

The walk (tools/bots/walkthrough.py) at real stakes (--nogod, DAMAGE x1), the yard played by the pinned novice (--novice=1: reads each new plate
2.0 s, 1.0 s between lamps, 40-tick holds, one late press per pressure beat), the story scenes walked by a person who holds the way and skips the
optional lines (--reader=1: a reader who talks to everyone, the lead's baseline rhythm), the probe tools/r60o/probe.gd noting every beat.
Writes <walk dir>/events.jsonl (t = seconds since the NEW GAME press = the walk's "enter title:name") and <walk dir>/STOPWATCH.md.
The ROW is set (--f2.r60_opening=on|off), never a private pin. Capped at 5 minutes of wall time (Run 19).
"""
from __future__ import annotations

import json
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r60o"))
import stopwatch  # noqa: E402


def timeline(wd: Path) -> list[dict]:
    """The walk's notes: walk_log.json, else its stdout's "WALK <t> <what>" lines (a walk the 5-minute cap killed writes no log)."""
    wl = wd / "walk_log.json"
    if wl.exists():
        return json.loads(wl.read_text(encoding="utf-8", errors="replace")).get("timeline", [])
    tl: list[dict] = []
    so = wd / "walk_stdout.txt"
    for ln in (so.read_text(encoding="utf-8", errors="replace").splitlines() if so.exists() else []):
        if not ln.startswith("WALK "):
            continue
        parts = ln.split(" ", 2)
        try:
            tl.append({"t": float(parts[1]), "what": parts[2] if len(parts) > 2 else ""})
        except ValueError:
            continue
    return tl


def to_events(wd: Path) -> list[dict]:
    tl = timeline(wd)
    t0 = next((float(x["t"]) for x in tl if x["what"] == "enter title:name"), None)
    if t0 is None:
        t0 = next((float(x["t"]) for x in tl if str(x["what"]).startswith("enter story")), 0.0)
    out: list[dict] = [{"t": 0.0, "ev": "new_game"}]
    for x in tl:
        t = round(float(x["t"]) - t0, 2)
        w = str(x["what"])
        if t < 0:
            continue
        if w.startswith("R60O "):
            try:
                o = json.loads(w[5:])
            except json.JSONDecodeError:
                continue
            o["t"] = t
            out.append(o)
        elif w.startswith("enter "):
            c = w[6:]
            out.append({"t": t, "ev": "scene", "id": c})
            if c.startswith("story:training"):
                out.append({"t": t, "ev": "yard"})
        elif "SCRIPT ERROR" in w or w.startswith("FAIL") or w.startswith("ASSIST"):
            out.append({"t": t, "ev": "walk_flag", "what": w})
    return out


def sheets(wd: Path) -> list[Path]:
    """The probe's stills (o_stills/tNNNN_<ctx>.jpg, every 2 s, sRGB) -> 3 labelled sheets (0:00-1:50, 1:50-3:40, 3:40-5:30) + six reader stills."""
    from PIL import Image, ImageDraw
    sd = wd / "o_stills"
    stills: dict[int, tuple[Path, str]] = {}
    for p in (sorted(sd.glob("t*.jpg")) if sd.exists() else []):
        try:
            stills[int(p.name[1:5])] = (p, p.stem[6:])
        except ValueError:
            continue
    made: list[Path] = []
    for r in [30, 60, 120, 180, 240, 300]:
        if r in stills:
            q = wd / f"reader_{r // 60:02d}{r % 60:02d}.jpg"
            q.write_bytes(stills[r][0].read_bytes())
            made.append(q)
    for name, a0, b0 in (("sheet_a.jpg", 0, 110), ("sheet_b.jpg", 110, 220), ("sheet_c.jpg", 220, 331)):
        keys = [k for k in sorted(stills) if a0 <= k < b0]
        if not keys:
            continue
        cols = 8
        rows = (len(keys) + cols - 1) // cols
        im = Image.new("RGB", (640 * cols, 376 * rows), (12, 12, 16))
        dr = ImageDraw.Draw(im)
        for i, k in enumerate(keys):
            x, y = (i % cols) * 640, (i // cols) * 376
            im.paste(Image.open(stills[k][0]).convert("RGB"), (x, y + 16))
            dr.text((x + 4, y + 2), f"{k // 60}:{k % 60:02d}  {stills[k][1]}", fill=(255, 255, 255))
        im.save(wd / name, quality=88)
        made.append(wd / name)
    return made


def main(argv: list[str]) -> int:
    a = dict(x[2:].split("=", 1) for x in argv if x.startswith("--") and "=" in x)
    opening = a.get("opening", "on")
    secs = int(a.get("secs", "330"))
    label = a.get("label", f"o_{opening}{'_reader' if a.get('reader') == '1' else ''}")
    env = dict(os.environ)
    env.setdefault("CALAMITY_RUN_DIR", "r60")
    env.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r60o")
    env.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR60O")
    cmd = [sys.executable, str(ROOT / "tools" / "bots" / "walkthrough.py"), f"--build={label}", f"--max={secs + 12}", "--dmg=1", "--nogod=1",
           "--novice=1", "--probe=res://tools/r60o/probe.gd", f"--timeout={a.get('timeout', '290')}", f"--f2.r60_opening={opening}", "--fast=1"]
    cmd += ["--nocap=1"] if a.get("nocap") == "1" else ["--lean=1"]
    cmd += ["--reader=1"] if a.get("reader") == "1" else []
    for k, v in a.items():
        if k.startswith("f2."):
            cmd.append(f"--{k}={v}")
    print("film:", " ".join(cmd[1:]))
    r = subprocess.run(cmd, cwd=str(ROOT), env=env, capture_output=True, text=True)
    print(r.stdout[-3000:])
    head = subprocess.run(["git", "rev-parse", "--short=8", "HEAD"], cwd=ROOT, capture_output=True, text=True).stdout.strip()
    wd = ROOT / "proofs" / env["CALAMITY_RUN_DIR"] / f"walk_{label}_{head}"
    evs = to_events(wd)
    if len(evs) < 3:
        print("film: no notes in", wd)
        return 1
    (wd / "events.jsonl").write_text("\n".join(json.dumps(e) for e in evs) + "\n", encoding="utf-8")
    s, f = stopwatch.load(wd / "events.jsonl")
    txt = "# Stopwatch: %s (R60 OPENING %s)\n\n" % (label, opening.upper()) + stopwatch.table([(label, s)])
    txt += "\n\nScenes: " + ", ".join("%s @%.1f" % (c, t) for t, c in s["scenes"][:30])
    for n in s["notes"]:
        txt += "\n- " + n
    errs = sum(1 for ln in (wd / "walk_stdout.txt").read_text(encoding="utf-8", errors="replace").splitlines() if "SCRIPT ERROR" in ln) if (wd / "walk_stdout.txt").exists() else -1
    txt += "\n- SCRIPT ERROR lines: %d" % errs
    made = sheets(wd)
    txt += "\n- pictures: " + ", ".join(p.name for p in made)
    if "vs" in a:
        b, _ = stopwatch.load(Path(a["vs"]))
        txt += "\n\n" + stopwatch.table([(label, s), (Path(a["vs"]).name, b)])
    (wd / "STOPWATCH.md").write_text(txt + "\n", encoding="utf-8")
    print(txt)
    print("\nfilm dir:", wd)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
