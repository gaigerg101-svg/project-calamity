extends Node
## Run 63 K (the grapple's opal rim IN A ROOM, FEEL > R63 COMBAT --row=on|off): the Snow trail, the walk's hook step at x 7894 (its ring at (7995, -130));
## he stands there (god ON: a picture), the mouse on the ring; a 1x still and a 3x crop once the rim has a target (or at t 300).
##   python tools/godot_slot.py --timeout 90 -- --path . --resolution 640x360 --windowed --audio-driver Dummy --fixed-fps 60 res://tools/r63k/rim_room_shot.tscn -- --row=on --out=<abs dir>

const RING: Vector2 = Vector2(7995.0, -130.0)

var row_on: bool = true
var out_dir: String = ""
var _room: SnowRoom = null
var _t: int = 0
var _done: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--row="):
			row_on = a.substr(6) == "on"
		elif a.begins_with("--out="):
			out_dir = a.substr(6)
	await get_tree().process_frame
	for act: StringName in InputMap.get_actions():
		for e: InputEvent in InputMap.action_get_events(act):
			if e is InputEventJoypadMotion or e is InputEventJoypadButton:
				InputMap.action_erase_event(act, e)
	HeroHud.card_seen = true
	if not F2Tunables.has(SnowRoom.WHOLE_ROW):
		SnowRoom.register_f2()
	F2Tunables.set_value(SnowRoom.WHOLE_ROW, true)
	F2Tunables.set_value(R63Scope.ROW_COMBAT, row_on)
	F2Tunables.set_value(CheatsPage.GOD, true)
	Kit.force_active = 1
	Kit.reset_story()
	for k: String in ["weapon", "parry", "ichor", "tab", "level", "dash", "double_jump", "grapple"]:
		Kit.unlock(StringName(k))
	SnowRoom.entry = Vector2(7880.0, -60.0)
	var sc: Node = (load("res://rooms/snow/trail.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(sc)
	get_tree().current_scene = sc
	_room = sc as SnowRoom
	DirAccess.make_dir_recursive_absolute(out_dir)


func _physics_process(_d: float) -> void:
	if _room == null or _done or _room.hero == null:
		return
	_t += 1
	var h: Hero = _room.hero
	if _t == 5:
		h.relics.set_from(["line"])
	h.grapple.aim_point = RING
	var rim: R63RingRim = h.get_node_or_null(^"R63RingRim") as R63RingRim
	var has: bool = rim != null and rim.target != null
	if (_t >= 90 and has and _t % 8 == 0) or _t == 300:
		var img: Image = get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		img.linear_to_srgb()
		img.convert(Image.FORMAT_RGB8)
		var tag: String = "on" if row_on else "off"
		img.save_png(out_dir.path_join("rim_room_%s_1x.png" % tag))
		var sp: Vector2 = get_viewport().get_canvas_transform() * RING
		var crop: Image = img.get_region(Rect2i(clampi(int(sp.x) - 80, 0, 480), clampi(int(sp.y) - 50, 0, 260), 160, 100))
		crop.resize(480, 300, Image.INTERPOLATE_NEAREST)
		crop.save_png(out_dir.path_join("rim_room_%s_3x.png" % tag))
		print("R63K RIMROOM %s t=%d target=%s hero=(%d,%d) floor=%s" % [tag, _t, str(has), int(h.global_position.x), int(h.global_position.y), str(h.is_on_floor())])
		_done = true
		get_tree().quit(0)
