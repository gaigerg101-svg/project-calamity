#!/usr/bin/env python3
"""Run 10 lane E: adds lane E's nodes to the five room scenes (idempotent: a node already there is replaced with today's settings).
  /World/Lighting     LightRig (game/world/lighting/light_rig.gd), per-room exports below
  /World/WeatherBack  AmbientMotes (game/world/weather/ambient_motes.gd), behind the play band
  /World/PostGrade    PostGrade (game/world/post/post_grade.gd), CanvasLayer 38
  python tools/r10e_room_nodes.py
"""
from __future__ import annotations

import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCRIPTS = {
    "Lighting": ("res://game/world/lighting/light_rig.gd", "Node2D", "e1_rig"),
    "WeatherBack": ("res://game/world/weather/ambient_motes.gd", "Node2D", "e2_motes"),
    "PostGrade": ("res://game/world/post/post_grade.gd", "CanvasLayer", "e3_grade"),
}
ROOMS: dict[str, dict[str, dict[str, str]]] = {
    "rooms/test/movement_lab.tscn": {"Lighting": {}, "WeatherBack": {"kind": '&"dust"'}, "PostGrade": {}},
    "rooms/combat/combat_lab.tscn": {"Lighting": {}, "WeatherBack": {"kind": '&"dust"'}, "PostGrade": {}},
    "rooms/light/rain_room.tscn": {"Lighting": {"hero_fill": "0.75", "lift": "0.45", "hero_rim": "Color(0.7098, 0.7059, 0.8157, 1)"}, "PostGrade": {}},
    "rooms/light/bright_room.tscn": {"Lighting": {"hero_fill": "0.6", "lift": "0.35"}, "WeatherBack": {"kind": '&"dust"'}, "PostGrade": {}},
    "rooms/light/pitch_room.tscn": {"Lighting": {"hero_fill": "0.3", "lift": "0.3", "glow_scale": "0.8"}, "WeatherBack": {"kind": '&"arcane"'}, "PostGrade": {"shadow_amt": "0.0"}},
}


def main() -> int:
    for rel, nodes in ROOMS.items():
        p = ROOT / rel
        s = p.read_text(encoding="utf-8")
        for name, (path, typ, rid) in SCRIPTS.items():
            # drop any earlier copy
            s = re.sub(rf'\[ext_resource type="Script" path="{re.escape(path)}" id="{rid}"\]\n', "", s)
            s = re.sub(rf'\n\[node name="{name}" type="[A-Za-z0-9]+" parent="\."\]\n(?:[^\[\n][^\n]*\n)*', "\n", s)
            if name not in nodes:
                continue
            ext = f'[ext_resource type="Script" path="{path}" id="{rid}"]\n'
            last = [m.end() for m in re.finditer(r"\[ext_resource[^\n]*\]\n", s)][-1]
            s = s[:last] + ext + s[last:]
            body = f'[node name="{name}" type="{typ}" parent="."]\n'
            if typ == "CanvasLayer":
                body += "layer = 38\n"
            body += f'script = ExtResource("{rid}")\n'
            for k, v in nodes[name].items():
                body += f"{k} = {v}\n"
            s = s.rstrip("\n") + "\n\n" + body
        n_ext = len(re.findall(r"\[ext_resource", s))
        s = re.sub(r"load_steps=\d+", f"load_steps={n_ext + 1}", s, count=1)
        s = re.sub(r"\n{3,}", "\n\n", s)
        p.write_bytes(s.replace("\r\n", "\n").encode("utf-8"))
        print("updated", rel)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
