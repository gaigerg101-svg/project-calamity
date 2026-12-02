#!/usr/bin/env python3
"""Run 54 lead (step 0 item 6): writes tools/r54/merge.py, tools/r54/lane_check_r54.py and tools/r54/walk_audit.py from Run 53's tools.
Every replacement is asserted to hit exactly ONE site (Run 22 lesson 1). Run once on main: python tools/r54/gen_tools.py
"""
from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def rep(s: str, old: str, new: str, n: int = 1) -> str:
    assert s.count(old) == n, f"expected {n} site(s) of {old!r}, found {s.count(old)}"
    return s.replace(old, new)


def gen_merge() -> None:
    s = (ROOT / "tools/r53/merge.py").read_text(encoding="utf-8")
    s = rep(s, '"""Run 53 lead (from tools/r52/merge.py;', '"""Run 54 lead (from tools/r53/merge.py; adds HUNKED_R53 = HUNKED_R52 + the hero, the HUD, the boss bar, the pause menu and the combat files vs v3-r53-final, BEGIN/END += # R54; a file that did not exist at v3-r53-final is open). Run 53 lead (from tools/r52/merge.py;')
    s = rep(s, 'BEGIN = ("# R47 begin", "# R48 begin", "# R49 begin", "# R50 begin", "# R51 begin", "# R52 begin", "# R53 begin")',
            '# Run 54: the same + the hero (GG\'s frozen method: every hero hunk is a fix behind a row), the HUD, the boss bar, the pause menu, the combat files, hunks only vs v3-r53-final\n'
            'HUNKED_R53 = list(HUNKED_R52) + ["game/actors/hero.gd", "game/hero/*.gd", "game/ui/hero_hud.gd", "game/ui/boss_bar.gd", "game/ui/menus/pause_controller.gd", "game/combat/*.gd"]\n'
            'BEGIN = ("# R47 begin", "# R48 begin", "# R49 begin", "# R50 begin", "# R51 begin", "# R52 begin", "# R53 begin", "# R54 begin")')
    s = rep(s, 'END = ("# R47 end", "# R48 end", "# R49 end", "# R50 end", "# R51 end", "# R52 end", "# R53 end")',
            'END = ("# R47 end", "# R48 end", "# R49 end", "# R50 end", "# R51 end", "# R52 end", "# R53 end", "# R54 end")')
    s = rep(s, '    for base, n in pairs:\n        if n in OPEN or n.endswith(".uid"):\n            continue\n',
            '    pairs += [("v3-r53-final", n) for n in git("diff", "--name-only", "v3-r53-final", "--", *HUNKED_R53).stdout.split()]\n'
            '    for base, n in pairs:\n        if n in OPEN or n.endswith(".uid"):\n            continue\n'
            '        if base == "v3-r53-final" and git("cat-file", "-e", "%s:%s" % (base, n), check=False).returncode != 0:\n            continue  # Run 54: a file new since v3-r53-final is its lane\'s own\n')
    s = rep(s, "outside '# R47-R53 begin/end'", "outside '# R47-R54 begin/end'")
    s = rep(s, 'dest = ROOT / "_to_delete" / "r53" / "merge_blockers"', 'dest = ROOT / "_to_delete" / "r54" / "merge_blockers"')
    s = rep(s, 'print("DESIRE GUARD (R53): "', 'print("GUARD (R54): "', 2)
    s = rep(s, 'CALAMITY_RUN_DIR="r53", CALAMITY_GODOT_SLOT="Local\\\\CalamityGodotR53Import"', 'CALAMITY_RUN_DIR="r54", CALAMITY_GODOT_SLOT="Local\\\\CalamityGodotR54Import"')
    s = rep(s, 'full = msg + "\\n\\nCo-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"', 'full = msg + "\\n\\nCo-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>"')
    # Run 53 LEARNED 8: a sparse merge deletes proofs/.gdignore and the next import pulls in every walk JPEG
    s = rep(s, '    if do_import:\n', '    if do_import:\n        (ROOT / "proofs").mkdir(exist_ok=True)\n        (ROOT / "proofs" / ".gdignore").touch()\n')
    (ROOT / "tools/r54/merge.py").write_text(s, encoding="utf-8", newline="\n")


def gen_lane_check() -> None:
    s = (ROOT / "tools/r53/lane_check_r53.py").read_text(encoding="utf-8")
    s = rep(s, '"""Run 53 lead: tools/r52/lane_check_r52.py for lanes f|v|a|lead.',
            '"""Run 54 lead: tools/r53/lane_check_r53.py for lanes q|m|b|lead. Two foreground calls before every head:\n'
            '  python tools/r54/lane_check_r54.py <q|m|b> --no-suites --beat=<beat> [--hall] [--ui]   (the room step with the lane\'s rows ON, <= 5 min; b: --beat=snow_s6 and --hall; q: --ui = the UI probe)\n'
            '  python tools/r54/lane_check_r54.py <q|m|b> --no-room --tests=r54_off_test,<your grep hits>   (suites, <= 8 min)\n'
            '--art: the art checks on *_r54*.png layers (a head that adds art). --observe=<beat>: the observer walk vs tools/r53/room_base.json.\n'
            'Run 53 header: tools/r52/lane_check_r52.py for lanes f|v|a|lead.')
    s = rep(s, 'LANE_ROWS = {"f": ["--f2.r53_flow=on"], "v": ["--f2.r53_look=on"]}',
            'LANE_ROWS = {"q": ["--f2.r54_fixes=on", "--f2.r54_ui=on"], "m": ["--f2.r54_move_fixes=on", "--f2.r54_gameplay=on"], "b": ["--f2.r54_boss_fixes=on", "--f2.r54_boss_polish=on"]}')
    s = rep(s, 'sys.argv[1] not in ("f", "v", "a", "lead")', 'sys.argv[1] not in ("q", "m", "b", "lead")')
    s = rep(s, 'os.environ.setdefault("CALAMITY_RUN_DIR", "r53")', 'os.environ.setdefault("CALAMITY_RUN_DIR", "r54")')
    s = rep(s, 'f"calamity-demo-3-r53{lane}"', 'f"calamity-demo-3-r54{lane}"')
    s = rep(s, '"Local\\\\CalamityGodotR53" + lane.upper()', '"Local\\\\CalamityGodotR54" + lane.upper()')
    s = rep(s, 'LANE CHECK r53 {lane}', 'LANE CHECK r54 {lane}')
    s = rep(s, 'out = ROOT / "proofs" / "r53" / "lane_check"', 'out = ROOT / "proofs" / "r54" / "lane_check"')
    s = rep(s, 'if lane in ("f", "v") and args.get("beat")', 'if lane in ("q", "m", "b") and args.get("beat")')
    s = rep(s, 'if lane == "v" and "--no-room" not in flags:', 'if "--art" in flags and "--no-room" not in flags:')
    s = rep(s, 'rglob("*_r53*.png")', 'rglob("*_r54*.png")')
    s = rep(s, '    if lane in ("f", "v"):\n        for t in ("r32_p_float_gate_test", "r32_l_no_popin_test", "r45_w_float_test"):',
            '    if lane == "q":\n        for t in ("r32_p_float_gate_test", "r32_l_no_popin_test", "r45_w_float_test"):')
    s = rep(s, '(ROOT / "proofs" / "r53").glob(f"walk_lane{lane}_hall_*")', '(ROOT / "proofs" / "r54").glob(f"walk_lane{lane}_hall_*")')
    s = rep(s, 'glob(f"r53_{lane}_*test.gd")', 'glob(f"r54_{lane}_*test.gd")')
    s = rep(s, 'no tests/r53_{lane}_*_test.gd suites yet', 'no tests/r54_{lane}_*_test.gd suites yet')
    s = rep(s, 'ob = sh([sys.executable, str(ROOT / "tools/r53f/walk_audit.py")', 'ob = sh([sys.executable, str(ROOT / "tools/r54/walk_audit.py")')
    ui = ('    if lane == "q" and "--ui" in flags:  # Run 54: the UI probe (tools/r54q/ui_probe.tscn; the lead\'s stub until lane Q fills it): a still per screen, no SCRIPT ERROR\n'
          '        up = run_godot(["--path", str(ROOT), "--resolution", "640x360", "--windowed", "--audio-driver", "Dummy", "--fixed-fps", "60", "res://tools/r54q/ui_probe.tscn", "--", f"--out={out / (\'ui_\' + head)}"], timeout_s=280)\n'
          '        uerrs = [ln for ln in up.stdout.splitlines() if "SCRIPT ERROR" in ln or "Parse Error" in ln]\n'
          '        res = [ln for ln in up.stdout.splitlines() if ln.startswith("UI_PROBE")]\n'
          '        lines.append("  ui probe: " + (res[-1][:200] if res else "no UI_PROBE line"))\n'
          '        if uerrs or not res or "FAIL" in res[-1]:\n'
          '            fails.append("ui probe: " + (uerrs[0][:200] if uerrs else (res[-1][:200] if res else "no result line; exit %s" % up.returncode)))\n'
          '\n')
    s = rep(s, '    if "--no-suites" not in flags:\n        from run_suite import run_suite', ui + '    if "--no-suites" not in flags:\n        from run_suite import run_suite')
    (ROOT / "tools/r54/lane_check_r54.py").write_text(s, encoding="utf-8", newline="\n")


def gen_walk_audit() -> None:
    s = (ROOT / "tools/r53f/walk_audit.py").read_text(encoding="utf-8")
    s = rep(s, '# Run 53 lead: a copy of tools/r52w/walk_audit.py for lane F',
            '# Run 54 lead: tools/r53f/walk_audit.py with the out dir proofs/r54/w and the slot / user folder named after the worktree it runs in (main = Lead).\n# Run 53 lead: a copy of tools/r52w/walk_audit.py for lane F')
    s = rep(s, 'os.environ.setdefault("CALAMITY_RUN_DIR", "r53")', 'os.environ.setdefault("CALAMITY_RUN_DIR", "r54")')
    s = rep(s, 'os.environ.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r53f")',
            '_LANE = ROOT.name.rsplit("-r54", 1)[1] if "-r54" in ROOT.name else "lead"\nos.environ.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r54" + _LANE)')
    s = rep(s, 'os.environ.setdefault("CALAMITY_GODOT_SLOT", r"Local\\CalamityGodotR53F")', 'os.environ.setdefault("CALAMITY_GODOT_SLOT", "Local\\\\CalamityGodotR54" + _LANE.capitalize())')
    s = rep(s, 'out = ROOT / "proofs" / "r53" / "w" / f"{build}_{head}"', 'out = ROOT / "proofs" / "r54" / "w" / f"{build}_{head}"')
    (ROOT / "tools/r54/walk_audit.py").write_text(s, encoding="utf-8", newline="\n")


if __name__ == "__main__":
    gen_merge()
    gen_lane_check()
    gen_walk_audit()
    print("wrote tools/r54/merge.py, lane_check_r54.py, walk_audit.py")
