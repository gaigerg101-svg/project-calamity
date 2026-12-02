#!/usr/bin/env python3
"""Run 59 lead (step 0, the lead's helper): writes tools/r59/merge.py, suites.py, flip.py, lane_check_r59.py, build_walks.py, walk_audit.py,
sweep.py, walkread.py, sum24.py, log_line.py, fill.py and features.py from Run 58's tools in tools/r58/. Every replacement is asserted to
hit exactly the expected number of sites (Run 22 lesson 1). Run once on main: python tools/r59/gen_tools.py (re-runnable: it only reads
tools/r58/ and overwrites those twelve files in tools/r59/).
Lanes (docs/goal59/LANE_RULES.md): t + y = the tutorial (row r59_tutorial, first10 walk); f = the frame and the feel (rows r59_fades,
r59_talk_key, r59_title, r59_path, first10 walk); h = the last fight at Cairnspire (row r59_final_boss, the boss walk from the Wasteland boss).
Kept on purpose: "R57 NOTE" (the Run 57 arena's bot notes), "R57 BOSSES" (the frozen stage), --f2.r57_boss (a Run 57 row), wasteland_r57.
"""
from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def rep(s: str, old: str, new: str, n: int = 1) -> str:
    assert s.count(old) == n, f"expected {n} site(s) of {old!r}, found {s.count(old)}"
    return s.replace(old, new)


def read(name: str) -> str:
    return (ROOT / "tools/r58" / name).read_text(encoding="utf-8")


def write(name: str, s: str) -> None:
    (ROOT / "tools/r59" / name).write_text(s, encoding="utf-8", newline="\n")


# Run 59: the shared files the R59 lanes hunk (docs/goal59/LANE_RULES.md), hunks only vs v3-r58-final; a file new since then is its lane's own
HUNKED_R58_NEW = ["game/ui/menus/f2_tunables.gd", "game/autoload/loadout.gd", "rooms/story/training.gd", "rooms/story/tutorial58/tutorial58.gd",
                  "game/npc/seren_spar.gd", "tools/bots/walkthrough.gd", "tools/bots/walkthrough.py", "rooms/showcase/title.gd", "rooms/showcase/chain.gd",
                  "game/story/story.gd", "game/story/story_lines.gd", "game/autoload/game_state.gd", "rooms/forest/cairnspire_card.gd",
                  "game/ui/pause/pause_menu.gd"]
R59_SPELLINGS = ["R59", "R59T", "R59Y", "R59F", "R59H"]


def gen_merge() -> None:
    missing = [f for f in HUNKED_R58_NEW if not (ROOT / f).exists()]
    assert not missing, f"HUNKED_R58: {missing} do not exist"
    s = read("merge.py")
    s = rep(s, '"""Run 58 lead (from tools/r57/merge.py;',
            '"""Run 59 lead (from tools/r58/merge.py; adds HUNKED_R58 = Run 58\'s guarded files that still exist + the shared files the R59 lanes hunk '
            '(f2_tunables, loadout, the yard, the spar, the walk, the title, the chain, story, story_lines, game_state, the card, pause) vs v3-r58-final, '
            'BEGIN/END += # R59 / # R59T / # R59Y / # R59F / # R59H; in f2_tunables.gd SAVE_VERSION, MIGRATIONS and R57_/R58_/R59_*_DEFAULT lines are '
            'allowed outside the markers (flip.py writes those); a file new since v3-r58-final is its lane\'s own). Run 58 lead (from tools/r57/merge.py;')
    s = rep(s, "python tools/r58/merge.py", "python tools/r59/merge.py", 3)
    s = rep(s, r"R5[78]_\w+_DEFAULT: bool) = ", r"R5[789]_\w+_DEFAULT: bool) = ", 2)
    allow57 = 'ALLOW_R57 = {"game/ui/menus/f2_tunables.gd": re.compile(r"^const (SAVE_VERSION: int|MIGRATIONS: Dictionary|R5[789]_\\w+_DEFAULT: bool) = ")}\n'
    s = rep(s, allow57, allow57 +
            '# Run 59: the same + the shared files the R59 lanes hunk, hunks only vs v3-r58-final (a listed path that no longer exists is dropped; globs kept)\n'
            'HUNKED_R58 = [f for f in dict.fromkeys(list(HUNKED_R57) + [' + ", ".join('"%s"' % f for f in HUNKED_R58_NEW) + ']) if "*" in f or (ROOT / f).exists()]\n'
            '# Run 59: lines flip.py writes outside any marker (vs v3-r58-final only)\n'
            'ALLOW_R58 = {"game/ui/menus/f2_tunables.gd": re.compile(r"^const (SAVE_VERSION: int|MIGRATIONS: Dictionary|R5[789]_\\w+_DEFAULT: bool) = ")}\n')
    s = rep(s, '"# R58F begin")', '"# R58F begin", ' + ", ".join('"# %s begin"' % m for m in R59_SPELLINGS) + ")")
    s = rep(s, '"# R58F end")', '"# R58F end", ' + ", ".join('"# %s end"' % m for m in R59_SPELLINGS) + ")")
    r57_pairs = '    pairs += [("v3-r57-final", n) for n in git("diff", "--name-only", "v3-r57-final", "--", *HUNKED_R57).stdout.split()]\n'
    s = rep(s, r57_pairs, r57_pairs + '    pairs += [("v3-r58-final", n) for n in git("diff", "--name-only", "v3-r58-final", "--", *HUNKED_R58).stdout.split()]\n')
    r57_skip = '            continue  # Run 58: a file new since v3-r57-final is its lane\'s own\n'
    s = rep(s, r57_skip, r57_skip + '        if base == "v3-r58-final" and git("cat-file", "-e", "%s:%s" % (base, n), check=False).returncode != 0:\n'
                                    '            continue  # Run 59: a file new since v3-r58-final is its lane\'s own\n')
    s = rep(s, '            allow = ALLOW_R56.get(n) if base == "v3-r56-final" else ALLOW_R57.get(n) if base == "v3-r57-final" else None\n',
            '            allow = ALLOW_R56.get(n) if base == "v3-r56-final" else ALLOW_R57.get(n) if base == "v3-r57-final" else ALLOW_R58.get(n) if base == "v3-r58-final" else None\n')
    s = rep(s, "continue  # Run 57/58: flip.py's SAVE_VERSION", "continue  # Run 57/58/59: flip.py's SAVE_VERSION")
    s = rep(s, "outside '# R47-R58 begin/end'", "outside '# R47-R59 begin/end'")
    s = rep(s, 'dest = ROOT / "_to_delete" / "r58" / "merge_blockers"', 'dest = ROOT / "_to_delete" / "r59" / "merge_blockers"')
    s = rep(s, 'print("GUARD (R58): "', 'print("GUARD (R59): "', 2)
    s = rep(s, r'CALAMITY_RUN_DIR="r58", CALAMITY_GODOT_SLOT="Local\\CalamityGodotR58Import"', r'CALAMITY_RUN_DIR="r59", CALAMITY_GODOT_SLOT="Local\\CalamityGodotR59Import"')
    write("merge.py", s)


def gen_lane_check() -> None:
    s = read("lane_check_r58.py")
    head = '''"""Run 59 lead: tools/r58/lane_check_r58.py for lanes t|y|f|h|lead (t = the tutorial's rules and the spar; y = the tutorial's look and Seren's
animations; f = the frame and the feel; h = the last fight at Cairnspire). Two foreground calls before every head:
  python tools/r59/lane_check_r59.py <t|y|f|h> --no-suites [--walk=first10|begin|boss|den|forest_boss] [--beat=<beat>] [--rows=<row,row>] [--art] [--hall]
  python tools/r59/lane_check_r59.py <t|y|f|h> --no-room [--off] [--tests=<your grep hits>]   (suites tests/r59_<lane>_*test.gd + --tests=; --off: the OFF proofs in one process)
  python tools/r59/lane_check_r59.py lead [--no-room]   (tests/r59_lead_*test.gd + the OFF proofs in one process)
  python tools/r59/lane_check_r59.py <lane> --plan [...]   (print the plan: env, rows, walk command, suites, OFF group; runs nothing)
Walks: t, y, f, lead = first10 (BEGIN from the title to the Forest); h = boss (from the Wasteland boss's JUMP TO; FAILS unless the notes show the fight).
Rows ON by default: t, y -> r59_tutorial; f -> r59_fades, r59_talk_key, r59_title, r59_path; h -> r59_final_boss; lead -> none. --rows=a,b overrides them.
Env defaults from the lane: CALAMITY_RUN_DIR=r59, CALAMITY_USER_TAG=calamity-demo-3-r59<lane>, CALAMITY_GODOT_SLOT=Local\\\\CalamityGodotR59<LANE>.
Run 58 header follows.
'''
    s = rep(s, '"""Run 58 lead: tools/r57/lane_check_r57.py for lanes', head + 'Run 58 lead: tools/r57/lane_check_r57.py for lanes')
    s = rep(s, 'LANE_ROWS = {"t": ["r58_tutorial"], "y": ["r58_tutorial"], "b": ["r58_boss_std"], "f": ["r58_flow"], "lead": []}\n'
               'LANE_WALK = {"t": "first10", "y": "first10", "b": "boss", "f": "first10", "lead": "first10"}',
            'LANE_ROWS = {"t": ["r59_tutorial"], "y": ["r59_tutorial"], "f": ["r59_fades", "r59_talk_key", "r59_title", "r59_path"], "h": ["r59_final_boss"], "lead": []}\n'
            'LANE_WALK = {"t": "first10", "y": "first10", "f": "first10", "h": "boss", "lead": "first10"}')
    s = rep(s, 'sys.argv[1] not in ("t", "y", "b", "f", "lead")', 'sys.argv[1] not in ("t", "y", "f", "h", "lead")')
    s = rep(s, 'os.environ.setdefault("CALAMITY_RUN_DIR", "r58")', 'os.environ.setdefault("CALAMITY_RUN_DIR", "r59")')
    s = rep(s, 'f"calamity-demo-3-r58{lane}"', 'f"calamity-demo-3-r59{lane}"')
    s = rep(s, '"Local\\\\CalamityGodotR58" + lane.upper()', '"Local\\\\CalamityGodotR59" + lane.upper()')
    s = rep(s, 'LANE CHECK r58 {lane}', 'LANE CHECK r59 {lane}')
    s = rep(s, 'ROOT / "proofs" / "r58" / "lane_check"', 'ROOT / "proofs" / "r59" / "lane_check"')
    s = rep(s, 'ROOT.joinpath("proofs", "r58")', 'ROOT.joinpath("proofs", "r59")')
    s = rep(s, 'ROOT / "proofs" / "r58" / lane / "art_checks" / head', 'ROOT / "proofs" / "r59" / lane / "art_checks" / head')
    s = rep(s, '(ROOT / "proofs" / "r58").glob(f"walk_lane{lane}_hall_*")', '(ROOT / "proofs" / "r59").glob(f"walk_lane{lane}_hall_*")')
    s = rep(s, 'str(ROOT / "tools/r58/walk_audit.py")', 'str(ROOT / "tools/r59/walk_audit.py")')
    s = rep(s, 'str(ROOT / "tools/r58/suites.py")', 'str(ROOT / "tools/r59/suites.py")')
    s = rep(s, "glob(f'r58_{lane}_*test.gd')", "glob(f'r59_{lane}_*test.gd')")
    s = rep(s, 'glob(f"r58_{lane}_*test.gd")', 'glob(f"r59_{lane}_*test.gd")')
    s = rep(s, 'no tests/r58_{lane}_*_test.gd suites yet', 'no tests/r59_{lane}_*_test.gd suites yet')
    write("lane_check_r59.py", s)


def simple(name: str, counts: dict[str, int], extra: list[tuple[str, str, int]] | None = None, out: str | None = None) -> None:
    """The plain run-number moves (r58 -> r59, Run 58 -> Run 59, from tools/r57/ -> from tools/r58/), each asserted to its exact count."""
    s = read(name)
    for old, new, n in extra or []:
        s = rep(s, old, new, n)
    for old, n in counts.items():
        s = rep(s, old, old.replace("58", "59").replace("r57", "r58"), n)
    write(out or name, s)


def gen_flip() -> None:
    s = read("flip.py")
    s = rep(s, '"""Run 58 lead (from tools/r57/flip.py): flip R58 rows (and Run 57\'s r57_moonshot) ON or OFF by default, with MIGRATIONS[21] and SAVE_VERSION 21 kept in',
            '"""Run 59 lead (from tools/r58/flip.py): flip R59 rows ON or OFF by default, with MIGRATIONS[22] and SAVE_VERSION 22 kept in')
    s = rep(s, 'python tools/r58/flip.py on r58_tutorial', 'python tools/r59/flip.py on r59_tutorial')
    s = rep(s, 'python tools/r58/flip.py off r58_flow', 'python tools/r59/flip.py off r59_fades')
    s = rep(s, 'Only these flip here: r58_tutorial, r58_boss_std, r58_flow, any later r58_<area>, and r57_moonshot (',
            'Only these flip here: the six R59 rows and any later r59_<area> (')
    s = rep(s, 'R58_ROWS = {"r58_tutorial", "r58_boss_std", "r58_flow", "r57_moonshot"}',
            'R59_ROWS = {"r59_tutorial", "r59_fades", "r59_talk_key", "r59_title", "r59_path", "r59_final_boss"}')
    s = rep(s, 'return r in R58_ROWS or re.fullmatch(r"r58_[a-z0-9_]+", r) is not None', 'return r in R59_ROWS or re.fullmatch(r"r59_[a-z0-9_]+", r) is not None')
    s = rep(s, 'usage: flip.py on|off <r58 row...>', 'usage: flip.py on|off <r59 row...>')
    s = rep(s, '"const %s_DEFAULT: bool = %s  # Run 58 lead: %s"', '"const %s_DEFAULT: bool = %s  # Run 59 lead: %s"')
    s = rep(s, '    m21 = re.search(r", 21: \\{([^}]*)\\}", s)\n    cur = [e.strip() for e in m21.group(1).split(", &") if e.strip()] if m21 else []\n',
            '    m22 = re.search(r", 22: \\{([^}]*)\\}", s)\n    cur = [e.strip() for e in m22.group(1).split(", &") if e.strip()] if m22 else []\n')
    s = rep(s, 'entry = ", 21: {%s}" % ', 'entry = ", 22: {%s}" % ')
    s = rep(s, '''    if m21:
        assert s.count(m21.group(0)) == 1
        s = s.replace(m21.group(0), entry)
    else:
        tail = '&"r57_no_fall": [false, true]}}'  # the end of MIGRATIONS[20], the last entry today
        if s.count(tail) != 1:
            print("FLIP FAILED (nothing written): the end of MIGRATIONS[20] (%s) is at %d site(s), not 1" % (tail, s.count(tail)))
            return 3
        s = s.replace(tail, '&"r57_no_fall": [false, true]}%s}' % entry)
''', '''    if m22:
        assert s.count(m22.group(0)) == 1
        s = s.replace(m22.group(0), entry)
    else:
        tail = '&"r58_boss_std": [false, true]}}'  # the end of MIGRATIONS[21], the last entry today
        if s.count(tail) != 1:
            print("FLIP FAILED (nothing written): the end of MIGRATIONS[21] (%s) is at %d site(s), not 1" % (tail, s.count(tail)))
            return 3
        s = s.replace(tail, '&"r58_boss_std": [false, true]}%s}' % entry)
''')
    s = rep(s, '''    if old[0] == "20" and ids:
        s = s.replace("const SAVE_VERSION: int = 20  # ", "const SAVE_VERSION: int = 21  # Run 58: 21 = the R58 rows the lead turned ON; ", 1)
''', '''    if old[0] == "21" and ids:
        s = s.replace("const SAVE_VERSION: int = 21  # ", "const SAVE_VERSION: int = 22  # Run 59: 22 = the R59 rows the lead turned ON; ", 1)
''')
    s = rep(s, 'print("flip %s: %s; MIGRATIONS[21] = %s (UNCOMMITTED', 'print("flip %s: %s; MIGRATIONS[22] = %s (UNCOMMITTED')
    write("flip.py", s)


if __name__ == "__main__":
    (ROOT / "tools" / "r59").mkdir(exist_ok=True)
    gen_merge()
    gen_lane_check()
    gen_flip()
    simple("suites.py", {"r58": 9, "R58": 1, "Run 58": 1, "from tools/r57/": 1})
    simple("walk_audit.py", {"r58": 10, "R58": 2, "Run 58": 1, "from tools/r57/": 1})
    simple("build_walks.py", {"r58": 5, "R58": 1, "Run 58": 1, "from tools/r57/": 1},
           extra=[("[--rows=r58_tutorial,r58_boss_std,r58_flow]", "[--rows=r59_tutorial,r59_fades,r59_final_boss]", 1)])
    simple("sweep.py", {"r58": 14, "R58": 1, "Run 58": 2, "from tools/r57/": 1})
    simple("fill.py", {"r58": 1, "Run 58": 1, "from tools/r57/": 1})
    simple("features.py", {"r58": 7, "Run 58": 2, "from tools/r57/": 1})
    simple("log_line.py", {"goal58": 1, "Run 58": 1, "from tools/r57/": 1})
    simple("walkread.py", {"Run 58": 1, "from tools/r57/": 1},
           extra=[('R57/R58 notes', 'R57/R58/R59 notes', 1),
                  ('or "R58 NOTE" in str(e.get("what", ""))', 'or "R58 NOTE" in str(e.get("what", "")) or "R59 NOTE" in str(e.get("what", ""))', 1)])
    simple("sum24.py", {}, extra=[('"""Run 58 lead (from tools/r57/sum24.py;', '"""Run 59 lead (from tools/r58/sum24.py;', 1)])
    print("wrote tools/r59/merge.py, lane_check_r59.py, flip.py, suites.py, walk_audit.py, build_walks.py, sweep.py, fill.py, features.py, log_line.py, walkread.py, sum24.py")
