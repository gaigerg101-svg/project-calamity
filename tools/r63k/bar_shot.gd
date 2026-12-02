extends Node
## Run 63 K (C2's picture): the real Wasteland (place44), the real hero beside the first trooper, FEEL > R63 COMBAT set by --row=on|off, god ON (a
## picture, not a reading), the sword held for a few blows; a 1x still (sRGB: the 2D buffer is linear) the tick after his second blow lands, and a 3x
## crop around the foe. Windowed:
##   python tools/godot_slot.py --timeout 120 -- --path . --resolution 640x360 --windowed --audio-driver Dummy --fixed-fps 60 res://tools/r63k/bar_shot.tscn -- --row=on --out=<abs dir>
## Prints "R63K SHOT ..." lines. --after=<ticks> waits that long after the blows (the bar's 2 s hide: --after=130).

var row_on: bool = true
var out_dir: String = ""
var after_f: int = 3
var weapon: StringName = &"ferrum"
var tip: StringName = &""
var hex: StringName = &""
var rim: bool = false
var _rim_ring: Node2D = null
var _tip_f: int = 0
var _room: WastelandRoom = null
var _foe: IchorEnemy = null
var _t: int = 0
var _hit_t: int = -1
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
		elif a.begins_with("--after="):
			after_f = int(a.substr(8))
		elif a.begins_with("--weapon="):
			weapon = StringName(a.substr(9))
		elif a.begins_with("--tip="):
			tip = StringName(a.substr(6))
		elif a.begins_with("--hex="):
			hex = StringName(a.substr(6))
		elif a == "--rim=1":
			rim = true
	await get_tree().process_frame
	for act: StringName in InputMap.get_actions():
		for e: InputEvent in InputMap.action_get_events(act):
			if e is InputEventJoypadMotion or e is InputEventJoypadButton:
				InputMap.action_erase_event(act, e)
	HeroHud.card_seen = true
	GameState.reset()
	F2Tunables.set_value(R63Scope.ROW_COMBAT, row_on)
	F2Tunables.set_value(R63Scope.ROW_THREE_WEAPONS, row_on)
	F2Tunables.set_value(CheatsPage.GOD, true)
	R63Tips.tips_path = "user://tests/r63k_shot_tips.cfg"  # a picture: never the profile's counts
	DirAccess.remove_absolute(ProjectSettings.globalize_path(R63Tips.tips_path))
	Kit.force_active = 1
	Kit.reset_story()
	for k: StringName in [&"weapon", &"parry", &"ichor", &"tab", &"dash", &"double_jump", &"grapple"]:
		Kit.unlock(k)
	WastelandRoom.killed.clear()
	var sc: Node = (load("res://rooms/wasteland/place44.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(sc)
	get_tree().current_scene = sc
	_room = sc as WastelandRoom
	DirAccess.make_dir_recursive_absolute(out_dir)


func _physics_process(_d: float) -> void:
	if _room == null or _done:
		return
	_t += 1
	var h: Hero = _room.hero
	if h == null:
		return
	if _t == 20:
		h.combat.set_slot(&"a", weapon)
	if rim:  # --rim=1: the grapple's opal rim on the ring E would take: he stands below-left of the first ring past x 3000, the mouse on it
		if _t == 25:
			h.relics.set_from(["line"])
			h.global_position = Vector2(9275.0, 150.0)  # place44's route: the hook step from x 9275 to the ring at (9461, 112) (the w3 chain)
			h.velocity = Vector2.ZERO
		if _t >= 60 and _rim_ring == null and _t <= 100:
			var best: Node2D = null
			var xs: PackedStringArray = PackedStringArray()
			for n: Node in get_tree().get_nodes_in_group(Grapple.RING_GROUP):
				var r: Node2D = n as Node2D
				if r != null:
					xs.append("%d,%d" % [int(r.global_position.x), int(r.global_position.y)])
				if r != null and r.is_visible_in_tree() and r.global_position.x > h.global_position.x and (best == null or r.global_position.x < best.global_position.x):
					best = r
			_rim_ring = best
			if best != null:
				print("R63K SHOT rim ring at (%d,%d) rings: %s" % [int(best.global_position.x), int(best.global_position.y), " ".join(xs)])
		if _rim_ring != null and _t > 25:
			h.grapple.aim_point = _rim_ring.global_position
		var rim_node: R63RingRim = h.get_node_or_null(^"R63RingRim") as R63RingRim
		if _t == 110 or (_t > 110 and _t % 30 == 0 and _t < 400):
			var img: Image = get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			img.linear_to_srgb()
			img.convert(Image.FORMAT_RGB8)
			img.save_png(out_dir.path_join("rim_%s_1x.png" % ("on" if row_on else "off")))
			if _rim_ring != null:
				var sp: Vector2 = get_viewport().get_canvas_transform() * _rim_ring.global_position
				var crop: Image = img.get_region(Rect2i(clampi(int(sp.x) - 60, 0, 520), clampi(int(sp.y) - 40, 0, 280), 120, 80))
				crop.resize(360, 240, Image.INTERPOLATE_NEAREST)
				crop.save_png(out_dir.path_join("rim_%s_3x.png" % ("on" if row_on else "off")))
			print("R63K SHOT rim t=%d target=%s hero=(%d,%d) floor=%s" % [_t, str(rim_node.target != null) if rim_node != null else "no node", int(h.global_position.x), int(h.global_position.y), str(h.is_on_floor())])
			if rim_node == null or rim_node.target != null or _t >= 380:
				_finish()
		return
	if hex != &"":  # --hex=double_jump|grapple|special: lane H's seal on the HUD (R63Hex.seal by an owner that stays alive), grabbed 20 ticks in
		if _t == 30:
			R63Hex.seal(self, hex)
		if _t == 50:
			var img: Image = get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			img.linear_to_srgb()
			img.convert(Image.FORMAT_RGB8)
			img.save_png(out_dir.path_join("hex_%s_1x.png" % String(hex)))
			var crop: Image = img.get_region(Rect2i(0, 0, 160, 80))
			crop.resize(480, 240, Image.INTERPOLATE_NEAREST)
			crop.save_png(out_dir.path_join("hex_%s_3x.png" % String(hex)))
			print("R63K SHOT hex %s left_f=%d" % [String(hex), R63Hex.left_f()])
			R63Hex.clear(self)
			_finish()
		return
	if tip != &"":  # --tip=<id>: the tip line's look (its triggers are proven by tests/r63k_tips_test): asked at tick 30, grabbed 10 ticks into it
		if _t == 30:
			R63Tips.request(tip)
		if R63Tips.up():
			_tip_f += 1
			if _tip_f == 10:
				_foe = null
				_grab_tip()
				_finish()
		elif _t > 900:
			print("R63K SHOT the tip never showed")
			_finish()
		return
	if _foe == null and _t > 20:
		var best: float = INF
		for n: Node in get_tree().get_nodes_in_group(&"enemies"):
			var e: IchorEnemy = n as IchorEnemy
			if e != null and String(e.enemy_id) == "wl_trooper" and absf(e.global_position.x - 1040.0) < best:
				best = absf(e.global_position.x - 1040.0)
				_foe = e
		if _foe != null:
			h.global_position = _foe.global_position + Vector2(-26.0, 0.0)
			h.velocity = Vector2.ZERO
			print("R63K SHOT foe=%s at=(%d,%d) hp=%d/%d row=%s" % [_foe.enemy_id, int(_foe.global_position.x), int(_foe.global_position.y), _foe.health.hp, _foe.health.max_hp, str(row_on)])
	if _foe == null or not is_instance_valid(_foe):
		return
	if _hit_t < 0:
		h.facing = 1
		if (_t / 6) % 2 == 0:
			Input.action_press(&"attack_a")
		else:
			Input.action_release(&"attack_a")
		if _foe.hits_taken >= 2:
			_hit_t = _t
			Input.action_release(&"attack_a")
		elif _t > 600:
			print("R63K SHOT no blow landed")
			_finish()
		return
	if _t - _hit_t >= after_f:
		_grab()
		_finish()


func _grab() -> void:
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	img.convert(Image.FORMAT_RGB8)
	var tag: String = "%s_%s_after%d" % ["on" if row_on else "off", String(weapon), after_f]
	img.save_png(out_dir.path_join("bar_%s_1x.png" % tag))
	var cam: Camera2D = get_viewport().get_camera_2d()
	var sp: Vector2 = get_viewport().get_canvas_transform() * _foe.global_position
	var r: Rect2i = Rect2i(clampi(int(sp.x) - 40, 0, 640 - 80), clampi(int(sp.y) - 70, 0, 360 - 80), 80, 80)
	var crop: Image = img.get_region(r)
	crop.resize(240, 240, Image.INTERPOLATE_NEAREST)
	crop.save_png(out_dir.path_join("bar_%s_3x.png" % tag))
	var bar: Node = _foe.get_node_or_null(^"R63Bar")
	print("R63K SHOT saved %s hp=%d/%d bar=%s visible=%s cam=%s" % [tag, _foe.health.hp, _foe.health.max_hp, str(bar != null), str(bar != null and (bar as CanvasItem).visible), str(cam != null)])


func _grab_tip() -> void:
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(out_dir.path_join("tip_%s_1x.png" % String(tip)))
	var crop: Image = img.get_region(Rect2i(200, 0, 240, 60))
	crop.resize(720, 180, Image.INTERPOLATE_NEAREST)
	crop.save_png(out_dir.path_join("tip_%s_3x.png" % String(tip)))
	print("R63K SHOT tip %s words=%s" % [String(tip), R63Tips.words(tip)])


func _finish() -> void:
	_done = true
	Input.action_release(&"attack_a")
	get_tree().quit(0)
