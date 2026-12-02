extends "res://tools/r29/w_space_frames.gd"
## Run 30 lead: Run 28/29 W's story-space frames + every static collider (world space) in colliders.json, for
## `python tools/r30/checks30.py overlay|floating <dir>`. Same args as tools/r28/w_space_frames.gd (--out, --spaces, --stills, --props).

var _acc: Dictionary = {}


func _shot(id: String, stop: String, floor_y: int, room_w: int, hero: Node2D) -> void:
	ColliderDump.collect(get_tree().root, _acc)
	await super(id, stop, floor_y, room_w, hero)
	ColliderDump.write(out, _acc)
