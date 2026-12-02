extends Node
## Run 64 K (P1, GG 2 Dec 07:56: "mana needs to charge much faster when standing still"): THE STANDING-STILL PROBE. The real Forest (the story's
## scarce bar: Kit active, R31 SCARCE MANA ON), the real hero, no input. At tick 60 he spends what he has (as a cast that empties the bar would: the
## 0.8 s wait starts), then he stands. Counted in physics ticks (60 a second): seconds from the spend to 25 and to the full 30; also from 5 left
## (one 25 special spent from a full 30). FEEL > R64 POLISH set by --row=on|off. Prints "R64K MANA {...}".
## Headless (numbers):  python tools/godot_slot.py --timeout 120 -- --headless --path . --fixed-fps 60 --audio-driver Dummy res://tools/r64k/mana_probe.tscn -- --row=on
## Windowed film (--cap=<abs dir>: a 640x360 sRGB frame every 2 ticks from the spend for 4.5 s; ffmpeg makes the clip):
##   python tools/godot_slot.py --timeout 120 -- --path . --resolution 640x360 --windowed --audio-driver Dummy --fixed-fps 60 res://tools/r64k/mana_probe.tscn -- --row=on --cap=<abs dir>

var row_on: bool = true
var cap: String = ""
var _room: ForestRoom = null
var _t: int = 0
var _spend_t: int = -1
var _t25: int = -1
var _t30: int = -1
var _from5_t: int = -1
var _from5_25: int = -1
var _phase: int = 0
var _done: bool = false
var _log: Array[String] = []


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
		elif a.begins_with("--cap="):
			cap = a.substr(6)
	await get_tree().process_frame
	for act: StringName in InputMap.get_actions():  # a real gamepad's stick drift releases scripted keys (Run 59 lesson 3)
		for e: InputEvent in InputMap.action_get_events(act):
			if e is InputEventJoypadMotion or e is InputEventJoypadButton:
				InputMap.action_erase_event(act, e)
	HeroHud.card_seen = true
	GameState.reset()
	R64Scope.register_f2()
	F2Tunables.set_value(R64Scope.ROW_POLISH, row_on)
	F2Tunables.set_value(CheatsPage.GOD, true)  # a reading of the bar, not of a fight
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
	if h == null or h.combat == null:
		return
	var c: HeroCombat = h.combat
	if _t == 60:
		_spend_t = _t
		c.spend_mana(c.mana)  # the bar emptied by a cast: the refill's 0.8 s wait starts now
		_log.append("spent: mana %.2f max %.1f scarce %s still %.1f/s on_floor %s vx %.1f" % [c.mana, c.mana_max, str(ManaMomentum.scarce()), ManaMomentum.story_still(), str(h.is_on_floor()), h.velocity.x])
	if _spend_t > 0 and _phase == 0:
		if _t25 < 0 and c.mana >= 25.0 - 0.001:
			_t25 = _t - _spend_t
		if _t30 < 0 and c.mana >= c.mana_max - 0.001:
			_t30 = _t - _spend_t
		if cap != "" and (_t - _spend_t) % 2 == 0 and _t - _spend_t <= 270:
			_snap(_t - _spend_t)
		if _t30 >= 0 and (cap == "" or _t - _spend_t > 270):
			_phase = 1
			c.spend_mana(25.0)  # one 25 special from a full bar: 5 left, the wait starts again
			_from5_t = _t
	elif _phase == 1:
		if _from5_25 < 0 and c.mana >= 25.0 - 0.001:
			_from5_25 = _t - _from5_t
		if _from5_25 >= 0 or _t - _from5_t > 60 * 30:
			_finish(h)
	if _t > 60 * 60:
		_finish(h)


func _snap(i: int) -> void:
	var img: Image = get_viewport().get_texture().get_image()
	if img == null:
		return
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()  # the 2D buffer is linear (Run 59 lesson 2)
	img.convert(Image.FORMAT_RGB8)
	img.save_png(cap.path_join("f_%04d.png" % i))


func _finish(h: Hero) -> void:
	_done = true
	for l: String in _log:
		print("R64K MANA LOG " + l)
	print("R64K MANA %s" % JSON.stringify({"row": row_on, "still_per_s": ManaMomentum.story_still(), "wait_s": F2Tunables.get_f(&"mana_regen_delay", 0.8),
		"bar": h.combat.mana_max, "spend_to_25_s": snappedf(float(_t25) / 60.0, 0.01), "spend_to_full_s": snappedf(float(_t30) / 60.0, 0.01),
		"from5_to_25_s": snappedf(float(_from5_25) / 60.0, 0.01), "trickled": snappedf(h.combat.momentum.scarce_trickled, 0.1)}))
	get_tree().quit(0)
