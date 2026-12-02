extends Node
## Run 13 E (critic b3: "the BEFORE/AFTER previews, a white bar and a stick figure, tell you nothing"; GG: "a short preview of what it does"): each
## upgrade recorded in the combat lab with real input, the hero's own drawings and the move's real effect: the same move twice, WITHOUT the upgrade
## then WITH it, 16 frames each (every 2nd tick), an 80 x 88 window at native size round the action. One strip per upgrade, 32 frames side by side,
## assets/skill_previews/r13e/<node id>.png; the Grimoire's info box plays it with BEFORE / AFTER over it. Windowed (it saves nothing of GG's: every
## persist flag is off first, and override.cfg points user:// away):
##   python tools/godot_slot.py --timeout 400 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r13e_mod_strips.tscn
## Optional `-- --only=<node id>` records one.

const OUT: String = "res://assets/skill_previews/r13e/"
const W: int = 80
const H: int = 88
const FRAMES: int = 16
const BASE_X: float = 640.0
const FLOOR_Y: float = 320.0
## node id, mod, weapon, input (tap | hold_a | special | dash), right-click alternate ("" = keep), dummies (x from his feet), walls (Rect2 from his
## feet), aim (from his chest), window x (from his feet), start (tap / special: ticks after the press; hold_a: the move id the strip starts on)
const RECIPES: Array = [
	["bow_ricochet", &"ricochet", &"sagitta", "tap", "", [-30.0], [Rect2(30, -90, 8, 90)], Vector2(80, 0), -44, 0],
	["magic_bolt_bounce", &"bolt_bounce", &"arcanum", "tap", "", [-30.0], [Rect2(30, -90, 8, 90)], Vector2(80, 0), -44, 0],
	["magic_bolt_chain", &"bolt_chain", &"arcanum", "tap", "", [34.0, 62.0], [], Vector2(100, 0), -12, 0],
	["magic_bolt_seek", &"bolt_seek", &"arcanum", "tap", "", [60.0], [], Vector2(80, -38), -14, 0],
	["sword_echo", &"echo_edge", &"ferrum", "hold_a", "", [30.0], [], Vector2(80, 0), 0, "ferrum_slash_3"],
	["bow_ice_shatter", &"ice_shatter", &"sagitta", "special", "ice_lance", [40.0, 74.0], [], Vector2(100, 0), -10, 0],
	["magic_bolt_pierce", &"bolt_pierce", &"arcanum", "tap", "", [40.0, 74.0], [], Vector2(100, 0), -10, 0],
	["bow_triple", &"triple_shot", &"sagitta", "tap", "", [62.0], [], Vector2(80, 0), -6, 0],
	["sword_spin_pull", &"spin_pull", &"ferrum", "special", "spin_slash", [-38.0, 38.0], [], Vector2(80, 0), -40, 0],
	["sword_cleave_wave", &"cleave_wave", &"ferrum", "special_hold", "charged_cleave", [70.0], [], Vector2(80, 0), -12, 0],
	["move_dash_cut", &"dash_cut", &"ferrum", "dash", "", [36.0], [], Vector2(80, 0), -14, 0],
	["magic_beam_shock", &"beam_shock", &"arcanum", "special_hold", "", [56.0], [], Vector2(80, 0), -12, 0],
]

var _room: Node
var _hero: Hero
var _win_x: int = -24


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	GrimoireHelp.persist = false
	SkillNodes.persist = false
	HeroHud.card_seen = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_room = (load("res://rooms/combat/combat_lab.tscn") as PackedScene).instantiate()
	add_child(_room)
	await _frames(20)
	_hero = _room.get_node(^"Hero") as Hero
	var hud: Node = _hero.get_node_or_null(^"HeroHud")
	if hud != null:
		(hud as CanvasLayer).visible = false
	HeroCombat.showcase_only = false
	Loadout.test_mode = true  # in memory: every special may be used
	F2Tunables.set_value(&"hit_numbers", false)
	F2Tunables.set_value(&"hit_combo", false)
	(_room.get("turret") as TurretDummy).enabled = false
	var walker: MovingDummy = _room.get("walker") as MovingDummy
	walker.position.x = 1560.0
	walker.patrol_from_x = 1560.0
	walker.patrol_to_x = 1560.0
	var only: String = ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=")
	for r: Array in RECIPES:
		if only != "" and String(r[0]) != only:
			continue
		var strip: Image = Image.create(W * FRAMES * 2, H, false, Image.FORMAT_RGBA8)
		for half: int in 2:
			SkillNodes.forced_mods[r[1] as StringName] = half == 1
			await _record(r, strip, half * FRAMES)
		SkillNodes.forced_mods.erase(r[1] as StringName)
		strip.save_png(ProjectSettings.globalize_path(OUT + String(r[0]) + ".png"))
		print("[r13e-strips] %s saved" % r[0])
	get_tree().quit(0)


func _record(r: Array, strip: Image, at: int) -> void:
	var weapon: StringName = r[2]
	_hero.combat.set_slot(&"a", weapon)
	if String(r[4]) != "":
		Loadout._rmb[String(weapon)] = String(r[4])  # in memory only
	else:
		Loadout._rmb.erase(String(weapon))
	_hero.global_position = Vector2(BASE_X, FLOOR_Y)
	_hero.velocity = Vector2.ZERO
	_hero.facing = 1
	var dummies: Array[StrawDummy] = [_room.get("straw_a") as StrawDummy, _room.get("straw_b") as StrawDummy]
	var xs: Array = r[5]
	for i: int in dummies.size():
		dummies[i].global_position = Vector2(BASE_X + (float(xs[i]) if i < xs.size() else 900.0), FLOOR_Y)
		dummies[i].set(&"_kn_active", false)
	var before: int = _room.get_child_count()
	for wr: Rect2 in (r[6] as Array):
		_room.call(&"_block", Rect2(Vector2(BASE_X, FLOOR_Y) + wr.position, wr.size), false)
	(_room.get("cam") as Node).call(&"reset")
	_hero.combat.mana = _hero.combat.mana_max
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + (r[7] as Vector2)
	_win_x = int(r[8])
	await _physics(40)
	_hero.combat.mana = _hero.combat.mana_max
	var kind: String = String(r[3])
	var start: Variant = r[9]
	var action: StringName = &"attack_b" if kind.begins_with("special") else (&"dash" if kind == "dash" else &"attack_a")
	var hold: int = 70 if kind == "hold_a" else (28 if kind == "special_hold" else 2)
	Input.action_press(action)
	var shot: int = 0
	var began: int = -1
	for tk: int in 220:
		await _physics(1)
		if tk == hold:
			Input.action_release(action)
		if began < 0:
			if start is String:
				var d: AttackData = _hero.combat.runner.data
				if _hero.combat.runner.running and d != null and String(d.id).begins_with(String(start)):
					began = tk
			elif tk >= maxi(0, (hold - 6) if kind == "special_hold" else int(start)):
				began = tk
		if began >= 0 and (tk - began) % 2 == 0 and shot < FRAMES:
			await RenderingServer.frame_post_draw
			_grab(strip, at + shot)
			shot += 1
		if shot >= FRAMES and tk > hold:
			break
	Input.action_release(action)
	_hero.input.mouse_override = null
	await _physics(30)
	while _room.get_child_count() > before:
		var c: Node = _room.get_child(_room.get_child_count() - 1)
		_room.remove_child(c)
		c.queue_free()


func _grab(strip: Image, i: int) -> void:
	var src: Image = get_viewport().get_texture().get_image()
	var p: Vector2 = (_hero.get_viewport().get_canvas_transform() * Vector2(BASE_X, FLOOR_Y)).round()
	var x0: int = int(p.x) + _win_x
	var y0: int = int(p.y) - 70
	for y: int in H:
		for x: int in W:
			var c: Color = src.get_pixel(clampi(x0 + x, 0, src.get_width() - 1), clampi(y0 + y, 0, src.get_height() - 1)).linear_to_srgb()
			c.a = 1.0
			strip.set_pixel(i * W + x, y, c)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _physics(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame
