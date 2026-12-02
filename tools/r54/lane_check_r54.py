"""Run 54 lead: tools/r53/lane_check_r53.py for lanes q|m|b|lead. Two foreground calls before every head:
  python tools/r54/lane_check_r54.py <q|m|b> --no-suites --beat=<beat> [--hall] [--ui]   (the room step with the lane's rows ON, <= 5 min; b: --beat=snow_s6 and --hall; q: --ui = the UI probe)
  python tools/r54/lane_check_r54.py <q|m|b> --no-room --tests=r54_off_test,<your grep hits>   (suites, <= 8 min)
--art: the art checks on *_r54*.png layers (a head that adds art). --observe=<beat>: the observer walk vs tools/r53/room_base.json.
Run 53 header: tools/r52/lane_check_r52.py for lanes f|v|a|lead. f and v: the room step (--beat=, a capture-free walk) and the float/pop-in suites; run it as two foreground calls: `--no-suites --beat=snow_s1` (<= 5 min) then `--no-room` (suites, <= 8 min). v also runs tools/r18/art_checks.py all (in the room call). --observe=<beat>: the R52 observer walk (tools/r53f/walk_audit.py), warns on a room worst frame > 1.15x tools/r53/room_base.json (a room fails only on 2 of 2 walks). No pop step, no clip contract.
  python tools/r53/lane_check_r53.py <f|v|a|lead> [--tests=a,b] [--beat=snow_s1] [--no-suites] [--no-room] [--observe=snow_s1] [--hall]
"""
#!/usr/bin/env python3
"""Run 52 lead: the lane check (from tools/r51/lane_check_r51.py; lanes r, e, w, lead; e and w never run the pop step; lane e runs
tools/r52/enemy_step.py, lane w the room step: walkthrough.py --nocap=1 --start=<--beat=> (<= 5 min) + the float / pop-in suites).
  python tools/r52/lane_check_r52.py <r|e|w|lead> [--tests=a,b] [--beat=snow_s1] [--no-pops] [--no-clip] [--no-suites] [--hall] [--bot]
Run 51 header: the lane check (from tools/r50/lane_check_r50.py; lanes r, t, q, lead) with the forge experiment's POP step. A builder runs it on its
worktree before every head and pastes the summary.

  python tools/r51/lane_check_r51.py <r|t|q|lead> [--tests=a,b] [--no-pops] [--no-clip] [--no-suites] [--hall] [--bot]

  0. THE POP STEP (all lanes; replaces Run 50's den probe): three 40 s in-game logs (tools/r51/gait_log.tscn, --jump=1 --bot=person, every R50 and R51
     row ON): full health, --boss_pct=60 (P2), --boss_pct=30 (P3); tools/r51/pop_finder.py on each; the worst pop per transition kind is printed.
     SCRIPT ERROR / Parse Error / a drawing the finder cannot load = FAIL. Lane r FAILS when a kind pops more than POP_BAR (48 px) unless
     tools/r51/pop_allow.json names it with a reason; lanes t, q (and lead) FAIL only when a kind gets WORSE than main's baseline
     tools/r51/pop_base.json (+4 px); a new kind over POP_BAR is a warning (R owns cuts). `--write_base` (lead, on main) rewrites the baseline.

  1. the rig clip contract (lanes r, n and lead): every assets/bosses/rimefang_r50/*.json is Run 46's clip format (cell, frames, holds, events
     tell_end/strike_on/strike_off/recover_end, sockets, origin, ground_y, anchor_x), its PNG is frames x cell, alpha 0/255, holds >= 1,
     events inside the clip, no run of three neighbouring drawings with the same hold (uniform timing reads mechanical);
  2. the den probe (lanes a, f and lead): one 60 s fight through JUMP TO (tools/r46f/r46f_fight.tscn --jump=1 --bot=precision) with
     F2 SNOW BOSS > R49 DEN ON and R49 RIG ANIMATION ON: SCRIPT ERROR / Parse Error / the run's result line;
  3. the lane's suites tests/r50_<lane>*_test.gd plus --tests=, through tools/r47f/run_suite.py;
  4. --hall: the HALL walk (per build only, the lead): tools/bots/walkthrough.py --start=desire_1 --lean=1.
Environment: CALAMITY_RUN_DIR=r50, CALAMITY_USER_TAG=calamity-demo-3-r50<lane> (set here when missing).
Output: proofs/r50/lane_check/<lane>_<head>.txt. Exit 0 = GREEN.
"""


import json
import os
import re
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
sys.path.insert(0, str(ROOT / "tools" / "r47f"))
CLIPS_DIRS = [ROOT / "assets/bosses/rimefang_r50", ROOT / "assets/bosses/rimefang_r51", ROOT / "assets/bosses/rimefang_r52"]
POP_BAR = 48.0
POP_SLACK = 4.0
EVENTS = ("tell_end", "strike_on", "strike_off", "recover_end")
KEYS = ("cell", "frames", "holds", "events", "sockets", "origin", "ground_y", "anchor_x")
ROWS_ON = ["--f2.r50_telegraphs=on", "--f2.r50_frames=on", "--f2.r50_new_attacks=on", "--f2.r51_transitions=on", "--f2.r51_strings=on", "--f2.r51_fixes=on", "--f2.r52_rimefang=on"]


def sh(cmd: list[str], timeout: int) -> subprocess.CompletedProcess:
    return subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=timeout)


def clip_contract(fails: list[str], warns: list[str], lines: list[str]) -> None:
    from PIL import Image  # noqa: E402
    js = sorted(p for c in CLIPS_DIRS if c.exists() for p in c.glob("*.json") if not p.name.endswith(".rig.json"))
    if not js:
        lines.append("  clip contract: no rimefang_r50/r51 clips yet")
        return
    ok = 0
    for j in js:
        try:
            d = json.loads(j.read_text(encoding="utf-8"))
        except Exception as e:  # noqa: BLE001
            fails.append(f"{j.name}: not JSON ({e})")
            continue
        if "frames" not in d and "clips" in d:  # an index file, not a clip
            continue
        miss = [k for k in KEYS if k not in d]
        if miss:
            fails.append(f"{j.name}: missing {miss}")
            continue
        n, holds, ev = int(d["frames"]), list(d["holds"]), dict(d["events"])
        cw, ch = int(d["cell"][0]), int(d["cell"][1])
        if len(holds) != n or any(int(h) < 1 for h in holds):
            fails.append(f"{j.name}: holds {len(holds)} for {n} frames (each >= 1)")
        if len(d["sockets"]) != n:
            fails.append(f"{j.name}: sockets {len(d['sockets'])} for {n} frames")
        if d.get("kind", "motion") == "motion" and not d.get("loop", False):
            bad = [e for e in EVENTS if e in ev and not (0 <= int(ev[e]) <= n)]
            if bad:
                fails.append(f"{j.name}: events outside the clip {bad}")
        for i in range(n - 2):
            if holds[i] == holds[i + 1] == holds[i + 2] and n > 4 and not d.get("loop", False):
                warns.append(f"{j.name}: drawings {i}-{i + 2} share hold {holds[i]} (uniform timing)")
                break
        png = j.with_suffix(".png")
        if not png.exists():
            fails.append(f"{j.name}: no {png.name}")
            continue
        im = Image.open(png).convert("RGBA")
        cols = max(1, im.width // cw)
        if im.width % cw or im.height % ch or cols * (im.height // ch) < n:
            fails.append(f"{png.name}: {im.size} does not hold {n} cells of {cw}x{ch}")
        a = set(im.getchannel("A").getdata())
        if a - {0, 255}:
            fails.append(f"{png.name}: alpha not 0/255 ({sorted(a - {0, 255})[:4]})")
        ok += 1
    lines.append(f"  clip contract: {ok}/{len(js)} rimefang_r50 + r51 clips checked")


POP_RUNS = (("full", []), ("p2", ["--boss_pct=60"]), ("p3", ["--boss_pct=30"]))


def pops(lane: str, head: str, out: Path, run_godot, fails: list[str], warns: list[str], lines: list[str], write_base: bool) -> None:
    worst: dict[str, float] = {}
    for tag, extra in POP_RUNS:
        log = (out / f"gait_{lane}_{head}_{tag}.log").resolve()
        rr = run_godot(["--headless", "--fixed-fps", "60", "--path", str(ROOT), "res://tools/r51/gait_log.tscn", "--", "--jump=1", "--bot=person", "--fights=1",
                        "--max_s=40", f"--log={log.as_posix()}"] + extra + ROWS_ON, timeout_s=400)
        (out / f"gait_{lane}_{head}_{tag}.stdout.txt").write_text(rr.stdout, encoding="utf-8", errors="replace")
        errs = [ln for ln in rr.stdout.splitlines() if "SCRIPT ERROR" in ln or "Parse Error" in ln]
        rows = [ln for ln in rr.stdout.splitlines() if ln.startswith("R46F ROWS")]
        if errs:
            fails += [f"pops {tag}: " + e.strip()[:200] for e in errs[:4]]
        if not rows or "r51_transitions=true" not in rows[-1] or "r51_strings=true" not in rows[-1] or "r51_fixes=true" not in rows[-1]:
            fails.append(f"pops {tag}: the R51 rows were not ON in the run ({rows[-1][:160] if rows else 'no R46F ROWS line'})")
        if not log.exists():
            fails.append(f"pops {tag}: no log written (exit {rr.returncode})")
            continue
        js = out / f"pops_{lane}_{head}_{tag}.json"
        pf = subprocess.run([sys.executable, str(ROOT / "tools" / "r51" / "pop_finder.py"), str(log), "--top", "12", "--json", str(js)], capture_output=True, text=True, timeout=600)
        (out / f"pops_{lane}_{head}_{tag}.txt").write_text(pf.stdout + pf.stderr, encoding="utf-8")
        if pf.returncode != 0 or not js.exists():
            fails.append(f"pops {tag}: pop_finder exit {pf.returncode}: " + ((pf.stdout + pf.stderr).strip().splitlines() or ["-"])[-1][:200])
            if not js.exists():
                continue
        d = json.loads(js.read_text(encoding="utf-8"))
        for k, v in d["kinds"].items():
            worst[k] = max(worst.get(k, 0.0), float(v))
        lines.append(f"  pops {tag}: {d['changes']} drawing changes, worst {max(d['kinds'].values()) if d['kinds'] else 0:.1f} px")
    allow_p = ROOT / "tools" / "r51" / "pop_allow.json"
    base_p = ROOT / "tools" / "r51" / "pop_base.json"
    allow = json.loads(allow_p.read_text(encoding="utf-8")) if allow_p.exists() else {}
    base = json.loads(base_p.read_text(encoding="utf-8")) if base_p.exists() else {}
    known_p = ROOT / "tools" / "r51" / "pop_known.json"  # Run 51 lead: old faults a new fight path reaches (owner named): lanes t/q warn, never fail
    known = json.loads(known_p.read_text(encoding="utf-8")) if known_p.exists() else {}
    lines.append(f"  POP TABLE (worst per kind, 3 logs; bar {POP_BAR:.0f} px):")
    for k, v in sorted(worst.items(), key=lambda kv: -kv[1])[:16]:
        mark = ""
        if lane == "r":
            if v > POP_BAR and k not in allow:
                fails.append(f"pop {k} {v:.1f} px > {POP_BAR:.0f} (not in pop_allow.json)")
                mark = "  FAIL"
            elif v > POP_BAR:
                mark = "  allowed: " + str(allow[k])[:60]
        else:
            if k in known and k in base and v > float(base[k]) + POP_SLACK:
                warns.append(f"known old fault {k} {v:.1f} px (base {float(base[k]):.1f}): {str(known[k])[:80]}")
                mark = "  known: " + str(known[k])[:50]
            elif k in base and v > float(base[k]) + POP_SLACK:
                fails.append(f"pop {k} {v:.1f} px worse than main's {float(base[k]):.1f} (+{POP_SLACK:.0f})")
                mark = "  FAIL (base %.1f)" % float(base[k])
            elif k not in base and v > POP_BAR:
                warns.append(f"new kind {k} pops {v:.1f} px (> {POP_BAR:.0f}; lane R owns cuts)")
                mark = "  new kind"
            elif k in base:
                mark = "  (base %.1f)" % float(base[k])
        lines.append(f"    {k}: {v:.1f}{mark}")
    if write_base:
        base_p.write_text(json.dumps({k: round(v, 1) for k, v in sorted(worst.items())}, indent=1) + "\n", encoding="utf-8")
        lines.append(f"  pop baseline written: {base_p.relative_to(ROOT).as_posix()} ({len(worst)} kinds)")


# the room step walks with the lane's own Snow row ON (V's report 00:16: OFF never ran lane code)
LANE_ROWS = {"q": ["--f2.r54_fixes=on", "--f2.r54_ui=on"], "m": ["--f2.r54_move_fixes=on", "--f2.r54_gameplay=on"], "b": ["--f2.r54_boss_fixes=on", "--f2.r54_boss_polish=on"]}


def main() -> int:
    if len(sys.argv) < 2 or sys.argv[1] not in ("q", "m", "b", "lead"):
        print(__doc__)
        return 64
    lane = sys.argv[1]
    args = dict(a[2:].split("=", 1) for a in sys.argv[2:] if a.startswith("--") and "=" in a)
    flags = {a for a in sys.argv[2:] if a.startswith("--") and "=" not in a}
    os.environ.setdefault("CALAMITY_RUN_DIR", "r54")
    os.environ.setdefault("CALAMITY_USER_TAG", f"calamity-demo-3-r54{lane}")
    os.environ.setdefault("CALAMITY_GODOT_SLOT", "Local\\CalamityGodotR54" + lane.upper())
    from godot_slot import run_godot  # noqa: E402
    t0 = time.time()
    head = sh(["git", "rev-parse", "--short=8", "HEAD"], 30).stdout.strip()
    dirty = sh(["git", "status", "--porcelain", "--untracked-files=no"], 30).stdout.strip()
    lines = [f"LANE CHECK r54 {lane} at {head}{' (+uncommitted changes)' if dirty else ''} {time.strftime('%H:%M')}"]
    fails: list[str] = []
    warns: list[str] = []
    out = ROOT / "proofs" / "r54" / "lane_check"
    out.mkdir(parents=True, exist_ok=True)


    if lane == "lead" and (ROOT / "tools" / "r52" / "enemy_step.py").exists():  # Run 52: the enemy step (sheets, holds vs data ticks, alpha, palette, feet)
        es = subprocess.run([sys.executable, str(ROOT / "tools" / "r52" / "enemy_step.py"), "--quiet"], cwd=ROOT, capture_output=True, text=True, timeout=600)
        tail = (es.stdout.strip().splitlines() or ["-"])
        lines.append("  enemy step: " + tail[-1][:200])
        if es.returncode != 0:
            fails += ["enemy step: " + ln[:200] for ln in tail if ln.startswith("FAIL")][:12] or ["enemy step: exit %d %s" % (es.returncode, es.stderr.strip()[-200:])]
    if lane in ("q", "m", "b") and args.get("beat") and "--no-room" not in flags:  # Run 52: the room step: a capture-free beat walk (<= 5 min)
        rw = sh([sys.executable, str(ROOT / "tools/bots/walkthrough.py"), f"--build=lane{lane}_{head}", f"--start={args['beat']}", "--class=sword", "--nocap=1"] + LANE_ROWS.get(lane, []) + [
                 "--timeout=300", f"--max={args.get('max', '150')}"], 420)  # Run 52 W: a Snow beat at --max=280 needs > 300 s wall
        lgs = sorted((p for p in ROOT.joinpath("proofs").glob(f"r*/walk_lane{lane}_{head}_*/**/walk_log.json")), key=lambda q: q.stat().st_mtime)
        lgs += sorted((p for p in ROOT.joinpath("proofs").glob(f"r*/walk_lane{lane}_{head}_*/walk_log.json")), key=lambda q: q.stat().st_mtime)
        if not lgs:
            fails.append("room step: no walk log; " + rw.stdout[-300:])
        else:
            d = json.loads(lgs[-1].read_text(encoding="utf-8"))
            lines.append(f"  room step ({args['beat']}): {d['result']} in {d['seconds']} s")
            fails += [f"room step: {f}" for f in d["fails"] if "never reached the ending" not in f]
    if "--art" in flags and "--no-room" not in flags:  # REDTEAM 7: the art checks every head that touches art
        # V's report 00:16: `all` renders every space (> 600 s); the per-head step is the fast passes on the R53 layers + provenance;
        # `--art-all` runs the full set (Build 1 and the end, by the lead)
        r53_layers = [str(q) for q in sorted((ROOT / "art" / "arenas").rglob("*_r54*.png"))]
        steps = [["all", "--out", str(out / f"art_{head}")]] if "--art-all" in flags else ([["originality"] + r53_layers, ["density"] + r53_layers] if r53_layers else []) + [["provenance"]]
        for st in steps:
            try:
                ac = sh([sys.executable, str(ROOT / "tools/r18/art_checks.py")] + st, 1500 if st[0] == "all" else 400)
            except subprocess.TimeoutExpired:
                fails.append(f"art checks {st[0]}: timed out")
                continue
            lines.append(f"  art checks {st[0]}: " + ((ac.stdout.strip().splitlines() or ["-"])[-1])[:160])
            if ac.returncode != 0:
                fails.append("art checks %s: exit %d %s" % (st[0], ac.returncode, ac.stdout.strip()[-300:]))
    if args.get("observe"):  # REDTEAM 8: the observer walk vs the step-0 per-room worst frame
        ob = sh([sys.executable, str(ROOT / "tools/r54/walk_audit.py"), f"--build=obs{lane}_{head}", f"--start={args['observe']}", "--lean=1", "--timeout=300", "--max=200"], 420)
        base_p = ROOT / "tools/r53/room_base.json"
        aud = sorted(ROOT.joinpath("proofs").glob(f"r5*/w/obs{lane}_{head}_*/audit.jsonl"), key=lambda q: q.stat().st_mtime)
        if not aud:
            warns.append("observer: no audit; " + ob.stdout[-200:])
        else:
            worst: dict = {}
            for ln in aud[-1].read_text(encoding="utf-8", errors="replace").splitlines():
                try:
                    r = json.loads(ln)
                except json.JSONDecodeError:
                    continue
                if r.get("k") == "hitch":
                    worst[r.get("room", "?")] = max(worst.get(r.get("room", "?"), 0.0), float(r.get("ms", 0)))
            base = json.loads(base_p.read_text(encoding="utf-8")) if base_p.exists() else {}
            for room, ms in sorted(worst.items()):
                b = float(base.get(room, 0) or 0)
                lines.append(f"  observer {room}: worst {ms:.0f} ms (base {b:.0f})")
                if b > 0 and ms > b * 1.15:
                    warns.append(f"observer {room}: worst frame {ms:.0f} ms > base {b:.0f} x1.15 (fails only on 2 of 2 walks: run it again)")
    if lane == "q":
        for t in ("r32_p_float_gate_test", "r32_l_no_popin_test", "r45_w_float_test"):
            if t not in args.get("tests", ""):
                args["tests"] = (args.get("tests", "") + "," + t).strip(",")

    if "--hall" in flags:
        r = sh([sys.executable, str(ROOT / "tools/bots/walkthrough.py"), f"--build=lane{lane}_hall", "--start=desire_1", "--class=sword", "--lean=1",
                "--timeout=300", "--max=120"], 420)
        cands = sorted((ROOT / "proofs" / "r54").glob(f"walk_lane{lane}_hall_*"), key=lambda q: q.stat().st_mtime)
        lg = (cands[-1] / "desire_1" / "walk_log.json") if cands else None
        if not lg or not lg.exists():
            fails.append("hall walk: no log; " + r.stdout[-300:])
        else:
            d = json.loads(lg.read_text(encoding="utf-8"))
            lines.append(f"  hall walk: {d['result']} in {d['seconds']} s, overlaps {d.get('overlaps', 0)}")
            fails += [f"hall walk: {f}" for f in d["fails"] if "never reached the ending" not in f]

    if lane == "q" and "--ui" in flags:  # Run 54: the UI probe (tools/r54q/ui_probe.tscn; the lead's stub until lane Q fills it): a still per screen, no SCRIPT ERROR
        up = run_godot(["--path", str(ROOT), "--resolution", "640x360", "--windowed", "--audio-driver", "Dummy", "--fixed-fps", "60", "res://tools/r54q/ui_probe.tscn", "--", f"--out={out / ('ui_' + head)}"], timeout_s=280)
        uerrs = [ln for ln in up.stdout.splitlines() if "SCRIPT ERROR" in ln or "Parse Error" in ln]
        res = [ln for ln in up.stdout.splitlines() if ln.startswith("UI_PROBE")]
        lines.append("  ui probe: " + (res[-1][:200] if res else "no UI_PROBE line"))
        if uerrs or not res or "FAIL" in res[-1]:
            fails.append("ui probe: " + (uerrs[0][:200] if uerrs else (res[-1][:200] if res else "no result line; exit %s" % up.returncode)))

    if "--no-suites" not in flags:
        from run_suite import run_suite  # noqa: E402
        suites = sorted(p.stem for p in (ROOT / "tests").glob(f"r54_{lane}_*test.gd"))
        suites += [s for s in args.get("tests", "").split(",") if s and s not in suites]
        for s in suites:
            ok, st, bad = run_suite(s, 560)
            lines.append(f"  suite {s}: {'PASS' if ok else 'FAIL'} ({st})")
            if not ok:
                fails.append(f"suite {s}: " + " | ".join(bad[:4]))
        if not suites:
            warns.append(f"no tests/r54_{lane}_*_test.gd suites yet: add one per feature")

    if "--bot" in flags:  # Run 51: opt-in only (RED TEAM: 10 fights cost ~8 min every head); T runs its 60-fight batches by hand
        rb = subprocess.run([sys.executable, str(ROOT / "tools" / "r50t" / "batch.py"), "--bot=person", "--fights=10", "--tele=on"], capture_output=True, text=True, timeout=1500)
        lines.append("  person batch (10 fights, R50 TELEGRAPHS ON):")
        lines += ["    " + ln for ln in rb.stdout.strip().splitlines()[-14:]]
        if rb.returncode != 0:
            fails.append("person batch: exit %d %s" % (rb.returncode, rb.stderr.strip()[-200:]))
    verdict = "GREEN" if not fails else "RED"
    lines.append(f"RESULT {verdict}: {len(fails)} fails, {len(warns)} warnings, {int(time.time() - t0)} s")
    lines += ["  FAIL " + f for f in fails] + ["  warn " + w for w in warns]
    (out / f"{lane}_{head}.txt").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("\n".join(lines))
    return 0 if verdict == "GREEN" else 1


if __name__ == "__main__":
    raise SystemExit(main())
