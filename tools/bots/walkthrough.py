#!/usr/bin/env python3
"""Run 17/18 lead: the walkthrough on the checked-out commit (tools/bots/walkthrough.gd), then contact sheets for the lead's eyes.

  python tools/bots/walkthrough.py --build=b1 [--choice=spared] [--max=900] [--timeout=590] [--lean=1 [--strips=t1,ending]] [--pad=1: Run 35 U, every press is a gamepad event]
  Run 52: --start=<forest_*|deep_*|sapheart|climb_out|snow_*> --stop_at=<ctx prefix> --join_every=1 (with --joins=<dir>: the join ring every tick)
  Run 21 --lean=1: stills every 4 s as JPEG q90, JPEG sheets, a cutscene strip only when its context contains one of --strips

Output: proofs/r19/walk_<build>_<hash>/ (+ spots/, and proofs/r19/gg_spots/<set>_NN_before_after.png for GG's 18 spots) : stills/ (every 2 s), strip_NN_<cutscene>/ (12 fps), walk_log.json, sheets/*.png
(4 columns at 1x, every frame). Exit 0 = PASS. A windowed Godot through godot_slot (its own user://; GG's saves untouched).
"""
from __future__ import annotations

import json
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
os.environ.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR20Lead")
from godot_slot import run_godot  # noqa: E402


def sheets(out: Path) -> list[Path]:
    from PIL import Image
    made: list[Path] = []
    sd = out / "sheets"
    sd.mkdir(exist_ok=True)
    lean = any((out / "stills").glob("*.jpg"))  # Run 21 --lean: JPEG frames -> JPEG sheets
    groups = [("stills", sorted((out / "stills").glob("*.png")) + sorted((out / "stills").glob("*.jpg")))]
    for d in sorted(out.glob("strip_*")):
        groups.append((d.name, sorted(d.glob("*.png")) + sorted(d.glob("*.jpg"))))
    for name, files in groups:
        per = 16
        for k in range(0, len(files), per):
            chunk = files[k:k + per]
            cols = 4
            rows = (len(chunk) + cols - 1) // cols
            sheet = Image.new("RGB", (640 * cols, 360 * rows + 0), (12, 12, 16))
            for i, f in enumerate(chunk):
                im = Image.open(f).convert("RGB")
                sheet.paste(im, ((i % cols) * 640, (i // cols) * 360))
            p = sd / f"{name}_{k // per:02d}.{'jpg' if lean else 'png'}"
            if lean:
                sheet.save(p, quality=90)
            else:
                sheet.save(p)
            made.append(p)
    return made


GG_DIRS = [("r17", ROOT / "docs" / "art_ref" / "gg_playtest_r17"), ("r18", ROOT / "docs" / "art_ref" / "gg_playtest_r18"), ("r19", ROOT / "docs" / "art_ref" / "gg_playtest_r19")]


def dotted_lines(out: Path) -> list[str]:
    """Run 18 (critic B1: nothing checked for box marks or dotted lines): a 1 px DOTTED line in crimson-magenta or gold (8+ dots, gaps of
    1-3 px, nothing above or below it: a line, not a dither fill) in any still or strip frame. Returns 'file: what' for each hit."""
    import numpy as np
    from PIL import Image
    hits: list[str] = []
    files = sorted((out / "stills").glob("*.png")) + sorted(out.glob("strip_*/*.png")) + sorted((out / "stills").glob("*.jpg")) + sorted(out.glob("strip_*/*.jpg"))
    for f in files:
        a = np.asarray(Image.open(f).convert("RGB")).astype(int)
        r, g, b = a[..., 0], a[..., 1], a[..., 2]
        crimson = (r > 170) & (g < 70) & (b > 70) & (r > b)
        gold = (r > 180) & (g > 150) & (b < 130) & (r - b > 60) & (r >= g)
        white = (r > 225) & (g > 225) & (b > 225)  # Run 19 (critic B1: a white dot row on the Cloister walkway)
        for name, m in (("crimson", crimson), ("gold", gold), ("white", white)):
            if m.sum() < 8:
                continue
            for axis in (0,):  # rows only: vertical gold/crimson leading in stained glass reads as dotted columns (calibrated on b1)
                mm = m if axis == 0 else m.T
                near = np.zeros_like(mm)
                for dy in (-1, 1):
                    for dx in (-1, 0, 1):
                        sh = np.roll(np.roll(mm, dy, axis=0), dx, axis=1)
                        near |= sh
                iso = mm & ~near  # nothing above or below, diagonals too: a thin line, not a dither fill
                left = np.zeros_like(iso); left[:, 1:] = iso[:, :-1]
                dots = iso & ~left  # each dot's first pixel
                for y in np.nonzero(dots.sum(axis=1) >= 8)[0]:
                    xs = np.nonzero(dots[y])[0]
                    run = best = 1
                    prev_gap = -1
                    for i in range(1, len(xs)):
                        gap = xs[i] - xs[i - 1]
                        # Run 19: a drawn dotted line is REGULAR (one gap, repeated); cloud-rim highlights in a row are not (b1 ride false positive)
                        ok = 2 <= gap <= 4 and not iso[y, xs[i - 1] + 1:xs[i]].any() and (prev_gap < 0 or gap == prev_gap)
                        if ok:  # and it STANDS OUT: a dither row between two close warm tones (the sun's bands) is not a mark
                            lum = a[y, xs[i - 1]:xs[i] + 1].sum(axis=1)
                            ok = int(lum[0]) - int(lum[1:-1].max()) > 90
                        run = run + 1 if ok else 1
                        prev_gap = gap if 2 <= gap <= 4 else -1
                        best = max(best, run)
                    if best >= 8:
                        hits.append(f"{f.relative_to(out)}: {name} dotted {'row' if axis == 0 else 'column'} {y} ({best} dots)")
                        break
    return hits


def gg_spots(out: Path, build: str, head: str) -> list[str]:
    """Run 19: each of GG's 18 spots (Run 17's 11 + Run 18's 7) beside this build's re-shot: proofs/r19/gg_spots/<set>_NN_before_after.png."""
    from PIL import Image, ImageDraw
    dst = ROOT / "proofs" / os.environ.get("CALAMITY_RUN_DIR", "r21") / "gg_spots"
    dst.mkdir(parents=True, exist_ok=True)
    missing: list[str] = []
    for tag, gdir in GG_DIRS:
        for g in sorted(gdir.glob("[0-9][0-9]_*.png")):
            ours = out / "spots" / f"{tag}_{g.name}"
            before = Image.open(g).convert("RGB")
            w, h = before.size
            if w / h < 1.7 and w > 3000:  # a full window grab: cut the title bar and the taskbar to the 16:9 game area
                top = int(h * 0.036)
                before = before.crop((0, top, w, min(h, top + int(w * 9 / 16))))
            bh = 720
            before = before.resize((max(1, int(before.width * bh / before.height)), bh), Image.LANCZOS)
            if ours.exists():
                a0 = Image.open(ours).convert("RGB")
                k = max(1, min(1280 // a0.width, 720 // a0.height))
                after = a0.resize((a0.width * k, a0.height * k), Image.NEAREST)
            else:
                after = Image.new("RGB", (1280, 720), (40, 0, 40))
                missing.append(f"{tag}_{g.stem}")
            sheet = Image.new("RGB", (before.width + max(1280, after.width) + 16, 720 + 28), (10, 10, 14))
            sheet.paste(before, (0, 28))
            sheet.paste(after, (before.width + 16, 28))
            d = ImageDraw.Draw(sheet)
            d.text((8, 8), f"BEFORE: GG's capture {tag}/{g.name}", fill=(230, 230, 230))
            d.text((before.width + 24, 8), f"AFTER: Run 20 {build} {head}" + ("  (NOT RE-SHOT)" if not ours.exists() else ""), fill=(230, 230, 230))
            sheet.save(dst / f"{tag}_{g.stem[:2]}_before_after.png")
            sheet.save(out / "spots" / f"{tag}_{g.stem[:2]}_before_after.png")
    return missing


def tick_rows(out: Path) -> list[str]:
    """Run 19 (GG's 06_fall: 'one warning is a row of red ticks'): 5+ small crimson/gold vertical marks (2-4 px wide, 3+ px tall) sitting
    on one baseline at an even spacing (6-48 px, spread <= 2 px) in any still or strip frame. Returns 'file: what' per hit."""
    import numpy as np
    from PIL import Image
    try:
        from scipy import ndimage
    except Exception:
        return []
    hits: list[str] = []
    files = sorted((out / "stills").glob("*.png")) + sorted(out.glob("strip_*/*.png")) + sorted((out / "stills").glob("*.jpg")) + sorted(out.glob("strip_*/*.jpg"))
    for f in files:
        a = np.asarray(Image.open(f).convert("RGB")).astype(int)
        r, g, b = a[..., 0], a[..., 1], a[..., 2]
        crimson = (r > 170) & (g < 80) & (b > 60) & (r > b)
        gold = (r > 180) & (g > 150) & (b < 130) & (r - b > 60) & (r >= g)
        for name, m in (("crimson", crimson), ("gold", gold)):
            if m.sum() < 15:
                continue
            lab, n = ndimage.label(m)
            if n < 5:
                continue
            boxes = ndimage.find_objects(lab)
            ticks = []
            for sl in boxes:
                hh = sl[0].stop - sl[0].start
                ww = sl[1].stop - sl[1].start
                if 3 <= hh <= 24 and ww <= 4 and hh >= ww * 1.5:
                    ticks.append((sl[0].stop, (sl[1].start + sl[1].stop) / 2))
            if len(ticks) < 5:
                continue
            ticks.sort()
            found = False
            for i in range(len(ticks)):
                row = sorted(x for (yb, x) in ticks if abs(yb - ticks[i][0]) <= 2)
                if len(row) < 5:
                    continue
                for j in range(len(row) - 4):
                    gaps = np.diff(row[j:j + 5])
                    if gaps.min() >= 6 and gaps.max() <= 48 and gaps.max() - gaps.min() <= 2:
                        hits.append(f"{f.relative_to(out)}: {name} tick row at y {ticks[i][0]} (x {row[j]:.0f}.., gap {gaps.mean():.0f})")
                        found = True
                        break
                if found:
                    break
            if found:
                break
    return hits


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    build = args.get("build", "local")
    head = subprocess.run(["git", "rev-parse", "--short=8", "HEAD"], cwd=ROOT, capture_output=True, text=True).stdout.strip()
    base = ROOT / "proofs" / os.environ.get("CALAMITY_RUN_DIR", "r21") / f"walk_{build}_{head}"
    out = base / args["start"] if args.get("start") in ("opening", "trials", "hall", "continue") or str(args.get("start", "")).startswith("desire_") else base  # Run 24: THE HALL and CONTINUE walks in their own folders
    out.mkdir(parents=True, exist_ok=True)
    extra = [f"--out={out}", f"--choice={args.get('choice', 'killed')}", f"--max={args.get('max', '900')}", f"--start={args.get('start', 'title')}", f"--dmg={args.get('dmg', '10')}"]
    extra += [a for a in sys.argv[1:] if a.startswith('--f2.')]
    # R56T begin
    if args.get("novice") == "1":
        extra.append("--novice")  # Run 56 T (ANSWERS 7b): the novice walk (only what a cap has shown for 60 ticks)
    # R56T end
    extra += [a for a in sys.argv[1:] if a == '--r47census']  # Run 47 lead: the census log flag goes through to the game  # Run 41 B: any `--f2.<row>=<value>` goes through to the game (the R41 WASTELAND PASS route proof)
    audio = [] if args.get("audio") == "real" else ["--audio-driver", "Dummy"]
    if args.get("reader") == "1":
        audio += ["--disable-vsync"]  # Run 30 S: the minute map runs faster than real time (--fixed-fps keeps game time exact)  # Run 19 C: --audio=real for the conductor's sync proof
    # R58T begin
    if args.get("fast") == "1" and "--disable-vsync" not in audio:
        audio += ["--disable-vsync"]  # --fast=1: a capture-free BEGIN walk as fast as the machine runs (--fixed-fps keeps game time exact)
    # R58T end
    cmd = ["--path", str(ROOT), "--resolution", "640x360", "--windowed"] + audio + ["--fixed-fps", "60",
           "res://tools/bots/walkthrough.tscn", "--"] + extra + (["--nocap"] if args.get("nocap") == "1" else []) + (["--lean"] if args.get("lean") == "1" else []) + (["--opendoors"] if args.get("opendoors") == "1" else []) + ([f"--strips={args['strips']}"] if args.get("strips") else []) + ([f"--class={args['class']}"] if args.get("class") else []) + ([f"--joins={args['joins']}"] if args.get("joins") else []) + ([f"--strip_s={args['strip_s']}"] if args.get("strip_s") else []) + ([f"--still_ticks={args['still_ticks']}"] if args.get("still_ticks") else []) + ([f"--story_from={args['story_from']}"] if args.get("story_from") else []) + (["--reader"] if args.get("reader") == "1" else []) + (["--pad"] if args.get("pad") == "1" else []) + ([f"--stop_at={args['stop_at']}"] if args.get("stop_at") else []) + ([f"--join_every={args['join_every']}"] if args.get("join_every") else [])
    # R58F begin
    cmd += ["--allow_finale"] if args.get("allow_finale") == "1" else []  # Run 58 F: only this lets a walk past the Hall's gate
    # R58F end
    # R60O begin
    cmd += ["--nogod"] if args.get("nogod") == "1" else []  # R60O
    cmd += [f"--walk_probe={args['probe']}"] if args.get("probe") else []  # R60O; R62B: passed as --walk_probe= (TestTools reads --probe=<ticks>: a probe path with digits in it quit a JUMP TO walk after that many ticks)
    # R60O end
    # R61B begin
    if args.get("skip_rooms"):  # Run 61 B (F's N9): Esc > SKIP ROOM after <s> s in every room; the menu's row ON for this walk
        cmd += [f"--skip_rooms={args['skip_rooms']}"] + ([] if any(a.startswith("--f2.r61_menu=") for a in sys.argv[1:]) else ["--f2.r61_menu=on"])
    # R61B end
    r = run_godot(cmd, timeout_s=int(args.get("timeout", "300")))  # Run 19 capture rule: 5 min wall time
    lines = [ln for ln in r.stdout.splitlines() if ln.startswith("WALK") or "SCRIPT ERROR" in ln or "ERROR" in ln[:8]]
    (out / "walk_stdout.txt").write_text(r.stdout[-200000:], encoding="utf-8")
    print("\n".join(lines[-80:]))
    if out == base and args.get("opening", "0") == "1" and args.get("start", "title") == "title":  # Run 24: BEGIN plays the opening itself now (off unless --opening=1)  # Run 18: the sky opening is its own cheat; one command still re-shoots all 11 spots
        subprocess.run([sys.executable, str(Path(__file__)), f"--build={build}", "--start=opening", "--max=150", "--timeout=200", f"--lean={args.get('lean', '0')}"] + ([f"--strips={args['strips']}"] if args.get("strips") else []), cwd=ROOT)
    made = sheets(out)
    (out / "spots").mkdir(exist_ok=True)
    if out != base:  # the opening run: its spots join the build's own
        import shutil
        (base / "spots").mkdir(parents=True, exist_ok=True)
        for f in list((out / "spots").glob("r17_0[34]_*.png")) + list((out / "spots").glob("r18_03_*.png")):
            if "before_after" not in f.name:
                shutil.copy(f, base / "spots" / f.name)
    miss = gg_spots(base, build, head)
    dl = dotted_lines(out)
    if dl:
        print(f"DOTTED LINES: {len(dl)} frames (first: {dl[0]})")
        lg = out / "walk_log.json"
        if lg.exists():
            d0 = json.loads(lg.read_text())
            d0["fails"].append(f"dotted crimson/gold lines in {len(dl)} frames, e.g. {dl[:3]}")
            d0["dotted"] = dl[:60]
            d0["result"] = "FAIL"
            lg.write_text(json.dumps(d0, indent=1))
    tr = tick_rows(out)
    if tr:
        print(f"TICK ROWS: {len(tr)} frames (first: {tr[0]})")
        lg = out / "walk_log.json"
        if lg.exists():
            d0 = json.loads(lg.read_text())
            d0["fails"].append(f"a warning drawn as a row of ticks in {len(tr)} frames, e.g. {tr[:3]}")
            d0["tick_rows"] = tr[:60]
            d0["result"] = "FAIL"
            lg.write_text(json.dumps(d0, indent=1))
    print(f"GG spots: {19 - len(miss)} of 19 re-shot" + (f"; missing {miss}" if miss else ""))
    print(f"{len(made)} sheets in {out.relative_to(ROOT)}/sheets")
    log = out / "walk_log.json"
    if log.exists():
        d = json.loads(log.read_text())
        errs = [ln for ln in r.stdout.splitlines() if ln.startswith("SCRIPT ERROR")]
        if errs:
            d["fails"].append(f"{len(errs)} SCRIPT ERRORs, first: {errs[0]}")
            d["result"] = "FAIL"
            log.write_text(json.dumps(d, indent=1))
        if args.get("float") == "1":  # Run 45 W (row 6, `--float=1`): the walk fails on a float: the strict float check (every enemy and hook ring of the Forest, Snow and Wasteland rooms) runs once after it; ~110 s
            fr = subprocess.run([sys.executable, str(ROOT / "tools" / "r45w" / "float_check.py")], cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace")
            fl = [ln.strip() for ln in fr.stdout.splitlines() if ln.strip().startswith("FLOAT ") and "CHECK" not in ln]
            print(next((ln for ln in fr.stdout.splitlines() if ln.startswith("FLOAT CHECK")), "FLOAT CHECK: no result"))
            if fr.returncode != 0:
                d["fails"].append(f"FLOAT: {len(fl)} bodies float, e.g. {fl[:2]}")
                d["result"] = "FAIL"
                log.write_text(json.dumps(d, indent=1))
        print(f"RESULT {d['result']} {d['seconds']} s, fails {len(d['fails'])}")
        for f in d["fails"]:
            print("  FAIL", f)
        return 0 if d["result"] == "PASS" else 2
    print("no walk_log.json (crashed or timed out)")
    return 3


if __name__ == "__main__":
    raise SystemExit(main())
