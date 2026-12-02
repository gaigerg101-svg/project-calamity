extends Node
## Run 57 S: the Ichor Forest's first screen as the game draws it with nobody on it (the trail's foot: context image and before / after).
##   python tools/godot_slot.py --timeout 120 -- --path . res://tools/r57s/forest_shot.tscn -- --out=<dir> [--nofall=1]
## Loads rooms/forest/forest.tscn, hides the hero far off the world, holds the camera at the room's left end, waits 60 ticks (chunks, lights,
## grade), saves <out>/forest_s0_<on|off>.png at 1x, then quits.

var _room: Node = null
var _f: int = 0
var _out: String = "user://forest_shot"
var _tag: String = "off"


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a == "--nofall=1":
			_tag = "on"
	F2Tunables.persist = false
	F2Tunables.set_value(R57Scope.ROW_NO_FALL, _tag == "on")
	HeroHud.enabled = false  # no bars, no keys card: the picture is the place
	HeroHud.card_seen = true
	_room = (load("res://rooms/forest/forest.tscn") as PackedScene).instantiate()
	add_child(_room)


func _physics_process(_d: float) -> void:
	_f += 1
	var hero: Node2D = _room.get(&"hero") as Node2D
	if hero != null and _f > 2:
		hero.visible = false
		hero.modulate = Color(1.0, 1.0, 1.0, 0.0)  # pixel-ok: a capture tool hides the hero (his drawing re-shows itself); never in the game
		hero.global_position = Vector2(320.0, 320.0)
		if hero is CharacterBody2D:
			(hero as CharacterBody2D).velocity = Vector2.ZERO
	if _f == 60:
		DirAccess.make_dir_recursive_absolute(_out)
		var img: Image = get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		img.linear_to_srgb()
		img.convert(Image.FORMAT_RGB8)
		var p: String = _out.path_join("forest_s0_%s.png" % _tag)
		img.save_png(p)
		print("FOREST_SHOT ", p)
		get_tree().quit(0)
