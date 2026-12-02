extends Node
## Run 16 lane D: before / after stills of the polish sweep at 1x. Windowed, with a tag after `--`:
##   python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r16d/polish_stills.tscn -- --tag=before
## Writes proofs/r16/d/polish/<tag>_<name>.png:
##   rope_1, rope_2      the lab: the grapple's rope in flight and taut (the "long dotted line")
##   platform            the rain room: the one-way planks (the "table legs")
##   clouds              the Cloister: the cloud bands in the sky

const OUT: String = "res://proofs/r16/d/polish/"

var _tag: String = "after"


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--tag="):
			_tag = a.trim_prefix("--tag=")
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	HeroHud.card_seen = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	await _lab()
	await _rain_room()
	await _cloister()
	get_tree().quit(0)


func _ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _swap(path: String) -> Node:
	for c: Node in get_children():
		remove_child(c)
		c.queue_free()
	await _ticks(2)
	Beats.reset_for_test()
	var room: Node = (load(path) as PackedScene).instantiate()
	room.name = "World"
	add_child(room)
	return room


func _lab() -> void:
	var room: Node = await _swap("res://rooms/test/movement_lab.tscn")
	await _ticks(60)
	var hero: Hero = room.get_node(^"Hero") as Hero
	hero.relics.set_on(&"line", true)
	Input.action_press(&"move_right")
	await _ticks(40)
	Input.action_release(&"move_right")
	Input.action_press(&"jump")
	await _ticks(6)
	Input.action_release(&"jump")
	Input.action_press(&"grapple")
	await _ticks(2)
	Input.action_release(&"grapple")
	await _ticks(3)
	await _shot("rope_1")
	await _ticks(5)
	await _shot("rope_2")
	print("[r16d-polish] grapple throws %d, phase %s" % [hero.grapple.throws, hero.grapple.phase])


func _rain_room() -> void:
	await _swap("res://rooms/light/rain_room.tscn")
	await _ticks(60)
	await _shot("platform")


func _cloister() -> void:
	FinaleRoom.start_checkpoint = 2
	FinaleRoom.skip_beats = true
	await _swap("res://rooms/finale/finale.tscn")
	await _ticks(200)
	await _shot("clouds")
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false


func _to_srgb(src: Image) -> Image:
	var out: Image = Image.create(src.get_width(), src.get_height(), false, Image.FORMAT_RGBA8)
	for y: int in src.get_height():
		for x: int in src.get_width():
			var c: Color = src.get_pixel(x, y).linear_to_srgb()
			c.a = 1.0
			out.set_pixel(x, y, c)
	return out


func _shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img.get_format() != Image.FORMAT_RGBA8 and img.get_format() != Image.FORMAT_RGB8:
		img = _to_srgb(img)
	img.save_png(ProjectSettings.globalize_path(OUT + _tag + "_" + file + ".png"))
	print("[r16d-polish] %s_%s" % [_tag, file])
