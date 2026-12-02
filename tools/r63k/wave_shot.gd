extends Node
## Run 63 K (W5's film as stills): the Snow trail's sealed room (s2_lock, 3 waves) with FEEL > R63 COMBAT ON, the walk's own Snow person bot (SnowBot style
## person, the same as the Snow meter), god OFF but his max HP pinned at --hp (a picture, not a reading), DAMAGE x--dmg. Stills (sRGB JPEG, 1x) every
## --every ticks while WAVE n / N is up, and EVERY tick for 16 ticks from each wave's last foe's death (the freeze, the burst, the Ichor flying).
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy --fixed-fps 60 res://tools/r63k/wave_shot.tscn -- --out=<abs dir>
## Prints "R63K WAVE ..." lines (R63Waves.log as it grows) and the end.

var out_dir: String = ""
var every: int = 30
var hp_pin: int = 40
var dmg: float = 2.0
var secs: float = 150.0
var _room: SnowRoom = null
var _bot: SnowBot = null
var _t: int = 0
var _burst_left: int = 0
var _log_n: int = 0
var _n: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a.begins_with("--every="):
			every = int(a.substr(8))
		elif a.begins_with("--hp="):
			hp_pin = int(a.substr(5))
		elif a.begins_with("--dmg="):
			dmg = float(a.substr(6))
		elif a.begins_with("--secs="):
			secs = float(a.substr(7))
	await get_tree().process_frame
	for act: StringName in InputMap.get_actions():
		for e: InputEvent in InputMap.action_get_events(act):
			if e is InputEventJoypadMotion or e is InputEventJoypadButton:
				InputMap.action_erase_event(act, e)
	HeroHud.card_seen = true
	if not F2Tunables.has(SnowRoom.WHOLE_ROW):
		SnowRoom.register_f2()
	F2Tunables.set_value(SnowRoom.WHOLE_ROW, true)
	F2Tunables.set_value(R63Scope.ROW_COMBAT, true)
	F2Tunables.set_value(R63Scope.ROW_THREE_WEAPONS, true)  # the HUD's weapon row in the same stills (C3)
	F2Tunables.set_value(CheatsPage.GOD, false)
	F2Tunables.set_value(CheatsPage.DAMAGE_X, dmg)
	Kit.force_active = 1
	Kit.reset_story()
	for k: String in ["weapon", "parry", "ichor", "tab", "level", "dash", "double_jump", "grapple"]:
		Kit.unlock(StringName(k))
	Loadout.xp = 40
	SnowRoom.scene_handler = func(_p: String) -> void: _end("left")
	SnowRoom.entry = Vector2(9700.0, 300.0)
	var sc: Node = (load("res://rooms/snow/trail.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(sc)
	get_tree().current_scene = sc
	_room = sc as SnowRoom
	_room.hero.max_hp = hp_pin
	_room.hero.hp = hp_pin
	_bot = SnowBot.new()
	_bot.name = "SnowBot"
	_bot.room = _room
	_bot.style = &"person"
	add_child(_bot)
	DirAccess.make_dir_recursive_absolute(out_dir)
	print("R63K WAVE start at=(%d,%d) hp=%d dmg=%.0f" % [int(_room.hero.global_position.x), int(_room.hero.global_position.y), hp_pin, dmg])


func _physics_process(_d: float) -> void:
	if _room == null or not is_instance_valid(_room) or _room.hero == null:
		return
	_t += 1
	if _room.hero.hp < 3:
		_room.hero.hp = hp_pin  # a picture: he never dies here
	while _log_n < R63Waves.log.size():
		var s: String = R63Waves.log[_log_n]
		print("R63K WAVE t=%.1f %s" % [float(_t) / 60.0, s])
		if s.begins_with("last:"):
			_burst_left = 16
		_log_n += 1
	var waves: Node = _room.hero.get_tree().root.find_child("R63Waves", true, false)
	var up: bool = waves != null and String(waves.get(&"_show")) != ""
	if _burst_left > 0:
		_burst_left -= 1
		_grab("burst")
	elif up and _t % every == 0:
		_grab("wave")
	if float(_t) / 60.0 >= secs:
		_end("time")


func _grab(tag: String) -> void:
	var img: Image = get_viewport().get_texture().get_image()
	if img == null:
		return
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	img.convert(Image.FORMAT_RGB8)
	_n += 1
	img.save_jpg(out_dir.path_join("%04d_%s_t%05d.jpg" % [_n, tag, _t]), 0.9)


func _end(why: String) -> void:
	print("R63K WAVE end why=%s t=%.1f stills=%d log=%s" % [why, float(_t) / 60.0, _n, str(R63Waves.log)])
	set_physics_process(false)
	get_tree().quit(0)
