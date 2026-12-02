#!/usr/bin/env python3
"""Run 56 lead (step 0): writes tools/r56/merge.py, lane_check_r56.py, suites.py, walk_audit.py, build_walks.py, sweep.py and flip.py
from Run 55's tools in tools/r55/. Every replacement is asserted to hit exactly the expected number of sites (Run 22 lesson 1).
Run once on main: python tools/r56/gen_tools.py   (re-runnable: it only reads tools/r55/ and overwrites tools/r56/; never touches slow_film.py)
Not carried over: tools/r55/crawl.py and gen_off_test.py (not asked for this run).
"""
from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def rep(s: str, old: str, new: str, n: int = 1) -> str:
    assert s.count(old) == n, f"expected {n} site(s) of {old!r}, found {s.count(old)}"
    return s.replace(old, new)


def cut(s: str, start: str, end: str) -> str:
    """Delete from the line `start` up to (not including) the line `end`; each marker must be a unique site."""
    assert s.count(start) == 1, f"cut start {start!r}: {s.count(start)} site(s)"
    assert s.count(end) == 1, f"cut end {end!r}: {s.count(end)} site(s)"
    a, b = s.index(start), s.index(end)
    assert a < b, "cut markers out of order"
    return s[:a] + s[b:]


def read(name: str) -> str:
    return (ROOT / "tools/r55" / name).read_text(encoding="utf-8")


def write(name: str, s: str) -> None:
    (ROOT / "tools/r56" / name).write_text(s, encoding="utf-8", newline="\n")


# Run 56: the first ten minutes (home, town, training yard, the start of the Forest) + the walk's own files, hunks only vs v3-r55-final
HUNKED_R55_FILES = ["rooms/story/training.gd", "rooms/story/home28.gd", "rooms/story/town.gd", "game/fx/r31_places.gd", "game/ui/hint_table.gd",
                    "game/ui/input_prompts.gd", "game/story/foot_caps.gd", "tools/bots/walkthrough.gd", "tools/bots/walkthrough.py",
                    "game/world/forest/forest_level.gd"]


def gen_merge() -> None:
    for f in HUNKED_R55_FILES:
        assert (ROOT / f).exists(), f"HUNKED_R55: {f} does not exist"
    s = read("merge.py")
    s = rep(s, '"""Run 55 lead (from tools/r54/merge.py;',
            '"""Run 56 lead (from tools/r55/merge.py; adds HUNKED_R55 = HUNKED_R54 + the first ten minutes (training, home28, town, r31_places, hint_table, input_prompts, foot_caps, '
            'forest_level) and the walk (walkthrough.gd/.py) vs v3-r55-final, BEGIN/END += # R56 / # R56T / # R56B / # R56A / # R56P (matched as a SUBSTRING of a line); '
            'a file that did not exist at v3-r55-final is open). Run 55 lead (from tools/r54/merge.py;')
    s = rep(s, '  python tools/r55/merge.py <sha> "<message>" [--no-import] [--atlas-too]', '  python tools/r56/merge.py <sha> "<message>" [--no-import] [--atlas-too]')
    s = rep(s, '  python tools/r55/merge.py --guard', '  python tools/r56/merge.py --guard')
    s = rep(s, '  python tools/r55/merge.py --atlas ', '  python tools/r56/merge.py --atlas ')
    old_begin = 'BEGIN = ("# R47 begin", "# R48 begin", "# R49 begin", "# R50 begin", "# R51 begin", "# R52 begin", "# R53 begin", "# R54 begin", "# R55 begin", "# R55A begin", "# R55N begin", "# R55D begin")'
    new_begin = ('# Run 56: the same + the first ten minutes of the game and the walk, hunks only vs v3-r55-final\n'
                 'HUNKED_R55 = list(HUNKED_R54) + [' + ", ".join('"%s"' % f for f in HUNKED_R55_FILES) + ']\n'
                 'BEGIN = ("# R47 begin", "# R48 begin", "# R49 begin", "# R50 begin", "# R51 begin", "# R52 begin", "# R53 begin", "# R54 begin", "# R55 begin", "# R55A begin", "# R55N begin", "# R55D begin", '
                 '"# R56 begin", "# R56T begin", "# R56B begin", "# R56A begin", "# R56P begin")')
    s = rep(s, old_begin, new_begin)
    s = rep(s, 'END = ("# R47 end", "# R48 end", "# R49 end", "# R50 end", "# R51 end", "# R52 end", "# R53 end", "# R54 end", "# R55 end", "# R55A end", "# R55N end", "# R55D end")',
            'END = ("# R47 end", "# R48 end", "# R49 end", "# R50 end", "# R51 end", "# R52 end", "# R53 end", "# R54 end", "# R55 end", "# R55A end", "# R55N end", "# R55D end", '
            '"# R56 end", "# R56T end", "# R56B end", "# R56A end", "# R56P end")')
    r54_pairs = '    pairs += [("v3-r54-final", n) for n in git("diff", "--name-only", "v3-r54-final", "--", *HUNKED_R54).stdout.split()]\n'
    s = rep(s, r54_pairs, r54_pairs + '    pairs += [("v3-r55-final", n) for n in git("diff", "--name-only", "v3-r55-final", "--", *HUNKED_R55).stdout.split()]\n')
    r54_skip = '            continue  # Run 55: a file new since v3-r54-final is its lane\'s own\n'
    s = rep(s, r54_skip, r54_skip + '        if base == "v3-r55-final" and git("cat-file", "-e", "%s:%s" % (base, n), check=False).returncode != 0:\n'
                                    '            continue  # Run 56: a file new since v3-r55-final is its lane\'s own\n')
    s = rep(s, "outside '# R47-R55 begin/end'", "outside '# R47-R56 begin/end'")
    s = rep(s, 'dest = ROOT / "_to_delete" / "r55" / "merge_blockers"', 'dest = ROOT / "_to_delete" / "r56" / "merge_blockers"')
    s = rep(s, 'print("GUARD (R55): "', 'print("GUARD (R56): "', 2)
    s = rep(s, r'CALAMITY_RUN_DIR="r55", CALAMITY_GODOT_SLOT="Local\\CalamityGodotR55Import"', r'CALAMITY_RUN_DIR="r56", CALAMITY_GODOT_SLOT="Local\\CalamityGodotR56Import"')
    s = rep(s, 'full = msg + "\\n\\nCo-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>"', 'full = msg + "\\n\\nCo-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>"')  # unchanged: asserts the line is there
    write("merge.py", s)


OFF_GROUP = ["r52_w_warm_test", "r52_e_off_test", "r52_w_off_test", "r53_off_test", "r54_off_test", "r55_off_test", "r56_off_test", "r52_e_data_test"]


def gen_lane_check() -> None:
    s = read("lane_check_r55.py")
    old_head = '''"""Run 55 lead: tools/r54/lane_check_r54.py for lanes a|n|d|lead (a = enemy animation, n = new enemies, d = attack sets + world art). Two foreground calls before every head:
  python tools/r55/lane_check_r55.py <a|n|d> --no-suites --beat=<beat> [--hall] [--art]   (the room step with the lane's rows ON, <= 5 min)
  python tools/r55/lane_check_r55.py <a|n|d> --no-room --tests=r55_off_test,<your grep hits>   (suites tests/r55_<lane>_*test.gd + --tests=, <= 8 min)
'''
    new_head = '''"""Run 56 lead: tools/r55/lane_check_r55.py for lanes t|b|a|p|lead (t = tutorial + ghost + recap, b = backgrounds, a = animation, p = asset polish in the Snow / Wasteland / Forest rooms). Two foreground calls before every head:
  python tools/r56/lane_check_r56.py <t|b|a|p> --no-suites [--walk=first10|begin] [--beat=<beat>] [--rows=<row,row>] [--art] [--hall]   (the walk step with the lane's rows ON)
  python tools/r56/lane_check_r56.py <t|b|a|p> --no-room [--off] [--tests=<your grep hits>]   (suites tests/r56_<lane>_*test.gd + --tests=; --off: the OFF proofs in one process)
  python tools/r56/lane_check_r56.py lead [--no-room]   (tests/r56_lead_*test.gd + the OFF proofs in one process: %s)
The walk step (--walk=): first10 (default for t, b, a, lead) = tools/bots/walkthrough.py --start=title --stop_at=<STOP_AT> --max=480 --lean=1 --class=sword (the walk's
default DAMAGE x10); begin (default for p) = the whole BEGIN walk (--max=1700, no stop_at, ~30 min wall: run it detached-safe, it is foreground here);
lane p with --beat=<snow_*|wasteland_*|forest_*> instead runs Run 55's capture-free room step from that beat (--nocap=1, --max=150, <= 7 min).
--f2.<row>=on for the lane's rows (--rows= overrides them; --rows= empty = no row ON). It fails on the walk's own fails (overlaps, debug text, placeholders, dotted lines, tick rows, stuck, holds,
SCRIPT ERRORs), on not reaching STOP_AT (first10); it prints the ASSIST count (each ASSIST is a defect row: a warning here), the overlap / placeholder counts and the worst frame per context.
--art: also tools/r18/art_checks.py all --out proofs/r56/<lane>/art_checks/<head> + the reminder: check.ps1 -Smoke GREEN before an art head (this check skips pixel_lint).
Kept from Run 55 for lane p only: the --beat= room step, lane d's float / pop-in suites (they ride on lane b now).
Run 55 header: tools/r54/lane_check_r54.py for lanes a|n|d|lead (a = enemy animation, n = new enemies, d = attack sets + world art). Two foreground calls before every head:
  python tools/r55/lane_check_r55.py <a|n|d> --no-suites --beat=<beat> [--hall] [--art]   (the room step with the lane's rows ON, <= 5 min)
  python tools/r55/lane_check_r55.py <a|n|d> --no-room --tests=r55_off_test,<your grep hits>   (suites tests/r55_<lane>_*test.gd + --tests=, <= 8 min)
''' % ",".join(OFF_GROUP)
    s = rep(s, old_head, new_head)
    s = rep(s, '# the room step walks with the lane\'s own Snow row ON (V\'s report 00:16: OFF never ran lane code)\n'
               'LANE_ROWS = {"a": ["--f2.r55_enemy_anim=on"], "n": ["--f2.r55_new_enemies=on"], "d": ["--f2.r55_attack_sets=on", "--f2.r55_world_art=on"]}',
            '# the walk step walks with the lane\'s own rows ON (V\'s report 00:16: OFF never ran lane code); --rows=<row,row> overrides them\n'
            'LANE_ROWS = {"t": ["r56_tutorial", "r56_ghost", "r56_recap"], "b": ["r56_backgrounds"], "a": ["r56_anim"], "p": ["r56_assets"], "lead": []}\n'
            'STOP_AT = "forest:s5"  # Run 56: the BEGIN walk stops when it enters this context (the lead tunes it: the end of the first ten minutes)\n'
            'WALK_MAX = "480"\n'
            'OFF_GROUP = [' + ", ".join('"%s"' % t for t in OFF_GROUP) + ']  # one process, the warm suite first (the order matters)')
    s = rep(s, 'sys.argv[1] not in ("a", "n", "d", "lead")', 'sys.argv[1] not in ("t", "b", "a", "p", "lead")')
    s = rep(s, 'os.environ.setdefault("CALAMITY_RUN_DIR", "r55")', 'os.environ.setdefault("CALAMITY_RUN_DIR", "r56")')
    s = rep(s, 'f"calamity-demo-3-r55{lane}"', 'f"calamity-demo-3-r56{lane}"')
    s = rep(s, r'"Local\\CalamityGodotR55" + lane.upper()', r'"Local\\CalamityGodotR56" + lane.upper()')
    s = rep(s, 'LANE CHECK r55 {lane}', 'LANE CHECK r56 {lane}')
    s = rep(s, 'out = ROOT / "proofs" / "r55" / "lane_check"', 'out = ROOT / "proofs" / "r56" / "lane_check"')
    # the walk step replaces Run 55's --beat= room step (Snow / Wasteland beats): BEGIN from the title, stopped at STOP_AT
    old_room = '''    if lane in ("a", "n", "d") and args.get("beat") and "--no-room" not in flags:  # Run 52: the room step: a capture-free beat walk (<= 5 min)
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
'''
    new_room = '''    walk = args.get("walk", "begin" if lane == "p" else "first10")
    if lane == "p" and args.get("beat") and "--no-room" not in flags:  # Run 55's room step (kept for lane p): a capture-free beat walk (<= 7 min)
        rows = [r for r in args["rows"].split(",") if r] if "rows" in args else LANE_ROWS.get(lane, [])
        rw = sh([sys.executable, str(ROOT / "tools/bots/walkthrough.py"), f"--build=lane{lane}_{head}", f"--start={args['beat']}", "--class=sword", "--nocap=1"] + [f"--f2.{r}=on" for r in rows] + [
                 "--timeout=300", f"--max={args.get('max', '150')}"], 420)  # Run 52 W: a Snow beat at --max=280 needs > 300 s wall
        lgs = sorted((p for p in ROOT.joinpath("proofs").glob(f"r*/walk_lane{lane}_{head}_*/**/walk_log.json")), key=lambda q: q.stat().st_mtime)
        lgs += sorted((p for p in ROOT.joinpath("proofs").glob(f"r*/walk_lane{lane}_{head}_*/walk_log.json")), key=lambda q: q.stat().st_mtime)
        if not lgs:
            fails.append("room step: no walk log; " + rw.stdout[-300:])
        else:
            d = json.loads(lgs[-1].read_text(encoding="utf-8"))
            assists = [str(e.get("what", "")) for e in d.get("timeline", []) if "ASSIST" in str(e.get("what", ""))]
            lines.append(f"  room step ({args['beat']}, rows ON: {', '.join(rows) or '(none)'}): {d['result']} in {d['seconds']} s, overlaps {d.get('overlaps', 0)}, ASSIST {len(assists)}")
            fails += [f"room step: {f}" for f in d["fails"] if "never reached the ending" not in f]
            warns += [f"walk ASSIST (a defect row): {a[:160]}" for a in assists]
    elif "--no-room" not in flags:  # Run 56: the walk step: BEGIN from the title, lean, DAMAGE x10; first10 stops at STOP_AT, begin plays it whole
        assert walk in ("first10", "begin"), f"--walk={walk}: first10 or begin"
        rows = [r for r in args["rows"].split(",") if r] if "rows" in args else LANE_ROWS.get(lane, [])
        stop_at = args.get("stop_at", STOP_AT) if walk == "first10" else ""
        mx, wall = (args.get("max", WALK_MAX), 600) if walk == "first10" else (args.get("max", "1700"), 1850)
        t_walk = time.time()
        try:
            rw = sh([sys.executable, str(ROOT / "tools/bots/walkthrough.py"), f"--build=lane{lane}_{head}", "--start=title", "--class=sword", "--lean=1",
                     f"--max={mx}", f"--timeout={wall}"] + ([f"--stop_at={stop_at}"] if stop_at else []) + [f"--f2.{r}=on" for r in rows], wall + 120)
            rw_out = rw.stdout
        except subprocess.TimeoutExpired:
            rw_out = f"(walkthrough.py timed out at {wall + 120} s)"
        lines.append(f"  walk step ({walk}): title -> {stop_at or 'the end of BEGIN'}, rows ON: {', '.join(rows) or '(none)'}, {int(time.time() - t_walk)} s wall")
        lgs = sorted((p for p in ROOT.joinpath("proofs").glob(f"r56/walk_lane{lane}_{head}_*/walk_log.json")), key=lambda q: q.stat().st_mtime)
        if not lgs or lgs[-1].stat().st_mtime < t_walk:
            fails.append("walk step: no walk log from this run; " + rw_out[-300:])
        else:
            d = json.loads(lgs[-1].read_text(encoding="utf-8"))
            tl = [str(e.get("what", "")) for e in d.get("timeline", [])]
            assists = [w for w in tl if "ASSIST" in w] + [f"trials {a}" for a in d.get("trials_assists", [])]
            reached = any(w.startswith("stop_at: entered") for w in tl) or not stop_at
            lines.append(f"  walk step: {d['result']} in {d['seconds']} s game, overlaps {d.get('overlaps', 0)}, placeholders {len(d.get('placeholders', {}) or {})}, "
                         f"ASSIST {len(assists)}, stop_at {'reached' if reached else 'NOT reached'} ({lgs[-1].parent.relative_to(ROOT).as_posix()})")
            fails += [f"walk step: {f}" for f in d["fails"] if "never reached the ending" not in f]  # BEGIN walks stop at the Hall's gate (GG, Run 29)
            if not reached:
                fails.append(f"walk step: never entered {stop_at} (the walk did not cover the lane's ten minutes)")
            warns += [f"walk ASSIST (a defect row): {a[:160]}" for a in assists]
            perf = d.get("perf_uncapped_incl_captures", {}) or {}
            for ctx, p in sorted(perf.items(), key=lambda kv: -float(kv[1].get("max_ms", 0)))[:4]:
                lines.append(f"    worst frame {ctx}: {float(p.get('max_ms', 0)):.0f} ms (p95 {float(p.get('p95_ms', 0)):.0f}, {p.get('frames', 0)} frames)")
'''
    s = rep(s, old_room, new_room)
    # the art step: the whole art_checks set into proofs/r56/<lane>/art_checks/<head>, and ONE reminder line (the lane check skips pixel_lint)
    old_art = s[s.index('    if "--art" in flags and "--no-room" not in flags:'):s.index('    if args.get("observe"):')]
    assert s.count(old_art) == 1 and 'r55_layers' in old_art and old_art.count("\n") == 15, old_art
    new_art = '''    if "--art" in flags and "--no-room" not in flags:  # REDTEAM 7: the art checks every head that touches art
        lines.append("  art head: run powershell -NoProfile -ExecutionPolicy Bypass -File tools\\\\check.ps1 -Smoke GREEN before it is a head (the lane check skips pixel_lint)")
        art_out = ROOT / "proofs" / "r56" / lane / "art_checks" / head
        art_out.mkdir(parents=True, exist_ok=True)
        try:  # Run 55 V: `all` renders every space (> 600 s)
            ac = sh([sys.executable, str(ROOT / "tools/r18/art_checks.py"), "all", "--out", str(art_out)], 1500)
            lines.append("  art checks all: " + ((ac.stdout.strip().splitlines() or ["-"])[-1])[:160] + f" ({art_out.relative_to(ROOT).as_posix()})")
            if ac.returncode != 0:
                fails.append("art checks all: exit %d %s" % (ac.returncode, ac.stdout.strip()[-300:]))
        except subprocess.TimeoutExpired:
            fails.append("art checks all: timed out (1500 s)")
'''
    s = s.replace(old_art, new_art)
    s = rep(s, 'str(ROOT / "tools/r55/walk_audit.py")', 'str(ROOT / "tools/r56/walk_audit.py")')
    s = rep(s, '    if lane == "d":  # Run 55: the float / pop-in suites ride on lane d (world art + attack sets); lane q does not exist this run\n',
            '    if lane == "b":  # Run 56: the float / pop-in suites ride on lane b (backgrounds); lane d does not exist this run\n')
    s = rep(s, '(ROOT / "proofs" / "r55").glob(f"walk_lane{lane}_hall_*")', '(ROOT / "proofs" / "r56").glob(f"walk_lane{lane}_hall_*")')
    s = rep(s, 'glob(f"r55_{lane}_*test.gd")', 'glob(f"r56_{lane}_*test.gd")')
    s = rep(s, 'no tests/r55_{lane}_*_test.gd suites yet', 'no tests/r56_{lane}_*_test.gd suites yet')
    # the OFF proofs: one process, the warm suite first (lead always; a lane with --off), through tools/r56/suites.py (it parses the failure count as a number)
    old_bot = '    if "--bot" in flags:  # Run 51: opt-in only'
    s = rep(s, old_bot, '''    if "--no-suites" not in flags and (lane == "lead" or "--off" in flags):  # Run 56: the OFF proofs in ONE process after the warm suite
        have = [t for t in OFF_GROUP if (ROOT / "tests" / f"{t}.gd").exists()]
        miss = [t for t in OFF_GROUP if t not in have]
        if miss:
            warns.append("OFF group: missing " + ", ".join(miss))
        try:
            og = sh([sys.executable, str(ROOT / "tools/r56/suites.py"), ",".join(have), "--timeout=900"], 1000)
            og_out = og.stdout.strip().splitlines()
            ok = og.returncode == 0
        except subprocess.TimeoutExpired:
            og_out, ok = ["timed out (1000 s)"], False
        lines.append(f"  OFF group ({len(have)} suites, one process): " + (og_out[0][:200] if og_out else "-"))
        if not ok:
            fails += ["OFF group: " + ln.strip()[:200] for ln in og_out[:12]] or ["OFF group: no output"]
''' + old_bot)
    write("lane_check_r56.py", s)


def gen_suites() -> None:
    s = read("suites.py")
    s = rep(s, '"""Run 55 lead (from tools/r54/suites.py): gdUnit4 suites through godot_slot.', '"""Run 56 lead (from tools/r55/suites.py): gdUnit4 suites through godot_slot.')
    s = rep(s, 'python tools/r55/suites.py r55_lead_wiring_test r52_w_warm_test,r55_off_test [--timeout=560]', 'python tools/r56/suites.py r56_lead_wiring_test r52_w_warm_test,r56_off_test [--timeout=560]')
    s = rep(s, 'proofs/r55/suites/<first>.txt', 'proofs/r56/suites/<first>.txt')
    s = rep(s, '_LANE = ROOT.name.rsplit("-r55", 1)[1] if "-r55" in ROOT.name else "lead"', '_LANE = ROOT.name.rsplit("-r56", 1)[1] if "-r56" in ROOT.name else "lead"')
    s = rep(s, 'os.environ.setdefault("CALAMITY_RUN_DIR", "r55")', 'os.environ.setdefault("CALAMITY_RUN_DIR", "r56")')
    s = rep(s, '"calamity-demo-3-r55" + _LANE', '"calamity-demo-3-r56" + _LANE')
    s = rep(s, r'r"Local\CalamityGodotR55" + _LANE.capitalize()', r'r"Local\CalamityGodotR56" + _LANE.capitalize()')
    s = rep(s, 'out = ROOT / "proofs" / "r55" / "suites"', 'out = ROOT / "proofs" / "r56" / "suites"')
    write("suites.py", s)


def gen_walk_audit() -> None:
    s = read("walk_audit.py")
    s = rep(s, '# Run 55 lead (from tools/r54/walk_audit.py): the run number moved to r55',
            '# Run 56 lead (from tools/r55/walk_audit.py): the run number moved to r56 (out dir proofs/r56/w, user folder calamity-demo-3-r56<lane>, slot CalamityGodotR56<Lane>; a worktree named ...-r56<lane> is that lane, main = Lead).\n'
            '# Run 55 lead (from tools/r54/walk_audit.py): the run number moved to r55')
    s = rep(s, '  python tools/r55/walk_audit.py --build=', '  python tools/r56/walk_audit.py --build=')
    s = rep(s, 'Output: proofs/r55/w/<build>_<hash>/', 'Output: proofs/r56/w/<build>_<hash>/')
    s = rep(s, 'os.environ.setdefault("CALAMITY_RUN_DIR", "r55")', 'os.environ.setdefault("CALAMITY_RUN_DIR", "r56")')
    s = rep(s, '_LANE = ROOT.name.rsplit("-r55", 1)[1] if "-r55" in ROOT.name else "lead"', '_LANE = ROOT.name.rsplit("-r56", 1)[1] if "-r56" in ROOT.name else "lead"')
    s = rep(s, '"calamity-demo-3-r55" + _LANE', '"calamity-demo-3-r56" + _LANE')
    s = rep(s, r'"Local\\CalamityGodotR55" + _LANE.capitalize()', r'"Local\\CalamityGodotR56" + _LANE.capitalize()')
    s = rep(s, 'out = ROOT / "proofs" / "r55" / "w" / f"{build}_{head}"', 'out = ROOT / "proofs" / "r56" / "w" / f"{build}_{head}"')
    write("walk_audit.py", s)


def gen_build_walks() -> None:
    s = read("build_walks.py")
    s = rep(s, '"""Run 55 lead (from tools/r54/build_walks.py): a build\'s walks,', '"""Run 56 lead (from tools/r55/build_walks.py): a build\'s walks,')
    s = rep(s, 'python tools/r55/build_walks.py --root=C:/Users/gaige/calamity-demo-3-ci --tag=b1 --walks=import,begin,hall,den,trials [--rows=r55_attack_sets,r55_enemy_anim,r55_new_enemies]',
            'python tools/r56/build_walks.py --root=C:/Users/gaige/calamity-demo-3-ci --tag=b1 --walks=import,begin,hall,den,trials [--rows=r56_tutorial,r56_ghost,r56_recap,r56_backgrounds,r56_anim,r56_assets]')
    s = rep(s, 'Writes <main>/proofs/r55/walks/<tag>.txt', 'Writes <main>/proofs/r56/walks/<tag>.txt')
    s = rep(s, 'out = MAIN / "proofs" / "r55" / "walks"', 'out = MAIN / "proofs" / "r56" / "walks"')
    s = rep(s, 'env["CALAMITY_RUN_DIR"] = "r55"', 'env["CALAMITY_RUN_DIR"] = "r56"')
    s = rep(s, 'env["CALAMITY_USER_TAG"] = "calamity-demo-3-r55" + args.get("slot", "walk").lower()', 'env["CALAMITY_USER_TAG"] = "calamity-demo-3-r56" + args.get("slot", "walk").lower()')
    s = rep(s, r'env["CALAMITY_GODOT_SLOT"] = r"Local\CalamityGodotR55" + args.get("slot", "Walk")', r'env["CALAMITY_GODOT_SLOT"] = r"Local\CalamityGodotR56" + args.get("slot", "Walk")')
    write("build_walks.py", s)


def gen_sweep() -> None:
    s = read("sweep.py")
    s = rep(s, '"""Run 55 lead (from tools/r54/sweep.py): a suite sweep', '"""Run 56 lead (from tools/r55/sweep.py): a suite sweep')
    s = rep(s, 'python tools/r55/sweep.py --root=', 'python tools/r56/sweep.py --root=')
    s = rep(s, 'through <root>/tools/r55/suites.py; writes', 'through <root>/tools/r56/suites.py; writes')
    s = rep(s, '<main>/proofs/r55/sweep_<tag>_result.txt', '<main>/proofs/r56/sweep_<tag>_result.txt')
    s = rep(s, 'env["CALAMITY_RUN_DIR"] = "r55"', 'env["CALAMITY_RUN_DIR"] = "r56"')
    s = rep(s, 'env["CALAMITY_USER_TAG"] = "calamity-demo-3-r55sweep" + tag', 'env["CALAMITY_USER_TAG"] = "calamity-demo-3-r56sweep" + tag')
    s = rep(s, r'env["CALAMITY_GODOT_SLOT"] = r"Local\CalamityGodotR55Sweep" + tag', r'env["CALAMITY_GODOT_SLOT"] = r"Local\CalamityGodotR56Sweep" + tag')
    s = rep(s, 'out = MAIN / "proofs" / "r55" / f"sweep_{tag}_result.txt"', 'out = MAIN / "proofs" / "r56" / f"sweep_{tag}_result.txt"')
    s = rep(s, 'str(root / "tools" / "r55" / "suites.py")', 'str(root / "tools" / "r56" / "suites.py")')
    # the wrong-commit refusal stays (Run 55 02:50: a whole sweep ran on the old commit)
    s = rep(s, '    if at != head:\n        print(f"SWEEP ABORT: {root.name} is at {at[:9]}, main is {head[:9]}', '    if at != head:\n        print(f"SWEEP ABORT: {root.name} is at {at[:9]}, main is {head[:9]}')  # unchanged: asserts it is there
    write("sweep.py", s)


R56_ROWS = ["r56_tutorial", "r56_ghost", "r56_recap", "r56_backgrounds", "r56_anim", "r56_assets"]


def gen_flip() -> None:
    s = read("flip.py")
    s = rep(s, '"""Run 55 lead (from tools/r54/flip.py): flip R55 rows ON or OFF by default, with MIGRATIONS[18] and SAVE_VERSION 18 kept in step (tests/r55_lead_migration_test.gd).',
            '"""Run 56 lead (from tools/r55/flip.py): flip R56 rows ON or OFF by default, with MIGRATIONS[19] and SAVE_VERSION 19 kept in step (tests/r56_lead_migration_test.gd).')
    s = rep(s, '  python tools/r55/flip.py on r55_attack_sets r55_enemy_anim "<why: the look, the walks>"', '  python tools/r56/flip.py on r56_tutorial r56_ghost "<why: the look, the walks>"')
    s = rep(s, '  python tools/r55/flip.py off r55_attack_sets "<why>"', '  python tools/r56/flip.py off r56_tutorial "<why>"')
    s = rep(s, 'One site per replace (asserted). R55 WORLD ART and R55 BEGIN never flip here (a new look merges OFF until it passes the lead\'s eye beside the last build GG saw; BEGIN = the showcase).',
            'One site per replace (asserted). Only the six R56 rows flip here: %s (a new look merges OFF until it passes the lead\'s eye beside the last build GG saw).' % ", ".join(R56_ROWS))
    s = rep(s, 'NEVER = {"r55_world_art", "r55_begin"}', 'NEVER: set[str] = set()\nR56_ROWS = {' + ", ".join('"%s"' % r for r in R56_ROWS) + '}')
    s = rep(s, '''    mode, rows, why = sys.argv[1], [a for a in sys.argv[2:-1]], sys.argv[-1]
    assert mode in ("on", "off") and rows and not (set(rows) & NEVER), "usage: flip.py on|off <row...> \\"<why>\\""
''', '''    if len(sys.argv) < 4 or sys.argv[1] not in ("on", "off"):
        print(__doc__)
        return 64
    mode, rows, why = sys.argv[1], [a for a in sys.argv[2:-1]], sys.argv[-1]
    assert mode in ("on", "off") and rows and not (set(rows) & NEVER) and set(rows) <= R56_ROWS, "usage: flip.py on|off <r56 row...> \\"<why>\\""
''')
    s = rep(s, '"const %s_DEFAULT: bool = %s  # Run 55 lead: %s"', '"const %s_DEFAULT: bool = %s  # Run 56 lead: %s"')
    s = rep(s, '    m18 = re.search(r", 18: \\{([^}]*)\\}", s)\n    cur = [e.strip() for e in m18.group(1).split(", &") if e.strip()] if m18 else []\n',
            '    m19 = re.search(r", 19: \\{([^}]*)\\}", s)\n    cur = [e.strip() for e in m19.group(1).split(", &") if e.strip()] if m19 else []\n')
    s = rep(s, 'entry = ", 18: {%s}" % ', 'entry = ", 19: {%s}" % ')
    s = rep(s, '''    if m18:
        assert s.count(m18.group(0)) == 1
        s = s.replace(m18.group(0), entry)
    else:
        tail = '&"r54_enemies": [false, true]}}'
        assert s.count(tail) == 1
        s = s.replace(tail, '&"r54_enemies": [false, true]}%s}' % entry)
''', '''    if m19:
        assert s.count(m19.group(0)) == 1
        s = s.replace(m19.group(0), entry)
    else:
        tail = '&"r55_new_enemies": [false, true]}}'
        assert s.count(tail) == 1
        s = s.replace(tail, '&"r55_new_enemies": [false, true]}%s}' % entry)
''')
    s = rep(s, '''    if old[0] == "17" and ids:
        s = s.replace("const SAVE_VERSION: int = 17  # ", "const SAVE_VERSION: int = 18  # Run 55: 18 = the R55 rows the lead turned ON; ", 1)
''', '''    if old[0] == "18" and ids:
        s = s.replace("const SAVE_VERSION: int = 18  # ", "const SAVE_VERSION: int = 19  # Run 56: 19 = the R56 rows the lead turned ON; ", 1)
''')
    s = rep(s, 'print("flip %s: %s; MIGRATIONS[18] = %s"', 'print("flip %s: %s; MIGRATIONS[19] = %s"')
    write("flip.py", s)


if __name__ == "__main__":
    (ROOT / "tools" / "r56").mkdir(exist_ok=True)
    gen_merge()
    gen_lane_check()
    gen_suites()
    gen_walk_audit()
    gen_build_walks()
    gen_sweep()
    gen_flip()
    print("wrote tools/r56/merge.py, lane_check_r56.py, suites.py, walk_audit.py, build_walks.py, sweep.py, flip.py")
