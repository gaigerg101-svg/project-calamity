# Run 42 A: THE WARDEN'S EYE arena (docs/goal28/BOSSES.md section 4, docs/goal42/ITER_A.md). One scene, rooms/boss/wasteland_eye.tscn (EyeArena, a WastelandRoom), built with the Wasteland's polygon
# language (tools/r41b/wl_lib.py): the walk-in ramp (x 0-320), the TRENCH (x 320-1600, two screens), the road out (x 1600-2240, behind a gate that opens when the fight ends).
# Run: python tools/r42a/eye_build.py <worktree> [--paint]. It writes rooms/wasteland/eye42.json, rooms/wasteland/chunks42/e0N.tscn, rooms/boss/wasteland_eye.tscn and data/bosses/wasteland_arena.json
# (lane E reads that file: the Eye, the shaft, the shells and the geysers are placed from it).
# World px, y down. The floor is y 336 and the camera's view is y 56..416 (the pits are 64 deep and must show; the Eye sits at the top of the view). A pit hides him from the shaft only under the
# lip on the Eye's side (the test `tests/r42_a_eye_arena_test.gd` casts the lens-to-torso ray against the polygons below).
import json
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..', 'r41b'))
from wl_lib import Piece, write, world_polys  # noqa: E402

ROOT = sys.argv[1] if len(sys.argv) > 1 and not sys.argv[1].startswith('--') else '.'
PAINT = '--paint' in sys.argv

W = 2240
FLOOR = 336
PIT_FLOOR = 400
VIEW_TOP, VIEW_BOT = 56, 416
TRENCH = (320, 1600)
PITS = [(480, 620), (1300, 1440)]
PILES = [(348, 412), (758, 822), (1098, 1162), (1468, 1532)]
PILE_H = 66
STEPS = []  # none: the two piles under the gantry (x 758-822 and 1098-1162, top y 278) are its steps (single jump 58, then a double jump 135); a crate step between the Eye and a pit would shade the whole pit
STEP_TOP = 256
GANTRY = (700, 1220, 184)  # x0, x1, y: 152 px over the floor (a double jump from the floor reaches 143: the crate steps are the way up)
MAST_PLATE = (860, 0, 1060, FLOOR)
EYE_RECT = (912, 72, 1008, 136)
LENS = (960, 104)
RIM_Y = 210  # the rampart's crown (sandbag row): the mast's lattice shows between the lamp room (y 136) and it
ROAD_X = 1600
START = (96, 250)


def _pit_pts(x0, x1, seed):
    """A pit: both walls lean in going down (never a vertical face over 48 px: WORLD_RULES R9), a small rim chip on each lip, a level floor."""
    j = [(0, 0), (-5, 12), (2, 26), (-3, 42), (3, 64)]
    jl = [(0, 0), (4, 14), (-2, 30), (3, 46), (-2, 64)]
    left = [(x0 + dx + (seed % 2), FLOOR + dy) for (dx, dy) in j]
    left[-1] = (x0 + 18, PIT_FLOOR)
    right = [(x1 - dx - (seed % 3 - 1), FLOOR + dy) for (dx, dy) in jl]
    right[-1] = (x1 - 14, PIT_FLOOR)
    return left + list(reversed(right))


def build():
    p = Piece('eye42', W, VIEW_TOP, VIEW_BOT, 520, START, nxt='pass_end')
    pts = [(0, 250), (70, 250), (140, 268), (210, 300), (280, 328), (320, FLOOR)]
    # the two pits
    x = 320
    for i, (a, b) in enumerate(PITS):
        pts += [(a - 20, FLOOR), (a, FLOOR)]
        pp = _pit_pts(a, b, i)
        pts += pp
        pts += [(b, FLOOR)]
        x = b
    # (the pit's right wall comes back up to the floor at x1; points must be x-monotone except the equal-x steps: the walls lean, so no point goes back in x)
    pts += [(ROAD_X, FLOOR), (ROAD_X + 60, FLOOR), (1740, 318), (1860, 282), (1960, 258), (2060, 248), (2160, 246), (W, 246)]
    pts = _mono(pts)
    p.island(pts)
    p.start = (START[0], int(round(p.ground_y(START[0]))))
    for (a, b) in PITS:
        p.pits.append((a, b, PIT_FLOOR, FLOOR))
    # the piles are NOT chunk walls: the arena builds one EyePile body per pile (its collider follows its state: intact 64 px, sagging 64, rubble 26)
    for (a, b) in STEPS:
        p.wall(a, STEP_TOP, b - a, FLOOR - STEP_TOP)
    p.plat(GANTRY[0], GANTRY[2], GANTRY[1] - GANTRY[0])
    p.meta['floor_y'] = FLOOR
    p.meta['subs'] = [{'id': 'eye', 'x0': 0, 'x1': W}]
    p.meta['checkpoints'] = []
    p.meta['layers'] = [{'id': 'far_0', 'path': 'res://art/arenas/wasteland/eye42/far.png', 'scroll': 0.015, 'x': 0, 'y': 0}]
    p.meta['arena'] = 'eye42'
    return p


def _mono(pts):
    out = []
    for x, y in pts:
        x, y = int(round(x)), int(round(y))
        if out and x < out[-1][0]:
            x = out[-1][0]
        if out and (x, y) == out[-1]:
            continue
        out.append((x, y))
    return out


def arena_json(piece):
    ground = piece.ground[0]
    solids_floor = [list(pt) for pt in ground] + [[W, 520], [0, 520]]
    piles = [[[a, FLOOR], [a, FLOOR - PILE_H], [b, FLOOR - PILE_H], [b, FLOOR]] for (a, b) in PILES]
    steps = [[[a, FLOOR], [a, STEP_TOP], [b, STEP_TOP], [b, FLOOR]] for (a, b) in STEPS]
    d = {
        '_about': "Run 42 A (builder A writes it with tools/r42a/eye_build.py, lane E reads it). THE WARDEN'S EYE arena, ONE scene (rooms/boss/wasteland_eye.tscn). World px, y down, x = scene x. The trench is 2 screens wide "
                  "(1280) between its end walls; the walk-in ramp is to its left, the road out (opens after the fight) to its right. Floor y 336, pit floor y 400, view y 56..416 (fixed; the camera follows x only). "
                  "`solids` holds the polygons E's rays test (the shaft, the beam, the shells' landing marks); the hero collides with the same. One-way planks are in `one_way` (rays pass them).",
        'rect': [0, VIEW_TOP, W, VIEW_BOT - VIEW_TOP],
        'trench': list(TRENCH),
        'floor_y': FLOOR,
        'pit_floor_y': PIT_FLOOR,
        'hero_spawn': [START[0], int(round(piece.start[1]))],
        'fight_start_x': 380,
        'camera': {'fight_x': [240, 1680], 'view_y': [VIEW_TOP, VIEW_BOT], 'approach_hold_mast': [960, 200], 'approach_pan_ticks': 150},
        'mast': {'plate': [MAST_PLATE[0], MAST_PLATE[1], MAST_PLATE[2], MAST_PLATE[3]], 'eye_rect': list(EYE_RECT), 'lens_centre': list(LENS), 'beam_pivot': list(LENS),
                 'gun_origin': [LENS[0], LENS[1] + 16], 'drone_bays': [[900, LENS[1] - 4], [1020, LENS[1] - 4]], 'lamp_dark_first': True},
        'gantry': {'y': GANTRY[2], 'x': [GANTRY[0], GANTRY[1]], 'one_way': True, 'trestles': [720, 1200],
                   'note': '152 px over the floor; out of a double jump from the floor (143), so the way up is the pile under it (jump onto the pile, then a double jump: 135 up)'},
        'crate_steps': [[a, b, STEP_TOP] for (a, b) in STEPS],
        'pits': [{'x': [a, b], 'floor_y': PIT_FLOOR, 'note': 'Searing Gaze cover: 64 deep; the Eye-side lip shades the torso within ~40 px of that wall (test: tests/r42_a_eye_arena_test.gd)'} for (a, b) in PITS],
        'cover_piles': [{'id': 'pile_%d' % i, 'x': [a, b], 'top_y': FLOOR - PILE_H, 'states': 3} for i, (a, b) in enumerate(PILES)],
        'pile_art': 'res://art/arenas/wasteland/eye42/pile_<i>_<state>.png (state 0 intact, 1 sagging and smoking, 2 rubble)',
        'pipe': {'y': [FLOOR - 28, FLOOR - 4], 'x': list(TRENCH), 'plane': 'back', 'geysers': [[440, 40, FLOOR - 4], [1480, 40, FLOOR - 4]]},
        'parapet_y': VIEW_TOP,
        'rim_y': RIM_Y,
        'mortar': {'launch_y': RIM_Y, 'x': [340, 1580], 'note': 'the shells pop up from behind the rampart crown (y 210) and arc off the top of the view'},
        'gun_ports': [[400, RIM_Y + 14], [640, RIM_Y + 14], [1280, RIM_Y + 14], [1520, RIM_Y + 14]],
        'mud': {'rect': [TRENCH[0], FLOOR - 20, TRENCH[1], PIT_FLOOR], 'note': '50 % flood (slow, harmless): E applies the slow, A paints a dim amber surface at y 316'},
        'valve_wheel': [1580, FLOOR - 28],
        'exit_gate': [1590, 216, 1620, FLOOR],
        'road': [ROAD_X, W],
        'solids': {'floor': solids_floor, 'piles': piles, 'crate_steps': steps, 'one_way': [[GANTRY[0], GANTRY[2], GANTRY[1], GANTRY[2] + 8]], 'mast_base': None},
    }
    return d


if __name__ == '__main__':
    pc = build()
    if PAINT:
        sys.path.insert(0, os.path.dirname(__file__))
        import eye_paint
        eye_paint.paint(pc, ROOT)
    n = write(pc, ROOT, art_dir='art/arenas/wasteland/eye42', chunk_dir='rooms/wasteland/chunks42', json_rel='rooms/wasteland/eye42.json',
              scene_rel='rooms/boss/wasteland_eye.tscn', script='res://game/world/wasteland/eye_arena.gd', cprefix='e')
    aj = arena_json(pc)
    with open(os.path.join(ROOT, 'data/bosses/wasteland_arena.json'), 'w', newline='\n') as f:
        json.dump(aj, f, indent=1)
    print('eye42', n, 'chunks, ground pts', len(pc.ground[0]), 'walls', len(pc.walls), 'plats', len(pc.plats))
