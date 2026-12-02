#!/usr/bin/env python3
"""Run 57 lead (step 0.6): writes tools/r57/merge.py, lane_check_r57.py, suites.py, walk_audit.py, build_walks.py, sweep.py and flip.py
from Run 56's tools in tools/r56/. Every replacement is asserted to hit exactly the expected number of sites (Run 22 lesson 1).
Run once on main: python tools/r57/gen_tools.py   (re-runnable: it only reads tools/r56/ and overwrites those seven files in tools/r57/;
never touches eye_baseline.py, gen_off_test.py or step0_hunks.py).
"""
from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def rep(s: str, old: str, new: str, n: int = 1) -> str:
    assert s.count(old) == n, f"expected {n} site(s) of {old!r}, found {s.count(old)}"
    return s.replace(old, new)


def between(s: str, start: str, end: str, new: str) -> str:
    """Replace from `start` up to (not including) `end`; each marker must be a unique site."""
    assert s.count(start) == 1, f"start {start!r}: {s.count(start)} site(s)"
    assert s.count(end) == 1, f"end {end!r}: {s.count(end)} site(s)"
    a, b = s.index(start), s.index(end)
    assert a < b, "markers out of order"
    return s[:a] + new + s[b:]


def read(name: str) -> str:
    return (ROOT / "tools/r56" / name).read_text(encoding="utf-8")


def write(name: str, s: str) -> None:
    (ROOT / "tools/r57" / name).write_text(s, encoding="utf-8", newline="\n")


# Run 57: every existing file the brief (V3_RUN_57.md l.163-228) and NO_FALL_PLAN section 5 give marked hunks, hunks only vs v3-r56-final
HUNKED_R56_FILES = ["game/world/wasteland/eye_arena.gd", "game/autoload/loadout.gd", "game/story/story.gd", "rooms/story/training.gd",
                    "rooms/story/street.gd", "rooms/story/road.gd", "game/world/r56/r56_yard.gd", "tools/bots/walkthrough.gd",
                    "tools/bots/walkthrough.py", "tools/r41b/walk_wasteland.gd", "game/ui/menus/f2_tunables.gd", "rooms/forest/forest.gd",
                    "game/world/forest/forest_level.gd"]
R57_SPELLINGS = ["R57", "R57W", "R57D", "R57S"]


def gen_merge() -> None:
    for f in HUNKED_R56_FILES:
        assert (ROOT / f).exists(), f"HUNKED_R56: {f} does not exist"
    s = read("merge.py")
    s = rep(s, '"""Run 56 lead (from tools/r55/merge.py;',
            '"""Run 57 lead (from tools/r56/merge.py; adds HUNKED_R56 = HUNKED_R55 + the swap point (eye_arena), the row registration (loadout, story, f2_tunables), '
            'the fall removed (training, street, road, r56_yard, forest, forest_level) and the walk (walkthrough.gd/.py, walk_wasteland) vs v3-r56-final, '
            'BEGIN/END += # R57 / # R57W / # R57D / # R57S (matched as a SUBSTRING of a line); in f2_tunables.gd a changed line that is '
            'SAVE_VERSION, MIGRATIONS or an R57_*_DEFAULT const is allowed outside the markers (flip.py writes those); '
            'a file that did not exist at v3-r56-final is open). Run 56 lead (from tools/r55/merge.py;')
    s = rep(s, '  python tools/r56/merge.py <sha> "<message>" [--no-import] [--atlas-too]', '  python tools/r57/merge.py <sha> "<message>" [--no-import] [--atlas-too]')
    s = rep(s, '  python tools/r56/merge.py --guard', '  python tools/r57/merge.py --guard')
    s = rep(s, '  python tools/r56/merge.py --atlas ', '  python tools/r57/merge.py --atlas ')
    old_begin = s[s.index('BEGIN = ("# R47 begin"'):s.index('\nEND = (')]
    assert s.count(old_begin) == 1 and old_begin.endswith('"# R56P begin")'), old_begin
    new_begin = ('# Run 57: the same + the new boss swap point, the rows, the fall removed and the walk, hunks only vs v3-r56-final\n'
                 'HUNKED_R56 = list(HUNKED_R55) + [' + ", ".join('"%s"' % f for f in HUNKED_R56_FILES) + ']\n'
                 '# Run 57: lines flip.py writes outside any marker (vs v3-r56-final only)\n'
                 'ALLOW_R56 = {"game/ui/menus/f2_tunables.gd": re.compile(r"^const (SAVE_VERSION: int|MIGRATIONS: Dictionary|R57_\\w+_DEFAULT: bool) = ")}\n'
                 + old_begin[:-1] + ", " + ", ".join('"# %s begin"' % m for m in R57_SPELLINGS) + ")")
    s = rep(s, old_begin, new_begin)
    old_end = s[s.index('\nEND = (') + 1:s.index('\n', s.index('\nEND = (') + 1)]
    assert old_end.endswith('"# R56P end")'), old_end
    s = rep(s, old_end, old_end[:-1] + ", " + ", ".join('"# %s end"' % m for m in R57_SPELLINGS) + ")")
    r55_pairs = '    pairs += [("v3-r55-final", n) for n in git("diff", "--name-only", "v3-r55-final", "--", *HUNKED_R55).stdout.split()]\n'
    s = rep(s, r55_pairs, r55_pairs + '    pairs += [("v3-r56-final", n) for n in git("diff", "--name-only", "v3-r56-final", "--", *HUNKED_R56).stdout.split()]\n')
    r55_skip = '            continue  # Run 56: a file new since v3-r55-final is its lane\'s own\n'
    s = rep(s, r55_skip, r55_skip + '        if base == "v3-r56-final" and git("cat-file", "-e", "%s:%s" % (base, n), check=False).returncode != 0:\n'
                                    '            continue  # Run 57: a file new since v3-r56-final is its lane\'s own\n')
    chk = '            if not any(inside[min(max(k, 0), len(cur) + 1)] for k in rows) or (cnt and not all(inside[min(k, len(cur) + 1)] for k in rows)):\n'
    s = rep(s, chk, '            allow = ALLOW_R56.get(n) if base == "v3-r56-final" else None\n'
                    '            if allow is not None and cnt and all(inside[min(k, len(cur) + 1)] or (1 <= k <= len(cur) and allow.match(cur[k - 1])) for k in rows):\n'
                    '                continue  # Run 57: flip.py\'s SAVE_VERSION / MIGRATIONS / R57_*_DEFAULT lines\n' + chk)
    s = rep(s, "outside '# R47-R56 begin/end'", "outside '# R47-R57 begin/end'")
    s = rep(s, 'dest = ROOT / "_to_delete" / "r56" / "merge_blockers"', 'dest = ROOT / "_to_delete" / "r57" / "merge_blockers"')
    s = rep(s, 'print("GUARD (R56): "', 'print("GUARD (R57): "', 2)
    s = rep(s, r'CALAMITY_RUN_DIR="r56", CALAMITY_GODOT_SLOT="Local\\CalamityGodotR56Import"', r'CALAMITY_RUN_DIR="r57", CALAMITY_GODOT_SLOT="Local\\CalamityGodotR57Import"')
    write("merge.py", s)


OFF_GROUP = ["r52_w_warm_test", "r52_e_off_test", "r52_w_off_test", "r53_off_test", "r54_off_test", "r55_off_test", "r56_off_test", "r57_off_test", "r52_e_data_test"]


def gen_lane_check() -> None:
    s = read("lane_check_r56.py")
    new_head = '''"""Run 57 lead: tools/r56/lane_check_r56.py for lanes w|d|s|lead (w = the new Wasteland boss's fight, d = the boss drawn + its arena, s = the fall removed + the partner's hooks). Two foreground calls before every head:
  python tools/r57/lane_check_r57.py <w|d|s> --no-suites [--walk=boss|first10|begin] [--beat=<beat>] [--rows=<row,row>] [--art] [--hall]   (the walk step with the lane's rows ON)
  python tools/r57/lane_check_r57.py <w|d|s> --no-room [--off] [--tests=<your grep hits>]   (suites tests/r57_<lane>_*test.gd + --tests=; --off: the OFF proofs in one process)
  python tools/r57/lane_check_r57.py lead [--no-room]   (tests/r57_lead_*test.gd + the OFF proofs in one process: %s)
The walk step (--walk=): boss (default for w and d) = tools/bots/walkthrough.py --start=wasteland_eye --max=300 --timeout=420 --lean=1 --class=sword (the walk's default DAMAGE x10;
--max= / --timeout= override); first10 (default for s and lead) = --start=title --stop_at=<STOP_AT> --max=480; begin = the whole BEGIN walk (--max=1700, ~30 min wall).
--beat=<beat> (any lane) instead runs the capture-free room step from that beat (--nocap=1, --max=150, <= 7 min).
Rows ON by default: w, d -> r57_boss; s -> r57_no_fall; lead -> none (the shipped defaults). --rows=a,b overrides them (--rows= empty = no row ON).
It fails on the walk's own fails (overlaps, debug text, placeholders, dotted lines, tick rows, stuck, holds, SCRIPT ERRORs), on not reaching STOP_AT (first10);
it prints the ASSIST count (each ASSIST is a defect row: a warning here), the overlap / placeholder counts and the worst frame per context.
--art: also tools/r18/art_checks.py all --out proofs/r57/<lane>/art_checks/<head> + the reminder: check.ps1 -Smoke GREEN before an art head (this check skips pixel_lint).
Lane d carries the float / pop-in suites (Run 56's lane b). --observe=<beat>: the observer walk (tools/r57/walk_audit.py).
''' % ",".join(OFF_GROUP)
    s = rep(s, '"""Run 56 lead: tools/r55/lane_check_r55.py for lanes', new_head + 'Run 56 header: tools/r55/lane_check_r55.py for lanes')
    old_rows = s[s.index('LANE_ROWS = {"t"'):s.index('\n\n\ndef main()')]
    assert s.count(old_rows) == 1 and old_rows.count("\n") == 3, old_rows
    s = rep(s, old_rows, 'LANE_ROWS = {"w": ["r57_boss"], "d": ["r57_boss"], "s": ["r57_no_fall"], "lead": []}\n'
                         'LANE_WALK = {"w": "boss", "d": "boss", "s": "first10", "lead": "first10"}\n'
                         'STOP_AT = "forest:s5"  # Run 56: the BEGIN walk stops when it enters this context (the lead tunes it: the end of the first ten minutes)\n'
                         'WALK_MAX = "480"\n'
                         'BOSS_START, BOSS_MAX, BOSS_TIMEOUT = "wasteland_eye", "300", "420"  # Run 57: the boss walk (the Eye\'s jump; r57_boss ON swaps the fight)\n'
                         'BOSS_NOTES = ["R57 NOTE phase 2", "R57 NOTE phase 3", "R57 NOTE part_broken", "R57 NOTE fight_ended"]  # the arena bot_tick prints these (BOSS_DESIGN 8.3)\n'
                         'OFF_GROUP = [' + ", ".join('"%s"' % t for t in OFF_GROUP) + ']  # one process, the warm suite first (the order matters)')
    s = rep(s, '\n\n\ndef main()', '\n\n\ndef boss_start() -> str:\n'
            '    """Run 57 lead: the new arena own JUMP TO entry once lane W has added one (the beat whose scene is wasteland_r57.tscn); else the Eye approach."""\n'
            '    try:\n'
            '        for e in json.loads((ROOT / "data/test/jumps.json").read_text(encoding="utf-8")).get("beats", []):\n'
            '            if str(e.get("scene", "")).endswith("wasteland_r57.tscn"):\n'
            '                return str(e["id"])\n'
            '    except (OSError, ValueError, KeyError):\n'
            '        pass\n'
            '    return BOSS_START\n\n\ndef main()')
    s = rep(s, 'sys.argv[1] not in ("t", "b", "a", "p", "lead")', 'sys.argv[1] not in ("w", "d", "s", "lead")')
    s = rep(s, 'os.environ.setdefault("CALAMITY_RUN_DIR", "r56")', 'os.environ.setdefault("CALAMITY_RUN_DIR", "r57")')
    s = rep(s, 'f"calamity-demo-3-r56{lane}"', 'f"calamity-demo-3-r57{lane}"')
    s = rep(s, r'"Local\\CalamityGodotR56" + lane.upper()', r'"Local\\CalamityGodotR57" + lane.upper()')
    s = rep(s, 'LANE CHECK r56 {lane}', 'LANE CHECK r57 {lane}')
    s = rep(s, 'out = ROOT / "proofs" / "r56" / "lane_check"', 'out = ROOT / "proofs" / "r57" / "lane_check"')
    new_walk = '''    walk = args.get("walk", LANE_WALK.get(lane, "first10"))
    rows = [r for r in args["rows"].split(",") if r] if "rows" in args else LANE_ROWS.get(lane, [])
    if args.get("beat") and "--no-room" not in flags:  # Run 55's room step (any lane in Run 57): a capture-free beat walk (<= 7 min)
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
    elif "--no-room" not in flags:  # Run 57: the walk step, lean, DAMAGE x10: boss = from the Eye's jump; first10 = from the title to STOP_AT; begin = BEGIN whole
        assert walk in ("first10", "begin", "boss"), f"--walk={walk}: boss, first10 or begin"
        if walk == "boss":
            start, stop_at, mx, wall = boss_start(), "", args.get("max", BOSS_MAX), int(args.get("timeout", BOSS_TIMEOUT))
        elif walk == "first10":
            start, stop_at, mx, wall = "title", args.get("stop_at", STOP_AT), args.get("max", WALK_MAX), int(args.get("timeout", "600"))
        else:
            start, stop_at, mx, wall = "title", "", args.get("max", "1700"), int(args.get("timeout", "1850"))
        t_walk = time.time()
        try:
            rw = sh([sys.executable, str(ROOT / "tools/bots/walkthrough.py"), f"--build=lane{lane}_{head}", f"--start={start}", "--class=sword", "--lean=1",
                     f"--max={mx}", f"--timeout={wall}"] + ([f"--stop_at={stop_at}"] if stop_at else []) + [f"--f2.{r}=on" for r in rows], wall + 120)
            rw_out = rw.stdout
        except subprocess.TimeoutExpired:
            rw_out = f"(walkthrough.py timed out at {wall + 120} s)"
        lines.append(f"  walk step ({walk}): {start} -> {stop_at or 'the walk end'}, rows ON: {', '.join(rows) or '(none)'}, {int(time.time() - t_walk)} s wall")
        lgs = sorted((p for dd in ROOT.joinpath("proofs", "r57").glob(f"walk_lane{lane}_{head}_*") for p in dd.rglob("walk_log.json")), key=lambda q: q.stat().st_mtime)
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
            if walk == "boss" and "r57_boss" in rows and (ROOT / "rooms/boss/wasteland_r57.tscn").exists():  # Run 57 lead (BUGS L5: the walk hopped the Eye's gate for 15 runs): a green boss walk counts only when its log shows the fight
                so = lgs[-1].parent / "walk_stdout.txt"
                notes = [w for w in tl if "R57 NOTE" in w] + ([ln for ln in so.read_text(encoding="utf-8", errors="replace").splitlines() if "R57 NOTE" in ln] if so.exists() else [])
                miss = [n for n in BOSS_NOTES if not any(n in w for w in notes)]
                lines.append(f"  boss fight notes: {len(notes)} ({'; '.join(sorted({w[w.index('R57 NOTE') + 9:][:36] for w in notes}))[:300]})")
                if miss:
                    fails.append(f"walk step: the new boss was NOT fought to its end in this walk: no {miss} in the walk's notes")
            perf = d.get("perf_uncapped_incl_captures", {}) or {}
            for ctx, p in sorted(perf.items(), key=lambda kv: -float(kv[1].get("max_ms", 0)))[:4]:
                lines.append(f"    worst frame {ctx}: {float(p.get('max_ms', 0)):.0f} ms (p95 {float(p.get('p95_ms', 0)):.0f}, {p.get('frames', 0)} frames)")
'''
    s = between(s, '    walk = args.get("walk", "begin" if lane == "p" else "first10")\n', '    if "--art" in flags and "--no-room" not in flags:', new_walk)
    s = rep(s, 'art_out = ROOT / "proofs" / "r56" / lane / "art_checks" / head', 'art_out = ROOT / "proofs" / "r57" / lane / "art_checks" / head')
    s = rep(s, 'str(ROOT / "tools/r56/walk_audit.py")', 'str(ROOT / "tools/r57/walk_audit.py")')
    s = rep(s, '    if lane == "b":  # Run 56: the float / pop-in suites ride on lane b (backgrounds); lane d does not exist this run\n',
            '    if lane == "d":  # Run 57: the float / pop-in suites ride on lane d (the boss drawn + its painted arena)\n')
    s = rep(s, '(ROOT / "proofs" / "r56").glob(f"walk_lane{lane}_hall_*")', '(ROOT / "proofs" / "r57").glob(f"walk_lane{lane}_hall_*")')
    s = rep(s, 'glob(f"r56_{lane}_*test.gd")', 'glob(f"r57_{lane}_*test.gd")')
    s = rep(s, 'no tests/r56_{lane}_*_test.gd suites yet', 'no tests/r57_{lane}_*_test.gd suites yet')
    s = rep(s, 'str(ROOT / "tools/r56/suites.py"), ",".join(have)', 'str(ROOT / "tools/r57/suites.py"), ",".join(have)')
    write("lane_check_r57.py", s)


def gen_suites() -> None:
    s = read("suites.py")
    s = rep(s, '"""Run 56 lead (from tools/r55/suites.py): gdUnit4 suites through godot_slot.', '"""Run 57 lead (from tools/r56/suites.py): gdUnit4 suites through godot_slot.')
    s = rep(s, 'python tools/r56/suites.py r56_lead_wiring_test r52_w_warm_test,r56_off_test [--timeout=560]', 'python tools/r57/suites.py r57_lead_wiring_test r52_w_warm_test,r57_off_test [--timeout=560]')
    s = rep(s, 'proofs/r56/suites/<first>.txt', 'proofs/r57/suites/<first>.txt')
    s = rep(s, '_LANE = ROOT.name.rsplit("-r56", 1)[1] if "-r56" in ROOT.name else "lead"', '_LANE = ROOT.name.rsplit("-r57", 1)[1] if "-r57" in ROOT.name else "lead"')
    s = rep(s, 'os.environ.setdefault("CALAMITY_RUN_DIR", "r56")', 'os.environ.setdefault("CALAMITY_RUN_DIR", "r57")')
    s = rep(s, '"calamity-demo-3-r56" + _LANE', '"calamity-demo-3-r57" + _LANE')
    s = rep(s, r'r"Local\CalamityGodotR56" + _LANE.capitalize()', r'r"Local\CalamityGodotR57" + _LANE.capitalize()')
    s = rep(s, 'out = ROOT / "proofs" / "r56" / "suites"', 'out = ROOT / "proofs" / "r57" / "suites"')
    write("suites.py", s)


def gen_walk_audit() -> None:
    s = read("walk_audit.py")
    s = rep(s, '# Run 56 lead (from tools/r55/walk_audit.py): the run number moved to r56',
            '# Run 57 lead (from tools/r56/walk_audit.py): the run number moved to r57 (out dir proofs/r57/w, user folder calamity-demo-3-r57<lane>, slot CalamityGodotR57<Lane>; a worktree named ...-r57<lane> is that lane, main = Lead).\n'
            '# Run 56 lead (from tools/r55/walk_audit.py): the run number moved to r56')
    s = rep(s, '  python tools/r56/walk_audit.py --build=', '  python tools/r57/walk_audit.py --build=')
    s = rep(s, 'Output: proofs/r56/w/<build>_<hash>/', 'Output: proofs/r57/w/<build>_<hash>/')
    s = rep(s, 'os.environ.setdefault("CALAMITY_RUN_DIR", "r56")', 'os.environ.setdefault("CALAMITY_RUN_DIR", "r57")')
    s = rep(s, '_LANE = ROOT.name.rsplit("-r56", 1)[1] if "-r56" in ROOT.name else "lead"', '_LANE = ROOT.name.rsplit("-r57", 1)[1] if "-r57" in ROOT.name else "lead"')
    s = rep(s, '"calamity-demo-3-r56" + _LANE', '"calamity-demo-3-r57" + _LANE')
    s = rep(s, r'"Local\\CalamityGodotR56" + _LANE.capitalize()', r'"Local\\CalamityGodotR57" + _LANE.capitalize()')
    s = rep(s, 'out = ROOT / "proofs" / "r56" / "w" / f"{build}_{head}"', 'out = ROOT / "proofs" / "r57" / "w" / f"{build}_{head}"')
    write("walk_audit.py", s)


def gen_build_walks() -> None:
    s = read("build_walks.py")
    s = rep(s, '"""Run 56 lead (from tools/r55/build_walks.py): a build\'s walks,', '"""Run 57 lead (from tools/r56/build_walks.py): a build\'s walks,')
    s = rep(s, 'python tools/r56/build_walks.py --root=C:/Users/gaige/calamity-demo-3-ci --tag=b1 --walks=import,begin,hall,den,trials [--rows=r56_tutorial,r56_ghost,r56_recap,r56_backgrounds,r56_anim,r56_assets]',
            'python tools/r57/build_walks.py --root=C:/Users/gaige/calamity-demo-3-ci2 --tag=b1 --walks=import,boss,eye,begin,hall,den,trials [--rows=r57_no_fall,r57_moonshot] [--slot=Walk]')
    s = rep(s, 'den = --start=snow_s6; trials = --start=trials.',
            'den = --start=snow_s6; trials = --start=trials;\nboss = --start=wasteland_eye with --f2.r57_boss=on (the new fight); eye = the same start with --f2.r57_boss=off (the old fight beside it).')
    s = rep(s, 'Writes <main>/proofs/r56/walks/<tag>.txt', 'Writes <main>/proofs/r57/walks/<tag>.txt')
    s = rep(s, '"trials": ["--start=trials", "--max=560", "--timeout=590"]}',
            '"trials": ["--start=trials", "--max=560", "--timeout=590"],\n'
            '         "boss": ["--start=wasteland_eye", "--max=300", "--timeout=420", "--f2.r57_boss=on"],\n'
            '         "eye": ["--start=wasteland_eye", "--max=300", "--timeout=420", "--f2.r57_boss=off"]}')
    s = rep(s, 'out = MAIN / "proofs" / "r56" / "walks"', 'out = MAIN / "proofs" / "r57" / "walks"')
    s = rep(s, 'env["CALAMITY_RUN_DIR"] = "r56"', 'env["CALAMITY_RUN_DIR"] = "r57"')
    s = rep(s, 'env["CALAMITY_USER_TAG"] = "calamity-demo-3-r56" + args.get("slot", "walk").lower()', 'env["CALAMITY_USER_TAG"] = "calamity-demo-3-r57" + args.get("slot", "walk").lower()')
    s = rep(s, r'env["CALAMITY_GODOT_SLOT"] = r"Local\CalamityGodotR56" + args.get("slot", "Walk")', r'env["CALAMITY_GODOT_SLOT"] = r"Local\CalamityGodotR57" + args.get("slot", "Walk")')
    s = rep(s, '+ WALKS[w] + [f"--f2.{r}=on" for r in rows]',
            '+ WALKS[w] + [f"--f2.{r}=on" for r in rows if not (w in ("boss", "eye") and r == "r57_boss")]  # Run 57: boss / eye set r57_boss themselves')
    write("build_walks.py", s)


def gen_sweep() -> None:
    s = read("sweep.py")
    s = rep(s, '"""Run 56 lead (from tools/r55/sweep.py): a suite sweep', '"""Run 57 lead (from tools/r56/sweep.py): a suite sweep')
    s = rep(s, 'python tools/r56/sweep.py --root=C:/Users/gaige/calamity-demo-3-ci2 --list=<file: one comma group per line> --tag=2',
            'python tools/r57/sweep.py --root=C:/Users/gaige/calamity-demo-3-ci2 --list=<file: one comma group per line> --tag=2 [--r57=1]\n'
            '  (--r57=1 adds every <root>/tests/r57_*_test.gd not already in the list, one process each; no --list = those r57 suites only)')
    s = rep(s, 'through <root>/tools/r56/suites.py; writes', 'through <root>/tools/r57/suites.py; writes')
    s = rep(s, '<main>/proofs/r56/sweep_<tag>_result.txt', '<main>/proofs/r57/sweep_<tag>_result.txt')
    s = rep(s, 'env["CALAMITY_RUN_DIR"] = "r56"', 'env["CALAMITY_RUN_DIR"] = "r57"')
    s = rep(s, 'env["CALAMITY_USER_TAG"] = "calamity-demo-3-r56sweep" + tag', 'env["CALAMITY_USER_TAG"] = "calamity-demo-3-r57sweep" + tag')
    s = rep(s, r'env["CALAMITY_GODOT_SLOT"] = r"Local\CalamityGodotR56Sweep" + tag', r'env["CALAMITY_GODOT_SLOT"] = r"Local\CalamityGodotR57Sweep" + tag')
    s = rep(s, 'out = MAIN / "proofs" / "r56" / f"sweep_{tag}_result.txt"', 'out = MAIN / "proofs" / "r57" / f"sweep_{tag}_result.txt"')
    s = rep(s, 'str(root / "tools" / "r56" / "suites.py")', 'str(root / "tools" / "r57" / "suites.py")')
    s = rep(s, '    for g in [ln.strip() for ln in Path(args["list"]).read_text(encoding="utf-8").splitlines() if ln.strip()]:\n',
            '    groups = [ln.strip() for ln in Path(args["list"]).read_text(encoding="utf-8").splitlines() if ln.strip()] if "list" in args else []\n'
            '    if args.get("r57") == "1" or "list" not in args:  # Run 57: the run\'s own suites (tests/r57_*) ride along\n'
            '        listed = {x for g in groups for x in g.split(",")}\n'
            '        groups += [p.stem for p in sorted((root / "tests").glob("r57_*_test.gd")) if p.stem not in listed]\n'
            '    for g in groups:\n')
    s = rep(s, '    if at != head:\n        print(f"SWEEP ABORT: {root.name} is at {at[:9]}, main is {head[:9]}', '    if at != head:\n        print(f"SWEEP ABORT: {root.name} is at {at[:9]}, main is {head[:9]}')  # unchanged: asserts it is there
    write("sweep.py", s)


R57_ROWS = ["r57_boss", "r57_no_fall", "r57_moonshot", "r57_lines"]


def gen_flip() -> None:
    s = read("flip.py")
    s = rep(s, '"""Run 56 lead (from tools/r55/flip.py): flip R56 rows ON or OFF by default, with MIGRATIONS[19] and SAVE_VERSION 19 kept in step (tests/r56_lead_migration_test.gd).',
            '"""Run 57 lead (from tools/r56/flip.py): flip R57 rows ON or OFF by default, with MIGRATIONS[20] and SAVE_VERSION 20 kept in step (tests/r57_lead_migration_test.gd).\n'
            'Before the first flip: f2_tunables.gd needs one `const R57_<ROW>_DEFAULT: bool = false` line per row (the regex below must find exactly one).')
    s = rep(s, '  python tools/r56/flip.py on r56_tutorial r56_ghost "<why: the look, the walks>"', '  python tools/r57/flip.py on r57_boss "<why: the look, the walks>"')
    s = rep(s, '  python tools/r56/flip.py off r56_tutorial "<why>"', '  python tools/r57/flip.py off r57_no_fall "<why>"')
    s = rep(s, 'Only the six R56 rows flip here: r56_tutorial, r56_ghost, r56_recap, r56_backgrounds, r56_anim, r56_assets (',
            'Only the R57 rows flip here: %s (' % ", ".join(R57_ROWS))
    s = rep(s, 'R56_ROWS = {"r56_tutorial", "r56_ghost", "r56_recap", "r56_backgrounds", "r56_anim", "r56_assets"}',
            'R57_ROWS = {' + ", ".join('"%s"' % r for r in R57_ROWS) + '}')
    s = rep(s, 'and set(rows) <= R56_ROWS, "usage: flip.py on|off <r56 row...> \\"<why>\\""', 'and set(rows) <= R57_ROWS, "usage: flip.py on|off <r57 row...> \\"<why>\\""')
    s = rep(s, '"const %s_DEFAULT: bool = %s  # Run 56 lead: %s"', '"const %s_DEFAULT: bool = %s  # Run 57 lead: %s"')
    s = rep(s, '    m19 = re.search(r", 19: \\{([^}]*)\\}", s)\n    cur = [e.strip() for e in m19.group(1).split(", &") if e.strip()] if m19 else []\n',
            '    m20 = re.search(r", 20: \\{([^}]*)\\}", s)\n    cur = [e.strip() for e in m20.group(1).split(", &") if e.strip()] if m20 else []\n')
    s = rep(s, 'entry = ", 19: {%s}" % ', 'entry = ", 20: {%s}" % ')
    s = rep(s, '''    if m19:
        assert s.count(m19.group(0)) == 1
        s = s.replace(m19.group(0), entry)
    else:
        tail = '&"r55_new_enemies": [false, true]}}'
        assert s.count(tail) == 1
        s = s.replace(tail, '&"r55_new_enemies": [false, true]}%s}' % entry)
''', '''    if m20:
        assert s.count(m20.group(0)) == 1
        s = s.replace(m20.group(0), entry)
    else:
        tail = '&"r56_anim": [false, true]}}'  # the end of MIGRATIONS[19], the last entry today
        assert s.count(tail) == 1
        s = s.replace(tail, '&"r56_anim": [false, true]}%s}' % entry)
''')
    s = rep(s, '''    if old[0] == "18" and ids:
        s = s.replace("const SAVE_VERSION: int = 18  # ", "const SAVE_VERSION: int = 19  # Run 56: 19 = the R56 rows the lead turned ON; ", 1)
''', '''    if old[0] == "19" and ids:
        s = s.replace("const SAVE_VERSION: int = 19  # ", "const SAVE_VERSION: int = 20  # Run 57: 20 = the R57 rows the lead turned ON; ", 1)
''')
    s = rep(s, 'print("flip %s: %s; MIGRATIONS[19] = %s"', 'print("flip %s: %s; MIGRATIONS[20] = %s"')
    write("flip.py", s)


if __name__ == "__main__":
    (ROOT / "tools" / "r57").mkdir(exist_ok=True)
    tail = (ROOT / "game/ui/menus/f2_tunables.gd").read_text(encoding="utf-8")
    assert tail.count('&"r56_anim": [false, true]}}') == 1, "flip.py's first-flip anchor (the end of MIGRATIONS[19]) moved: fix gen_flip"
    gen_merge()
    gen_lane_check()
    gen_suites()
    gen_walk_audit()
    gen_build_walks()
    gen_sweep()
    gen_flip()
    print("wrote tools/r57/merge.py, lane_check_r57.py, suites.py, walk_audit.py, build_walks.py, sweep.py, flip.py")
