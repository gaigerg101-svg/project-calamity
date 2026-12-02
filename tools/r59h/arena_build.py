"""Run 59 lane H: writes the last fight's arena at Cairnspire (docs/goal59/BOSS_DESIGN.md section 2). Pattern: tools/r57w/arena_build.py.

python tools/r59h/arena_build.py            # writes the files below (idempotent)
python tools/r59h/arena_build.py --check    # exits 1 when a written file differs from what it would write

Writes:
  rooms/boss/cairnspire_r59.json          the room data (a WastelandRoom base: chunks, floor, the arena numbers the boss reads)
  rooms/boss/cairnspire_r59_c0..c3.tscn   four WastelandChunk scenes (greybox plates; the ground, the three one-way galleries)
  rooms/boss/cairnspire_r59.tscn          the arena scene (root script game/bosses/r59/r59_arena.gd)
World px, y down; floor y 296; the view y 0..360 (fixed in y); the hall x 272..2112 (1840 px = 2.9 screens) between the two seals.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FLOOR_Y = 296
BOTTOM = 420
CHUNK_W = 640
ROOM_W = 2560
GALLERY_Y = 208  # 88 px over the floor: a double jump reaches it (the R57 tower's low plank)
ARENA = {
    "floor_y": FLOOR_Y,
    "view": [0, 360],
    "mouth": [0, 240],
    "west_seal": [240, 272],
    "hall": [272, 2112],
    "east_seal": [2112, 2144],
    "corridor": [2144, ROOM_W],
    "lid_y": [0, 16],  # at the view's top (the critic: a lid above the view let a grapple hang him off screen)
    "galleries": [
        {"id": "A", "x": [440, 620], "y": GALLERY_Y},
        {"id": "B", "x": [1100, 1260], "y": GALLERY_Y},
        {"id": "C", "x": [1720, 1900], "y": GALLERY_Y},
    ],
    "side_door": {"x": [2280, 2328], "h": 72},
    "hero_spawn": [96, FLOOR_Y],
    "fight_spawn": [700, FLOOR_Y],
    "boss_spawn": [1500, FLOOR_Y],
    "entrance_x": 300,
    "walk_x": [372, 2012],
}


def room_json() -> dict:
    chunks = []
    for i in range(ROOM_W // CHUNK_W):
        chunks.append({"id": "r59_c%d" % i, "path": "res://rooms/boss/cairnspire_r59_c%d.tscn" % i, "x0": i * CHUNK_W, "x1": (i + 1) * CHUNK_W})
    return {
        "_about": "Run 59 lane H: the last fight's arena at Cairnspire (docs/goal59/BOSS_DESIGN.md section 2), written by tools/r59h/arena_build.py. World px, y down.",
        "id": "r59_arena",
        "top": 0,
        "bottom": 360,
        "floor_y": FLOOR_Y,
        "start_x": ARENA["hero_spawn"][0],
        "start_y": ARENA["hero_spawn"][1],
        "exit_pad_px": 24,
        "next": "r59_end",
        "subs": [{"id": "r59", "x0": 0, "x1": ROOM_W}],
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
    for g in ARENA["galleries"]:
        a, b = g["x"]
        if a >= x0 and b <= x0 + CHUNK_W:
            plats.append("Rect2(%.1f, %.1f, %.1f, 8.0)" % (a - x0, g["y"], b - a))
        elif a < x0 + CHUNK_W and b > x0:
            raise SystemExit("gallery %s crosses a chunk edge" % g["id"])
    return "\n".join([
        '[gd_scene load_steps=2 format=3]',
        '',
        '[ext_resource type="Script" path="res://game/world/wasteland/wasteland_chunk.gd" id="1_chunk"]',
        '',
        '[node name="R59C%d" type="Node2D"]' % i,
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
        '[ext_resource type="Script" path="res://game/bosses/r59/r59_arena.gd" id="1_room"]',
        '[ext_resource type="PackedScene" path="res://game/actors/hero.tscn" id="2_hero"]',
        '[ext_resource type="Script" path="res://game/world/pixel_camera.gd" id="3_cam"]',
        '',
        '[node name="World" type="Node2D"]',
        'script = ExtResource("1_room")',
        'data_path = "res://rooms/boss/cairnspire_r59.json"',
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
    out: dict[Path, str] = {ROOT / "rooms/boss/cairnspire_r59.json": json.dumps(room_json(), indent=1) + "\n"}
    for i in range(ROOM_W // CHUNK_W):
        out[ROOT / ("rooms/boss/cairnspire_r59_c%d.tscn" % i)] = chunk_tscn(i)
    out[ROOT / "rooms/boss/cairnspire_r59.tscn"] = scene_tscn()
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
