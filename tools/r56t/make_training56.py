#!/usr/bin/env python3
"""Run 56 lane T: writes the yard's lesson-screen blockout, rooms/story/spaces/training56.tscn, from ONE layout table (below).

The layout is docs/goal56/LESSONS.md's "The yard's new layout" (frozen at 17:50: after that only bugs). Grey stand-ins only: lane B paints the
play layer from this silhouette (art/arenas/training56/play.png), lane A draws the gates' two states (assets/props/yard_r56/<id>_shut|open.png).
Every shut gate's grey fills its own collision box (nothing invisible blocks; the lead, 16:25). The old class (rooms/story/training.gd) keys on
StepA / PostSpot / SackSpot: they are kept; the lesson controller (game/world/r56/r56_yard.gd) reads the `Lessons` markers' metadata.

  python tools/r56t/make_training56.py            (writes the scene; prints the zone table)
"""
from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "rooms" / "story" / "spaces" / "training56.tscn"

FLOOR = 320
PLATE_Y = 290  ## a cap plate's bottom: above the ground band, never on the floor edge (round-2 readers, 19:05: "prompts sit low and get partly lost")
ROOM_W = 6880
# the mill race's side channels (Y2) and the two pits under the swing rigs (Y4): ORDER MATTERS (R56Yard._land reads 2, 3 as the pits)
GAPS = [(1080, 1132), (1200, 1264), (2500, 2590), (2700, 2790)]
# pieces that collide: name, x0, x1, height (from the floor). Each is a Node2D `<name>` (+ child ColorRect "Grey") + a CollisionShape2D
# `Col_<name>` under Solids. Lane A draws them (assets/props/yard_r56/), lane P lays the ground around them.
SOLIDS = [("CrateA1", 429, 459, 26), ("CrateA2", 550, 578, 24), ("HayH1", 1772, 1828, 66), ("HayH2", 1952, 2008, 66)]  # lane A's drawings (17:20): crate_a 30x27, crate_b 28x25, hay 56x67 (one row under the walk line)
# gates = the attack lessons' targets (the lead, RESEARCH2 3.2: the target IS the gate): name, x (centre), width, height, lesson
GATES = [("RottenBarrier", 3700, 24, 98, "Y5"), ("PlankBarrier", 4400, 36, 113, "Y6"), ("Latch", 5440, 28, 123, "Y7")]  # lane A's drawings (17:30): each fills its box
# lessons (19:56, the final readers: Seren waits >= 96 px beyond the thing ("I can't tell which one is me"); 19:08, round 2: every cap at once (ANSWERS 4), Y1 / Y2 the same JUMP plate as home, plates above the ground band; 18:56: each cap planted 56 px before its thing, where he stands BEFORE the try: planted where he stands to try, his body hid it): id, zone x0, x1, Seren's start, where she waits after her SHOW, the hint cap, the cap's plant, her line ("" = none),
#          the gate, the kind of success, how many open it, late (a repeat of an input he has: the cap only after 90 ticks or a fail)
LESSONS = [
    ("Y1", 320, 680, 340, 680, "jump", (373, PLATE_Y), "train_step", "", "jump_up", 2, False),
    ("Y2", 1000, 1360, 1020, 1364, "jump", (1024, PLATE_Y), "train_gap", "", "jump_gap", 2, False),
    ("Y3", 1680, 2100, 1700, 2104, "hold_jump", (1716, PLATE_Y), "train_ledge", "", "hold_jump", 2, False),
    ("Y4", 2400, 2880, 2420, 2886, "r56_wait_go", (2444, PLATE_Y), "train_swing", "", "wait_go", 2, False),
    ("Y5", 3520, 3840, 3540, 3810, "attack", (3632, PLATE_Y), "", "RottenBarrier", "attack", 2, False),
    ("Y6", 4160, 4480, 4180, 4514, "combo", (4326, PLATE_Y), "train_post", "PlankBarrier", "combo", 2, False),
    ("Y7", 5120, 5480, 5140, 5550, "r56_air_attack", (5244, PLATE_Y), "train_sack", "Latch", "air_attack", 2, False),
    ("Y8", 5800, 6320, 5900, 5900, "", (6020, FLOOR), "spar_start", "", "spar", 3, False),
    ("YW", 6320, 6880, 6760, 6760, "", (6720, FLOOR), "", "", "weir", 1, False),
]
# the zones' names for lanes B, P, A (one landmark a lesson screen: REBUILD.md); the rests between them
ZONES = [("the mill at the gate", 0, 320), ("Y1 the tally rail", 320, 680), ("rest", 680, 1000), ("Y2 the mill race's channels", 1000, 1360),
         ("rest", 1360, 1680), ("Y3 the hay barn's frame", 1680, 2100), ("rest", 2100, 2400), ("Y4 the swing rigs", 2400, 2880),
         ("rest between acts", 2880, 3520), ("Y5 the rotten barrier", 3520, 3840), ("rest, a straw target", 3840, 4160),
         ("Y6 father's post", 4160, 4480), ("rest between acts, a loose plank", 4480, 5120), ("Y7 the wolf sack's gantry", 5120, 5480),
         ("rest", 5480, 5800), ("Y8 the sparring ring", 5800, 6320), ("the walk out to the weir", 6320, 6880)]
SWINGS = [("SwingRig1", 2545, 203, 0.0, 20, 39), ("SwingRig2", 2745, 206, 0.5, 17, 42)]  # pivot x, y (lane A: rig_a / rig_b feet on the walk line), phase (turns), the bag w, h
# things he can strike for free after ATTACK (RESEARCH2 3.5): name, x, y (its body's bottom middle), w, h; no collision, no count
FREE = [("Free_straw", 4000, FLOOR, 16, 44), ("Free_plank", 4900, FLOOR, 28, 45)]  # the gourds were dropped by the lead (17:48: they hung from nothing)
MARKERS = [("FloorY", 3440, FLOOR), ("Door", 60, FLOOR), ("HeroSpot", 84, FLOOR), ("SerenSpot", 260, FLOOR), ("StepA", 444, 294),
           ("StileSpot", 444, 294), ("StepB", 1080, FLOOR), ("StepC", 1800, 254), ("StepSpot", 1800, 254), ("StepD", 2650, FLOOR),
           ("PostSpot", 4300, FLOOR), ("SackSpot", 5300, 258), ("StepF", 5600, FLOOR), ("SparSpot", 6020, FLOOR),
           ("RiverSpot", 6720, FLOOR), ("RetryB", 1050, FLOOR), ("RetryD", 2470, FLOOR), ("LoreSpot_yard1", 850, FLOOR),
           ("LoreSpot_yard2", 5640, FLOOR), ("CamLeft", 320, 180), ("CamRight", ROOM_W - 320, 180)]
SKY = "3a3550"
FLOOR_LESSON = "4a4658"
FLOOR_REST = "3d4a50"
WATER = "2c4a5a"
PIECE = "6e6880"
GATE = "8c8098"
TARGET = "7a5a3a"
CHALK = "c9c2ae"


def tscn_color(hexs: str) -> str:
    r, g, b = (int(hexs[i:i + 2], 16) / 255.0 for i in (0, 2, 4))
    return f"Color({r:.4f}, {g:.4f}, {b:.4f}, 1)"


def main() -> int:
    subs: list[str] = []
    nodes: list[str] = []
    sid = 0

    def shape(w: float, h: float) -> str:
        nonlocal sid
        sid += 1
        subs.append(f'[sub_resource type="RectangleShape2D" id="R_{sid}"]\nsize = Vector2({w}, {h})\n')
        return f"R_{sid}"

    def rect(name: str, parent: str, x: float, y: float, w: float, h: float, col: str, z: int = 0, vis: bool = True) -> None:
        nodes.append(f'[node name="{name}" type="ColorRect" parent="{parent}"]\n' + (f"z_index = {z}\n" if z else "") +
                     ("visible = false\n" if not vis else "") + f"offset_left = {x}\noffset_top = {y}\noffset_right = {x + w}\n"
                     f"offset_bottom = {y + h}\nmouse_filter = 2\ncolor = {tscn_color(col)}\nmetadata/r56_grey = true\n")

    def ring(parent: str, cx: float, cy: float, r: int = 4) -> None:  # father's chalk ring on a thing to strike (never white, never gold)
        for nm, x, y, w, h in (("RingT", cx - r, cy - r, 2 * r, 1), ("RingB", cx - r, cy + r - 1, 2 * r, 1), ("RingL", cx - r, cy - r, 1, 2 * r),
                               ("RingR", cx + r - 1, cy - r, 1, 2 * r)):
            rect(nm, parent, x, y, w, h, CHALK, 4)

    gaps_s = ", ".join(f"Vector2({a}, {b})" for a, b in GAPS)
    nodes.append(f'[node name="Training56" type="Node2D"]\nscript = ExtResource("1_space")\nspace_id = "training56"\nroom_w = {ROOM_W}\n'
                 f"floor_gaps = Array[Vector2]([{gaps_s}])\nmetadata/r56_blockout = true\nmetadata/place = \"the Mill Yard\"\n")
    for n, x, y in MARKERS:
        nodes.append(f'[node name="{n}" type="Marker2D" parent="."]\nposition = Vector2({x}, {y})\n')
    nodes.append('[node name="Lessons" type="Node2D" parent="."]\n')
    for (lid, x0, x1, sx, wx, cap, plant, line, gate, kind, need, late) in LESSONS:
        nodes.append(f'[node name="{lid}" type="Marker2D" parent="Lessons"]\nposition = Vector2({x0}, {FLOOR})\nmetadata/x0 = {x0}\n'
                     f'metadata/x1 = {x1}\nmetadata/seren_x = {sx}\nmetadata/wait_x = {wx}\nmetadata/cap = "{cap}"\n'
                     f'metadata/plant = Vector2({plant[0]}, {plant[1]})\nmetadata/line = "{line}"\nmetadata/gate = "{gate}"\n'
                     f'metadata/kind = "{kind}"\nmetadata/need = {need}\nmetadata/late = {"true" if late else "false"}\n')
    nodes.append('[node name="Zones" type="Node2D" parent="."]\n')
    for i, (zn, a, b) in enumerate(ZONES):
        nodes.append(f'[node name="Z{i:02d}" type="Marker2D" parent="Zones"]\nposition = Vector2({a}, {FLOOR})\nmetadata/x1 = {b}\nmetadata/what = "{zn}"\n')
    # the grey blockout: the sky, the floor (lessons / rests in two greys), the water in the channels and the pits (hidden by the controller
    # once lane B's / P's painted play layer exists)
    nodes.append('[node name="Blockout" type="Node2D" parent="."]\nz_index = -11\n')
    nodes.append('[node name="BlockoutSky" type="CanvasLayer" parent="Blockout"]\nlayer = -100\n')
    rect("Sky", "Blockout/BlockoutSky", 0, 0, 640, 360, SKY)
    cuts = sorted({0, ROOM_W} | {a for a, _ in GAPS} | {b for _, b in GAPS} | {l[1] for l in LESSONS} | {l[2] for l in LESSONS})
    zones = [(l[1], l[2]) for l in LESSONS if l[0] != "YW"] + [(0, 320)]
    k = 0
    for a, b in zip(cuts, cuts[1:]):
        if any(g0 <= a and b <= g1 for g0, g1 in GAPS):
            rect(f"Water{k}", "Blockout", a, FLOOR + 24, b - a, 360 - FLOOR - 24, WATER)  # mud and a hand of water: a fall is wet
            continue
        lesson = any(z0 <= a and b <= z1 for z0, z1 in zones)
        k += 1
        rect(f"Floor{k}", "Blockout", a, FLOOR, b - a, 360 - FLOOR, FLOOR_LESSON if lesson else FLOOR_REST)
    # the weir and its water stand behind the walk line (lane B's near band): the path stays walkable to the room's end (lane P, 17:40)
    nodes.append('[node name="Solids" type="StaticBody2D" parent="."]\ncollision_layer = 1\ncollision_mask = 0\n')
    for n, x0, x1, h in SOLIDS:
        s_ = shape(x1 - x0, h)
        nodes.append(f'[node name="Col_{n}" type="CollisionShape2D" parent="Solids"]\nposition = Vector2({(x0 + x1) / 2}, {FLOOR - h / 2})\nshape = SubResource("{s_}")\n')
        nodes.append(f'[node name="{n}" type="Node2D" parent="."]\nposition = Vector2({(x0 + x1) / 2}, {FLOOR})\nmetadata/size = Vector2({x1 - x0}, {h})\n')
        rect("Grey", n, -(x1 - x0) / 2, -h, x1 - x0, h, PIECE, 1)
    # father's post (struck in the COMBO lesson's SHOW by Seren; no collision) and the wolf sack's gantry
    nodes.append(f'[node name="FatherPost" type="Node2D" parent="."]\nposition = Vector2(4300, {FLOOR})\nmetadata/size = Vector2(24, 75)\n')
    rect("Grey", "FatherPost", -12, -75, 24, 75, TARGET, 2)
    # the wolf on its gantry (lane A: gantry 104x155, the pivot 142 px above its feet, the knot 22 px under it, the body knot+30 .. knot+87)
    nodes.append('[node name="WolfSack" type="Node2D" parent="."]\nposition = Vector2(5300, 177)\n')
    rect("Rope", "WolfSack", 0, 0, 1, 52, "8c7a5c", 2)
    nodes.append('[node name="Bag" type="Node2D" parent="WolfSack"]\nposition = Vector2(0, 22)\n')
    rect("Grey", "WolfSack/Bag", -17, 30, 36, 57, TARGET, 2)
    ring("WolfSack/Bag", 1, 58, 4)
    for n, x, y, w, h in FREE:
        nodes.append(f'[node name="{n}" type="Node2D" parent="."]\nposition = Vector2({x}, {y})\nmetadata/size = Vector2({w}, {h})\n')
        rect("Grey", n, -w / 2, -h, w, h, TARGET, 2)
        ring(n, 0, -h / 2, min(4, int(min(w, h) / 2)))
    for n, x, w, h, lid in GATES:
        s_ = shape(w, h)
        nodes.append(f'[node name="{n}" type="StaticBody2D" parent="."]\nposition = Vector2({x}, {FLOOR})\ncollision_layer = 1\ncollision_mask = 0\n'
                     f'metadata/lesson = "{lid}"\nmetadata/size = Vector2({w}, {h})\n')
        nodes.append(f'[node name="Box" type="CollisionShape2D" parent="{n}"]\nposition = Vector2(0, {-h / 2})\nshape = SubResource("{s_}")\n')
        rect("Grey", n, -w / 2, -h, w, h, GATE if n != "Latch" else PIECE, 3)
        rect("GreyOpen", n, -h / 2, -8, h, 8, GATE if n != "Latch" else PIECE, -1, False)  # broken / open: lying flat, walkable
        if n != "Latch":
            ring(n, 0, -h / 2, min(5, int(w / 2)))
    for n, px, py, ph, bw, bh in SWINGS:
        nodes.append(f'[node name="{n}" type="Node2D" parent="."]\nposition = Vector2({px}, {py})\nmetadata/phase = {ph}\nmetadata/bag = Vector2({bw}, {bh})\n')
        rect("FrameL", n, -54, 0, 4, FLOOR - py, PIECE, -2)  # the A-frame's legs stand on the floor just past each lip (lane A draws the rig)
        rect("FrameR", n, 50, 0, 4, FLOOR - py, PIECE, -2)
        rect("FrameTop", n, -54, -4, 108, 4, PIECE, -2)
        nodes.append(f'[node name="Bag" type="Node2D" parent="{n}"]\nposition = Vector2(0, 65)\n')  # the knot, 65 px under the pivot (18:12: a fair window for a 70 px jump)
        rect("Grey", f"{n}/Bag", -bw / 2, 0, bw, bh, TARGET, 3)  # the sandbag hangs from the knot
    header = '[gd_scene load_steps={} format=3]\n\n[ext_resource type="Script" path="res://rooms/story/spaces/story_space.gd" id="1_space"]\n\n'.format(len(subs) + 2)
    OUT.write_text(header + "\n".join(subs) + "\n" + "\n".join(nodes), encoding="utf-8", newline="\n")
    print(f"wrote {OUT.relative_to(ROOT)}: room_w {ROOM_W}, {len(LESSONS)} lessons, {len(GATES)} gates, {len(GAPS)} gaps")
    for (lid, x0, x1, sx, wx, cap, plant, line, gate, kind, need, late) in LESSONS:
        print(f"  {lid:3s} {x0:5d}-{x1:5d} seren {sx:5d}->{wx:5d} cap {cap or '-':16s}{' (late)' if late else '':8s} line {line or '-':12s} gate {gate or '-':14s} {kind} x{need}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
