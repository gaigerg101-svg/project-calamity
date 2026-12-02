extends Node
## Run 63 W (W2): a 1x still of every area's way out with WORLD > R63 BEACONS ON (or as passed), in game: JUMP TO the area's last beat, stand
## him 170 px before the way on (the floor under that x found by a ray from his height), wait until the beacon stands and has read the room
## (bright when clear), grab (linear -> sRGB). Out: <out>/exit_<area>.png + exits_sheet_1x.png. Run (silent, windowed):
##   python tools/godot_slot.py --timeout 300 -- --path . --audio-driver Dummy res://tools/r63w/exit_stills.tscn -- --out=<dir> --f2.r63_beacons=on
## Prints `R63W EXIT <area> beacon=<x,y> bright=<b>` per area and `R63W EXITS <n>`.

const TARGETS: Array = [
	["home", "home"], ["forest", "forest_calm"], ["deep", "deep_end"], ["snow", "snow_ribgate"], ["wasteland", "wasteland_approach"],
	["cairnspire", "cairnspire_r59"],
]

var out_dir: String = ""
var driver: Driver = null


func _ready() -> void:
	F2Tunables.persist = false
	R63Scope.register_f2()
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--f2.") and a.contains("="):
			var kv: PackedStringArray = a.trim_prefix("--f2.").split("=")
			F2Tunables.set_value(StringName(kv[0]), kv[1] in ["on", "true", "1"])
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("res://proofs/r63/w/exits")
	DirAccess.make_dir_recursive_absolute(out_dir)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	RecordMode.launched = true
	RecordMode.state = &"clean"
	driver = Driver.new()
	driver.name = "R63WExitDriver"
	driver.out_dir = out_dir
	get_tree().root.add_child.call_deferred(driver)


class Driver extends Node:
	var out_dir: String = ""
	var k: int = -1
	var f: int = 0
	var phase: int = 0
	var shots: Array[Image] = []
	var names: Array[String] = []

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		_next()

	func _next() -> void:
		k += 1
		f = 0
		phase = 0
		if k >= TARGETS.size():
			var cols: int = 3
			var rows: int = int(ceil(float(shots.size()) / float(cols)))
			var sheet: Image = Image.create(640 * cols, 360 * rows, false, Image.FORMAT_RGBA8)
			sheet.fill(Color(0.05, 0.03, 0.08))
			for i: int in shots.size():
				sheet.blit_rect(shots[i], Rect2i(0, 0, 640, 360), Vector2i((i % cols) * 640, (i / cols) * 360))
			sheet.save_png(out_dir.path_join("exits_sheet_1x.png"))
			print("R63W EXITS %d %s" % [shots.size(), ",".join(names)])
			get_tree().quit(0)
			return
		JumpTo.go(get_tree(), String((TARGETS[k] as Array)[1]))

	func _physics_process(_d: float) -> void:
		f += 1
		var hero: Node2D = get_tree().get_first_node_in_group(&"hero") as Node2D
		var cs: Node = get_tree().current_scene
		if phase == 0:
			if f < 90 or hero == null or cs == null:
				return
			R63Beacons.watch(get_tree())
			var way: Vector2 = R63Beacons.way_on(cs)
			if way == Vector2.INF:
				print("R63W EXIT %s: no way on in %s" % [(TARGETS[k] as Array)[0], cs.scene_file_path])
				_next()
				return
			var x: float = way.x - 170.0
			var space: PhysicsDirectSpaceState2D = hero.get_world_2d().direct_space_state
			var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(Vector2(x, hero.global_position.y - 260.0), Vector2(x, hero.global_position.y + 420.0), Actor.L_WORLD)
			var hit: Dictionary = space.intersect_ray(q)
			if not hit.is_empty():
				hero.global_position = Vector2(x, float((hit["position"] as Vector2).y) - 1.0)
			else:
				hero.global_position.x = x
			phase = 1
			f = 0
			return
		if phase == 1 and f >= 150:
			RenderingServer.force_draw(false)
			var img: Image = get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			img.linear_to_srgb()
			if img.get_width() != 640 or img.get_height() != 360:
				img.resize(640, 360, Image.INTERPOLATE_NEAREST)
			var area: String = String((TARGETS[k] as Array)[0])
			img.save_png(out_dir.path_join("exit_%s.png" % area))
			shots.append(img)
			names.append(area)
			var b: Node2D = cs.get_node_or_null(^"R63Beacon") as Node2D if cs != null else null
			print("R63W EXIT %s beacon=%s bright=%s scene=%s" % [area, str(b.global_position) if b != null else "none", str(b.get(&"bright")) if b != null else "-", cs.scene_file_path if cs != null else ""])
			_next()
