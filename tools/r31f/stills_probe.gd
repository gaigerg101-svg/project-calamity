extends Node
## Run 31 F: stills from a Forest-family room (forest.tscn or a join) with him put at given spots. No combat, god mode, Kit active.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r31f/stills_probe.tscn -- --out=<abs dir> --scene=res://rooms/forest/forest.tscn --at=4700:320,4760:320 [--data=res://rooms/forest/join_hall.json] [--walk=right:60]
## Each spot: put, settle 40 ticks (camera), snap <out>/at_<x>_<y>.png. --walk=<dir>:<ticks> walks after the put and snaps again (_w suffix).
## Also writes <out>/colliders.json (every StaticBody2D rect in world px) for the checks.

var out: String = ""
var scene: String = "res://rooms/forest/forest.tscn"
var data: String = ""
var spots: Array[Vector2] = []
var walk_dir: String = ""
var walk_f: int = 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--scene="):
			scene = a.substr(8)
		elif a.begins_with("--data="):
			data = a.substr(7)
		elif a.begins_with("--at="):
			for s: String in a.substr(5).split(","):
				var p: PackedStringArray = s.split(":")
				spots.append(Vector2(float(p[0]), float(p[1])))
		elif a.begins_with("--walk="):
			var w: PackedStringArray = a.substr(7).split(":")
			walk_dir = w[0]
			walk_f = int(w[1])
	DirAccess.make_dir_recursive_absolute(out)
	F2Tunables.persist = false
	await get_tree().process_frame
	CheatsPage.register_f2()
	F2Tunables.set_value(CheatsPage.GOD, true)
	ForestRoom.register_f2()
	HeroHud.card_seen = true
	Kit.force_active = 1
	Kit.reset_story()
	Kit.unlock(&"weapon")
	var r: Node = (load(scene) as PackedScene).instantiate()
	if data != "" and r.get(&"data_path") != null:
		r.set(&"data_path", data)
	r.name = "World"
	get_tree().root.add_child(r)
	get_tree().current_scene = r
	await _w(200)  # the Forest's landing beat is over
	var hero: Hero = r.get(&"hero") as Hero
	var cam: Node = r.get(&"cam") as Node
	var lv: Node = r.get(&"level") as Node
	if lv != null and lv.get(&"_maw") != null:  # the wake beat done: its camera pan never takes a still
		lv.set(&"wake_f", 0)
		lv.call(&"_end_wake")
	for p: Vector2 in spots:
		for i: int in 90:  # pinned while the screens there stream in
			hero.global_position = p
			hero.velocity = Vector2.ZERO
			if cam != null and cam.has_method(&"snap_now"):
				cam.call(&"snap_now")
			await _w(1)
		await _w(20)
		await _snap("at_%d_%d" % [int(p.x), int(p.y)])
		if walk_dir != "":
			var act: StringName = &"move_right" if walk_dir == "right" else &"move_left"
			Input.action_press(act)
			await _w(walk_f)
			Input.action_release(act)
			await _w(4)
			await _snap("at_%d_%d_w" % [int(p.x), int(p.y)])
			print("F STILLS walked from ", p, " to ", hero.global_position)
	_colliders(r)
	print("F STILLS DONE ", out)
	get_tree().quit()


func _w(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _snap(name: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = (get_viewport().get_texture().get_image()).duplicate() as Image
	ColliderDump.to_srgb8(img)  # the 2D buffer is linear (hdr_2d): the sRGB curve in float, as the strips
	img.save_png(out.path_join(name + ".png"))


func _colliders(r: Node) -> void:
	var rows: Array = []
	for n: Node in r.find_children("*", "CollisionShape2D", true, false):
		var cs: CollisionShape2D = n as CollisionShape2D
		if not (cs.get_parent() is StaticBody2D) or not (cs.shape is RectangleShape2D):
			continue
		var sz: Vector2 = (cs.shape as RectangleShape2D).size
		var c: Vector2 = cs.global_position
		rows.append({"path": String(r.get_path_to(cs)), "rect": [c.x - sz.x * 0.5, c.y - sz.y * 0.5, sz.x, sz.y],
			"oneway": cs.one_way_collision})
	var f: FileAccess = FileAccess.open(out.path_join("colliders.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(rows, " "))
	f.close()
