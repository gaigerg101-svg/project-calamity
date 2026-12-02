"""Run 57 lane W: writes the new Wasteland boss's arena (docs/goal57/BOSS_DESIGN.md section 2).

python tools/r57w/arena_build.py            # writes the files below (idempotent)
python tools/r57w/arena_build.py --check    # exits 1 when a written file differs from what it would write

Writes:
  rooms/boss/wasteland_r57.json         the room data (a WastelandRoom: chunks, floor, arena numbers the boss reads)
  rooms/boss/wasteland_r57_c0..c2.tscn  three WastelandChunk scenes (greybox plates; the ground polygon, the tower's two one-way planks)
  rooms/boss/wasteland_r57.tscn         the arena scene (root script game/world/wasteland/r57_arena.gd)
World px, y down; floor y 296; the view y 0..360 (fixed in y); the trench x 232..1512 between the two seals.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FLOOR_Y = 296
BOTTOM = 420
CHUNK_W = 640
ROOM_W = 1920
ARENA = {
    "floor_y": FLOOR_Y,
    "view": [0, 360],
    "mouth": [0, 200],
    "west_seal": [200, 232],
    "trench": [232, 1512],
    "east_seal": [1512, 1544],
    "road": [1544, ROOM_W],
    "lid_y": [-48, -24],
    "piles": [
        {"id": "A", "x": [420, 484]},
        {"id": "B", "x": [860, 924]},
        {"id": "C", "x": [1260, 1324]},
    ],
    "tower": {"legs": [1080, 1160], "x": [1068, 1172], "planks_y": [208, 128]},
    "hero_spawn": [96, FLOOR_Y],
    "fight_spawn": [600, FLOOR_Y],
    "boss_spawn": [960, FLOOR_Y],
    "entrance_x": 232,
}


def room_json() -> dict:
    chunks = []
    for i in range(ROOM_W // CHUNK_W):
        chunks.append({"id": "r57_c%d" % i, "path": "res://rooms/boss/wasteland_r57_c%d.tscn" % i, "x0": i * CHUNK_W, "x1": (i + 1) * CHUNK_W})
    return {
        "_about": "Run 57 lane W: the new Wasteland boss's arena (docs/goal57/BOSS_DESIGN.md section 2), written by tools/r57w/arena_build.py. World px, y down.",
        "id": "r57_arena",
        "top": 0,
        "bottom": 360,
        "floor_y": FLOOR_Y,
        "start_x": ARENA["hero_spawn"][0],
        "start_y": ARENA["hero_spawn"][1],
        "exit_pad_px": 24,
        "next": "pass_end",
        "subs": [{"id": "r57", "x0": 0, "x1": ROOM_W}],
        "checkpoints": [],
        "beats": [],
        "props": [],
        "layers": [],
        "enemy_scenes": [],
        "room_w": ROOM_W,
        "items": [],
        "chunks": chunks,
        "arena": ARENA,
    }


def chunk_tscn(i: int) -> str:
    x0 = i * CHUNK_W
    ground = "PackedVector2Array(0.0, %.1f, %.1f, %.1f, %.1f, %.1f, 0.0, %.1f)" % (FLOOR_Y, CHUNK_W, FLOOR_Y, CHUNK_W, BOTTOM, BOTTOM)
    plats = []
    t = ARENA["tower"]
    for py in t["planks_y"]:
        a, b = t["x"]
        if a >= x0 and b <= x0 + CHUNK_W:
            plats.append("Rect2(%.1f, %.1f, %.1f, 8.0)" % (a - x0, py, b - a))
    return "\n".join([
        '[gd_scene load_steps=2 format=3]',
        '',
        '[ext_resource type="Script" path="res://game/world/wasteland/wasteland_chunk.gd" id="1_chunk"]',
        '',
        '[node name="R57C%d" type="Node2D"]' % i,
        'script = ExtResource("1_chunk")',
        'width = %.1f' % CHUNK_W,
        'floor_y = %.1f' % FLOOR_Y,
        'bottom = %.1f' % BOTTOM,
        'ground = Array[PackedVector2Array]([%s])' % ground,
        'platforms = Array[Rect2]([%s])' % ", ".join(plats),
        'walls = Array[Rect2]([])',
        'items = Array[Dictionary]([])',
        'greybox = true',
        '',
    ])


def scene_tscn() -> str:
    return "\n".join([
        '[gd_scene load_steps=4 format=3]',
        '',
        '[ext_resource type="Script" path="res://game/world/wasteland/r57_arena.gd" id="1_room"]',
        '[ext_resource type="PackedScene" path="res://game/actors/hero.tscn" id="2_hero"]',
        '[ext_resource type="Script" path="res://game/world/pixel_camera.gd" id="3_cam"]',
        '',
        '[node name="World" type="Node2D"]',
        'script = ExtResource("1_room")',
        'data_path = "res://rooms/boss/wasteland_r57.json"',
        '',
        '[node name="Chunks" type="Node2D" parent="."]',
        '',
        '[node name="LandSpot" type="Marker2D" parent="."]',
        'position = Vector2(%d, %d)' % (ARENA["hero_spawn"][0], FLOOR_Y),
        '',
        '[node name="Hero" parent="." instance=ExtResource("2_hero")]',
        '',
        '[node name="Effects" type="Node2D" parent="." groups=["fx_layer"]]',
        '',
        '[node name="Camera" type="Camera2D" parent="."]',
        'script = ExtResource("3_cam")',
        'target_path = NodePath("../Hero")',
        '',
    ])


def outputs() -> dict[Path, str]:
    out: dict[Path, str] = {ROOT / "rooms/boss/wasteland_r57.json": json.dumps(room_json(), indent=1) + "\n"}
    for i in range(ROOM_W // CHUNK_W):
        out[ROOT / ("rooms/boss/wasteland_r57_c%d.tscn" % i)] = chunk_tscn(i)
    out[ROOT / "rooms/boss/wasteland_r57.tscn"] = scene_tscn()
    return out


def main() -> int:
    check = "--check" in sys.argv
    bad = 0
    for p, text in outputs().items():
        if check:
            if not p.exists() or p.read_text(encoding="utf-8") != text:
                print("DIFFERS", p.relative_to(ROOT))
                bad += 1
            continue
        p.parent.mkdir(parents=True, exist_ok=True)
        with open(p, "w", encoding="utf-8", newline="\n") as f:
            f.write(text)
        print("wrote", p.relative_to(ROOT))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
