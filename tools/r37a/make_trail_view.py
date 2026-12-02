"""Run 37 lane A: in-engine view of the Trail's bands without W's scene: one WastelandRoom scene per camera state, flat floor, the real hero + camera (docs/goal37/ITER_A.md).
  python tools/r37a/make_trail_view.py            -> tools/r37a/views/trail_<state>.{json,tscn}
  python tools/r37a/trail_stills.py <out_dir>     -> runs Godot (godot_slot) and writes <state>.png (640x360, 1x) per state
The viewer's hero stands at x 400 on a flat floor (camera top 0). To show the TRUE state (hero at world x_h, camera top t) the layers are offset:
  x_layer = f * (400 - x_h);  y_layer = -360 f - f * t        (screen y of band row r = y + r - f * t, docs/goal37/SNOW_LOOK_RULES.md).
"""
from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
V = ROOT / "tools" / "r37a" / "views"
S1_W = 5120
SCROLL = {"sky": 0.0117, "far": 0.125, "mid": 0.30, "near": 0.55}
STATES = [("s1_start", 330), ("s1_mid", 2400), ("s1_end", 5000), ("s2_start", 5400), ("s2_mid", 8200), ("s2_end", 11200)]


def t_true(x: float) -> float:
    fy = 320 - 360 * min(1.0, x / (S1_W - 1))
    return max(-360.0, min(0.0, fy - 320.0))


def main() -> None:
    V.mkdir(parents=True, exist_ok=True)
    for name, xh in STATES:
        t = t_true(float(xh))
        layers = []
        sky_id = "sky_warm" if xh < 1800 else "sky_cool"
        for lid, key in [(sky_id, "sky"), ("far", "far"), ("mid", "mid"), ("near", "near")]:
            f = SCROLL[key]
            layers.append({"id": lid, "path": "res://art/arenas/snow/trail/%s.png" % lid, "scroll": f, "x": round(f * (400 - xh)), "y": round(-360 * f - f * t)})
        data = {"floor_y": 320, "top": 0, "bottom": 360, "exit_pad_px": 24, "start_x": 400, "rooms": [["view", 0, 1280]], "enemy_scenes": [], "layers": layers,
                "chunks": [{"id": "j0", "path": "res://rooms/wasteland/chunks/j0.tscn", "x0": 0, "x1": 640}, {"id": "c0", "path": "res://rooms/wasteland/chunks/c0.tscn", "x0": 640, "x1": 1280}], "props": []}
        (V / ("trail_%s.json" % name)).write_text(json.dumps(data, indent=1), encoding="utf-8")
        tscn = (ROOT / "rooms" / "wasteland" / "join_snow.tscn").read_text(encoding="utf-8").replace("res://rooms/wasteland/join_snow.json", "res://tools/r37a/views/trail_%s.json" % name)
        tscn = tscn.replace("load_steps=5", "load_steps=6").replace("\n[node name=\"World\"", "[ext_resource type=\"Script\" path=\"res://tools/r37a/view_boot.gd\" id=\"9_boot\"]\n\n[node name=\"World\"")
        tscn += "\n[node name=\"Boot\" type=\"Node\" parent=\".\"]\nscript = ExtResource(\"9_boot\")\n"
        (V / ("trail_%s.tscn" % name)).write_text(tscn, encoding="utf-8")
    print("views written", [n for n, _ in STATES])


if __name__ == "__main__":
    main()
