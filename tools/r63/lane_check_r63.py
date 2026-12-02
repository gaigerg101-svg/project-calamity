"""Run 63 lead: tools/r62/lane_check_r62.py for lanes k|w|b|h|z|g|a|r|s|lead (s = sound + music: worktree -ci3, branch r63s, slot R63L shared with the lead, suites tests/r63s_*; docs/goal63/LANE_RULES.md: k combat + kit, w world, b bosses I (Forest + Snow),
h bosses II (Wasteland + Cairnspire), z the last fight, g grades + profile, a art + light, r release). Two foreground calls before every head:
  python tools/r63/lane_check_r63.py <lane> --no-suites [--walk=first10|begin|boss|den|forest_boss] [--beat=<beat>] [--rows=<row,row>] [--art] [--hall]
  python tools/r63/lane_check_r63.py <lane> --no-room [--off] [--tests=<your grep hits>]   (suites tests/r63<lane>_*test.gd and tests/r63_<lane>_*test.gd + --tests=; --off: the OFF proofs in one process)
  python tools/r63/lane_check_r63.py lead [--no-room]   (tests/r63_lead_*test.gd + the OFF proofs in one process)
  python tools/r63/lane_check_r63.py <lane> --plan [...]   (print the plan: env, rows, walk command, suites, OFF group; runs nothing)
Rows ON by default: k -> r63_combat, r63_three_weapons; w -> r63_yard, r63_snow, r63_wasteland, r63_beacons; b -> r63_boss_fs; h -> r63_boss_wh; z -> r63_last_fight;
g -> r63_grades, r63_profile; a -> r63_light; r, lead -> none. Default walk by lane (Run 62 lesson 5: no tutorial walk unless the head changed the yard):
w, r -> first10 (W owns the yard, R the title); b, a -> forest_boss; k, h, z, g -> boss (Cairnspire); pass --walk= / --beat= for your own area.
Env defaults from the lane: CALAMITY_RUN_DIR=r63, CALAMITY_USER_TAG=calamity-demo-3-r63<lane>, CALAMITY_GODOT_SLOT=Local\\CalamityGodotR63<KG|WA|BH|ZR> (two lanes
share each slot and QUEUE; the lead is Local\\CalamityGodotR63L).
Run 62 header (for the history; its lanes are gone): Run 62 lead: tools/r61/lane_check_r61.py for lanes t|m|d|f|b|lead (t = the text out: no line of talk on the route, the big area titles,
the joins; m = the map (M / Esc > MAP); d = the art: the map's illustration and emblems, the titles' lettering, a remnant where each boss died;
f = the frame: the main menu on every launch, the concise pass, the trailer plan, Esc > MAP's entry; b = the feel, the bots, the balance).
Two foreground calls before every head:
  python tools/r62/lane_check_r62.py <lane> --no-suites [--walk=first10|begin|boss|den|forest_boss] [--beat=<beat>] [--rows=<row,row>] [--art] [--hall]
  python tools/r62/lane_check_r62.py <lane> --no-room [--off] [--tests=<your grep hits>]   (suites tests/r62_<lane>_*test.gd + --tests=; --off: the OFF proofs in one process)
  python tools/r62/lane_check_r62.py lead [--no-room]   (tests/r62_lead_*test.gd + the OFF proofs in one process)
  python tools/r62/lane_check_r62.py <lane> --plan [...]   (print the plan: env, rows, walk command, suites, OFF group; runs nothing)
Walks: t, m, d, f, lead = first10 (BEGIN from the title to forest:s5); b = begin (the whole route through the Snow: the walk bots re-timed;
for a quick room step pass --beat=snow_s1; --walk=boss for the Cairnspire fight).
Rows ON by default: t -> r62_no_dialogue, r62_titles; m -> r62_map; d -> r62_map, r62_titles, r62_boss_ends; f -> r62_concise; b -> r62_boss_ends, r62_dash_key, r62_sling; lead -> none.
Env defaults from the lane: CALAMITY_RUN_DIR=r62, CALAMITY_USER_TAG=calamity-demo-3-r62<lane>, CALAMITY_GODOT_SLOT=Local\\CalamityGodotR62X for EVERY
builder lane (Run 62: one slot shared by the five builders: their runs queue; the machine holds about four Godot processes, Run 61 lesson 8).
Run 61 header (for the history; its lanes are gone): Run 61 lead: tools/r60/lane_check_r60.py for lanes o|f|b|s|d|lead (o = the yard: spar health, red bags out, the stuck room, the mana hint,
the Tab step; f = the menus (Esc, CHEATS / LAB, SKIP ROOM, Tab, title music) and the death screen; b = the feel, no Kill / Spare, the route
(grapple at the Rot Serpent, a way after Rimefang); s = a sound for every enemy kind; d = the Snow cut and pressed). Two foreground calls before every head:
  python tools/r61/lane_check_r61.py <lane> --no-suites [--walk=first10|begin|boss|den|forest_boss] [--beat=<beat>] [--rows=<row,row>] [--art] [--hall]
  python tools/r61/lane_check_r61.py <lane> --no-room [--off] [--tests=<your grep hits>]   (suites tests/r61_<lane>_*test.gd + --tests=; --off: the OFF proofs in one process)
  python tools/r61/lane_check_r61.py lead [--no-room]   (tests/r61_lead_*test.gd + the OFF proofs in one process)
  python tools/r61/lane_check_r61.py <lane> --plan [...]   (print the plan: env, rows, walk command, suites, OFF group; runs nothing)
Walks: o, f, s, lead = first10 (BEGIN from the title to forest:s5); b = boss (from JUMP TO > CAIRNSPIRE, the beat whose scene is
rooms/boss/cairnspire_r59.tscn: the fight must print its R60B notes, Run 57 lesson 5); d = begin (the whole route through the Snow; for a quick
room step pass --beat=snow_s1).
Rows ON by default: o -> r61_yard; f -> r61_menu, r61_death; b -> r61_feel, r61_no_choice, r61_route; s -> r61_sfx; d -> r61_snow; lead -> none.
Env defaults from the lane: CALAMITY_RUN_DIR=r61, CALAMITY_USER_TAG=calamity-demo-3-r61<lane>, CALAMITY_GODOT_SLOT=Local\\CalamityGodotR61<O|F|B>; d and s
SHARE Local\\CalamityGodotR61DS (they queue behind each other).
Run 60 header (for the history; its lanes are gone): Run 60 lead: tools/r59/lane_check_r59.py for lanes o|b|d|f|s|m|lead (o = the first five minutes; b = the final boss's fight; d = the boss drawn
and the hall painted; f = the frame, the saves, the economy, the build; s = the sound effects; m = the music). Two foreground calls before every head:
  python tools/r60/lane_check_r60.py <lane> --no-suites [--walk=first10|begin|boss|den|forest_boss] [--beat=<beat>] [--rows=<row,row>] [--art] [--hall]
  python tools/r60/lane_check_r60.py <lane> --no-room [--off] [--tests=<your grep hits>]   (suites tests/r60_<lane>_*test.gd + --tests=; --off: the OFF proofs in one process)
  python tools/r60/lane_check_r60.py lead [--no-room]   (tests/r60_lead_*test.gd + the OFF proofs in one process)
  python tools/r60/lane_check_r60.py <lane> --plan [...]   (print the plan: env, rows, walk command, suites, OFF group; runs nothing)
Walks: o, f, s, m, lead = first10 (BEGIN from the title to forest:s5); b, d = boss (from JUMP TO > CAIRNSPIRE, the beat whose scene is
rooms/boss/cairnspire_r59.tscn; it WARNS until the Cairnspire boss prints fight notes the check can read: Run 57 lesson 5).
Rows ON by default: o -> r60_opening; f -> r60_frame, r60_checkpoints, r60_upgrades; b, d -> r59_final_boss; s -> r60_sfx; m -> r60_music; lead -> none.
Env defaults from the lane: CALAMITY_RUN_DIR=r60, CALAMITY_USER_TAG=calamity-demo-3-r60<lane>, CALAMITY_GODOT_SLOT=Local\\CalamityGodotR60<O|B|F>; d, s and m
SHARE Local\\CalamityGodotR60DSM (they queue behind each other).
Run 59 header (for the history; its lanes are gone): Run 59 lead: tools/r58/lane_check_r58.py for lanes t|y|f|h|lead (t = the tutorial's rules and the spar; y = the tutorial's look and Seren's
animations; f = the frame and the feel; h = the last fight at Cairnspire). Two foreground calls before every head:
  python tools/r59/lane_check_r59.py <t|y|f|h> --no-suites [--walk=first10|begin|boss|den|forest_boss] [--beat=<beat>] [--rows=<row,row>] [--art] [--hall]
  python tools/r59/lane_check_r59.py <t|y|f|h> --no-room [--off] [--tests=<your grep hits>]   (suites tests/r59_<lane>_*test.gd + --tests=; --off: the OFF proofs in one process)
  python tools/r59/lane_check_r59.py lead [--no-room]   (tests/r59_lead_*test.gd + the OFF proofs in one process)
  python tools/r59/lane_check_r59.py <lane> --plan [...]   (print the plan: env, rows, walk command, suites, OFF group; runs nothing)
Walks: t, y, f, lead = first10 (BEGIN from the title to the Forest); h = boss (from the Wasteland boss's JUMP TO; FAILS unless the notes show the fight).
Rows ON by default: t, y -> r59_tutorial; f -> r59_fades, r59_talk_key, r59_title, r59_path; h -> r59_final_boss; lead -> none. --rows=a,b overrides them.
Env defaults from the lane: CALAMITY_RUN_DIR=r59, CALAMITY_USER_TAG=calamity-demo-3-r59<lane>, CALAMITY_GODOT_SLOT=Local\\CalamityGodotR59<LANE>.
Run 58 header follows.
Run 58 lead: tools/r57/lane_check_r57.py for lanes t|y|b|f|lead (t = the tutorial's lessons, gates and bots; y = the tutorial's place drawn,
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
Env defaults from the lane: CALAMITY_RUN_DIR=r58, CALAMITY_USER_TAG=calamity-demo-3-r58<lane>, CALAMITY_GODOT_SLOT=Local\\CalamityGodotR58<LANE>.
Run 57 header: tools/r56/lane_check_r56.py for lanes w|d|s|lead (w = the new Wasteland boss's fight, d = the boss drawn + its arena, s = the fall removed + the partner's hooks). Two foreground calls before every head:
  python tools/r57/lane_check_r57.py <w|d|s> --no-suites [--walk=boss|first10|begin] [--beat=<beat>] [--rows=<row,row>] [--art] [--hall]   (the walk step with the lane's rows ON)
  python tools/r57/lane_check_r57.py <w|d|s> --no-room [--off] [--tests=<your grep hits>]   (suites tests/r57_<lane>_*test.gd + --tests=; --off: the OFF proofs in one process)
  python tools/r57/lane_check_r57.py lead [--no-room]   (tests/r57_lead_*test.gd + the OFF proofs in one process: r52_w_warm_test,r52_e_off_test,r52_w_off_test,r53_off_test,r54_off_test,r55_off_test,r56_off_test,r57_off_test,r52_e_data_test)
The walk step (--walk=): boss (default for w and d) = tools/bots/walkthrough.py --start=wasteland_eye --max=300 --timeout=420 --lean=1 --class=sword (the walk's default DAMAGE x10;
--max= / --timeout= override); first10 (default for s and lead) = --start=title --stop_at=<STOP_AT> --max=480; begin = the whole BEGIN walk (--max=1700, ~30 min wall).
--beat=<beat> (any lane) instead runs the capture-free room step from that beat (--nocap=1, --max=150, <= 7 min).
Rows ON by default: w, d -> r57_boss; s -> r57_no_fall; lead -> none (the shipped defaults). --rows=a,b overrides them (--rows= empty = no row ON).
It fails on the walk's own fails (overlaps, debug text, placeholders, dotted lines, tick rows, stuck, holds, SCRIPT ERRORs), on not reaching STOP_AT (first10);
it prints the ASSIST count (each ASSIST is a defect row: a warning here), the overlap / placeholder counts and the worst frame per context.
--art: also tools/r18/art_checks.py all --out proofs/r57/<lane>/art_checks/<head> + the reminder: check.ps1 -Smoke GREEN before an art head (this check skips pixel_lint).
Lane d carries the float / pop-in suites (Run 56's lane b). --observe=<beat>: the observer walk (tools/r57/walk_audit.py).
Run 56 header: tools/r55/lane_check_r55.py for lanes t|b|a|p|lead (t = tutorial + ghost + recap, b = backgrounds, a = animation, p = asset polish in the Snow / Wasteland / Forest rooms). Two foreground calls before every head:
  python tools/r56/lane_check_r56.py <t|b|a|p> --no-suites [--walk=first10|begin] [--beat=<beat>] [--rows=<row,row>] [--art] [--hall]   (the walk step with the lane's rows ON)
  python tools/r56/lane_check_r56.py <t|b|a|p> --no-room [--off] [--tests=<your grep hits>]   (suites tests/r56_<lane>_*test.gd + --tests=; --off: the OFF proofs in one process)
  python tools/r56/lane_check_r56.py lead [--no-room]   (tests/r56_lead_*test.gd + the OFF proofs in one process: r52_w_warm_test,r52_e_off_test,r52_w_off_test,r53_off_test,r54_off_test,r55_off_test,r56_off_test,r52_e_data_test)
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
--art: the art checks on *_r55*.png layers (a head that adds art) + a reminder line: run check.ps1 -Smoke before the head (this check skips pixel_lint).
--observe=<beat>: the observer walk (tools/r55/walk_audit.py) vs tools/r53/room_base.json. Lane d also runs the float / pop-in suites (r32_p_float_gate_test, r32_l_no_popin_test, r45_w_float_test).
No UI probe (Run 54's --ui was lane Q's; Run 55 has no UI lane).
Run 54 header: tools/r53/lane_check_r53.py for lanes q|m|b|lead, rows r54_*, the same room step / --art / --observe.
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


# the walk step walks with the lane's own rows ON (V's report 00:16: OFF never ran lane code); --rows=<row,row> overrides them
LANE_ROWS = {"k": ["r63_combat", "r63_three_weapons"], "w": ["r63_yard", "r63_snow", "r63_wasteland", "r63_beacons"], "b": ["r63_boss_fs"], "h": ["r63_boss_wh"], "z": ["r63_last_fight"], "g": ["r63_grades", "r63_profile"], "a": ["r63_light"], "r": [], "s": [], "lead": []}
LANE_WALK = {"k": "boss", "w": "first10", "b": "forest_boss", "h": "boss", "z": "boss", "g": "boss", "a": "forest_boss", "r": "first10", "s": "boss", "lead": "first10"}
SHARED_SLOT = {"k": "Local\\CalamityGodotR63KG", "g": "Local\\CalamityGodotR63KG", "w": "Local\\CalamityGodotR63WA", "a": "Local\\CalamityGodotR63WA", "b": "Local\\CalamityGodotR63BH", "h": "Local\\CalamityGodotR63BH", "z": "Local\\CalamityGodotR63ZR", "r": "Local\\CalamityGodotR63ZR", "s": "Local\\CalamityGodotR63L", "lead": "Local\\CalamityGodotR63L"}  # Run 63: two lanes per slot (they queue)
STOP_AT = "forest:s5"  # Run 56: the BEGIN walk stops when it enters this context (the lead tunes it: the end of the first ten minutes)
WALK_MAX = "480"
BOSS_START, BOSS_MAX, BOSS_TIMEOUT = "cairnspire_r59", "300", "420"  # Run 60: the last fight at Cairnspire (r59_final_boss ON)  # Run 57: the boss walk (the Eye's jump; r57_boss ON swaps the fight)
OTHER_BOSS = {"den": ("snow_s6", "280", "420", "snow:join"), "forest_boss": ("sapheart", "300", "420", "forest:card")}  # Run 58 (F, 11:57): a 4th field = where the walk STOPS: without it the Forest boss walk went on through the card into the finale (the Desire fight is never opened)  # Run 58 lane b: Rimefang's den, the Forest's boss
# R60B begin
BOSS_NOTES: list[str] = ["R60B NOTE fight_started", "R60B NOTE phase 2", "R60B NOTE fight_ended", "R60B NOTE corridor", "R60B NOTE side_door_seen", "R60B NOTE end_of_chapter"]  # Run 60 B: the Cairnspire arena's own notes (R59Arena.r59_bot_tick): a boss walk is green only when the fight ran to its end (Run 57 lesson 5)
NOTE_TAGS = ("R57 NOTE", "R60B NOTE", "R63 NOTE")
# R60B end
OFF_GROUP = ["r52_w_warm_test"] + sorted(p.stem for p in (ROOT / "tests").glob("*_off_test.gd")) + ["r52_e_data_test"]  # Run 58: globbed (one process, the warm suite first: the order matters)


def _lane_suites(lane: str) -> list[str]:
    """Run 63: a lane's suites are tests/r63<lane>_*test.gd (LANE_RULES: `git ls-files tests/r63<lane>*`) and tests/r63_<lane>_*test.gd."""
    if lane == "lead":
        return sorted(p.stem for p in (ROOT / "tests").glob("r63_lead_*test.gd"))
    return sorted({p.stem for p in (ROOT / "tests").glob(f"r63{lane}_*test.gd")} | {p.stem for p in (ROOT / "tests").glob(f"r63_{lane}_*test.gd")})


def boss_start() -> str:
    """Run 57 lead: the new arena own JUMP TO entry once lane W has added one (the beat whose scene is wasteland_r57.tscn); else the Eye approach."""
    try:
        for e in json.loads((ROOT / "data/test/jumps.json").read_text(encoding="utf-8")).get("beats", []):
            if str(e.get("scene", "")).endswith("cairnspire_r59.tscn"):
                return str(e["id"])
    except (OSError, ValueError, KeyError):
        pass
    return BOSS_START


def main() -> int:
    if len(sys.argv) < 2 or sys.argv[1] not in ("k", "w", "b", "h", "z", "g", "a", "r", "s", "lead"):
        print(__doc__)
        return 64
    lane = sys.argv[1]
    args = dict(a[2:].split("=", 1) for a in sys.argv[2:] if a.startswith("--") and "=" in a)
    flags = {a for a in sys.argv[2:] if a.startswith("--") and "=" not in a}
    os.environ.setdefault("CALAMITY_RUN_DIR", "r63")
    os.environ.setdefault("CALAMITY_USER_TAG", f"calamity-demo-3-r63{lane}")
    os.environ.setdefault("CALAMITY_GODOT_SLOT", SHARED_SLOT.get(lane, "Local\\CalamityGodotR63" + lane.upper()))
    from godot_slot import run_godot  # noqa: E402
    t0 = time.time()
    head = sh(["git", "rev-parse", "--short=8", "HEAD"], 30).stdout.strip()
    dirty = sh(["git", "status", "--porcelain", "--untracked-files=no"], 30).stdout.strip()
    lines = [f"LANE CHECK r63 {lane} at {head}{' (+uncommitted changes)' if dirty else ''} {time.strftime('%H:%M')}"]
    fails: list[str] = []
    warns: list[str] = []
    out = ROOT / "proofs" / "r63" / "lane_check"
    out.mkdir(parents=True, exist_ok=True)


    if lane == "lead" and (ROOT / "tools" / "r52" / "enemy_step.py").exists():  # Run 52: the enemy step (sheets, holds vs data ticks, alpha, palette, feet)
        es = subprocess.run([sys.executable, str(ROOT / "tools" / "r52" / "enemy_step.py"), "--quiet"], cwd=ROOT, capture_output=True, text=True, timeout=600)
        tail = (es.stdout.strip().splitlines() or ["-"])
        lines.append("  enemy step: " + tail[-1][:200])
        if es.returncode != 0:
            fails += ["enemy step: " + ln[:200] for ln in tail if ln.startswith("FAIL")][:12] or ["enemy step: exit %d %s" % (es.returncode, es.stderr.strip()[-200:])]
    walk = args.get("walk", LANE_WALK.get(lane, "first10"))
    rows = [r for r in args["rows"].split(",") if r] if "rows" in args else LANE_ROWS.get(lane, [])
    if "--plan" in flags:  # Run 58: the plan only
        st = (boss_start(), BOSS_MAX) if walk == "boss" else (OTHER_BOSS[walk][0], OTHER_BOSS[walk][1]) if walk in OTHER_BOSS else ("title", WALK_MAX if walk == "first10" else "1700")
        print("\n".join(lines))
        print(f"  PLAN env: CALAMITY_RUN_DIR={os.environ['CALAMITY_RUN_DIR']} CALAMITY_USER_TAG={os.environ['CALAMITY_USER_TAG']} CALAMITY_GODOT_SLOT={os.environ['CALAMITY_GODOT_SLOT']}")
        print(f"  PLAN walk ({walk}): --start={args.get('beat', st[0])} --max={args.get('max', st[1])}" + (f" --stop_at={args.get('stop_at', STOP_AT)}" if walk == "first10" else "") + f", rows ON: {', '.join(rows) or '(none)'}" + (" (SKIPPED: --no-room)" if "--no-room" in flags else ""))
        print(f"  PLAN suites: {_lane_suites(lane) + [t for t in args.get('tests', '').split(',') if t]}" + (" (SKIPPED: --no-suites)" if "--no-suites" in flags else ""))
        print(f"  PLAN OFF group ({'runs' if (lane == 'lead' or '--off' in flags) and '--no-suites' not in flags else 'not run'}): {','.join(OFF_GROUP)}")
        return 0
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
        assert walk in ("first10", "begin", "boss", "den", "forest_boss"), f"--walk={walk}: first10, begin, boss, den or forest_boss"
        if walk in OTHER_BOSS:  # Run 58 lane b: the den (Rimefang) or the Forest's boss
            start, stop_at, mx, wall = OTHER_BOSS[walk][0], args.get("stop_at", OTHER_BOSS[walk][3]), args.get("max", OTHER_BOSS[walk][1]), int(args.get("timeout", OTHER_BOSS[walk][2]))
        elif walk == "boss":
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
        lgs = sorted((p for dd in ROOT.joinpath("proofs", "r63").glob(f"walk_lane{lane}_{head}_*") for p in dd.rglob("walk_log.json")), key=lambda q: q.stat().st_mtime)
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
            if not reached and walk == "first10":  # Run 58: a boss walk that dies or ends before its stop point is judged by its own fails, not by the stop
                fails.append(f"walk step: never entered {stop_at} (the walk did not cover the lane's ten minutes)")
            warns += [f"walk ASSIST (a defect row): {a[:160]}" for a in assists]
            if walk == "boss" and not BOSS_NOTES:
                warns.append("boss walk: no fight notes are defined for cairnspire_r59 yet: this walk does not prove the fight was fought (lane B: print fight notes)")
            if walk == "boss" and BOSS_NOTES:  # Run 57 lead (BUGS L5: the walk hopped the Eye's gate for 15 runs): a green boss walk counts only when its log shows the fight
                so = lgs[-1].parent / "walk_stdout.txt"
                # R60B begin
                notes = [w for w in tl if any(g in w for g in NOTE_TAGS)] + ([ln for ln in so.read_text(encoding="utf-8", errors="replace").splitlines() if any(g in ln for g in NOTE_TAGS)] if so.exists() else [])
                miss = [n for n in BOSS_NOTES if not any(n in w for w in notes)]
                lines.append(f"  boss fight notes: {len(notes)} ({'; '.join(sorted({w[w.index('NOTE') + 5:][:36] for w in notes}))[:300]})")
                # R60B end
                if miss:
                    fails.append(f"walk step: the new boss was NOT fought to its end in this walk: no {miss} in the walk's notes")
            perf = d.get("perf_uncapped_incl_captures", {}) or {}
            for ctx, p in sorted(perf.items(), key=lambda kv: -float(kv[1].get("max_ms", 0)))[:4]:
                lines.append(f"    worst frame {ctx}: {float(p.get('max_ms', 0)):.0f} ms (p95 {float(p.get('p95_ms', 0)):.0f}, {p.get('frames', 0)} frames)")
    if "--art" in flags and "--no-room" not in flags:  # REDTEAM 7: the art checks every head that touches art
        lines.append("  art head: run powershell -NoProfile -ExecutionPolicy Bypass -File tools\\check.ps1 -Smoke GREEN before it is a head (the lane check skips pixel_lint)")
        art_out = ROOT / "proofs" / "r63" / lane / "art_checks" / head
        art_out.mkdir(parents=True, exist_ok=True)
        try:  # Run 55 V: `all` renders every space (> 600 s)
            ac = sh([sys.executable, str(ROOT / "tools/r18/art_checks.py"), "all", "--out", str(art_out)], 1500)
            lines.append("  art checks all: " + ((ac.stdout.strip().splitlines() or ["-"])[-1])[:160] + f" ({art_out.relative_to(ROOT).as_posix()})")
            if ac.returncode != 0:
                fails.append("art checks all: exit %d %s" % (ac.returncode, ac.stdout.strip()[-300:]))
        except subprocess.TimeoutExpired:
            fails.append("art checks all: timed out (1500 s)")
    if args.get("observe"):  # REDTEAM 8: the observer walk vs the step-0 per-room worst frame
        ob = sh([sys.executable, str(ROOT / "tools/r63/walk_audit.py"), f"--build=obs{lane}_{head}", f"--start={args['observe']}", "--lean=1", "--timeout=300", "--max=200"], 420)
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
    if lane == "y":  # Run 58: the float / pop-in suites ride on lane y (the tutorial's place drawn, then the weakest area)
        for t in ("r32_p_float_gate_test", "r32_l_no_popin_test", "r45_w_float_test"):
            if t not in args.get("tests", ""):
                args["tests"] = (args.get("tests", "") + "," + t).strip(",")

    if "--hall" in flags:
        r = sh([sys.executable, str(ROOT / "tools/bots/walkthrough.py"), f"--build=lane{lane}_hall", "--start=desire_1", "--class=sword", "--lean=1",
                "--timeout=300", "--max=120"], 420)
        cands = sorted((ROOT / "proofs" / "r63").glob(f"walk_lane{lane}_hall_*"), key=lambda q: q.stat().st_mtime)
        lg = (cands[-1] / "desire_1" / "walk_log.json") if cands else None
        if not lg or not lg.exists():
            fails.append("hall walk: no log; " + r.stdout[-300:])
        else:
            d = json.loads(lg.read_text(encoding="utf-8"))
            lines.append(f"  hall walk: {d['result']} in {d['seconds']} s, overlaps {d.get('overlaps', 0)}")
            fails += [f"hall walk: {f}" for f in d["fails"] if "never reached the ending" not in f]

    if "--no-suites" not in flags:
        from run_suite import run_suite  # noqa: E402
        suites = _lane_suites(lane)
        suites += [s for s in args.get("tests", "").split(",") if s and s not in suites]
        for s in suites:
            ok, st, bad = run_suite(s, 560)
            lines.append(f"  suite {s}: {'PASS' if ok else 'FAIL'} ({st})")
            if not ok:
                fails.append(f"suite {s}: " + " | ".join(bad[:4]))
        if not suites:
            warns.append(f"no tests/r63{lane}_*test.gd suites yet: add one per feature")

    if "--no-suites" not in flags and (lane == "lead" or "--off" in flags):  # Run 56: the OFF proofs in ONE process after the warm suite
        have = [t for t in OFF_GROUP if (ROOT / "tests" / f"{t}.gd").exists()]
        miss = [t for t in OFF_GROUP if t not in have]
        if miss:
            warns.append("OFF group: missing " + ", ".join(miss))
        try:
            og = sh([sys.executable, str(ROOT / "tools/r63/suites.py"), ",".join(have), "--timeout=900"], 1000)
            og_out = og.stdout.strip().splitlines()
            ok = og.returncode == 0
        except subprocess.TimeoutExpired:
            og_out, ok = ["timed out (1000 s)"], False
        lines.append(f"  OFF group ({len(have)} suites, one process): " + (og_out[0][:200] if og_out else "-"))
        if not ok:
            fails += ["OFF group: " + ln.strip()[:200] for ln in og_out[:12]] or ["OFF group: no output"]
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
