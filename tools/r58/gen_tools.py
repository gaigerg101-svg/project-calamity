#!/usr/bin/env python3
"""Run 58 lead (step 0 item 2): writes tools/r58/merge.py, suites.py, flip.py, lane_check_r58.py, build_walks.py, walk_audit.py, sweep.py,
walkread.py, sum24.py, log_line.py, fill.py and features.py from Run 57's tools in tools/r57/. Every replacement is asserted to hit exactly
the expected number of sites (Run 22 lesson 1). Run once on main: python tools/r58/gen_tools.py (re-runnable: it only reads tools/r57/
and overwrites those twelve files in tools/r58/).
Kept on purpose: "R57 NOTE" (the Run 57 arena's bot notes), "R57 BOSSES" (the frozen stage's summary line), --f2.r57_boss (a Run 57 row).
"""
from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def rep(s: str, old: str, new: str, n: int = 1) -> str:
    assert s.count(old) == n, f"expected {n} site(s) of {old!r}, found {s.count(old)}"
    return s.replace(old, new)


def read(name: str) -> str:
    return (ROOT / "tools/r57" / name).read_text(encoding="utf-8")


def write(name: str, s: str) -> None:
    (ROOT / "tools/r58" / name).write_text(s, encoding="utf-8", newline="\n")


def runnum(s: str, counts: dict[str, int]) -> str:
    """The plain run-number moves, each asserted to its exact count in the source file."""
    for old, n in counts.items():
        s = rep(s, old, old.replace("57", "58").replace("56", "57"), n)
    return s


# Run 58: the shared files this run's lanes hunk (docs/goal58/LANE_RULES.md), hunks only vs v3-r57-final; data/test/jumps.json is JSON: open
HUNKED_R57_NEW = ["game/story/story.gd", "rooms/story/street.gd", "rooms/story/training.gd", "tools/bots/walkthrough.gd", "tools/bots/walkthrough.py",
                  "tools/r41b/walk_wasteland.gd", "game/ui/menus/f2_tunables.gd", "game/autoload/loadout.gd", "game/world/wasteland/r57_arena.gd",
                  "game/world/wasteland/eye_arena.gd", "rooms/snow/boss46/arena46.gd", "rooms/snow/boss46/entrance46.gd", "game/bosses/forest/rot_serpent.gd",
                  "game/bosses/boss_death.gd", "game/ui/boss_bar.gd", "game/ui/r57_boss_bar.gd", "rooms/forest/cairnspire_card.gd", "game/story/place_names.gd",
                  "game/ui/pause/pause_menu.gd", "game/beats/beats.gd", "game/world/forest/forest_route.gd", "game/world/snow/snow_room.gd",
                  "game/world/wasteland/wasteland_room.gd"]
R58_SPELLINGS = ["R58", "R58T", "R58Y", "R58B", "R58F"]


def gen_merge() -> None:
    for f in HUNKED_R57_NEW:
        assert (ROOT / f).exists(), f"HUNKED_R57: {f} does not exist"
    s = read("merge.py")
    s = rep(s, '"""Run 57 lead (from tools/r56/merge.py;',
            '"""Run 58 lead (from tools/r57/merge.py; adds HUNKED_R57 = Run 57\'s guarded files that still exist + the shared files the R58 lanes hunk '
            '(story, street, training, the walk, f2_tunables, loadout, the boss arenas and entrances, the Serpent, boss_death, the boss bars, the card, '
            'place names, pause, beats, the room loaders) vs v3-r57-final, BEGIN/END += # R58 / # R58T / # R58Y / # R58B / # R58F; in f2_tunables.gd a '
            'changed line that is SAVE_VERSION, MIGRATIONS or an R57_/R58_*_DEFAULT const is allowed outside the markers (flip.py writes those); '
            'a file that did not exist at v3-r57-final is open; data/test/jumps.json is open). Run 57 lead (from tools/r56/merge.py;')
    s = rep(s, '  python tools/r57/merge.py <sha>', '  python tools/r58/merge.py <sha>')
    s = rep(s, '  python tools/r57/merge.py --guard', '  python tools/r58/merge.py --guard')
    s = rep(s, '  python tools/r57/merge.py --atlas ', '  python tools/r58/merge.py --atlas ')
    # flip.py (Run 58) may write R58_ consts too; vs v3-r56-final they are new lines as well
    s = rep(s, r'R57_\w+_DEFAULT: bool) = ")}', r'R5[78]_\w+_DEFAULT: bool) = ")}' + '\n'
            '# Run 58: the same + the shared files the R58 lanes hunk, hunks only vs v3-r57-final (a listed path that no longer exists is dropped; globs kept)\n'
            'HUNKED_R57 = [f for f in dict.fromkeys(list(HUNKED_R56) + [' + ", ".join('"%s"' % f for f in HUNKED_R57_NEW) + ']) if "*" in f or (ROOT / f).exists()]\n'
            '# Run 58: lines flip.py writes outside any marker (vs v3-r57-final only)\n'
            'ALLOW_R57 = {"game/ui/menus/f2_tunables.gd": re.compile(r"^const (SAVE_VERSION: int|MIGRATIONS: Dictionary|R5[78]_\\w+_DEFAULT: bool) = ")}')
    s = rep(s, '"# R57S begin")', '"# R57S begin", ' + ", ".join('"# %s begin"' % m for m in R58_SPELLINGS) + ")")
    s = rep(s, '"# R57S end")', '"# R57S end", ' + ", ".join('"# %s end"' % m for m in R58_SPELLINGS) + ")")
    r56_pairs = '    pairs += [("v3-r56-final", n) for n in git("diff", "--name-only", "v3-r56-final", "--", *HUNKED_R56).stdout.split()]\n'
    s = rep(s, r56_pairs, r56_pairs + '    pairs += [("v3-r57-final", n) for n in git("diff", "--name-only", "v3-r57-final", "--", *HUNKED_R57).stdout.split()]\n')
    r56_skip = '            continue  # Run 57: a file new since v3-r56-final is its lane\'s own\n'
    s = rep(s, r56_skip, r56_skip + '        if base == "v3-r57-final" and git("cat-file", "-e", "%s:%s" % (base, n), check=False).returncode != 0:\n'
                                    '            continue  # Run 58: a file new since v3-r57-final is its lane\'s own\n')
    s = rep(s, '            allow = ALLOW_R56.get(n) if base == "v3-r56-final" else None\n',
            '            allow = ALLOW_R56.get(n) if base == "v3-r56-final" else ALLOW_R57.get(n) if base == "v3-r57-final" else None\n')
    s = rep(s, "continue  # Run 57: flip.py's SAVE_VERSION / MIGRATIONS / R57_*_DEFAULT lines", "continue  # Run 57/58: flip.py's SAVE_VERSION / MIGRATIONS / R5x_*_DEFAULT lines")
    s = rep(s, "outside '# R47-R57 begin/end'", "outside '# R47-R58 begin/end'")
    s = rep(s, 'dest = ROOT / "_to_delete" / "r57" / "merge_blockers"', 'dest = ROOT / "_to_delete" / "r58" / "merge_blockers"')
    s = rep(s, 'print("GUARD (R57): "', 'print("GUARD (R58): "', 2)
    s = rep(s, r'CALAMITY_RUN_DIR="r57", CALAMITY_GODOT_SLOT="Local\\CalamityGodotR57Import"', r'CALAMITY_RUN_DIR="r58", CALAMITY_GODOT_SLOT="Local\\CalamityGodotR58Import"')
    write("merge.py", s)


def gen_lane_check() -> None:
    s = read("lane_check_r57.py")
    head = '''"""Run 58 lead: tools/r57/lane_check_r57.py for lanes t|y|b|f|lead (t = the tutorial's lessons, gates and bots; y = the tutorial's place drawn,
then the weakest area; b = the bosses to one standard; f = the game flows). Two foreground calls before every head:
  python tools/r58/lane_check_r58.py <t|y|b|f> --no-suites [--walk=first10|begin|boss|den|forest_boss] [--beat=<beat>] [--rows=<row,row>] [--art] [--hall]
  python tools/r58/lane_check_r58.py <t|y|b|f> --no-room [--off] [--tests=<your grep hits>]   (suites tests/r58_<lane>_*test.gd + --tests=; --off: the OFF proofs in one process)
  python tools/r58/lane_check_r58.py lead [--no-room]   (tests/r58_lead_*test.gd + the OFF proofs in one process)
  python tools/r58/lane_check_r58.py <lane> --plan [...]   (print the plan: env, rows, walk command, suites, OFF group; runs nothing)
The walk step (--walk=): first10 (default for t, y, f, lead) = tools/bots/walkthrough.py --start=title --stop_at=<STOP_AT> --max=480 --lean=1 --class=sword
(BEGIN from the title to the Forest past the dash; the walk's default DAMAGE x10); boss (default for b) = from the Run 57 arena's JUMP TO (wasteland_r57) --max=300
--timeout=420, and it FAILS unless the walk's notes show the fight (R57 NOTE phase 2 / phase 3 / part_broken / fight_ended); den = --start=snow_s6 (Rimefang)
--max=280; forest_boss = --start=sapheart (the Forest's boss arena) --max=300; begin = the whole BEGIN walk (--max=1700, ~30 min wall).
--beat=<beat> (any lane) instead runs the capture-free room step from that beat (--nocap=1, --max=150, <= 7 min).
Rows ON by default: t, y -> r58_tutorial; b -> r58_boss_std; f -> r58_flow; lead -> none (the shipped defaults). --rows=a,b overrides them (--rows= empty = no row ON).
The OFF group = r52_w_warm_test first, then every tests/*_off_test.gd (globbed at run time: tests/r58_off_test.gd joins once it exists), then r52_e_data_test.
--art: also tools/r18/art_checks.py all --out proofs/r58/<lane>/art_checks/<head> + the reminder: check.ps1 -Smoke GREEN before an art head (this check skips pixel_lint).
Lane y carries the float / pop-in suites (Run 57's lane d). --observe=<beat>: the observer walk (tools/r58/walk_audit.py).
Env defaults from the lane: CALAMITY_RUN_DIR=r58, CALAMITY_USER_TAG=calamity-demo-3-r58<lane>, CALAMITY_GODOT_SLOT=Local\\\\CalamityGodotR58<LANE>.
'''
    s = rep(s, '"""Run 57 lead: tools/r56/lane_check_r56.py for lanes', head + 'Run 57 header: tools/r56/lane_check_r56.py for lanes')
    old_rows = s[s.index('LANE_ROWS = {"w"'):s.index('\nSTOP_AT = ')]
    assert s.count(old_rows) == 1 and old_rows.count("\n") == 1, old_rows
    s = rep(s, old_rows, 'LANE_ROWS = {"t": ["r58_tutorial"], "y": ["r58_tutorial"], "b": ["r58_boss_std"], "f": ["r58_flow"], "lead": []}\n'
                         'LANE_WALK = {"t": "first10", "y": "first10", "b": "boss", "f": "first10", "lead": "first10"}')
    s = rep(s, 'BOSS_START, BOSS_MAX, BOSS_TIMEOUT = "wasteland_eye", "300", "420"  # Run 57: the boss walk (the Eye\'s jump; r57_boss ON swaps the fight)',
            'BOSS_START, BOSS_MAX, BOSS_TIMEOUT = "wasteland_eye", "300", "420"  # Run 57: the boss walk (the Eye\'s jump; r57_boss ON swaps the fight)\n'
            'OTHER_BOSS = {"den": ("snow_s6", "280", "420"), "forest_boss": ("sapheart", "300", "420")}  # Run 58 lane b: Rimefang\'s den, the Forest\'s boss')
    old_off = s[s.index('OFF_GROUP = ["r52_w_warm_test"'):s.index('\n', s.index('OFF_GROUP = ["r52_w_warm_test"'))]
    s = rep(s, old_off, 'OFF_GROUP = ["r52_w_warm_test"] + sorted(p.stem for p in (ROOT / "tests").glob("*_off_test.gd")) + ["r52_e_data_test"]'
                        '  # Run 58: globbed (one process, the warm suite first: the order matters)')
    s = rep(s, 'sys.argv[1] not in ("w", "d", "s", "lead")', 'sys.argv[1] not in ("t", "y", "b", "f", "lead")')
    s = rep(s, 'os.environ.setdefault("CALAMITY_RUN_DIR", "r57")', 'os.environ.setdefault("CALAMITY_RUN_DIR", "r58")')
    s = rep(s, 'f"calamity-demo-3-r57{lane}"', 'f"calamity-demo-3-r58{lane}"')
    s = rep(s, '"Local\\\\CalamityGodotR57" + lane.upper()', '"Local\\\\CalamityGodotR58" + lane.upper()')
    s = rep(s, 'LANE CHECK r57 {lane}', 'LANE CHECK r58 {lane}')
    s = rep(s, 'out = ROOT / "proofs" / "r57" / "lane_check"', 'out = ROOT / "proofs" / "r58" / "lane_check"')
    # --plan: print what would run, run nothing (inserted right after the rows are read)
    rows_line = '    rows = [r for r in args["rows"].split(",") if r] if "rows" in args else LANE_ROWS.get(lane, [])\n'
    s = rep(s, rows_line, rows_line +
            '    if "--plan" in flags:  # Run 58: the plan only\n'
            '        st = (boss_start(), BOSS_MAX) if walk == "boss" else (OTHER_BOSS[walk][0], OTHER_BOSS[walk][1]) if walk in OTHER_BOSS else ("title", WALK_MAX if walk == "first10" else "1700")\n'
            '        print("\\n".join(lines))\n'
            '        print(f"  PLAN env: CALAMITY_RUN_DIR={os.environ[\'CALAMITY_RUN_DIR\']} CALAMITY_USER_TAG={os.environ[\'CALAMITY_USER_TAG\']} CALAMITY_GODOT_SLOT={os.environ[\'CALAMITY_GODOT_SLOT\']}")\n'
            '        print(f"  PLAN walk ({walk}): --start={args.get(\'beat\', st[0])} --max={args.get(\'max\', st[1])}" + (f" --stop_at={args.get(\'stop_at\', STOP_AT)}" if walk == "first10" else "") + f", rows ON: {\', \'.join(rows) or \'(none)\'}" + (" (SKIPPED: --no-room)" if "--no-room" in flags else ""))\n'
            '        print(f"  PLAN suites: {sorted(p.stem for p in (ROOT / \'tests\').glob(f\'r58_{lane}_*test.gd\')) + [t for t in args.get(\'tests\', \'\').split(\',\') if t]}" + (" (SKIPPED: --no-suites)" if "--no-suites" in flags else ""))\n'
            '        print(f"  PLAN OFF group ({\'runs\' if (lane == \'lead\' or \'--off\' in flags) and \'--no-suites\' not in flags else \'not run\'}): {\',\'.join(OFF_GROUP)}")\n'
            '        return 0\n')
    s = rep(s, '        assert walk in ("first10", "begin", "boss"), f"--walk={walk}: boss, first10 or begin"\n        if walk == "boss":\n',
            '        assert walk in ("first10", "begin", "boss", "den", "forest_boss"), f"--walk={walk}: first10, begin, boss, den or forest_boss"\n'
            '        if walk in OTHER_BOSS:  # Run 58 lane b: the den (Rimefang) or the Forest\'s boss\n'
            '            start, stop_at, mx, wall = OTHER_BOSS[walk][0], "", args.get("max", OTHER_BOSS[walk][1]), int(args.get("timeout", OTHER_BOSS[walk][2]))\n'
            '        elif walk == "boss":\n')
    s = rep(s, 'glob(f"walk_lane{lane}_{head}_*") for p in dd.rglob("walk_log.json")', 'glob(f"walk_lane{lane}_{head}_*") for p in dd.rglob("walk_log.json")')
    s = rep(s, 'ROOT.joinpath("proofs", "r57").glob(f"walk_lane{lane}_{head}_*")', 'ROOT.joinpath("proofs", "r58").glob(f"walk_lane{lane}_{head}_*")')
    # r57_boss is ON by default since Run 57's Build 1: the fight check runs on every boss walk unless the walk turned the row off
    s = rep(s, 'if walk == "boss" and "r57_boss" in rows and (ROOT / "rooms/boss/wasteland_r57.tscn").exists():',
            'if walk == "boss" and (ROOT / "rooms/boss/wasteland_r57.tscn").exists():')
    s = rep(s, 'art_out = ROOT / "proofs" / "r57" / lane / "art_checks" / head', 'art_out = ROOT / "proofs" / "r58" / lane / "art_checks" / head')
    s = rep(s, 'str(ROOT / "tools/r57/walk_audit.py")', 'str(ROOT / "tools/r58/walk_audit.py")')
    s = rep(s, '    if lane == "d":  # Run 57: the float / pop-in suites ride on lane d (the boss drawn + its painted arena)\n',
            '    if lane == "y":  # Run 58: the float / pop-in suites ride on lane y (the tutorial\'s place drawn, then the weakest area)\n')
    s = rep(s, '(ROOT / "proofs" / "r57").glob(f"walk_lane{lane}_hall_*")', '(ROOT / "proofs" / "r58").glob(f"walk_lane{lane}_hall_*")')
    s = rep(s, 'glob(f"r57_{lane}_*test.gd")', 'glob(f"r58_{lane}_*test.gd")')
    s = rep(s, 'no tests/r57_{lane}_*_test.gd suites yet', 'no tests/r58_{lane}_*_test.gd suites yet')
    s = rep(s, 'str(ROOT / "tools/r57/suites.py"), ",".join(have)', 'str(ROOT / "tools/r58/suites.py"), ",".join(have)')
    write("lane_check_r58.py", s)


def gen_suites() -> None:
    s = read("suites.py")
    s = rep(s, '"""Run 57 lead (from tools/r56/suites.py)', '"""Run 58 lead (from tools/r57/suites.py)')
    s = rep(s, 'python tools/r57/suites.py r57_lead_wiring_test r52_w_warm_test,r57_off_test', 'python tools/r58/suites.py r58_lead_wiring_test r52_w_warm_test,r58_off_test')
    s = runnum(s, {'proofs/r57/suites/': 1, '"-r57"': 2, '"r57")': 1, '"calamity-demo-3-r57"': 1, 'CalamityGodotR57': 1, '"proofs" / "r57"': 1})
    assert "r57" not in s.lower().replace("from tools/r57", ""), [ln for ln in s.splitlines() if "r57" in ln.lower()]
    write("suites.py", s)


def gen_walk_audit() -> None:
    s = read("walk_audit.py")
    s = rep(s, '# Run 57 lead (from tools/r56/walk_audit.py)',
            '# Run 58 lead (from tools/r57/walk_audit.py): the run number moved to r58 (out dir proofs/r58/w, user folder calamity-demo-3-r58<lane>, slot CalamityGodotR58<Lane>).\n'
            '# Run 57 lead (from tools/r56/walk_audit.py)')
    s = rep(s, '  python tools/r57/walk_audit.py --build=', '  python tools/r58/walk_audit.py --build=')
    s = rep(s, 'Output: proofs/r57/w/<build>_<hash>/', 'Output: proofs/r58/w/<build>_<hash>/')
    s = runnum(s, {'os.environ.setdefault("CALAMITY_RUN_DIR", "r57")': 1, '"-r57"': 2, '"calamity-demo-3-r57"': 1, 'CalamityGodotR57" + _LANE': 1, '"proofs" / "r57" / "w"': 1})
    write("walk_audit.py", s)


def gen_build_walks() -> None:
    s = read("build_walks.py")
    s = rep(s, '"""Run 57 lead (from tools/r56/build_walks.py)', '"""Run 58 lead (from tools/r57/build_walks.py)')
    s = rep(s, 'python tools/r57/build_walks.py', 'python tools/r58/build_walks.py')
    s = rep(s, '[--rows=r57_no_fall,r57_moonshot]', '[--rows=r58_tutorial,r58_boss_std,r58_flow]')
    s = rep(s, '"trials": ["--start=trials", "--max=560", "--timeout=590"],\n',
            '"trials": ["--start=trials", "--max=560", "--timeout=590"],\n         "forest_boss": ["--start=sapheart", "--max=300", "--timeout=420"],\n')
    s = runnum(s, {'proofs/r57/walks/': 1, '"proofs" / "r57" / "walks"': 1, 'env["CALAMITY_RUN_DIR"] = "r57"': 1, '"calamity-demo-3-r57"': 1, 'CalamityGodotR57"': 1})
    write("build_walks.py", s)


def gen_sweep() -> None:
    s = read("sweep.py")
    s = rep(s, '"""Run 57 lead (from tools/r56/sweep.py)', '"""Run 58 lead (from tools/r57/sweep.py)')
    s = rep(s, 'python tools/r57/sweep.py', 'python tools/r58/sweep.py')
    s = rep(s, '[--r57=1]\n  (--r57=1 adds every <root>/tests/r57_*_test.gd not already in the list, one process each; no --list = those r57 suites only)',
            '[--r58=1]\n  (--r58=1 adds every <root>/tests/r58_*_test.gd not already in the list, one process each; no --list = those r58 suites only)')
    s = rep(s, 'if args.get("r57") == "1" or "list" not in args:  # Run 57: the run\'s own suites (tests/r57_*) ride along',
            'if args.get("r58") == "1" or "list" not in args:  # Run 58: the run\'s own suites (tests/r58_*) ride along')
    s = rep(s, 'glob("r57_*_test.gd")', 'glob("r58_*_test.gd")')
    s = runnum(s, {'tools/r57/suites.py': 1, 'proofs/r57/sweep_': 1, 'env["CALAMITY_RUN_DIR"] = "r57"': 1, '"calamity-demo-3-r57sweep"': 1, 'CalamityGodotR57Sweep': 1,
                   '"proofs" / "r57"': 1, '"tools" / "r57"': 1})
    write("sweep.py", s)


def gen_flip() -> None:
    s = read("flip.py")
    s = rep(s, '"""Run 57 lead (from tools/r56/flip.py): flip R57 rows ON or OFF by default, with MIGRATIONS[20] and SAVE_VERSION 20 kept in step (tests/r57_lead_migration_test.gd).\n'
               'Before the first flip: f2_tunables.gd needs one `const R57_<ROW>_DEFAULT: bool = false` line per row (the regex below must find exactly one).',
            '"""Run 58 lead (from tools/r57/flip.py): flip R58 rows (and Run 57\'s r57_moonshot) ON or OFF by default, with MIGRATIONS[21] and SAVE_VERSION 21 kept in\n'
            'step (tests/r8_settings_migration_test.gd). The change is LEFT UNCOMMITTED (Run 57 lesson 6: commit only after the suites on the new default are green).\n'
            'Every row needs its `const <ROW>_DEFAULT: bool = ...` line in f2_tunables.gd already (exactly one); a missing const is a clean failure, never created.\n'
            '--file=<path> flips a copy of f2_tunables.gd instead (a dry test).')
    s = rep(s, '  python tools/r57/flip.py on r57_boss "<why: the look, the walks>"', '  python tools/r58/flip.py on r58_tutorial "<why: the look, the walks>"')
    s = rep(s, '  python tools/r57/flip.py off r57_no_fall "<why>"', '  python tools/r58/flip.py off r58_flow "<why>"')
    s = rep(s, 'Only the R57 rows flip here: r57_boss, r57_no_fall, r57_moonshot, r57_lines (',
            'Only these flip here: r58_tutorial, r58_boss_std, r58_flow, any later r58_<area>, and r57_moonshot (')
    s = rep(s, 'R57_ROWS = {"r57_boss", "r57_no_fall", "r57_moonshot", "r57_lines"}',
            'R58_ROWS = {"r58_tutorial", "r58_boss_std", "r58_flow", "r57_moonshot"}\n\n\n'
            'def flippable(r: str) -> bool:\n'
            '    return r in R58_ROWS or re.fullmatch(r"r58_[a-z0-9_]+", r) is not None')
    s = rep(s, '    mode, rows, why = sys.argv[1], [a for a in sys.argv[2:-1]], sys.argv[-1]\n',
            '    argv = [a for a in sys.argv if not a.startswith("--file=")]\n'
            '    fpath = next((Path(a[7:]) for a in sys.argv if a.startswith("--file=")), F)\n'
            '    mode, rows, why = argv[1], [a for a in argv[2:-1]], argv[-1]\n')
    s = rep(s, 'and set(rows) <= R57_ROWS, "usage: flip.py on|off <r57 row...> \\"<why>\\""',
            'and all(flippable(r) for r in rows), "usage: flip.py on|off <r58 row...> \\"<why>\\""')
    s = rep(s, '    s = F.read_text(encoding="utf-8")\n    for r in rows:\n        m = re.findall(r"^const %s_DEFAULT: bool = (true|false).*$" % r.upper(), s, re.M)\n        assert len(m) == 1, (r, len(m))\n',
            '    s = fpath.read_text(encoding="utf-8")\n'
            '    for r in rows:\n'
            '        m = re.findall(r"^const %s_DEFAULT: bool = (true|false).*$" % r.upper(), s, re.M)\n'
            '        if len(m) != 1:\n'
            '            print("FLIP FAILED (nothing written): %s has %d `const %s_DEFAULT: bool = ...` line(s) in %s; it needs exactly one (add the row first, flip.py never creates it)"\n'
            '                  % (r, len(m), r.upper(), fpath.as_posix()))\n'
            '            return 2\n'
            '    for r in rows:\n')
    s = rep(s, '"const %s_DEFAULT: bool = %s  # Run 57 lead: %s"', '"const %s_DEFAULT: bool = %s  # Run 58 lead: %s"')
    s = rep(s, '    m20 = re.search(r", 20: \\{([^}]*)\\}", s)\n    cur = [e.strip() for e in m20.group(1).split(", &") if e.strip()] if m20 else []\n',
            '    m21 = re.search(r", 21: \\{([^}]*)\\}", s)\n    cur = [e.strip() for e in m21.group(1).split(", &") if e.strip()] if m21 else []\n')
    s = rep(s, 'entry = ", 20: {%s}" % ', 'entry = ", 21: {%s}" % ')
    s = rep(s, '''    if m20:
        assert s.count(m20.group(0)) == 1
        s = s.replace(m20.group(0), entry)
    else:
        tail = '&"r56_anim": [false, true]}}'  # the end of MIGRATIONS[19], the last entry today
        assert s.count(tail) == 1
        s = s.replace(tail, '&"r56_anim": [false, true]}%s}' % entry)
''', '''    if m21:
        assert s.count(m21.group(0)) == 1
        s = s.replace(m21.group(0), entry)
    else:
        tail = '&"r57_no_fall": [false, true]}}'  # the end of MIGRATIONS[20], the last entry today
        if s.count(tail) != 1:
            print("FLIP FAILED (nothing written): the end of MIGRATIONS[20] (%s) is at %d site(s), not 1" % (tail, s.count(tail)))
            return 3
        s = s.replace(tail, '&"r57_no_fall": [false, true]}%s}' % entry)
''')
    s = rep(s, '''    if old[0] == "19" and ids:
        s = s.replace("const SAVE_VERSION: int = 19  # ", "const SAVE_VERSION: int = 20  # Run 57: 20 = the R57 rows the lead turned ON; ", 1)
    F.write_text(s, encoding="utf-8", newline="\\n")
''', '''    if old[0] == "20" and ids:
        s = s.replace("const SAVE_VERSION: int = 20  # ", "const SAVE_VERSION: int = 21  # Run 58: 21 = the R58 rows the lead turned ON; ", 1)
    fpath.write_text(s, encoding="utf-8", newline="\\n")
''')
    s = rep(s, 'print("flip %s: %s; MIGRATIONS[20] = %s" % (mode, ", ".join(rows), ids))',
            'print("flip %s: %s; MIGRATIONS[21] = %s (UNCOMMITTED: run the suites on the new default first)" % (mode, ", ".join(rows), ids))')
    write("flip.py", s)


def gen_small() -> None:
    s = read("walkread.py")
    s = rep(s, '"""Run 57 lead: read one walk\'s log (result, ASSISTs, R57 notes,', '"""Run 58 lead (from tools/r57/walkread.py): read one walk\'s log (result, ASSISTs, R57/R58 notes,')
    s = rep(s, 'if "R57 NOTE" in str(e.get("what", ""))', 'if "R57 NOTE" in str(e.get("what", "")) or "R58 NOTE" in str(e.get("what", ""))')
    write("walkread.py", s)
    s = read("sum24.py")
    s = rep(s, '"""Run 57 lead: add up a 24-fight reading (four seed logs of tools/r57/boss_balance.tscn).',
            '"""Run 58 lead (from tools/r57/sum24.py; the stage stays tools/r57/boss_balance.tscn, FROZEN, and prints "R57 BOSSES"): add up a 24-fight reading (four seed logs).')
    write("sum24.py", s)
    s = read("log_line.py")
    s = rep(s, '"""Run 57 lead:', '"""Run 58 lead (from tools/r57/log_line.py):')
    s = rep(s, 'root / "docs/goal57/ITER_LEAD.md"', 'root / "docs/goal58/ITER_LEAD.md"')
    write("log_line.py", s)
    s = read("fill.py")
    s = rep(s, '"""Run 57 lead:', '"""Run 58 lead (from tools/r57/fill.py):')
    s = rep(s, 'python tools/r57/fill.py', 'python tools/r58/fill.py')
    write("fill.py", s)
    s = read("features.py")
    s = rep(s, '"""Run 57 lead:', '"""Run 58 lead (from tools/r57/features.py):')
    s = rep(s, 'python tools/r57/features.py --red', 'python tools/r58/features.py --red')
    s = rep(s, 'python tools/r57/features.py --check', 'python tools/r58/features.py --check')
    a, b = s.index("ENTRIES: list[tuple[str, str, str]] = ["), s.index("]\n\n\ndef main()") + 2
    s = s[:a] + '''def _entries() -> list[tuple[str, str, str]]:
    """Run 58: one entry per tests/r58_*_test.gd (id r58.<lane>.<rest>; desc = the suite's first comment line), found at run time."""
    out: list[tuple[str, str, str]] = []
    for p in sorted((ROOT / "tests").glob("r58_*_test.gd")):
        parts = p.stem[len("r58_"):-len("_test")].split("_", 1)
        fid = "r58." + ".".join(parts)
        desc = next((ln.lstrip("#").strip() for ln in p.read_text(encoding="utf-8").splitlines() if ln.startswith("#") and ln.lstrip("#").strip()), p.stem)
        out.append((fid, desc[:300], "tests/" + p.name))
    return out


ENTRIES = _entries()''' + s[b - 1:]
    write("features.py", s)


if __name__ == "__main__":
    (ROOT / "tools" / "r58").mkdir(exist_ok=True)
    gen_merge()
    gen_lane_check()
    gen_suites()
    gen_walk_audit()
    gen_build_walks()
    gen_sweep()
    gen_flip()
    gen_small()
    print("wrote tools/r58/merge.py, lane_check_r58.py, suites.py, walk_audit.py, build_walks.py, sweep.py, flip.py, walkread.py, sum24.py, log_line.py, fill.py, features.py")
