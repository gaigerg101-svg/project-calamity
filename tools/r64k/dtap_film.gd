extends Node
## Run 64 K (P6): a short film of the double-tap dash in the real Forest (FEEL > R64 POLISH ON, the setting at its default ON). He stands, then a
## person-paced double press of D (3 ticks down, 4 up, 3 down), a walk, and a second double press. A 640x360 sRGB frame every 2 ticks (--cap=<abs dir>).
##   python tools/godot_slot.py --timeout 120 -- --path . --resolution 640x360 --windowed --audio-driver Dummy --fixed-fps 60 res://tools/r64k/dtap_film.tscn -- --cap=<abs dir>
## Prints "R64K FILM {...}" (the ticks the state was "dash").

var cap: String = ""
var _room: ForestRoom = null
var _t: int = 0
var _dash_ticks: Array[int] = []
var _done: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--cap="):
			cap = a.substr(6)
	await get_tree().process_frame
	for act: StringName in InputMap.get_actions():  # a real gamepad's stick drift releases scripted keys (Run 59 lesson 3)
		for e: InputEvent in InputMap.action_get_events(act):
			if e is InputEventJoypadMotion or e is InputEventJoypadButton:
				InputMap.action_erase_event(act, e)
	HeroHud.card_seen = true
	GameState.reset()
	R64Scope.register_f2()
	F2Tunables.set_value(R64Scope.ROW_POLISH, true)
	F2Tunables.set_value(CheatsPage.GOD, true)
	Kit.force_active = 1
	Kit.reset_story()
	for k: StringName in [&"weapon", &"parry", &"ichor", &"tab", &"dash"]:
		Kit.unlock(k)
	var sc: Node = (load("res://rooms/forest/forest.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(sc)
	get_tree().current_scene = sc
	_room = sc as ForestRoom
	if cap != "":
		DirAccess.make_dir_recursive_absolute(cap)


func _physics_process(_d: float) -> void:
	if _room == null or _done:
		return
	_t += 1
	var h: Hero = _room.hero
	if h == null:
		return
	var plan: Dictionary = {90: [&"move_right", true], 93: [&"move_right", false], 97: [&"move_right", true], 100: [&"move_right", false],
		170: [&"move_right", true], 200: [&"move_right", false], 230: [&"move_right", true], 233: [&"move_right", false], 237: [&"move_right", true], 240: [&"move_right", false]}
	if plan.has(_t):
		var p: Array = plan[_t]
		if bool(p[1]):
			Input.action_press(p[0])
		else:
			Input.action_release(p[0])
	if h.state == &"dash":
		_dash_ticks.append(_t)
	if cap != "" and _t >= 70 and _t <= 330 and _t % 2 == 0:
		var img: Image = get_viewport().get_texture().get_image()
		if img != null:
			img.convert(Image.FORMAT_RGBA8)
			img.linear_to_srgb()
			img.convert(Image.FORMAT_RGB8)
			img.save_png(cap.path_join("f_%04d.png" % _t))
	if _t > 330:
		_done = true
		Input.action_release(&"move_right")
		print("R64K FILM %s" % JSON.stringify({"dash_ticks": _dash_ticks, "pairs": h.r35.pairs, "on": R64KDash.on()}))
		get_tree().quit(0)
