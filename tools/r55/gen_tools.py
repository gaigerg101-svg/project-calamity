#!/usr/bin/env python3
"""Run 55 lead (step 0): writes tools/r55/merge.py, lane_check_r55.py, suites.py, walk_audit.py, build_walks.py, sweep.py, crawl.py and flip.py
from Run 54's tools in tools/r54/. Every replacement is asserted to hit exactly the expected number of sites (Run 22 lesson 1).
Run once on main: python tools/r55/gen_tools.py   (re-runnable: it only reads tools/r54/ and overwrites tools/r55/)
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
    return (ROOT / "tools/r54" / name).read_text(encoding="utf-8")


def write(name: str, s: str) -> None:
    (ROOT / "tools/r55" / name).write_text(s, encoding="utf-8", newline="\n")


def gen_merge() -> None:
    s = read("merge.py")
    s = rep(s, '"""Run 54 lead (from tools/r53/merge.py;',
            '"""Run 55 lead (from tools/r54/merge.py; adds HUNKED_R54 = HUNKED_R53 + the Run 54 enemy files (r54_enemy_gold, snow_enemies, snow_bot, wl_bot, enemy_hall) vs v3-r54-final, '
            'BEGIN/END += # R55 / # R55A / # R55N / # R55D (a guard marker is matched as a SUBSTRING of a line, so every lane spelling is listed); a file that did not exist at v3-r54-final is open). '
            'Run 54 lead (from tools/r53/merge.py;')
    s = rep(s, '  python tools/r50/merge.py <sha> "<message>" [--no-import] [--atlas-too]', '  python tools/r55/merge.py <sha> "<message>" [--no-import] [--atlas-too]')
    s = rep(s, '  python tools/r50/merge.py --guard', '  python tools/r55/merge.py --guard')
    s = rep(s, '  python tools/r50/merge.py --atlas ', '  python tools/r55/merge.py --atlas ')
    old_begin = ('BEGIN = ("# R47 begin", "# R48 begin", "# R49 begin", "# R50 begin", "# R51 begin", "# R52 begin", "# R53 begin", "# R54 begin")')
    new_begin = ('# Run 55: the same + the Run 54 enemy files, hunks only vs v3-r54-final (enemy_art.gd and ichor_enemy.gd are already hunks-only through HUNKED_R51)\n'
                 'HUNKED_R54 = list(HUNKED_R53) + ["game/enemies/r54_enemy_gold.gd", "game/enemies/snow/snow_enemies.gd", "game/world/snow/snow_bot.gd", "game/world/wasteland/wl_bot.gd", "rooms/enemies/enemy_hall.gd"]\n'
                 'BEGIN = ("# R47 begin", "# R48 begin", "# R49 begin", "# R50 begin", "# R51 begin", "# R52 begin", "# R53 begin", "# R54 begin", "# R55 begin", "# R55A begin", "# R55N begin", "# R55D begin")')
    s = rep(s, old_begin, new_begin)
    s = rep(s, 'END = ("# R47 end", "# R48 end", "# R49 end", "# R50 end", "# R51 end", "# R52 end", "# R53 end", "# R54 end")',
            'END = ("# R47 end", "# R48 end", "# R49 end", "# R50 end", "# R51 end", "# R52 end", "# R53 end", "# R54 end", "# R55 end", "# R55A end", "# R55N end", "# R55D end")')
    r53_pairs = '    pairs += [("v3-r53-final", n) for n in git("diff", "--name-only", "v3-r53-final", "--", *HUNKED_R53).stdout.split()]\n'
    s = rep(s, r53_pairs, r53_pairs + '    pairs += [("v3-r54-final", n) for n in git("diff", "--name-only", "v3-r54-final", "--", *HUNKED_R54).stdout.split()]\n')
    r53_skip = '            continue  # Run 54: a file new since v3-r53-final is its lane\'s own\n'
    s = rep(s, r53_skip, r53_skip + '        if base == "v3-r54-final" and git("cat-file", "-e", "%s:%s" % (base, n), check=False).returncode != 0:\n'
                                    '            continue  # Run 55: a file new since v3-r54-final is its lane\'s own\n')
    s = rep(s, "outside '# R47-R54 begin/end'", "outside '# R47-R55 begin/end'")
    s = rep(s, 'dest = ROOT / "_to_delete" / "r54" / "merge_blockers"', 'dest = ROOT / "_to_delete" / "r55" / "merge_blockers"')
    s = rep(s, 'print("GUARD (R54): "', 'print("GUARD (R55): "', 2)
    s = rep(s, r'CALAMITY_RUN_DIR="r54", CALAMITY_GODOT_SLOT="Local\\CalamityGodotR54Import"', r'CALAMITY_RUN_DIR="r55", CALAMITY_GODOT_SLOT="Local\\CalamityGodotR55Import"')
    s = rep(s, 'full = msg + "\\n\\nCo-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>"', 'full = msg + "\\n\\nCo-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>"')  # unchanged: asserts the line is there
    write("merge.py", s)


def gen_lane_check() -> None:
    s = read("lane_check_r54.py")
    old_head = r'''"""Run 54 lead: tools/r53/lane_check_r53.py for lanes q|m|b|lead. Two foreground calls before every head:
  python tools/r54/lane_check_r54.py <q|m|b> --no-suites --beat=<beat> [--hall] [--ui]   (the room step with the lane's rows ON, <= 5 min; b: --beat=snow_s6 and --hall; q: --ui = the UI probe)
  python tools/r54/lane_check_r54.py <q|m|b> --no-room --tests=r54_off_test,<your grep hits>   (suites, <= 8 min)
--art: the art checks on *_r54*.png layers (a head that adds art). --observe=<beat>: the observer walk vs tools/r53/room_base.json.
'''
    new_head = r'''"""Run 55 lead: tools/r54/lane_check_r54.py for lanes a|n|d|lead (a = enemy animation, n = new enemies, d = attack sets + world art). Two foreground calls before every head:
  python tools/r55/lane_check_r55.py <a|n|d> --no-suites --beat=<beat> [--hall] [--art]   (the room step with the lane's rows ON, <= 5 min)
  python tools/r55/lane_check_r55.py <a|n|d> --no-room --tests=r55_off_test,<your grep hits>   (suites tests/r55_<lane>_*test.gd + --tests=, <= 8 min)
--art: the art checks on *_r55*.png layers (a head that adds art) + a reminder line: run check.ps1 -Smoke before the head (this check skips pixel_lint).
--observe=<beat>: the observer walk (tools/r55/walk_audit.py) vs tools/r53/room_base.json. Lane d also runs the float / pop-in suites (r32_p_float_gate_test, r32_l_no_popin_test, r45_w_float_test).
No UI probe (Run 54's --ui was lane Q's; Run 55 has no UI lane).
Run 54 header: tools/r53/lane_check_r53.py for lanes q|m|b|lead, rows r54_*, the same room step / --art / --observe.
'''
    s = rep(s, old_head, new_head)
    s = rep(s, 'LANE_ROWS = {"q": ["--f2.r54_fixes=on", "--f2.r54_ui=on"], "m": ["--f2.r54_move_fixes=on", "--f2.r54_gameplay=on"], "b": ["--f2.r54_boss_fixes=on", "--f2.r54_boss_polish=on"]}',
            'LANE_ROWS = {"a": ["--f2.r55_enemy_anim=on"], "n": ["--f2.r55_new_enemies=on"], "d": ["--f2.r55_attack_sets=on", "--f2.r55_world_art=on"]}')
    s = rep(s, 'sys.argv[1] not in ("q", "m", "b", "lead")', 'sys.argv[1] not in ("a", "n", "d", "lead")')
    s = rep(s, 'os.environ.setdefault("CALAMITY_RUN_DIR", "r54")', 'os.environ.setdefault("CALAMITY_RUN_DIR", "r55")')
    s = rep(s, 'f"calamity-demo-3-r54{lane}"', 'f"calamity-demo-3-r55{lane}"')
    s = rep(s, r'"Local\\CalamityGodotR54" + lane.upper()', r'"Local\\CalamityGodotR55" + lane.upper()')
    s = rep(s, 'LANE CHECK r54 {lane}', 'LANE CHECK r55 {lane}')
    s = rep(s, 'out = ROOT / "proofs" / "r54" / "lane_check"', 'out = ROOT / "proofs" / "r55" / "lane_check"')
    s = rep(s, 'if lane in ("q", "m", "b") and args.get("beat")', 'if lane in ("a", "n", "d") and args.get("beat")')
    # the art step: the *_r55* layers, and ONE reminder line in the summary (REDTEAM: the lane check skips pixel_lint)
    art_if = '    if "--art" in flags and "--no-room" not in flags:  # REDTEAM 7: the art checks every head that touches art\n'
    s = rep(s, art_if, art_if + r'''        lines.append("  art head: run powershell -NoProfile -ExecutionPolicy Bypass -File tools\\check.ps1 -Smoke before the head (the lane check skips pixel_lint)")
''')
    s = rep(s, "the per-head step is the fast passes on the R53 layers + provenance;", "the per-head step is the fast passes on the R55 layers + provenance;")
    s = rep(s, 'r53_layers', 'r55_layers', 4)
    s = rep(s, 'rglob("*_r54*.png")', 'rglob("*_r55*.png")')
    s = rep(s, 'str(ROOT / "tools/r54/walk_audit.py")', 'str(ROOT / "tools/r55/walk_audit.py")')
    # the float / pop-in suites: generic checks of the world's look, so they ride on lane d (attack sets + world art), no longer on the dropped lane q
    s = rep(s, '    if lane == "q":\n        for t in ("r32_p_float_gate_test", "r32_l_no_popin_test", "r45_w_float_test"):',
            '    if lane == "d":  # Run 55: the float / pop-in suites ride on lane d (world art + attack sets); lane q does not exist this run\n        for t in ("r32_p_float_gate_test", "r32_l_no_popin_test", "r45_w_float_test"):')
    s = rep(s, '(ROOT / "proofs" / "r54").glob(f"walk_lane{lane}_hall_*")', '(ROOT / "proofs" / "r55").glob(f"walk_lane{lane}_hall_*")')
    # lane Q's UI probe is dropped (no UI lane this run)
    s = cut(s, '    if lane == "q" and "--ui" in flags:  # Run 54: the UI probe', '    if "--no-suites" not in flags:\n        from run_suite import run_suite')
    s = rep(s, 'glob(f"r54_{lane}_*test.gd")', 'glob(f"r55_{lane}_*test.gd")')
    s = rep(s, 'no tests/r54_{lane}_*_test.gd suites yet', 'no tests/r55_{lane}_*_test.gd suites yet')
    write("lane_check_r55.py", s)


def gen_suites() -> None:
    s = read("suites.py")
    s = rep(s, '"""Run 54 lead: gdUnit4 suites through godot_slot.', '"""Run 55 lead (from tools/r54/suites.py): gdUnit4 suites through godot_slot.')
    s = rep(s, 'python tools/r54/suites.py r54_lead_wiring_test r52_w_warm_test,r54_off_test [--timeout=560]', 'python tools/r55/suites.py r55_lead_wiring_test r52_w_warm_test,r55_off_test [--timeout=560]')
    s = rep(s, 'proofs/r54/suites/<first>.txt', 'proofs/r55/suites/<first>.txt')
    s = rep(s, '_LANE = ROOT.name.rsplit("-r54", 1)[1] if "-r54" in ROOT.name else "lead"', '_LANE = ROOT.name.rsplit("-r55", 1)[1] if "-r55" in ROOT.name else "lead"')
    s = rep(s, 'os.environ.setdefault("CALAMITY_RUN_DIR", "r54")', 'os.environ.setdefault("CALAMITY_RUN_DIR", "r55")')
    s = rep(s, '"calamity-demo-3-r54" + _LANE', '"calamity-demo-3-r55" + _LANE')
    s = rep(s, r'r"Local\CalamityGodotR54" + _LANE.capitalize()', r'r"Local\CalamityGodotR55" + _LANE.capitalize()')
    s = rep(s, 'out = ROOT / "proofs" / "r54" / "suites"', 'out = ROOT / "proofs" / "r55" / "suites"')
    write("suites.py", s)


def gen_walk_audit() -> None:
    s = read("walk_audit.py")
    s = rep(s, '# Run 54 lead: tools/r53f/walk_audit.py with the out dir proofs/r54/w',
            '# Run 55 lead (from tools/r54/walk_audit.py): the run number moved to r55 (out dir proofs/r55/w, user folder calamity-demo-3-r55<lane>, slot CalamityGodotR55<Lane>; a worktree named ...-r55<lane> is that lane, main = Lead).\n'
            '# Run 54 lead: tools/r53f/walk_audit.py with the out dir proofs/r54/w')
    s = rep(s, '  python tools/r52w/walk_audit.py --build=', '  python tools/r55/walk_audit.py --build=')
    s = rep(s, 'Output: proofs/r52/w/<build>_<hash>/', 'Output: proofs/r55/w/<build>_<hash>/')
    s = rep(s, 'os.environ.setdefault("CALAMITY_RUN_DIR", "r54")', 'os.environ.setdefault("CALAMITY_RUN_DIR", "r55")')
    s = rep(s, '_LANE = ROOT.name.rsplit("-r54", 1)[1] if "-r54" in ROOT.name else "lead"', '_LANE = ROOT.name.rsplit("-r55", 1)[1] if "-r55" in ROOT.name else "lead"')
    s = rep(s, '"calamity-demo-3-r54" + _LANE', '"calamity-demo-3-r55" + _LANE')
    s = rep(s, r'"Local\\CalamityGodotR54" + _LANE.capitalize()', r'"Local\\CalamityGodotR55" + _LANE.capitalize()')
    s = rep(s, 'out = ROOT / "proofs" / "r54" / "w" / f"{build}_{head}"', 'out = ROOT / "proofs" / "r55" / "w" / f"{build}_{head}"')
    write("walk_audit.py", s)


def gen_build_walks() -> None:
    s = read("build_walks.py")
    s = rep(s, '"""Run 54 lead: a build\'s walks,', '"""Run 55 lead (from tools/r54/build_walks.py): a build\'s walks,')
    s = rep(s, 'python tools/r54/build_walks.py --root=C:/Users/gaige/calamity-demo-3-ci --tag=b1 --walks=import,begin,hall,den,trials [--rows=r54_fixes,r54_move_fixes,...]',
            'python tools/r55/build_walks.py --root=C:/Users/gaige/calamity-demo-3-ci --tag=b1 --walks=import,begin,hall,den,trials [--rows=r55_attack_sets,r55_enemy_anim,r55_new_enemies]')
    s = rep(s, 'Writes <main>/proofs/r54/walks/<tag>.txt', 'Writes <main>/proofs/r55/walks/<tag>.txt')
    s = rep(s, 'out = MAIN / "proofs" / "r54" / "walks"', 'out = MAIN / "proofs" / "r55" / "walks"')
    s = rep(s, 'env["CALAMITY_RUN_DIR"] = "r54"', 'env["CALAMITY_RUN_DIR"] = "r55"')
    s = rep(s, 'env["CALAMITY_USER_TAG"] = "calamity-demo-3-r54" + args.get("slot", "walk").lower()', 'env["CALAMITY_USER_TAG"] = "calamity-demo-3-r55" + args.get("slot", "walk").lower()')
    s = rep(s, r'env["CALAMITY_GODOT_SLOT"] = r"Local\CalamityGodotR54" + args.get("slot", "Walk")', r'env["CALAMITY_GODOT_SLOT"] = r"Local\CalamityGodotR55" + args.get("slot", "Walk")')
    write("build_walks.py", s)


def gen_sweep() -> None:
    s = read("sweep.py")
    s = rep(s, '"""Run 54 lead: a suite sweep', '"""Run 55 lead (from tools/r54/sweep.py): a suite sweep')
    s = rep(s, 'python tools/r54/sweep.py --root=', 'python tools/r55/sweep.py --root=')
    s = rep(s, 'through <root>/tools/r54/suites.py; writes', 'through <root>/tools/r55/suites.py; writes')
    s = rep(s, '<main>/proofs/r54/sweep_<tag>_result.txt', '<main>/proofs/r55/sweep_<tag>_result.txt')
    s = rep(s, 'env["CALAMITY_RUN_DIR"] = "r54"', 'env["CALAMITY_RUN_DIR"] = "r55"')
    s = rep(s, 'env["CALAMITY_USER_TAG"] = "calamity-demo-3-r54sweep" + tag', 'env["CALAMITY_USER_TAG"] = "calamity-demo-3-r55sweep" + tag')
    s = rep(s, r'env["CALAMITY_GODOT_SLOT"] = r"Local\CalamityGodotR54Sweep" + tag', r'env["CALAMITY_GODOT_SLOT"] = r"Local\CalamityGodotR55Sweep" + tag')
    s = rep(s, 'out = MAIN / "proofs" / "r54" / f"sweep_{tag}_result.txt"', 'out = MAIN / "proofs" / "r55" / f"sweep_{tag}_result.txt"')
    s = rep(s, 'str(root / "tools" / "r54" / "suites.py")', 'str(root / "tools" / "r55" / "suites.py")')
    write("sweep.py", s)


def gen_crawl() -> None:
    s = read("crawl.py")
    s = rep(s, '"""Run 54 lead: the baseline bug crawl', '"""Run 55 lead (from tools/r54/crawl.py): the baseline bug crawl')
    s = rep(s, 'python tools/r54/crawl.py --root=', 'python tools/r55/crawl.py --root=')
    # Run 54's crawl still ran r53f's walk_audit (it wrote proofs/r53/w); Run 55 runs its own tools/r55/walk_audit.py, which writes proofs/r55/w
    s = rep(s, 'Runs <root>/tools/r53f/walk_audit.py per beat', 'Runs <root>/tools/r55/walk_audit.py per beat')
    s = rep(s, '<main>/proofs/r54/crawl/<tag>/<beat>/ and writes <main>/proofs/r54/crawl/<tag>/CRAWL.txt', '<main>/proofs/r55/crawl/<tag>/<beat>/ and writes <main>/proofs/r55/crawl/<tag>/CRAWL.txt')
    s = rep(s, 'out = MAIN / "proofs" / "r54" / "crawl" / tag', 'out = MAIN / "proofs" / "r55" / "crawl" / tag')
    s = rep(s, 'env["CALAMITY_RUN_DIR"] = "r54"', 'env["CALAMITY_RUN_DIR"] = "r55"')
    s = rep(s, 'env["CALAMITY_USER_TAG"] = "calamity-demo-3-r54crawl"', 'env["CALAMITY_USER_TAG"] = "calamity-demo-3-r55crawl"')
    s = rep(s, r'env["CALAMITY_GODOT_SLOT"] = r"Local\CalamityGodotR54Crawl"', r'env["CALAMITY_GODOT_SLOT"] = r"Local\CalamityGodotR55Crawl"')
    s = rep(s, 'build = f"r54{tag}_{b}"', 'build = f"r55{tag}_{b}"')
    s = rep(s, 'str(root / "tools" / "r53f" / "walk_audit.py")', 'str(root / "tools" / "r55" / "walk_audit.py")')
    s = rep(s, 'src = root / "proofs" / "r53" / "w" / f"{build}_{head}"', 'src = root / "proofs" / "r55" / "w" / f"{build}_{head}"')
    write("crawl.py", s)


def gen_flip() -> None:
    s = read("flip.py")
    s = rep(s, '"""Run 54 lead: flip R54 rows ON or OFF by default, with MIGRATIONS[17] and SAVE_VERSION 17 kept in step (tests/r54_lead_migration_test.gd).',
            '"""Run 55 lead (from tools/r54/flip.py): flip R55 rows ON or OFF by default, with MIGRATIONS[18] and SAVE_VERSION 18 kept in step (tests/r55_lead_migration_test.gd).')
    s = rep(s, '  python tools/r54/flip.py on r54_fixes r54_move_fixes "<why: the look, the walks>"', '  python tools/r55/flip.py on r55_attack_sets r55_enemy_anim "<why: the look, the walks>"')
    s = rep(s, '  python tools/r54/flip.py off r54_fixes "<why>"', '  python tools/r55/flip.py off r55_attack_sets "<why>"')
    s = rep(s, 'One site per replace (asserted). R54 MOVE ASSISTS and R54 BEGIN PARTS never flip here (GG\'s feel; the showcase).',
            'One site per replace (asserted). R55 WORLD ART and R55 BEGIN never flip here (a new look merges OFF until it passes the lead\'s eye beside the last build GG saw; BEGIN = the showcase).')
    s = rep(s, 'NEVER = {"r54_move_assists", "r54_begin"}', 'NEVER = {"r55_world_art", "r55_begin"}')
    s = rep(s, '"const %s_DEFAULT: bool = %s  # Run 54 lead: %s"', '"const %s_DEFAULT: bool = %s  # Run 55 lead: %s"')
    s = rep(s, '    m17 = re.search(r", 17: \\{([^}]*)\\}", s)\n    cur = [e.strip() for e in m17.group(1).split(", &") if e.strip()] if m17 else []\n',
            '    m18 = re.search(r", 18: \\{([^}]*)\\}", s)\n    cur = [e.strip() for e in m18.group(1).split(", &") if e.strip()] if m18 else []\n')
    s = rep(s, 'entry = ", 17: {%s}" % ', 'entry = ", 18: {%s}" % ')
    s = rep(s, '''    if m17:
        assert s.count(m17.group(0)) == 1
        s = s.replace(m17.group(0), entry)
    else:
        tail = '&"r53_world_anim": [false, true]}}'
        assert s.count(tail) == 1
        s = s.replace(tail, '&"r53_world_anim": [false, true]}%s}' % entry)
''', '''    if m18:
        assert s.count(m18.group(0)) == 1
        s = s.replace(m18.group(0), entry)
    else:
        tail = '&"r54_enemies": [false, true]}}'
        assert s.count(tail) == 1
        s = s.replace(tail, '&"r54_enemies": [false, true]}%s}' % entry)
''')
    s = rep(s, '''    if old[0] == "16" and ids:
        s = s.replace("const SAVE_VERSION: int = 16  # ", "const SAVE_VERSION: int = 17  # Run 54: 17 = the R54 rows the lead turned ON; ", 1)
''', '''    if old[0] == "17" and ids:
        s = s.replace("const SAVE_VERSION: int = 17  # ", "const SAVE_VERSION: int = 18  # Run 55: 18 = the R55 rows the lead turned ON; ", 1)
''')
    s = rep(s, 'print("flip %s: %s; MIGRATIONS[17] = %s"', 'print("flip %s: %s; MIGRATIONS[18] = %s"')
    write("flip.py", s)


if __name__ == "__main__":
    (ROOT / "tools" / "r55").mkdir(exist_ok=True)
    gen_merge()
    gen_lane_check()
    gen_suites()
    gen_walk_audit()
    gen_build_walks()
    gen_sweep()
    gen_crawl()
    gen_flip()
    print("wrote tools/r55/merge.py, lane_check_r55.py, suites.py, walk_audit.py, build_walks.py, sweep.py, crawl.py, flip.py")
