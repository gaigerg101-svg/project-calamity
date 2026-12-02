extends Node
## Run 10 lane E: one still per room for the before / after pairs and the contrast numbers. Windowed (lights need a real renderer):
##   python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r10e_room_stills.tscn -- --tag=before
## For every room it pauses the tree, saves the frame (<room>_<tag>.png), then hides one subject at a time (the hero, the nearest straw
## dummy, the nearest lantern) and saves the frame again (<room>_<tag>_no_<subject>.png): the difference is the subject's exact
## pixels and the second frame is what is behind him. tools/r10e_contrast.py measures and builds the sheets.
## --fx=1 also fires the bow laser in the combat lab and saves combat_lab_<tag>_laser.png. --perf=1 logs frame times (see _perf).

const OUT: String = "res://proofs/r10/e/raw/"
const ROOMS: Dictionary[String, String] = {
	"movement_lab": "res://rooms/test/movement_lab.tscn",
	"combat_lab": "res://rooms/combat/combat_lab.tscn",
	"rain_room": "res://rooms/light/rain_room.tscn",
	"bright_room": "res://rooms/light/bright_room.tscn",
	"pitch_room": "res://rooms/light/pitch_room.tscn",
}

var tag: String = "now"
var fx: bool = false
var only: String = ""
var motes: bool = false
var perf: bool = false
var iris: bool = false
var flight: bool = false
var log_lines: PackedStringArray = PackedStringArray()


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--tag="):
			tag = a.substr(6)
		elif a.begins_with("--fx="):
			fx = a.substr(5) == "1"
		elif a.begins_with("--only="):
			only = a.substr(7)
		elif a.begins_with("--motes="):
			motes = a.substr(8) == "1"
		elif a.begins_with("--flight="):
			flight = a.substr(9) == "1"
		elif a.begins_with("--iris="):
			iris = a.substr(7) == "1"
		elif a.begins_with("--perf="):
			perf = a.substr(7) == "1"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	await get_tree().process_frame
	if flight:
		await _flight()
	elif iris:
		await _iris()
	elif motes:
		await _motes()
	elif perf:
		for room_id: String in ["combat_lab", "rain_room", "pitch_room"]:
			for on: bool in [false, true]:
				await _perf(room_id, on)
	else:
		for room_id: String in ROOMS.keys():
			if only != "" and room_id != only:
				continue
			await _shoot(room_id, ROOMS[room_id])
	var f: FileAccess = FileAccess.open(OUT + "stills_%s.txt" % tag, FileAccess.WRITE)
	f.store_string("\n".join(log_lines) + "\n")
	f.close()
	get_tree().quit(0)


func _shoot(room_id: String, path: String) -> void:
	var room: Node = (load(path) as PackedScene).instantiate()
	room.name = "World"
	get_tree().root.add_child(room)
	await _physics(40)
	var hero: Hero = room.get_node_or_null(^"Hero") as Hero
	if hero != null:
		var hud: Node = hero.get_node_or_null(^"HeroHud")
		if hud != null and hud.has_method(&"dismiss_card"):
			hud.call(&"dismiss_card")
	await _physics(30)
	get_tree().paused = true
	await _frames(3)
	await _save("%s_%s.png" % [room_id, tag])
	var subjects: Dictionary[String, CanvasItem] = {"hero": hero}
	var d: CanvasItem = _nearest(room, hero, func(n: Node) -> bool: return n is StrawDummy)
	if d != null:
		subjects["dummy"] = d
	var l: CanvasItem = _nearest(room, hero, func(n: Node) -> bool: return n is Lantern or n is PogoLantern)
	if l != null:
		subjects["lantern"] = l
	for s: String in subjects.keys():
		var ci: CanvasItem = subjects[s]
		if ci == null:
			continue
		var at: Vector2 = (ci as Node2D).get_global_transform_with_canvas().origin if ci is Node2D else Vector2.ZERO
		log_lines.append("%s %s %s %d %d" % [room_id, tag, s, roundi(at.x), roundi(at.y)])
		ci.visible = false
		await _frames(3)
		await _save("%s_%s_no_%s.png" % [room_id, tag, s])
		ci.visible = true
		await _frames(2)
	get_tree().paused = false
	if fx and room_id == "combat_lab" and hero != null:
		await _laser(room, hero, room_id)
	room.queue_free()
	await _frames(4)


## The bow laser at full charge towards the first dummy, saved 5 ticks after the release.
func _laser(room: Node, hero: Hero, room_id: String) -> void:
	HeroCombat.showcase_only = false
	hero.combat.set_slot(&"a", &"sagitta")
	Loadout._rmb["sagitta"] = ""
	var dummy: Node2D = _nearest(room, hero, func(n: Node) -> bool: return n is StrawDummy) as Node2D
	hero.combat.gain_mana(100.0)
	hero.input.mouse_override = (dummy.global_position + Vector2(0.0, -28.0)) if dummy != null else hero.global_position + Vector2(200.0, -28.0)
	Input.action_press(&"attack_b")
	await _physics(34)
	Input.action_release(&"attack_b")
	await _physics(5)
	await _save("%s_%s_laser.png" % [room_id, tag])
	await _physics(30)
	hero.input.mouse_override = hero.global_position + Vector2(200.0, -20.0)
	Input.action_press(&"attack_a")
	await _physics(2)
	Input.action_release(&"attack_a")
	await _physics(8)
	await _save("%s_%s_arrow.png" % [room_id, tag])
	await _physics(20)


## A bow arrow and a magic bolt in flight with their light (combat lab): flight_<weapon>_<tick>.png.
func _flight() -> void:
	var room: Node = (load(ROOMS["combat_lab"]) as PackedScene).instantiate()
	room.name = "World"
	get_tree().root.add_child(room)
	await _physics(40)
	var hero: Hero = room.get_node(^"Hero") as Hero
	var hud: Node = hero.get_node_or_null(^"HeroHud")
	if hud != null and hud.has_method(&"dismiss_card"):
		hud.call(&"dismiss_card")
	HeroCombat.showcase_only = false
	for w: StringName in [&"sagitta", &"arcanum"]:
		hero.combat.set_slot(&"a", w)
		hero.combat.gain_mana(100.0)
		await _physics(20)
		hero.input.mouse_override = hero.global_position + Vector2(300.0, -26.0)
		Input.action_press(&"attack_a")
		await _physics(2)
		Input.action_release(&"attack_a")
		for t: int in [6, 10, 14]:
			await _physics(4)
			await _save("flight_%s_%02d.png" % [w, t])
		await _physics(40)
	room.queue_free()
	await _frames(4)


## The room iris (row 32): the movement lab -> the rain room through the iris, frames saved as iris_NN.png (NN = the frame).
func _iris() -> void:
	var room: Node = (load(ROOMS["movement_lab"]) as PackedScene).instantiate()
	room.name = "World"
	get_tree().root.add_child(room)
	await _physics(40)
	var hero: Hero = room.get_node(^"Hero") as Hero
	var hud: Node = hero.get_node_or_null(^"HeroHud")
	if hud != null and hud.has_method(&"dismiss_card"):
		hud.call(&"dismiss_card")
	await _physics(10)
	var tree: SceneTree = get_tree()
	var swap: Callable = func() -> void:
		var old: Node = tree.root.get_node_or_null(^"World")
		if old != null:
			old.name = "Old"
			old.queue_free()
		var nr: Node = (load(ROOMS["rain_room"]) as PackedScene).instantiate()
		nr.name = "World"
		tree.root.add_child.call_deferred(nr)
		(func() -> void: tree.current_scene = nr).call_deferred()
	RoomIris.run(tree, swap)
	var shots: Array[int] = [6, 16, 24, 31, 38, 44, 52, 54, 56, 58, 62, 70]
	for n: int in 100:
		await get_tree().process_frame
		var ri: RoomIris = tree.root.get_node_or_null(^"RoomIris") as RoomIris
		if shots.has(n):
			await _save("iris_%02d.png" % n)
			log_lines.append("iris frame %d phase %s radius %.0f" % [n, ri.phase if ri != null else &"gone", ri.radius if ri != null else -1.0])
	var w: Node = tree.root.get_node_or_null(^"World")
	if w != null:
		w.queue_free()
	await _frames(4)


## The three ambient candidates in the combat lab (rule 5 sheet): motes_<kind>.png.
func _motes() -> void:
	var room: Node = (load(ROOMS["combat_lab"]) as PackedScene).instantiate()
	room.name = "World"
	get_tree().root.add_child(room)
	await _physics(40)
	var hero: Hero = room.get_node(^"Hero") as Hero
	var hud: Node = hero.get_node_or_null(^"HeroHud")
	if hud != null and hud.has_method(&"dismiss_card"):
		hud.call(&"dismiss_card")
	for k: StringName in [&"dust", &"arcane", &"embers"]:
		var old: Node = room.get_node_or_null(^"WeatherBack")
		if old != null:
			room.remove_child(old)
			old.free()
		var m: AmbientMotes = AmbientMotes.new()
		m.kind = k
		m.name = "WeatherBack"
		room.add_child(m)
		await _physics(150)
		await _save("motes_%s.png" % k)
	room.queue_free()
	await _frames(4)


## Frame cost with everything on (on = true) or lane E's four rows off: 300 frames, a bow laser every 50 ticks and bolts between.
## Logs CPU (process + physics) and GPU ms per frame, mean and worst, to perf_<room>_<on|off>.
func _perf(room_id: String, on: bool) -> void:
	for id: StringName in [&"r10e_glow_lights", &"r10e_hero_key", &"r10e_post_grade", &"r10e_ambient"]:
		F2Tunables.set_value(id, on)
	var room: Node = (load(ROOMS[room_id]) as PackedScene).instantiate()
	room.name = "World"
	get_tree().root.add_child(room)
	await _physics(40)
	var hero: Hero = room.get_node(^"Hero") as Hero
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	HeroCombat.showcase_only = false
	hero.combat.set_slot(&"a", &"sagitta")
	Loadout._rmb["sagitta"] = ""
	var cpu: PackedFloat32Array = PackedFloat32Array()
	var gpu: PackedFloat32Array = PackedFloat32Array()
	var last: int = Time.get_ticks_usec()
	var rig_us: PackedFloat32Array = PackedFloat32Array()
	for f: int in 300:
		hero.combat.gain_mana(100.0)
		hero.input.mouse_override = hero.global_position + Vector2(220.0, -24.0)
		var ph: int = f % 50
		if ph == 0:
			Input.action_press(&"attack_b")
		elif ph == 34:
			Input.action_release(&"attack_b")
		elif ph == 40 or ph == 46:
			Input.action_press(&"attack_a")
		elif ph == 41 or ph == 47:
			Input.action_release(&"attack_a")
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		cpu.append(float(now - last) / 1000.0)  # wall time of the frame (vsync: 16.7 ms when it holds 60)
		last = now
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
		var rg: LightRig = room.get_node_or_null(^"Lighting") as LightRig
		rig_us.append(float(rg.cost_us) if rg != null else 0.0)
	var lights: int = 0
	var rig: LightRig = room.get_node_or_null(^"Lighting") as LightRig
	if rig != null:
		lights = rig.used + rig.beams_used
	var late: int = 0
	for v: float in cpu.slice(5):
		if v > 20.0:
			late += 1
	log_lines.append("perf %s %s frame_mean_ms %.2f frame_max_ms %.2f late_frames %d/295 gpu_mean_ms %.3f gpu_max_ms %.3f rig_mean_us %.0f rig_max_us %.0f" % [room_id, "on" if on else "off", _mean(cpu.slice(5)), _max(cpu.slice(5)), late, _mean(gpu), _max(gpu), _mean(rig_us.slice(5)), _max(rig_us.slice(5))])
	room.queue_free()
	await _frames(4)
	for id: StringName in [&"r10e_glow_lights", &"r10e_hero_key", &"r10e_post_grade", &"r10e_ambient"]:
		F2Tunables.set_value(id, true)


func _mean(a: PackedFloat32Array) -> float:
	var t: float = 0.0
	for v: float in a:
		t += v
	return t / maxf(1.0, float(a.size()))


func _max(a: PackedFloat32Array) -> float:
	var m: float = 0.0
	for v: float in a:
		m = maxf(m, v)
	return m


func _nearest(room: Node, hero: Node2D, pred: Callable) -> CanvasItem:
	var best: CanvasItem = null
	var bd: float = INF
	var stack: Array[Node] = [room]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c: Node in n.get_children():
			stack.append(c)
		if pred.call(n) and n is Node2D:
			var dist: float = (n as Node2D).global_position.distance_to(hero.global_position) if hero != null else 0.0
			var scr: Vector2 = (n as Node2D).get_global_transform_with_canvas().origin
			if scr.x < 8.0 or scr.x > 632.0 or scr.y < 8.0 or scr.y > 352.0:
				continue
			if dist < bd:
				bd = dist
				best = n as CanvasItem
	return best


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _physics(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _save(file: String) -> void:
	await RenderingServer.frame_post_draw
	var src: Image = get_viewport().get_texture().get_image()
	src.convert(Image.FORMAT_RGBAF)
	var img: Image = Image.create(src.get_width(), src.get_height(), false, Image.FORMAT_RGBA8)
	for y: int in src.get_height():
		for x: int in src.get_width():
			var c: Color = src.get_pixel(x, y).linear_to_srgb()
			c.a = 1.0
			img.set_pixel(x, y, c)
	img.save_png(ProjectSettings.globalize_path(OUT + file))
