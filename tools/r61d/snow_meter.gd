extends Node
## Run 61 D (N20): the Snow's meter. A direct launch of one Snow piece (never the whole game) with WORLD > R61 SNOW set by --row=on|off.
##   --mode=hits  (default) the person bot (SnowBot style person, the SAME bot the walk uses) at REAL damage (DAMAGE x1, no god): every hit he takes is
##                counted by ROOM = the stretch from one checkpoint to the next (a death returns him to the last one, so a room is what a death restarts),
##                with the nearest enemy's kind; deaths too. Prints the pinned arrival FIRST: R61D METER ARRIVAL level xp max_hp class.
##   --mode=right a person who only holds RIGHT and jumps when a wall stops him (no route): where the piece's door takes him (the cut ends' check).
##   python tools/godot_slot.py --timeout 400 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r61d/snow_meter.tscn -- \
##     --scene=res://rooms/snow/trail.tscn --row=on --secs=300 [--x= --y=] [--xp=40] [--mode=hits|right] [--seed=1] [--out=<abs file>]
## Prints "R61D METER ..." lines; --out writes them to a file too.

var scene_path: String = "res://rooms/snow/trail.tscn"
var secs: float = 300.0
var row_on: bool = true
var mode: String = "hits"
var start: Vector2 = Vector2.INF
var xp: int = 40
var out: String = ""
var _t: int = 0
var _room: SnowRoom = null
var _bot: SnowBot = null
var _hits: Dictionary = {}  ## room id -> hits
var _kinds: Dictionary = {}  ## room id -> {kind: hits}
var _deaths: Dictionary = {}
var _enter_t: Dictionary = {}
var _rooms: Array[String] = []
var _left: String = ""
var _left_at: Vector2 = Vector2.INF
var _still_f: int = 0
var _jump_f: int = 0
var _lines: PackedStringArray = PackedStringArray()
# R63K begin
var r63k_weapon: StringName = &""
var r63k_pins: Dictionary = {}
var _r63k_first: Dictionary = {}
# R63K end


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--scene="):
			scene_path = a.substr(8)
		elif a.begins_with("--secs="):
			secs = float(a.substr(7))
		elif a.begins_with("--row="):
			row_on = a.substr(6) == "on"
		elif a.begins_with("--mode="):
			mode = a.substr(7)
		elif a.begins_with("--x="):
			start.x = float(a.substr(4))
		elif a.begins_with("--y="):
			start.y = float(a.substr(4))
		elif a.begins_with("--xp="):
			xp = int(a.substr(5))
		elif a.begins_with("--seed="):
			seed(int(a.substr(7)))
		elif a.begins_with("--out="):
			out = a.substr(6)
		# R63K begin: Run 63 K (C1's table): --weapon=, --f2.<row>=on|off, and a KILL row per foe (blows = its hits_taken, seconds from its first blow)
		elif a.begins_with("--weapon="):
			r63k_weapon = StringName(a.substr(9))
		elif a.begins_with("--f2."):
			var kv: PackedStringArray = a.substr(5).split("=")
			r63k_pins[StringName(kv[0])] = kv[1].to_lower() in ["true", "on", "1"]
		# R63K end
	await get_tree().process_frame
	for a: StringName in InputMap.get_actions():  # a real gamepad's stick drift releases scripted keys (Run 59 lesson 3): drop its bindings in memory only
		for e: InputEvent in InputMap.action_get_events(a):
			if e is InputEventJoypadMotion or e is InputEventJoypadButton:
				InputMap.action_erase_event(a, e)
	HeroHud.card_seen = true
	if not F2Tunables.has(SnowRoom.WHOLE_ROW):
		SnowRoom.register_f2()
	F2Tunables.set_value(SnowRoom.WHOLE_ROW, true)
	F2Tunables.set_value(R61Scope.ROW_SNOW, row_on)
	F2Tunables.set_value(R61Scope.ROW_DEATH, false)  # the lead 11:45: F's death card waits for CONTINUE; the meter reads hits and deaths, the Snow's own respawn stays (both sides pinned)
	F2Tunables.set_value(CheatsPage.GOD, false)
	F2Tunables.set_value(CheatsPage.DAMAGE_X, 1.0)
	CombatConfig.section("r35m")["double_tap_ticks"] = 2  # as snow_probe: a quick re-press is not a dash
	Kit.force_active = 1
	Kit.reset_story()
	for k: String in ["weapon", "parry", "ichor", "tab", "level", "dash", "double_jump", "grapple"]:
		Kit.unlock(StringName(k))
	Loadout.xp = xp
	SnowRoom.scene_handler = func(p: String) -> void:
		_left = p
		_left_at = _room.hero.global_position if _room != null and _room.hero != null else Vector2.INF
	if start != Vector2.INF:
		SnowRoom.entry = start
	Events.hero_hurt.connect(_on_hurt)
	Events.hero_died.connect(_on_died)
	# R63K begin
	for k: StringName in r63k_pins.keys():
		F2Tunables.set_value(k, bool(r63k_pins[k]))
	Events.hit_landed.connect(func(att: Node, victim: Node, _p: Vector2, _dm: int) -> void:
		if att is Hero and victim is IchorEnemy and not _r63k_first.has(victim.get_instance_id()):
			_r63k_first[victim.get_instance_id()] = _t)
	Events.enemy_died.connect(func(en: Node2D, _p: Vector2, _i: int) -> void:
		var ie: IchorEnemy = en as IchorEnemy
		if ie == null:
			return
		var f0: int = int(_r63k_first.get(ie.get_instance_id(), -1))
		_say("R63K KILL kind=%s blows=%d secs=%.2f hp=%d room=%s t=%.1f" % [String(ie.enemy_id), ie.hits_taken, float(_t - f0) / 60.0 if f0 >= 0 else -1.0,
			ie.health.max_hp, _room_id() if _room != null else "?", float(_t) / 60.0]))
	# R63K end
	var sc: Node = (load(scene_path) as PackedScene).instantiate()
	get_tree().root.add_child(sc)
	get_tree().current_scene = sc
	_room = sc as SnowRoom
	var h: Hero = _room.hero
	# R63K begin
	if r63k_weapon != &"":
		h.combat.set_slot(&"a", r63k_weapon)
	_say("R63K ARRIVAL level=%d max_hp=%d weapon=%s combat=%s" % [Loadout.level(), h.max_hp, String(h.combat.weapon), str(R63Scope.combat())])
	# R63K end
	_say("R61D METER ARRIVAL level=%d xp=%d max_hp=%d hp=%d row=%s scene=%s mode=%s" % [Levels.level_for_xp(xp), xp, h.max_hp, h.hp, "on" if row_on else "off", scene_path.get_file(), mode])
	if mode == "hits":
		_bot = SnowBot.new()
		_bot.name = "SnowBot"
		_bot.room = _room
		_bot.style = &"person"
		add_child(_bot)


func _room_id() -> String:
	return _room.cp_id if _room.cp_id != "" else "start"


func _on_hurt(_pos: Vector2, dmg: int) -> void:
	if _room == null:
		return
	var r: String = _room_id()
	_hits[r] = int(_hits.get(r, 0)) + 1
	var kind: String = "hazard"
	var best: float = 140.0
	for e: Node in get_tree().get_nodes_in_group(&"enemies"):
		var n: Node2D = e as Node2D
		if n == null or not is_instance_valid(n):
			continue
		var d: float = n.global_position.distance_to(_room.hero.global_position)
		if d < best:
			best = d
			kind = String(n.get(&"enemy_id")) if n.get(&"enemy_id") != null else n.name
	if not _kinds.has(r):
		_kinds[r] = {}
	(_kinds[r] as Dictionary)[kind] = int((_kinds[r] as Dictionary).get(kind, 0)) + 1
	_say("R61D METER HIT t=%.1f room=%s kind=%s dmg=%d at=(%d,%d) hp=%d" % [float(_t) / 60.0, r, kind, dmg, int(_room.hero.global_position.x), int(_room.hero.global_position.y), _room.hero.hp])


func _on_died(_pos: Vector2) -> void:
	var r: String = _room_id()
	_deaths[r] = int(_deaths.get(r, 0)) + 1
	_say("R61D METER DEATH t=%.1f room=%s" % [float(_t) / 60.0, r])


func _physics_process(_d: float) -> void:
	if _room == null or not is_instance_valid(_room) or _room.hero == null:
		return
	_t += 1
	var h: Hero = _room.hero
	var r: String = _room_id()
	if not _rooms.has(r):
		_rooms.append(r)
		_enter_t[r] = _t
	if mode == "right":
		_tick_right(h)
	if _left != "" or float(_t) / 60.0 >= secs:  # never on the bot's route end: the piece ends at its door (the bot walks on to it)
		_finish(h)
		set_physics_process(false)


## A person who only holds RIGHT: a wall or a step stops him -> he jumps (held 14 ticks), as anyone would.
func _tick_right(h: Hero) -> void:
	Input.action_press(&"move_right")
	if h.is_on_floor() and absf(h.velocity.x) < 20.0:
		_still_f += 1
	else:
		_still_f = 0
	if _jump_f > 0:
		_jump_f -= 1
		if _jump_f == 0:
			Input.action_release(&"jump")
	elif _still_f >= 4:
		Input.action_press(&"jump")
		_jump_f = 14
		_still_f = 0


func _finish(h: Hero) -> void:
	_say("R61D METER END t=%.1f x=%d y=%d left=%s left_at=(%d,%d) deaths=%d bot=%s" % [float(_t) / 60.0, int(h.global_position.x), int(h.global_position.y), _left.get_file(),
		int(_left_at.x) if _left_at != Vector2.INF else -1, int(_left_at.y) if _left_at != Vector2.INF else -1, _sum(_deaths), _bot.report() if _bot != null else "-"])
	if _bot != null:
		for fl: String in _bot.fail_log:
			_say("R61D METER ASSIST " + fl.substr(0, 200))
	for r: String in _rooms:
		_say("R61D METER ROOM %s hits=%d deaths=%d kinds=%s" % [r, int(_hits.get(r, 0)), int(_deaths.get(r, 0)), JSON.stringify(_kinds.get(r, {}))])
	_say("R61D METER TOTAL hits=%d deaths=%d rooms=%d" % [_sum(_hits), _sum(_deaths), _rooms.size()])
	if out != "":
		var fa: FileAccess = FileAccess.open(out, FileAccess.WRITE)
		if fa != null:
			fa.store_string("\n".join(_lines) + "\n")
			fa.close()
	Input.action_release(&"move_right")
	Input.action_release(&"jump")
	get_tree().quit(0)


func _sum(d: Dictionary) -> int:
	var n: int = 0
	for v: Variant in d.values():
		n += int(v)
	return n


func _say(s: String) -> void:
	_lines.append(s)
	print(s)
