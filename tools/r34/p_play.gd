extends Node
## Run 34 lane P: the "play it like GG" stage. Loads a room (--room=res://...), acts a named script with the same Input.action_press path as the
## keyboard, and writes full-frame PNG stills to --out=<dir> at the ticks the script marks (--script=dash|face|...). Windowed through godot_slot
## (its own user://): python tools/godot_slot.py --timeout 120 -- --path . --windowed --resolution 1280x720 res://tools/r34/p_play.tscn -- --script=dash --out=proofs/r34/p/x
## Stills are 640x360 (the viewport at native size); a 3x HUD crop is written beside each one.

var out_dir: String = "proofs/r34/p/still"
var room_path: String = "res://rooms/combat/combat_lab.tscn"
var script_name: String = "dash"
var room: Node = null
var hero: Hero = null
var shot_n: int = 0
var notes: Array[String] = []


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--room="):
			room_path = a.trim_prefix("--room=")
		elif a.begins_with("--script="):
			script_name = a.trim_prefix("--script=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + out_dir) if not out_dir.is_absolute_path() else out_dir)
	Kit.force_active = 0
	Loadout.persist = false
	room = (load(room_path) as PackedScene).instantiate()
	add_child(room)
	hero = room.get_node_or_null(^"Hero") as Hero
	_run.call_deferred()


func wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func press(action: StringName, ticks: int = 1) -> void:
	Input.action_press(action)
	await wait(ticks)
	Input.action_release(action)


func shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var base: String = "%s/%02d_%s" % [out_dir, shot_n, label]
	shot_n += 1
	img.save_png(ProjectSettings.globalize_path("res://" + base + ".png") if not base.is_absolute_path() else base + ".png")
	notes.append("%s tick=%d state=%s charges=%d air_dashes=%d x=%.0f" % [label, hero.tick, String(hero.state), hero.dash_charges, hero.air_dashes_left, hero.global_position.x])


func _run() -> void:
	await wait(40)
	match script_name:
		"dash":
			await _dash()
		_:
			notes.append("unknown script " + script_name)
	var f: FileAccess = FileAccess.open(ProjectSettings.globalize_path("res://" + out_dir + "/notes.txt"), FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(notes) + "\n")
		f.close()
	print("P_PLAY_DONE ", "\n".join(notes))
	get_tree().quit()


## Two quick dashes, a refused third, the charge coming back, one dash in the air.
func _dash() -> void:
	await shot("ready_two_notches")
	Input.action_press(&"move_right")
	await press(&"dash")
	await wait(3)
	await shot("first_dash")
	await wait(23)
	await press(&"dash")
	await wait(3)
	await shot("second_dash")
	await wait(23)
	await press(&"dash")
	await shot("third_refused")
	await wait(30)
	await shot("recharging")
	await wait(40)
	await shot("one_back")
	Input.action_release(&"move_right")
	await press(&"jump")
	await wait(10)
	await press(&"dash")
	await wait(3)
	await shot("air_dash")
	await wait(20)
	await press(&"dash")
	await shot("air_second_refused")
