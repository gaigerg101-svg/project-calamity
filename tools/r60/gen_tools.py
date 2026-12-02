#!/usr/bin/env python3
"""Run 60 lead (step 0, the lead's helper): writes tools/r60/merge.py, flip.py, lane_check_r60.py, suites.py, features.py, walkread.py, sum24.py,
log_line.py, build_walks.py, sweep.py and walk_audit.py from Run 59's tools in tools/r59/. Every replacement is asserted to hit exactly the expected
number of sites (Run 22 lesson 1). Re-runnable: it only reads tools/r59/ and overwrites its outputs in tools/r60/.
Lanes (docs/goal60/LANE_RULES.md): o (r60_opening) and f (r60_frame, r60_checkpoints, r60_upgrades) walk first10 (title -> forest:s5); b and d
(r59_final_boss) walk the boss walk into cairnspire_r59; s (r60_sfx) and m (r60_music) walk first10; d, s and m SHARE the slot
Local\\CalamityGodotR60DSM. Guard markers # R60 / R60O / R60B / R60D / R60F / R60S / R60M, base v3-r59-final. flip.py writes MIGRATIONS[23] /
SAVE_VERSION 23 and flips the six R60 rows and r59_final_boss.
"""
from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def rep(s: str, old: str, new: str, n: int = 1) -> str:
    assert s.count(old) == n, f"expected {n} site(s) of {old!r}, found {s.count(old)}"
    return s.replace(old, new)


def read(name: str) -> str:
    return (ROOT / "tools/r59" / name).read_text(encoding="utf-8")


def write(name: str, s: str) -> None:
    (ROOT / "tools/r60" / name).write_text(s, encoding="utf-8", newline="\n")


# Run 60: the shared files the R60 lanes hunk (S and M hook F's menus; the walk is B's; the rows are the lead's), hunks only vs v3-r59-final;
# a file new since then is its lane's own
HUNKED_R59_NEW = ["game/ui/menus/f2_tunables.gd", "game/autoload/loadout.gd", "game/story/story.gd", "game/story/story_lines.gd", "game/autoload/game_state.gd",
                  "rooms/showcase/title.gd", "rooms/showcase/chain.gd", "game/ui/pause/pause_menu.gd", "tools/bots/walkthrough.gd", "tools/bots/walkthrough.py",
                  "game/autoload/music.gd", "rooms/forest/cairnspire_card.gd", "game/world/forest/forest_route.gd", "game/world/snow/snow_room.gd",
                  "game/world/wasteland/wasteland_room.gd", "game/enemies/enemy_art.gd"]
R60_SPELLINGS = ["R60", "R60O", "R60B", "R60D", "R60F", "R60S", "R60M"]
ALLOW_RE = 're.compile(r"^const (SAVE_VERSION: int|MIGRATIONS: Dictionary|R(5[789]|60)_\\w+_DEFAULT: bool) = ")'

# Run 60 (the lead: Run 59's guard raised false alarms in 5 of 13 merges on blank lines and duplicated blocks). The cause: `git diff -U0` reports an
# inserted block at ONE of its equivalent positions; when the block's last line equals the line just above it (a blank line, a repeated `# R59 end`,
# a duplicated block) git may slide the reported hunk, so its range starts on the blank line above `# R60 begin` (outside the markers) although the
# inserted text is the block itself. The new check tries every equivalent position (slid up while line[s-1] == line[s+cnt-1], down while
# line[s+cnt] == line[s]) and counts an added blank line outside the markers as harmless.
OLD_CHECK = (
    '            allow = ALLOW_R56.get(n) if base == "v3-r56-final" else ALLOW_R57.get(n) if base == "v3-r57-final" else ALLOW_R58.get(n) if base == "v3-r58-final" else None\n'
    '            if allow is not None and cnt and all(inside[min(k, len(cur) + 1)] or (1 <= k <= len(cur) and allow.match(cur[k - 1])) for k in rows):\n'
    '                continue  # Run 57/58/59: flip.py\'s SAVE_VERSION / MIGRATIONS / R5x_*_DEFAULT lines\n')
NEW_CHECK = (
    '            allow = ALLOW_R56.get(n) if base == "v3-r56-final" else ALLOW_R57.get(n) if base == "v3-r57-final" else ALLOW_R58.get(n) if base == "v3-r58-final" else ALLOW_R59.get(n) if base == "v3-r59-final" else None\n'
    '            if allow is not None and cnt and all(inside[min(k, len(cur) + 1)] or (1 <= k <= len(cur) and allow.match(cur[k - 1])) for k in rows):\n'
    '                continue  # Run 57/58/59/60: flip.py\'s SAVE_VERSION / MIGRATIONS / R5x_ / R60_*_DEFAULT lines\n'
    '            if cnt and any(all(inside[min(k, len(cur) + 1)] or (1 <= k <= len(cur) and not cur[k - 1].strip()) for k in range(w, w + cnt)) for w in _slides(cur, start, cnt)):\n'
    '                continue  # Run 60: inside the markers at one of the hunk\'s equivalent positions (git slid it), or its only outside lines are blank\n')
SLIDES = (
    'def _slides(cur: list[str], start: int, cnt: int) -> list[int]:\n'
    '    """Run 60: every start line (1-based) git could have reported an added block of cnt lines at (the same text inserted)."""\n'
    '    out = [start]\n'
    '    w = start\n'
    '    while w - 1 >= 1 and w + cnt - 1 <= len(cur) and cur[w - 2] == cur[w + cnt - 2]:\n'
    '        w -= 1\n'
    '        out.append(w)\n'
    '    w = start\n'
    '    while w + cnt <= len(cur) and cur[w + cnt - 1] == cur[w - 1]:\n'
    '        w += 1\n'
    '        out.append(w)\n'
    '    return out\n'
    '\n'
    '\n'
    'def guard_problems() -> list[str]:\n')


def gen_merge() -> None:
    missing = [f for f in HUNKED_R59_NEW if not (ROOT / f).exists()]
    assert not missing, f"HUNKED_R59: {missing} do not exist"
    s = read("merge.py")
    s = rep(s, '"""Run 59 lead (from tools/r58/merge.py;',
            '"""Run 60 lead (from tools/r59/merge.py; adds HUNKED_R59 = Run 59\'s guarded files that still exist + the shared files the R60 lanes hunk '
            '(f2_tunables, loadout, story, story_lines, game_state, the title, the chain, pause, the walk, music, the card, the route rooms, enemy_art) vs v3-r59-final, '
            'BEGIN/END += # R60 / # R60O / # R60B / # R60D / # R60F / # R60S / # R60M; in f2_tunables.gd SAVE_VERSION, MIGRATIONS and R57_-R60_*_DEFAULT lines are '
            'allowed outside the markers (flip.py writes those); a file new since v3-r59-final is its lane\'s own; a hunk git slid along equal lines, or whose only '
            'outside lines are blank, is no longer a false alarm). Run 59 lead (from tools/r58/merge.py;')
    s = rep(s, "python tools/r59/merge.py", "python tools/r60/merge.py", 3)
    allow58 = 'ALLOW_R58 = {"game/ui/menus/f2_tunables.gd": re.compile(r"^const (SAVE_VERSION: int|MIGRATIONS: Dictionary|R5[789]_\\w+_DEFAULT: bool) = ")}\n'
    s = rep(s, allow58, allow58 +
            '# Run 60: the same + the shared files the R60 lanes hunk, hunks only vs v3-r59-final (a listed path that no longer exists is dropped; globs kept)\n'
            'HUNKED_R59 = [f for f in dict.fromkeys(list(HUNKED_R58) + [' + ", ".join('"%s"' % f for f in HUNKED_R59_NEW) + ']) if "*" in f or (ROOT / f).exists()]\n'
            '# Run 60: lines flip.py writes outside any marker (vs v3-r59-final only)\n'
            'ALLOW_R59 = {"game/ui/menus/f2_tunables.gd": ' + ALLOW_RE + '}\n')
    s = rep(s, '"# R59H begin")', '"# R59H begin", ' + ", ".join('"# %s begin"' % m for m in R60_SPELLINGS) + ")")
    s = rep(s, '"# R59H end")', '"# R59H end", ' + ", ".join('"# %s end"' % m for m in R60_SPELLINGS) + ")")
    r58_pairs = '    pairs += [("v3-r58-final", n) for n in git("diff", "--name-only", "v3-r58-final", "--", *HUNKED_R58).stdout.split()]\n'
    s = rep(s, r58_pairs, r58_pairs + '    pairs += [("v3-r59-final", n) for n in git("diff", "--name-only", "v3-r59-final", "--", *HUNKED_R59).stdout.split()]\n')
    r58_skip = "            continue  # Run 59: a file new since v3-r58-final is its lane's own\n"
    s = rep(s, r58_skip, r58_skip + '        if base == "v3-r59-final" and git("cat-file", "-e", "%s:%s" % (base, n), check=False).returncode != 0:\n'
                                    "            continue  # Run 60: a file new since v3-r59-final is its lane's own\n")
    s = rep(s, OLD_CHECK, NEW_CHECK)
    s = rep(s, "def guard_problems() -> list[str]:\n", SLIDES)
    s = rep(s, "outside '# R47-R59 begin/end'", "outside '# R47-R60 begin/end'")
    s = rep(s, 'dest = ROOT / "_to_delete" / "r59" / "merge_blockers"', 'dest = ROOT / "_to_delete" / "r60" / "merge_blockers"')
    s = rep(s, 'print("GUARD (R59): "', 'print("GUARD (R60): "', 2)
    s = rep(s, 'CALAMITY_RUN_DIR="r59", CALAMITY_GODOT_SLOT="Local\\\\CalamityGodotR59Import"', 'CALAMITY_RUN_DIR="r60", CALAMITY_GODOT_SLOT="Local\\\\CalamityGodotR60Import"')
    write("merge.py", s)


def gen_flip() -> None:
    s = read("flip.py")
    s = rep(s, '"""Run 59 lead (from tools/r58/flip.py): flip R59 rows ON or OFF by default, with MIGRATIONS[22] and SAVE_VERSION 22 kept in',
            '"""Run 60 lead (from tools/r59/flip.py): flip R60 rows (and Run 59\'s r59_final_boss) ON or OFF by default, with MIGRATIONS[23] and SAVE_VERSION 23 kept in')
    s = rep(s, "python tools/r59/flip.py on r59_tutorial", "python tools/r60/flip.py on r60_opening")
    s = rep(s, "python tools/r59/flip.py off r59_fades", "python tools/r60/flip.py off r60_sfx")
    s = rep(s, "Only these flip here: the six R59 rows and any later r59_<area> (", "Only these flip here: the six R60 rows, r59_final_boss and any later r60_<area> (")
    s = rep(s, 'R59_ROWS = {"r59_tutorial", "r59_fades", "r59_talk_key", "r59_title", "r59_path", "r59_final_boss"}',
            'R60_ROWS = {"r60_opening", "r60_frame", "r60_checkpoints", "r60_upgrades", "r60_sfx", "r60_music", "r59_final_boss"}')
    s = rep(s, 'return r in R59_ROWS or re.fullmatch(r"r59_[a-z0-9_]+", r) is not None', 'return r in R60_ROWS or re.fullmatch(r"r60_[a-z0-9_]+", r) is not None')
    s = rep(s, "usage: flip.py on|off <r59 row...>", "usage: flip.py on|off <r60 row...>")
    s = rep(s, '"const %s_DEFAULT: bool = %s  # Run 59 lead: %s"', '"const %s_DEFAULT: bool = %s  # Run 60 lead: %s"')
    s = rep(s, '    m22 = re.search(r", 22: \\{([^}]*)\\}", s)\n    cur = [e.strip() for e in m22.group(1).split(", &") if e.strip()] if m22 else []\n',
            '    m23 = re.search(r", 23: \\{([^}]*)\\}", s)\n    cur = [e.strip() for e in m23.group(1).split(", &") if e.strip()] if m23 else []\n')
    s = rep(s, 'entry = ", 22: {%s}" % ', 'entry = ", 23: {%s}" % ')
    s = rep(s, "    if m22:\n        assert s.count(m22.group(0)) == 1\n        s = s.replace(m22.group(0), entry)\n",
            "    if m23:\n        assert s.count(m23.group(0)) == 1\n        s = s.replace(m23.group(0), entry)\n")
    s = rep(s, "        tail = '&\"r58_boss_std\": [false, true]}}'  # the end of MIGRATIONS[21], the last entry today\n",
            "        tail = '&\"r59_path\": [false, true]}}'  # the end of MIGRATIONS[22], the last entry today\n")
    s = rep(s, 'print("FLIP FAILED (nothing written): the end of MIGRATIONS[21] (%s)', 'print("FLIP FAILED (nothing written): the end of MIGRATIONS[22] (%s)')
    s = rep(s, "        s = s.replace(tail, '&\"r58_boss_std\": [false, true]}%s}' % entry)\n",
            "        s = s.replace(tail, '&\"r59_path\": [false, true]}%s}' % entry)\n")
    s = rep(s, '    if old[0] == "21" and ids:\n        s = s.replace("const SAVE_VERSION: int = 21  # ", "const SAVE_VERSION: int = 22  # Run 59: 22 = the R59 rows the lead turned ON; ", 1)\n',
            '    if old[0] == "22" and ids:\n        s = s.replace("const SAVE_VERSION: int = 22  # ", "const SAVE_VERSION: int = 23  # Run 60: 23 = the R60 rows the lead turned ON; ", 1)\n'
            '    elif old[0] == "23" and not ids and "const SAVE_VERSION: int = 23  # Run 60: 23 = the R60 rows the lead turned ON; " in s:  # Run 60: every row OFF again: back to 22\n'
            '        s = s.replace("const SAVE_VERSION: int = 23  # Run 60: 23 = the R60 rows the lead turned ON; ", "const SAVE_VERSION: int = 22  # ", 1)\n')
    s = rep(s, 'print("flip %s: %s; MIGRATIONS[22] = %s (UNCOMMITTED', 'print("flip %s: %s; MIGRATIONS[23] = %s (UNCOMMITTED')
    write("flip.py", s)


LANE_HEAD = '''"""Run 60 lead: tools/r59/lane_check_r59.py for lanes o|b|d|f|s|m|lead (o = the first five minutes; b = the final boss's fight; d = the boss drawn
and the hall painted; f = the frame, the saves, the economy, the build; s = the sound effects; m = the music). Two foreground calls before every head:
  python tools/r60/lane_check_r60.py <lane> --no-suites [--walk=first10|begin|boss|den|forest_boss] [--beat=<beat>] [--rows=<row,row>] [--art] [--hall]
  python tools/r60/lane_check_r60.py <lane> --no-room [--off] [--tests=<your grep hits>]   (suites tests/r60_<lane>_*test.gd + --tests=; --off: the OFF proofs in one process)
  python tools/r60/lane_check_r60.py lead [--no-room]   (tests/r60_lead_*test.gd + the OFF proofs in one process)
  python tools/r60/lane_check_r60.py <lane> --plan [...]   (print the plan: env, rows, walk command, suites, OFF group; runs nothing)
Walks: o, f, s, m, lead = first10 (BEGIN from the title to forest:s5); b, d = boss (from JUMP TO > CAIRNSPIRE, the beat whose scene is
rooms/boss/cairnspire_r59.tscn; it WARNS until the Cairnspire boss prints fight notes the check can read: Run 57 lesson 5).
Rows ON by default: o -> r60_opening; f -> r60_frame, r60_checkpoints, r60_upgrades; b, d -> r59_final_boss; s -> r60_sfx; m -> r60_music; lead -> none.
Env defaults from the lane: CALAMITY_RUN_DIR=r60, CALAMITY_USER_TAG=calamity-demo-3-r60<lane>, CALAMITY_GODOT_SLOT=Local\\\\CalamityGodotR60<O|B|F>; d, s and m
SHARE Local\\\\CalamityGodotR60DSM (they queue behind each other).
Run 59 header (for the history; its lanes are gone): '''


def gen_lane_check() -> None:
    s = read("lane_check_r59.py")
    i = s.index('"""', 3)
    head, body = s[:i], s[i:]
    assert head.startswith('"""Run 59 lead: tools/r58/lane_check_r58.py for lanes') and head.count('"""') == 1
    head = LANE_HEAD + head[3:]
    body = rep(body, "r59", "r60", 19)
    body = rep(body, "R59", "R60", 1)
    body = rep(body, 'LANE_ROWS = {"t": ["r60_tutorial"], "y": ["r60_tutorial"], "f": ["r60_fades", "r60_talk_key", "r60_title", "r60_path"], "h": ["r60_final_boss"], "lead": []}\n'
                     'LANE_WALK = {"t": "first10", "y": "first10", "f": "first10", "h": "boss", "lead": "first10"}\n',
               'LANE_ROWS = {"o": ["r60_opening"], "b": ["r59_final_boss"], "d": ["r59_final_boss"], "f": ["r60_frame", "r60_checkpoints", "r60_upgrades"], "s": ["r60_sfx"], "m": ["r60_music"], "lead": []}\n'
               'LANE_WALK = {"o": "first10", "b": "boss", "d": "boss", "f": "first10", "s": "first10", "m": "first10", "lead": "first10"}\n'
               'SHARED_SLOT = {"d": "Local\\\\CalamityGodotR60DSM", "s": "Local\\\\CalamityGodotR60DSM", "m": "Local\\\\CalamityGodotR60DSM"}  # Run 60: D, S and M share one slot\n')
    body = rep(body, 'BOSS_START, BOSS_MAX, BOSS_TIMEOUT = "wasteland_eye", "300", "420"', 'BOSS_START, BOSS_MAX, BOSS_TIMEOUT = "cairnspire_r59", "300", "420"  # Run 60: the last fight at Cairnspire (r59_final_boss ON)')
    body = rep(body, 'BOSS_NOTES = ["R57 NOTE phase 2", "R57 NOTE phase 3", "R57 NOTE part_broken", "R57 NOTE fight_ended"]  # the arena bot_tick prints these (BOSS_DESIGN 8.3)',
               'BOSS_NOTES: list[str] = []  # Run 60: the Cairnspire boss prints no "R57 NOTE"-style fight notes yet (lane B adds them; then list them here: Run 57 lesson 5)')
    body = rep(body, '            if str(e.get("scene", "")).endswith("wasteland_r57.tscn"):', '            if str(e.get("scene", "")).endswith("cairnspire_r59.tscn"):')
    body = rep(body, 'sys.argv[1] not in ("t", "y", "f", "h", "lead")', 'sys.argv[1] not in ("o", "b", "d", "f", "s", "m", "lead")')
    body = rep(body, 'os.environ.setdefault("CALAMITY_GODOT_SLOT", "Local\\\\CalamityGodotR60" + lane.upper())',
               'os.environ.setdefault("CALAMITY_GODOT_SLOT", SHARED_SLOT.get(lane, "Local\\\\CalamityGodotR60" + lane.upper()))')
    body = rep(body, '            if walk == "boss" and (ROOT / "rooms/boss/wasteland_r57.tscn").exists():',
               '            if walk == "boss" and not BOSS_NOTES:\n'
               '                warns.append("boss walk: no fight notes are defined for cairnspire_r59 yet: this walk does not prove the fight was fought (lane B: print fight notes)")\n'
               '            if walk == "boss" and BOSS_NOTES:')
    write("lane_check_r60.py", head + body)


def simple(name: str, counts: dict[str, int], extra: list[tuple[str, str, int]] | None = None, post: list[tuple[str, str, int]] | None = None) -> None:
    """The plain run-number moves (r59 -> r60, R59 -> R60, Run 59 -> Run 60, goal59 -> goal60, then from tools/r58/ -> from tools/r59/)."""
    s = read(name)
    for old, new, n in extra or []:
        s = rep(s, old, new, n)
    for old, n in counts.items():
        s = rep(s, old, old.replace("59", "60"), n)
    s = rep(s, "from tools/r58/", "from tools/r59/")
    for old, new, n in post or []:
        s = rep(s, old, new, n)
    write(name, s)


if __name__ == "__main__":
    (ROOT / "tools" / "r60").mkdir(exist_ok=True)
    gen_merge()
    gen_flip()
    gen_lane_check()
    simple("suites.py", {"r59": 9, "R59": 1, "Run 59": 1})
    simple("features.py", {"r59": 7, "Run 59": 2})
    simple("walkread.py", {"Run 59": 1},
           extra=[('or "R59 NOTE" in str(e.get("what", ""))', 'or "R59 NOTE" in str(e.get("what", "")) or "R60 NOTE" in str(e.get("what", ""))', 1),
                  ("R57/R58/R59 notes", "R57/R58/R59/R60 notes", 1)])
    simple("sum24.py", {"Run 59": 1})
    simple("log_line.py", {"Run 59": 1, "goal59": 1})
    # the walks' example row list names rows that exist (the R60 rows + r59_final_boss)
    simple("build_walks.py", {"r59": 5, "R59": 1, "Run 59": 1},
           extra=[("[--rows=r59_tutorial,r59_fades,r59_final_boss]", "[--rows=r60_opening,r60_frame,FINAL_BOSS_ROW]", 1)],
           post=[("FINAL_BOSS_ROW", "r59_final_boss", 1)])
    simple("sweep.py", {"r59": 14, "R59": 1, "Run 59": 2})
    simple("walk_audit.py", {"r59": 10, "R59": 2, "Run 59": 1})
    print("wrote tools/r60/merge.py, flip.py, lane_check_r60.py, suites.py, features.py, walkread.py, sum24.py, log_line.py, build_walks.py, sweep.py, walk_audit.py")
