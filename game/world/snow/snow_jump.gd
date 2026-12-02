class_name SnowJump
extends RefCounted
## Run 37 W: JUMP TO for the Snow (data/test/jumps.json rows of kind "snow": {scene: trail|falls|ridge|mountain|join, x, y, kit}). JumpTo.go calls
## SnowJump.go (one line there); the rest is here: a fresh BEGIN with the beat's kit, the piece's scene, him put at (x, y). A jump never invents
## a second way into a room: SnowRoom.entry is the same seam the Snow's own joins use.

const SCENES: Dictionary[String, String] = {
	"trail": "res://rooms/snow/trail.tscn",
	"falls": "res://rooms/snow/falls.tscn",
	"ridge": "res://rooms/snow/ridge.tscn",
	"mountain": "res://rooms/snow/mountain.tscn",
	"join": "res://rooms/snow/join.tscn",
	"boss": "res://rooms/snow/boss/rimefang_arena.tscn",  # Run 46 (lead's row, R's head): JUMP TO snow_boss, Run 45's shaft (before/after stills)
	"boss46": "res://rooms/snow/boss46/arena46.tscn",  # Run 46 R (one line): JUMP TO snow_boss46, the new frozen shaft
	# R49 begin
	"boss49": "res://rooms/snow/boss49/arena49.tscn",  # Run 49 A: JUMP TO snow_boss49, the big den
	# R49 end
}


static func scene_for(b: Dictionary) -> String:
	return String(SCENES.get(String(b.get("scene", "trail")), SCENES["trail"]))


static func go(tree: SceneTree, b: Dictionary) -> void:
	JumpTo._begin(tree, b, true)
	Chain.where = &"forest"
	if (b.get("kit", []) as Array).has("grapple"):
		Chain.grant(&"grapple")  # Run 41 lead (B's finding): JUMP TO owns the key, the S2 shrine records the chain's step; a beat past it must too, or every hook fails
	SnowRoom.entry = Vector2(float(b.get("x_r38" if SnowRoom.whole_on() and b.has("x_r38") else "x", 200.0)), float(b.get("y_r38" if SnowRoom.whole_on() and b.has("y_r38") else "y", 320.0)))  # Run 40 A: the shaped layout's own spot where it moved (S1 is longer)
	SnowRoom.killed.clear()
	JumpTo._change(tree, scene_for(b))
