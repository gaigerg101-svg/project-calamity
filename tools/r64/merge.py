"""Run 64 lead: tools/r63/merge.py + BEGIN/END markers # R64 / R64K / R64W / R64B / R64H / R64G / R64R / R64S / R64T; flip lines R57-R64 *_DEFAULT allowed; run dir r64.
Run 63 lead (from tools/r62/merge.py; adds HUNKED_R62 = the same guarded files that still exist vs v3-r62-final, BEGIN/END += # R63 / # R63K / # R63W / # R63B / # R63H / # R63Z / # R63G / # R63A / # R63R; in f2_tunables.gd SAVE_VERSION, MIGRATIONS and R57_-R63_*_DEFAULT lines are allowed outside the markers (flip.py writes those); a file new since v3-r62-final is its lane's own). Run 62 lead (from tools/r61/merge.py; adds HUNKED_R61 = the same guarded files that still exist vs v3-r61-final, BEGIN/END += # R62 / # R62T / # R62M / # R62D / # R62F / # R62B / # R62S; in f2_tunables.gd SAVE_VERSION, MIGRATIONS and R57_-R62_*_DEFAULT lines are allowed outside the markers (flip.py writes those); a file new since v3-r61-final is its lane's own). Run 61 lead (from tools/r60/merge.py; adds HUNKED_R60 = Run 60's guarded files that still exist vs v3-r60-final, BEGIN/END += # R61 / # R61O / # R61F / # R61B / # R61S / # R61D; in f2_tunables.gd SAVE_VERSION, MIGRATIONS and R57_-R61_*_DEFAULT lines are allowed outside the markers (flip.py writes those); a file new since v3-r60-final is its lane's own). Run 60 lead (from tools/r59/merge.py; adds HUNKED_R59 = Run 59's guarded files that still exist + the shared files the R60 lanes hunk (f2_tunables, loadout, story, story_lines, game_state, the title, the chain, pause, the walk, music, the card, the route rooms, enemy_art) vs v3-r59-final, BEGIN/END += # R60 / # R60O / # R60B / # R60D / # R60F / # R60S / # R60M; in f2_tunables.gd SAVE_VERSION, MIGRATIONS and R57_-R60_*_DEFAULT lines are allowed outside the markers (flip.py writes those); a file new since v3-r59-final is its lane's own; a hunk git slid along equal lines, or whose only outside lines are blank, is no longer a false alarm). Run 59 lead (from tools/r58/merge.py; adds HUNKED_R58 = Run 58's guarded files that still exist + the shared files the R59 lanes hunk (f2_tunables, loadout, the yard, the spar, the walk, the title, the chain, story, story_lines, game_state, the card, pause) vs v3-r58-final, BEGIN/END += # R59 / # R59T / # R59Y / # R59F / # R59H; in f2_tunables.gd SAVE_VERSION, MIGRATIONS and R57_/R58_/R59_*_DEFAULT lines are allowed outside the markers (flip.py writes those); a file new since v3-r58-final is its lane's own). Run 58 lead (from tools/r57/merge.py; adds HUNKED_R57 = Run 57's guarded files that still exist + the shared files the R58 lanes hunk (story, street, training, the walk, f2_tunables, loadout, the boss arenas and entrances, the Serpent, boss_death, the boss bars, the card, place names, pause, beats, the room loaders) vs v3-r57-final, BEGIN/END += # R58 / # R58T / # R58Y / # R58B / # R58F; in f2_tunables.gd a changed line that is SAVE_VERSION, MIGRATIONS or an R57_/R58_*_DEFAULT const is allowed outside the markers (flip.py writes those); a file that did not exist at v3-r57-final is open; data/test/jumps.json is open). Run 57 lead (from tools/r56/merge.py; adds HUNKED_R56 = HUNKED_R55 + the swap point (eye_arena), the row registration (loadout, story, f2_tunables), the fall removed (training, street, road, r56_yard, forest, forest_level) and the walk (walkthrough.gd/.py, walk_wasteland) vs v3-r56-final, BEGIN/END += # R57 / # R57W / # R57D / # R57S (matched as a SUBSTRING of a line); in f2_tunables.gd a changed line that is SAVE_VERSION, MIGRATIONS or an R57_*_DEFAULT const is allowed outside the markers (flip.py writes those); a file that did not exist at v3-r56-final is open). Run 56 lead (from tools/r55/merge.py; adds HUNKED_R55 = HUNKED_R54 + the first ten minutes (training, home28, town, r31_places, hint_table, input_prompts, foot_caps, forest_level) and the walk (walkthrough.gd/.py) vs v3-r55-final, BEGIN/END += # R56 / # R56T / # R56B / # R56A / # R56P (matched as a SUBSTRING of a line); a file that did not exist at v3-r55-final is open). Run 55 lead (from tools/r54/merge.py; adds HUNKED_R54 = HUNKED_R53 + the Run 54 enemy files (r54_enemy_gold, snow_enemies, snow_bot, wl_bot, enemy_hall) vs v3-r54-final, BEGIN/END += # R55 / # R55A / # R55N / # R55D (a guard marker is matched as a SUBSTRING of a line, so every lane spelling is listed); a file that did not exist at v3-r54-final is open). Run 54 lead (from tools/r53/merge.py; adds HUNKED_R53 = HUNKED_R52 + the hero, the HUD, the boss bar, the pause menu and the combat files vs v3-r53-final, BEGIN/END += # R54; a file that did not exist at v3-r53-final is open). Run 53 lead (from tools/r52/merge.py; adds HUNKED_R52 = HUNKED_R51 + the camera, hit feedback, snow room, forest room, music conductor vs v3-r52-final, BEGIN/END += # R53). Run 52 lead (from tools/r51/merge.py; adds HUNKED_R51 = the Rimefang files + the enemy base files vs v3-r51-final, BEGIN/END += # R52. Run 51: from tools/r50/merge.py; adds HUNKED_R50 = the same file list vs v3-r50-final, BEGIN/END += # R51; a git call that fails is a FAIL, never an empty diff): merge one builder head into main and check it (tools/r47/merge.py + the five Run 48 guard edits, REDTEAM 10).

  python tools/r63/merge.py <sha> "<message>" [--no-import] [--atlas-too]
  python tools/r63/merge.py --guard
  python tools/r63/merge.py --atlas        (rebuild the R47 atlas from src/ and commit the outputs)

1. git merge --no-ff <sha>; if untracked files main's own import made (.uid / .import) block it, move them to _to_delete/r47/ and retry once;
2. the Run 47 Desire guard: CLOSED paths unchanged vs v3-r37-final; in the other game/bosses/desire*.gd and rooms/finale/finale.gd every
   changed hunk lies inside '# R47 begin' / '# R47 end'; desire_visual.gd and desire_air_visual.gd are open (lane F);
3. import (own Godot slot), grep SCRIPT ERROR / Parse Error;
4. the save guard.
"""
from __future__ import annotations

import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CLOSED = ["assets/bosses/desire_r15", "assets/bosses/desire_true", "game/story/cinema_shot.gd"]
# Run 48: closed vs v3-r47-final (they were not guarded in Run 37)
CLOSED_R47 = ["assets/approved", "rooms/story/awakening29.gd"]
OPEN = {"game/bosses/desire_visual.gd", "game/bosses/desire_air_visual.gd"}
HUNKED = ["game/bosses/desire*", "rooms/finale/finale.gd"]
# Run 48: hunked vs v3-r47-final (ending_shot.gd opened for R48 hunks from GG's APPROVE q5 pre-pick, decided before the run)
HUNKED_R47 = ["game/story/ending_shot.gd", "game/world/pixel_camera.gd"]
# Run 50: Rimefang files hunks-only vs v3-r49-final (lanes add `# R50 begin/end` blocks; game/bosses/snow/r50/** and r49/r49_moves.gd stay open to lane T/N)
HUNKED_R49 = ["game/bosses/snow/rimefang_clips.gd", "game/bosses/snow/rimefang_r46.gd", "game/bosses/snow/r46/r46_geo.gd", "game/bosses/snow/r46/r46_selector.gd",
              "game/bosses/snow/r46/r46_moves.gd", "game/bosses/snow/r46/r46_states.gd", "rooms/snow/boss46/arena46.gd", "rooms/snow/boss49/arena49.gd",
              "game/world/snow/snow_pass.gd", "game/world/snow/snow_jump.gd", "game/bosses/snow/r49/r49_selector.gd", "game/bosses/snow/r49/r49_utility.gd"]
# Run 49: Rimefang + the den seams, hunks only vs v3-r48-final
HUNKED_R48 = ["game/bosses/snow/rimefang_clips.gd", "rooms/snow/boss46/arena46.gd", "game/bosses/snow/rimefang_r46.gd",
              "game/bosses/snow/r46/r46_geo.gd", "game/bosses/snow/r46/r46_selector.gd", "game/world/snow/snow_pass.gd",
              "game/world/snow/snow_jump.gd"]
# Run 51: the same Rimefang files hunks-only vs v3-r50-final (lanes add `# R51 begin/end` blocks)
HUNKED_R50 = list(HUNKED_R49)
# Run 52: the same Rimefang files + the enemy base (every enemy, Hall, Wasteland, Trials, the Seren spar) and Sapheart, hunks only vs v3-r51-final
HUNKED_R51 = list(HUNKED_R49) + ["game/enemies/enemy_art.gd", "game/enemies/ichor_enemy.gd", "game/enemies/r45m_attacks.gd", "game/npc/seren_spar.gd", "game/bosses/forest/sapheart.gd"]
# Run 53: the same + the shared files the R53 lanes add hunks to (REDTEAM 1-2), hunks only vs v3-r52-final
HUNKED_R52 = list(HUNKED_R51) + ["game/world/pixel_camera.gd", "game/feedback/hit_feedback.gd", "game/world/snow/snow_room.gd", "rooms/forest/forest.gd", "game/autoload/music.gd", "game/combat/crunch.gd"]
# Run 54: the same + the hero (GG's frozen method: every hero hunk is a fix behind a row), the HUD, the boss bar, the pause menu, the combat files, hunks only vs v3-r53-final
HUNKED_R53 = list(HUNKED_R52) + ["game/actors/hero.gd", "game/hero/*.gd", "game/ui/hero_hud.gd", "game/ui/boss_bar.gd", "game/ui/menus/pause_controller.gd", "game/combat/*.gd"]
# Run 55: the same + the Run 54 enemy files, hunks only vs v3-r54-final (enemy_art.gd and ichor_enemy.gd are already hunks-only through HUNKED_R51)
HUNKED_R54 = list(HUNKED_R53) + ["game/enemies/r54_enemy_gold.gd", "game/enemies/snow/snow_enemies.gd", "game/world/snow/snow_bot.gd", "game/world/wasteland/wl_bot.gd", "rooms/enemies/enemy_hall.gd"]
# Run 56: the same + the first ten minutes of the game and the walk, hunks only vs v3-r55-final
HUNKED_R55 = list(HUNKED_R54) + ["rooms/story/training.gd", "rooms/story/home28.gd", "rooms/story/town.gd", "game/fx/r31_places.gd", "game/ui/hint_table.gd", "game/ui/input_prompts.gd", "game/story/foot_caps.gd", "tools/bots/walkthrough.gd", "tools/bots/walkthrough.py", "game/world/forest/forest_level.gd"]
# Run 57: the same + the new boss swap point, the rows, the fall removed and the walk, hunks only vs v3-r56-final
HUNKED_R56 = list(HUNKED_R55) + ["game/world/wasteland/eye_arena.gd", "game/autoload/loadout.gd", "game/story/story.gd", "rooms/story/training.gd", "rooms/story/street.gd", "rooms/story/road.gd", "game/world/r56/r56_yard.gd", "tools/bots/walkthrough.gd", "tools/bots/walkthrough.py", "tools/r41b/walk_wasteland.gd", "game/ui/menus/f2_tunables.gd", "rooms/forest/forest.gd", "game/world/forest/forest_level.gd"]
# Run 57: lines flip.py writes outside any marker (vs v3-r56-final only)
ALLOW_R56 = {"game/ui/menus/f2_tunables.gd": re.compile(r"^const (SAVE_VERSION: int|MIGRATIONS: Dictionary|R5[789]_\w+_DEFAULT: bool) = ")}
# Run 58: the same + the shared files the R58 lanes hunk, hunks only vs v3-r57-final (a listed path that no longer exists is dropped; globs kept)
HUNKED_R57 = [f for f in dict.fromkeys(list(HUNKED_R56) + ["game/story/story.gd", "rooms/story/street.gd", "rooms/story/training.gd", "tools/bots/walkthrough.gd", "tools/bots/walkthrough.py", "tools/r41b/walk_wasteland.gd", "game/ui/menus/f2_tunables.gd", "game/autoload/loadout.gd", "game/world/wasteland/r57_arena.gd", "game/world/wasteland/eye_arena.gd", "rooms/snow/boss46/arena46.gd", "rooms/snow/boss46/entrance46.gd", "game/bosses/forest/rot_serpent.gd", "game/bosses/boss_death.gd", "game/ui/boss_bar.gd", "game/ui/r57_boss_bar.gd", "rooms/forest/cairnspire_card.gd", "game/story/place_names.gd", "game/ui/pause/pause_menu.gd", "game/beats/beats.gd", "game/world/forest/forest_route.gd", "game/world/snow/snow_room.gd", "game/world/wasteland/wasteland_room.gd"]) if "*" in f or (ROOT / f).exists()]
# Run 58: lines flip.py writes outside any marker (vs v3-r57-final only)
ALLOW_R57 = {"game/ui/menus/f2_tunables.gd": re.compile(r"^const (SAVE_VERSION: int|MIGRATIONS: Dictionary|R5[789]_\w+_DEFAULT: bool) = ")}
# Run 59: the same + the shared files the R59 lanes hunk, hunks only vs v3-r58-final (a listed path that no longer exists is dropped; globs kept)
HUNKED_R58 = [f for f in dict.fromkeys(list(HUNKED_R57) + ["game/ui/menus/f2_tunables.gd", "game/autoload/loadout.gd", "rooms/story/training.gd", "tools/bots/walkthrough.gd", "tools/bots/walkthrough.py", "rooms/showcase/title.gd", "rooms/showcase/chain.gd", "game/story/story.gd", "game/story/story_lines.gd", "game/autoload/game_state.gd", "rooms/forest/cairnspire_card.gd", "game/ui/pause/pause_menu.gd"]) if "*" in f or (ROOT / f).exists()]
# Run 59: lines flip.py writes outside any marker (vs v3-r58-final only)
ALLOW_R58 = {"game/ui/menus/f2_tunables.gd": re.compile(r"^const (SAVE_VERSION: int|MIGRATIONS: Dictionary|R5[789]_\w+_DEFAULT: bool) = ")}
# Run 60: the same + the shared files the R60 lanes hunk, hunks only vs v3-r59-final (a listed path that no longer exists is dropped; globs kept)
HUNKED_R59 = [f for f in dict.fromkeys(list(HUNKED_R58) + ["game/ui/menus/f2_tunables.gd", "game/autoload/loadout.gd", "game/story/story.gd", "game/story/story_lines.gd", "game/autoload/game_state.gd", "rooms/showcase/title.gd", "rooms/showcase/chain.gd", "game/ui/pause/pause_menu.gd", "tools/bots/walkthrough.gd", "tools/bots/walkthrough.py", "game/autoload/music.gd", "rooms/forest/cairnspire_card.gd", "game/world/forest/forest_route.gd", "game/world/snow/snow_room.gd", "game/world/wasteland/wasteland_room.gd", "game/enemies/enemy_art.gd"]) if "*" in f or (ROOT / f).exists()]
# Run 60: lines flip.py writes outside any marker (vs v3-r59-final only)
ALLOW_R59 = {"game/ui/menus/f2_tunables.gd": re.compile(r"^const (SAVE_VERSION: int|MIGRATIONS: Dictionary|R(5[789]|60)_\w+_DEFAULT: bool) = ")}
# Run 61: the same files, hunks only vs v3-r60-final (a listed path that no longer exists is dropped; globs kept)
HUNKED_R60 = [f for f in dict.fromkeys(list(HUNKED_R59)) if "*" in f or (ROOT / f).exists()]
# Run 61: lines flip.py writes outside any marker (vs v3-r60-final only)
ALLOW_R60 = {"game/ui/menus/f2_tunables.gd": re.compile(r"^const (SAVE_VERSION: int|MIGRATIONS: Dictionary|R(5[789]|6[01])_\w+_DEFAULT: bool) = ")}
# Run 62: the same files, hunks only vs v3-r61-final (a listed path that no longer exists is dropped; globs kept)
HUNKED_R61 = [f for f in dict.fromkeys(list(HUNKED_R60)) if "*" in f or (ROOT / f).exists()]
# Run 62: lines flip.py writes outside any marker (vs v3-r61-final only)
ALLOW_R61 = {"game/ui/menus/f2_tunables.gd": re.compile(r"^const (SAVE_VERSION: int|MIGRATIONS: Dictionary|R(5[789]|6[012])_\w+_DEFAULT: bool) = ")}
# Run 63: the same files + three R63 shared files no lane had touched at 00:40 (hero_combat.gd K, light_rig.gd A, make_attacks.py K: "# R63K begin" is a Python
# comment too), hunks only vs v3-r62-final (a listed path that no longer exists is dropped; globs kept). NOT r59_route.gd: lane Z's branch already has a
# one-line R63Z hunk outside the markers there (line ~101, R63ZLast.at_door): guarding it now would turn Z's next merge red.
HUNKED_R62 = [f for f in dict.fromkeys(list(HUNKED_R61) + ["game/components/hero_combat.gd", "game/world/lighting/light_rig.gd", "data/attacks/make_attacks.py"]) if "*" in f or (ROOT / f).exists()]
# Run 63: lines flip.py writes outside any marker (vs v3-r62-final only)
ALLOW_R62 = {"game/ui/menus/f2_tunables.gd": re.compile(r"^const (SAVE_VERSION: int|MIGRATIONS: Dictionary|R(5[789]|6[01234])_\w+_DEFAULT: bool) = ")}
BEGIN = ("# R47 begin", "# R48 begin", "# R49 begin", "# R50 begin", "# R51 begin", "# R52 begin", "# R53 begin", "# R54 begin", "# R55 begin", "# R55A begin", "# R55N begin", "# R55D begin", "# R56 begin", "# R56T begin", "# R56B begin", "# R56A begin", "# R56P begin", "# R57 begin", "# R57W begin", "# R57D begin", "# R57S begin", "# R58 begin", "# R58T begin", "# R58Y begin", "# R58B begin", "# R58F begin", "# R59 begin", "# R59T begin", "# R59Y begin", "# R59F begin", "# R59H begin", "# R60 begin", "# R60O begin", "# R60B begin", "# R60D begin", "# R60F begin", "# R60S begin", "# R60M begin", "# R61 begin", "# R61O begin", "# R61F begin", "# R61B begin", "# R61S begin", "# R61D begin", "# R61M begin", "# R62 begin", "# R62T begin", "# R62M begin", "# R62D begin", "# R62F begin", "# R62B begin", "# R62S begin", "# R63 begin", "# R63K begin", "# R63W begin", "# R63B begin", "# R63H begin", "# R63Z begin", "# R63G begin", "# R63A begin", "# R63R begin", "# R64 begin", "# R64K begin", "# R64W begin", "# R64B begin", "# R64H begin", "# R64G begin", "# R64R begin", "# R64S begin", "# R64T begin")
END = ("# R47 end", "# R48 end", "# R49 end", "# R50 end", "# R51 end", "# R52 end", "# R53 end", "# R54 end", "# R55 end", "# R55A end", "# R55N end", "# R55D end", "# R56 end", "# R56T end", "# R56B end", "# R56A end", "# R56P end", "# R57 end", "# R57W end", "# R57D end", "# R57S end", "# R58 end", "# R58T end", "# R58Y end", "# R58B end", "# R58F end", "# R59 end", "# R59T end", "# R59Y end", "# R59F end", "# R59H end", "# R60 end", "# R60O end", "# R60B end", "# R60D end", "# R60F end", "# R60S end", "# R60M end", "# R61 end", "# R61O end", "# R61F end", "# R61B end", "# R61S end", "# R61D end", "# R61M end", "# R62 end", "# R62T end", "# R62M end", "# R62D end", "# R62F end", "# R62B end", "# R62S end", "# R63 end", "# R63K end", "# R63W end", "# R63B end", "# R63H end", "# R63Z end", "# R63G end", "# R63A end", "# R63R end", "# R64 end", "# R64K end", "# R64W end", "# R64B end", "# R64H end", "# R64G end", "# R64R end", "# R64S end", "# R64T end")


class GitFail(RuntimeError):
    pass


def git(*a: str, check: bool = True) -> subprocess.CompletedProcess:
    r = subprocess.run(["git", "-C", str(ROOT), *a], capture_output=True, text=True)
    if check and r.returncode != 0:
        raise GitFail("git %s -> exit %d: %s" % (" ".join(a), r.returncode, (r.stderr or r.stdout).strip()[:300]))
    return r


def _slides(cur: list[str], start: int, cnt: int) -> list[int]:
    """Run 60: every start line (1-based) git could have reported an added block of cnt lines at (the same text inserted)."""
    out = [start]
    w = start
    while w - 1 >= 1 and w + cnt - 1 <= len(cur) and cur[w - 2] == cur[w + cnt - 2]:
        w -= 1
        out.append(w)
    w = start
    while w + cnt <= len(cur) and cur[w + cnt - 1] == cur[w - 1]:
        w += 1
        out.append(w)
    return out


def guard_problems() -> list[str]:
    bad: list[str] = []
    for base, closed in (("v3-r37-final", CLOSED), ("v3-r47-final", CLOSED_R47)):
        g = git("diff", "--stat", base, "--", *closed).stdout.strip()
        if g:
            bad.append("closed paths changed (vs %s):\n%s" % (base, g))
    pairs = [("v3-r37-final", n) for n in git("diff", "--name-only", "v3-r37-final", "--", *HUNKED).stdout.split()]
    pairs += [("v3-r47-final", n) for n in git("diff", "--name-only", "v3-r47-final", "--", *HUNKED_R47).stdout.split()]
    pairs += [("v3-r48-final", n) for n in git("diff", "--name-only", "v3-r48-final", "--", *HUNKED_R48).stdout.split() if n not in HUNKED_R49]
    pairs += [("v3-r49-final", n) for n in git("diff", "--name-only", "v3-r49-final", "--", *HUNKED_R49).stdout.split()]
    pairs += [("v3-r50-final", n) for n in git("diff", "--name-only", "v3-r50-final", "--", *HUNKED_R50).stdout.split()]
    pairs += [("v3-r51-final", n) for n in git("diff", "--name-only", "v3-r51-final", "--", *HUNKED_R51).stdout.split()]
    pairs += [("v3-r52-final", n) for n in git("diff", "--name-only", "v3-r52-final", "--", *HUNKED_R52).stdout.split()]
    pairs += [("v3-r53-final", n) for n in git("diff", "--name-only", "v3-r53-final", "--", *HUNKED_R53).stdout.split()]
    pairs += [("v3-r54-final", n) for n in git("diff", "--name-only", "v3-r54-final", "--", *HUNKED_R54).stdout.split()]
    pairs += [("v3-r55-final", n) for n in git("diff", "--name-only", "v3-r55-final", "--", *HUNKED_R55).stdout.split()]
    pairs += [("v3-r56-final", n) for n in git("diff", "--name-only", "v3-r56-final", "--", *HUNKED_R56).stdout.split()]
    pairs += [("v3-r57-final", n) for n in git("diff", "--name-only", "v3-r57-final", "--", *HUNKED_R57).stdout.split()]
    pairs += [("v3-r58-final", n) for n in git("diff", "--name-only", "v3-r58-final", "--", *HUNKED_R58).stdout.split()]
    pairs += [("v3-r59-final", n) for n in git("diff", "--name-only", "v3-r59-final", "--", *HUNKED_R59).stdout.split()]
    pairs += [("v3-r60-final", n) for n in git("diff", "--name-only", "v3-r60-final", "--", *HUNKED_R60).stdout.split()]
    pairs += [("v3-r61-final", n) for n in git("diff", "--name-only", "v3-r61-final", "--", *HUNKED_R61).stdout.split()]
    pairs += [("v3-r62-final", n) for n in git("diff", "--name-only", "v3-r62-final", "--", *HUNKED_R62).stdout.split()]
    for base, n in pairs:
        if n in OPEN or n.endswith(".uid"):
            continue
        if base == "v3-r53-final" and git("cat-file", "-e", "%s:%s" % (base, n), check=False).returncode != 0:
            continue  # Run 54: a file new since v3-r53-final is its lane's own
        if base == "v3-r54-final" and git("cat-file", "-e", "%s:%s" % (base, n), check=False).returncode != 0:
            continue  # Run 55: a file new since v3-r54-final is its lane's own
        if base == "v3-r55-final" and git("cat-file", "-e", "%s:%s" % (base, n), check=False).returncode != 0:
            continue  # Run 56: a file new since v3-r55-final is its lane's own
        if base == "v3-r56-final" and git("cat-file", "-e", "%s:%s" % (base, n), check=False).returncode != 0:
            continue  # Run 57: a file new since v3-r56-final is its lane's own
        if base == "v3-r57-final" and git("cat-file", "-e", "%s:%s" % (base, n), check=False).returncode != 0:
            continue  # Run 58: a file new since v3-r57-final is its lane's own
        if base == "v3-r58-final" and git("cat-file", "-e", "%s:%s" % (base, n), check=False).returncode != 0:
            continue  # Run 59: a file new since v3-r58-final is its lane's own
        if base == "v3-r59-final" and git("cat-file", "-e", "%s:%s" % (base, n), check=False).returncode != 0:
            continue  # Run 60: a file new since v3-r59-final is its lane's own
        if base == "v3-r60-final" and git("cat-file", "-e", "%s:%s" % (base, n), check=False).returncode != 0:
            continue  # Run 61: a file new since v3-r60-final is its lane's own
        if base == "v3-r61-final" and git("cat-file", "-e", "%s:%s" % (base, n), check=False).returncode != 0:
            continue  # Run 62: a file new since v3-r61-final is its lane's own
        if base == "v3-r62-final" and git("cat-file", "-e", "%s:%s" % (base, n), check=False).returncode != 0:
            continue  # Run 63: a file new since v3-r62-final is its lane's own
        p = ROOT / n
        cur = p.read_text(encoding="utf-8").splitlines() if p.exists() else []
        inside = [False] * (len(cur) + 2)
        depth = 0  # Run 51: nesting-aware (an `# R51` hunk may sit inside an `# R50` one)
        for i, ln in enumerate(cur, 1):
            if any(b in ln for b in BEGIN):
                depth += 1
            inside[i] = depth > 0
            if any(e in ln for e in END):
                depth = max(0, depth - 1)
        for ln in git("diff", "-U0", base, "--", n).stdout.splitlines():
            m = re.match(r"@@ -\d+(?:,\d+)? \+(\d+)(?:,(\d+))? @@", ln)
            if not m:
                continue
            start, cnt = int(m.group(1)), int(m.group(2) or "1")
            rows = range(start, start + cnt) if cnt else range(start, start + 2)  # a pure removal sits between start and start + 1
            allow = ALLOW_R56.get(n) if base == "v3-r56-final" else ALLOW_R57.get(n) if base == "v3-r57-final" else ALLOW_R58.get(n) if base == "v3-r58-final" else ALLOW_R59.get(n) if base == "v3-r59-final" else ALLOW_R60.get(n) if base == "v3-r60-final" else ALLOW_R61.get(n) if base == "v3-r61-final" else ALLOW_R62.get(n) if base == "v3-r62-final" else None
            if allow is not None and cnt and all(inside[min(k, len(cur) + 1)] or (1 <= k <= len(cur) and allow.match(cur[k - 1])) for k in rows):
                continue  # Run 57/58/59/60/61/62: flip.py's SAVE_VERSION / MIGRATIONS / R5x_ / R60_ / R61_ / R62_*_DEFAULT lines
            if cnt and any(all(inside[min(k, len(cur) + 1)] or (1 <= k <= len(cur) and not cur[k - 1].strip()) for k in range(w, w + cnt)) for w in _slides(cur, start, cnt)):
                continue  # Run 60: inside the markers at one of the hunk's equivalent positions (git slid it), or its only outside lines are blank
            if not any(inside[min(max(k, 0), len(cur) + 1)] for k in rows) or (cnt and not all(inside[min(k, len(cur) + 1)] for k in rows)):
                bad.append("%s: a change outside '# R47-R63 begin/end' (vs %s) at new line %d" % (n, base, start))
    return bad


def rebuild_atlas(true_changed: bool, src_changed: bool, force: bool = False) -> None:
    """Step 0 item 6: the lead is the atlas's one builder. Builders commit src/** only."""
    if not (src_changed or force):
        print("ATLAS: no src change, not rebuilt")
        return
    steps = [[sys.executable, str(ROOT / "tools" / "r47f" / "extend_atlas.py"), "build"]]
    if true_changed or force:
        steps.append([sys.executable, str(ROOT / "tools" / "r47" / "build_true.py")])
    for s in steps:
        r = subprocess.run(s, capture_output=True, text=True, cwd=str(ROOT))
        print("ATLAS %s exit %d: %s" % (Path(s[1]).name, r.returncode, ((r.stdout + r.stderr).strip().splitlines() or ["-"])[-1]))
    git("add", "-A", "--", "assets/bosses/desire_r47")
    if git("diff", "--cached", "--quiet", check=False).returncode != 0:
        git("commit", "-m", "Run 51 lead: atlas rebuilt from src (tools/r48/merge.py)\n\nCo-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>")
        print("ATLAS committed " + git("log", "--oneline", "-1").stdout.strip())
    else:
        print("ATLAS: outputs unchanged")


def main() -> int:
    sha, msg = sys.argv[1], sys.argv[2]
    do_import = "--no-import" not in sys.argv
    full = msg + "\n\nCo-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
    r = git("merge", "--no-ff", sha, "-m", full, check=False)
    if r.returncode != 0:
        blocked = re.findall(r"^\s+(\S+\.(?:uid|import))$", r.stderr + r.stdout, re.M)
        if blocked:
            dest = ROOT / "_to_delete" / "r63" / "merge_blockers"
            for b in blocked:
                p = ROOT / b
                if p.exists():
                    (dest / b).parent.mkdir(parents=True, exist_ok=True)
                    shutil.move(str(p), str(dest / b))
            print("moved %d blocking files to %s" % (len(blocked), dest))
            r = git("merge", "--no-ff", sha, "-m", full, check=False)
        if r.returncode != 0:
            print("MERGE FAILED\n" + r.stdout + r.stderr)
            return 2
    print(git("log", "--oneline", "-1").stdout.strip())
    try:
        bad = guard_problems()
    except GitFail as e:
        bad = ["GIT FAILED: %s" % e]
    print("GUARD (R64): " + ("OK" if not bad else "FAIL\n" + "\n".join(bad)))
    if bad:
        return 3
    if "--atlas-too" in sys.argv:  # Run 49: no Desire work, atlas off by default
        changed = git("diff", "--name-only", "HEAD^1", "HEAD").stdout.split()
        rebuild_atlas(any(c.startswith("assets/bosses/desire_r47/src/true/") for c in changed),
                      any(c.startswith("assets/bosses/desire_r47/src/") for c in changed))
    if do_import:
        (ROOT / "proofs").mkdir(exist_ok=True)
        (ROOT / "proofs" / ".gdignore").touch()
        env = dict(os.environ, CALAMITY_USER_TAG=os.environ.get("CALAMITY_USER_TAG", "calamity-demo-3-lead"), CALAMITY_RUN_DIR="r64", CALAMITY_GODOT_SLOT=os.environ.get("CALAMITY_GODOT_SLOT", "Local\\CalamityGodotR64L"))
        imp = subprocess.run([sys.executable, str(ROOT / "tools" / "godot_slot.py"), "--timeout", "600", "--", "--headless", "--path",
                              str(ROOT), "--import"], capture_output=True, text=True, env=env, cwd=str(ROOT))
        errs = [ln for ln in (imp.stdout + imp.stderr).splitlines() if "SCRIPT ERROR" in ln or "Parse Error" in ln]
        print("IMPORT exit %d, %d script errors" % (imp.returncode, len(errs)))
        for e in errs[:10]:
            print("  " + e)
    sg = subprocess.run([sys.executable, str(ROOT / "tools" / "gg_save_guard.py")], capture_output=True, text=True, cwd=str(ROOT))
    out = (sg.stdout + sg.stderr).strip()
    print("SAVE GUARD: " + (out.splitlines()[-1] if out else "(no output)"))
    return 0


if __name__ == "__main__":
    if len(sys.argv) == 2 and sys.argv[1] == "--guard":
        try:
            b = guard_problems()
        except GitFail as e:
            b = ["GIT FAILED: %s" % e]
        print("GUARD (R64): " + ("OK" if not b else "FAIL\n" + "\n".join(b)))
        sys.exit(1 if b else 0)
    if len(sys.argv) >= 2 and sys.argv[1] == "--atlas":
        rebuild_atlas(True, True, force=True)
        sys.exit(0)
    sys.exit(main())
