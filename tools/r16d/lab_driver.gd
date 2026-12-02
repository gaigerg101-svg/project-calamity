extends Node
## Run 16 lane D: BACK TO LAB's REAL scene change, driven from outside the scene (the unit test stands in for it, because it would replace the
## test runner's own scene). This node moves itself under the root, so it lives across scene changes; for each room it loads the room as the
## current scene, lets it run (beats, hazards, a boss attacking), hurts him and spends his mana, opens the pause menu the way Esc does, picks
## BACK TO LAB with Enter, waits for the lab to be the current scene and checks what is left behind. Windowed:
##   python tools/godot_slot.py --timeout 400 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r16d/lab_driver.tscn
## Writes proofs/r16/d/lab/results.json and a still of the lab after each return. Never saves GG's files (godot_slot's own user://).

const OUT: String = "res://proofs/r16/d/lab/"
const LAB: String = "res://rooms/test/movement_lab.tscn"
## [name, scene, finale checkpoint (0 = none), ticks in the room before Esc, start the showcase chain]
const CASES: Array[Array] = [
	["lab", "res://rooms/test/movement_lab.tscn", 0, 60, false],
	["desire_arena", "res://rooms/boss/desire_arena.tscn", 0, 200, false],
	["finale_hall_intro_beat", "res://rooms/finale/finale.tscn", -1, 50, false],
	["finale_hall", "res://rooms/finale/finale.tscn", 1, 260, false],
	["finale_cloister", "res://rooms/finale/finale.tscn", 2, 260, false],
	["finale_fall", "res://rooms/finale/finale.tscn", 3, 260, false],
	["opening_fall", "res://rooms/finale/opening.tscn", 0, 170, false],
	["showcase_chain", "", 0, 150, true],
]

var _results: Array = []
var _moved: bool = false
var _root_before: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	HeroHud.card_seen = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_move.call_deferred()


func _move() -> void:
	if get_tree().current_scene == self:
		get_tree().current_scene = null  # this node stays under the root; a scene change never frees it
	_moved = true
	_run.call_deferred()


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _root_names() -> Array[String]:
	var out: Array[String] = []
	for c: Node in get_tree().root.get_children():
		if c != self and c != get_tree().current_scene:
			out.append(String(c.name))
	out.sort()
	return out


func _wait_scene(path: String, max_frames: int) -> bool:
	for i: int in max_frames:
		await get_tree().process_frame
		var cs: Node = get_tree().current_scene
		if cs != null and cs.scene_file_path == path and cs.is_node_ready():
			return true
	return false


func _run() -> void:
	for c: Array in CASES:
		await _case(String(c[0]), String(c[1]), int(c[2]), int(c[3]), bool(c[4]))
	var f: FileAccess = FileAccess.open(ProjectSettings.globalize_path(OUT + "results.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(_results, " "))
	f.close()
	var bad: int = 0
	for r: Variant in _results:
		if not bool((r as Dictionary)["ok"]):
			bad += 1
	print("[r16d-lab] %d cases, %d failed" % [_results.size(), bad])
	get_tree().quit(0 if bad == 0 else 1)


func _case(cname: String, path: String, checkpoint: int, room_ticks: int, chain: bool) -> void:
	var tree: SceneTree = get_tree()
	var r: Dictionary = {"case": cname, "ok": false, "problems": []}
	var problems: Array = r["problems"]
	GameState.door_arrival = &""
	if chain:
		Showcase.start(tree)
		path = "res://rooms/finale/opening.tscn"
	elif checkpoint > 0:
		FinaleRoom.jump_to(tree, checkpoint)
	else:
		if checkpoint < 0:  # the finale from its very start, beats on: Esc in the middle of the entry beat
			FinaleRoom.start_checkpoint = 1
			FinaleRoom.skip_beats = false
		tree.change_scene_to_file.call_deferred(path)
	if not await _wait_scene(path, 600):
		problems.append("the room never loaded")
		_results.append(r)
		return
	if _root_before.is_empty():
		_root_before = _root_names()
	await _ticks(room_ticks)
	var hero: Hero = tree.get_first_node_in_group(&"hero") as Hero
	if hero != null:  # hurt and drained: the lab must give both back
		hero.hp = maxi(1, hero.hp - 2)
		hero.combat.mana = 3.0
	r["beat_at_esc"] = String(Beats.current())
	r["hp_at_esc"] = hero.hp if hero != null else -1
	var pms: Array[Node] = tree.current_scene.find_children("*", "PauseMenu", true, false)
	if pms.is_empty():
		problems.append("no pause menu in the room")
		_results.append(r)
		return
	var pm: PauseMenu = pms[0] as PauseMenu
	var owner_menu: PlaytestMenu = pm.get_parent() as PlaytestMenu
	owner_menu.set_pause_open(true)
	await _frames(6)
	r["paused_in_menu"] = tree.paused
	pm.row_index = pm.item_ids().find(&"lab")
	if cname == "finale_fall":
		await _shot("menu_in_%s" % cname)
	pm.activate()  # Enter on BACK TO LAB: the real BackToLab.go
	if not await _wait_scene(LAB, 600):
		problems.append("the lab never became the current scene")
		_results.append(r)
		return
	await _ticks(40)
	hero = tree.get_first_node_in_group(&"hero") as Hero
	r["scene"] = tree.current_scene.scene_file_path
	if tree.paused:
		problems.append("still paused")
	if not is_equal_approx(Engine.time_scale, 1.0):
		problems.append("time scale %.2f" % Engine.time_scale)
	if Beats.is_playing():
		problems.append("a beat still plays: %s" % Beats.current())
	if Showcase.active:
		problems.append("the showcase chain is still on")
	if FinaleRoom.start_checkpoint != 1 or FinaleRoom.skip_beats:
		problems.append("the finale checkpoint was kept")
	var extra: Array[String] = []
	for n: String in _root_names():
		if not _root_before.has(n):
			extra.append(n)
	if not extra.is_empty():
		problems.append("left under the root: %s" % ", ".join(extra))
	var heroes: int = tree.get_nodes_in_group(&"hero").size()
	if heroes != 1:
		problems.append("%d heroes" % heroes)
	if hero == null:
		problems.append("no hero in the lab")
	else:
		r["hp"] = hero.hp
		r["mana"] = hero.combat.mana
		if hero.hp != hero.max_hp:
			problems.append("health %d of %d" % [hero.hp, hero.max_hp])
		if hero.combat.mana < hero.combat.mana_max - 0.5:
			problems.append("mana %.0f of %.0f" % [hero.combat.mana, hero.combat.mana_max])
		if not hero.input.enabled:
			problems.append("his input is still locked")
		if hero.fall_frame != null:
			problems.append("he is still in a fall frame")
		var cam: Camera2D = tree.current_scene.get_node_or_null(^"Camera") as Camera2D
		if cam != null and cam.zoom != Vector2.ONE:
			problems.append("camera zoom %s" % cam.zoom)
		var x0: float = hero.global_position.x
		Input.action_press(&"move_right")
		await _ticks(30)
		Input.action_release(&"move_right")
		r["moved_px"] = hero.global_position.x - x0
		if hero.global_position.x - x0 < 20.0:
			problems.append("he cannot move (%.0f px in 30 ticks)" % (hero.global_position.x - x0))
		await _ticks(20)
	var hostile: int = 0
	for g: StringName in [&"enemy", &"boss", &"hazard", &"desire_hazard", &"golem_hazard"]:
		hostile += tree.get_nodes_in_group(g).size()
	r["hostile_nodes_in_lab"] = hostile
	await _shot("lab_after_%s" % cname)
	r["ok"] = problems.is_empty()
	print("[r16d-lab] %s: %s %s" % [cname, "OK" if r["ok"] else "FAILED", problems])
	_results.append(r)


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
	img.save_png(ProjectSettings.globalize_path(OUT + file + ".png"))
