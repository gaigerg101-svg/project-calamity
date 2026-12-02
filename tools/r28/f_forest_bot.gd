extends Node
## Run 28 lane F (the lead's leftover: balance): a human-ish bot plays the Forest's screens at REAL damage (no god mode, no DAMAGE x) with one
## class, to MEASURE each screen (time, hits taken, deaths), never to tune. It may know what a player sees: where enemies stand and what
## their bodies show (the tell has started, its colour: a gold throat, a crimson eye), after a reaction time (REACT_F 14 ticks, 230 ms),
## with a little timing error. It touches the hero only through the input seam (Input.action_press / release, mouse_override).
##   sword: walks in, swings, parries a Mawroot's gold throat in its last ticks, jumps a rolling log, steps off a Crow's locked line,
##          walks out from under a swaying Husk; bow / magic: the same, shooting from 120-170 px.
## A death is logged and he is set back on his feet at full health where he fell (the screen's numbers keep counting).
##   python tools/godot_slot.py --timeout 260 -- --headless --path . --fixed-fps 60 res://tools/r28/f_forest_bot.tscn -- --class=ferrum --out=<json>

const FOREST: String = "res://rooms/forest/forest.tscn"
## Run 31 B (the lead: the person-pace minutes for the Forest, docs/goal31/MINUTES_FOREST.md): --room=<res path> (default the Forest),
## --person=1 (reactions 24 ticks, the story kit: weapon, parry, the dash; scarce mana and walk first ON). Defaults = Run 28's bot exactly.
var room_path: String = FOREST
var person: bool = false
var react_f: int = 14
var end_x: float = 3840.0
const REACT_F: int = 14
const MAX_TICKS: int = 60 * 150
var klass: StringName = &"ferrum"
var out: String = "user://f_forest_bot.json"
var room: Node
var hero: Hero
var keys: Dictionary[StringName, bool] = {}
var tick: int = 0
var seen_tell: Dictionary[int, int] = {}  ## enemy id -> tick its tell was first seen
var per_screen: Dictionary = {}  ## "s<N>" -> {ticks, hits, deaths, kills}
var last_hp: int = 0
var deaths: int = 0
var kills: int = 0
var swing_cd: int = 0
var jump_hold: int = 0
var dash_cd: int = 0
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var best_x: float = -1.0e9
var best_at: int = 0
var assist_f: int = 0
var floor_wet_y: float = 380.0
var _in_water: bool = false
var river_falls: int = 0
var ferry_assists: int = 0  ## Run 31 B: the river crossed for the bot after two falls (the ferry ride is ~10 s of a person's time, added by hand)
var shots_dir: String = ""
var shot_x: Array[float] = []
var stop_x: float = -1.0
var art: bool = true
var assists: int = 0  ## Run 31 B: stalls the bot could not solve (8 s without progress), each one a 40-tick push right


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--class="):
			klass = StringName(a.substr(8))
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--room="):
			room_path = a.substr(7)
		elif a.begins_with("--person="):
			person = a.substr(9) == "1"
		elif a.begins_with("--shots="):  # Run 32 L: stills (a windowed run) the first time he passes each --shot_x
			shots_dir = a.substr(8)
		elif a.begins_with("--shot_x="):
			for v: String in a.substr(9).split(","):
				shot_x.append(float(v))
		elif a.begins_with("--stop_x="):  # Run 32 L: measure only up to here (the first screens)
			stop_x = float(a.substr(9))
		elif a.begins_with("--art="):  # Run 32 L: --art=0 = the greybox blockout (F2 WORLD > R28 FOREST ART OFF)
			art = a.substr(6) != "0"
	if person:
		react_f = 24
		Kit.force_active = 1  # a BEGIN story run before the card: scarce mana through Kit.active()
		Kit.reset_story()
		for k: StringName in [&"weapon", &"parry", &"ichor", &"tab", &"dash"]:
			Kit.unlock(k)
		WalkFirst.force = 1
	rng.seed = 28
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	await get_tree().process_frame
	if not art:
		ForestRoom.register_f2()
		F2Tunables.set_value(ForestRoom.ART_ROW, false)
	room = (load(room_path) as PackedScene).instantiate()
	room.name = "World"
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	Events.enemy_died.connect(func(_e: Node2D, _p: Vector2, _i: int) -> void: kills += 1; _screen()["kills"] = int(_screen()["kills"]) + 1)
	await get_tree().physics_frame
	hero = room.get(&"hero") as Hero
	hero.invulnerable = false
	hero.combat.set_slot(&"a", klass)
	last_hp = hero.hp
	var rw: Variant = room.get(&"room_w")
	if (rw is float or rw is int) and float(rw) > 0.0:
		end_x = float(rw) - 40.0  # the room's own end (the Deep Forest is not 3840 px)
	if stop_x > 0.0:
		end_x = stop_x
	set_physics_process(true)


func _screen() -> Dictionary:
	var k: String = "s%d" % clampi(int(hero.global_position.x / 640.0), 0, 20)
	if not per_screen.has(k):
		per_screen[k] = {"ticks": 0, "hits": 0, "deaths": 0, "kills": 0}
	return per_screen[k]


func _hold(a: StringName, on: bool) -> void:
	if on and not keys.has(a):
		Input.action_press(a)
		keys[a] = true
	elif not on and keys.has(a):
		Input.action_release(a)
		keys.erase(a)


func _tap(a: StringName) -> void:
	Input.action_press(a)
	keys[a] = true


func _physics_process(_d: float) -> void:
	if hero == null:
		return
	tick += 1
	for a: StringName in [&"attack_a", &"parry", &"dash"]:  # taps last one tick
		if keys.has(a) and a != &"jump":
			_hold(a, false)
	if jump_hold > 0:
		jump_hold -= 1
		if jump_hold == 0:
			_hold(&"jump", false)
	swing_cd = maxi(swing_cd - 1, 0)
	dash_cd = maxi(dash_cd - 1, 0)
	if shots_dir != "" and not shot_x.is_empty() and hero.global_position.x >= shot_x[0]:
		_shot("x%04d_t%05d" % [int(shot_x[0]), tick])
		shot_x.remove_at(0)
	var sc: Dictionary = _screen()
	sc["ticks"] = int(sc["ticks"]) + 1
	if hero.hp < last_hp:
		sc["hits"] = int(sc["hits"]) + (last_hp - hero.hp)
	if hero.hp <= 0:
		deaths += 1
		sc["deaths"] = int(sc["deaths"]) + 1
		hero.hp = hero.max_hp
	last_hp = hero.hp
	if hero.global_position.y > floor_wet_y and not _in_water:
		_in_water = true
		river_falls += 1
		if river_falls >= 2:  # Run 31 B: the ferry failed twice (a bot problem, told F): carry him to the far bank, logged as a FERRY ASSIST
			var lgs: Array[Node] = get_tree().get_nodes_in_group(&"floating_logs")
			if not lgs.is_empty():
				var lg: Node2D = lgs[0] as Node2D
				var far_x: float = lg.get_parent().global_position.x + float(lg.get(&"x_to")) + float(lg.get(&"length_px")) + 40.0
				hero.global_position = Vector2(far_x, 300.0)
				hero.velocity = Vector2.ZERO
				var dbo: Variant = room.get(&"_deep_bot")
				if dbo != null:
					(dbo as Object).set(&"_log_phase", 3)
				ferry_assists += 1
				river_falls = 0
	elif hero.global_position.y < 330.0:
		_in_water = false
	if hero.global_position.x > best_x + 40.0:
		best_x = hero.global_position.x
		best_at = tick
	var dbv: Variant = room.get(&"_deep_bot")
	var ferry: bool = dbv != null and int((dbv as Object).get(&"_log_phase")) in [1, 2]
	if tick - best_at > 480 and assist_f == 0 and not ferry:  # Run 31 B: no progress for 8 s: a person would find the way; the bot gets an ASSIST
		assists += 1                               # (logged): it holds right and jumps for half a second
		assist_f = 40
		best_at = tick
	if assist_f > 0:
		assist_f -= 1
		_hold(&"move_left", false)
		_hold(&"move_right", true)
		if assist_f % 20 == 19 and hero.is_on_floor():
			_hold(&"jump", true)
			jump_hold = 16
		return
	if OS.get_cmdline_user_args().has("--debug") and tick % 60 == 0 and tick < 1500:
		var dbg: Variant = room.get(&"_deep_bot")
		var lgs: Array[Node] = get_tree().get_nodes_in_group(&"floating_logs")
		print("R31B DBG t=%d x=%.0f y=%.0f fl=%s phase=%s log=%s" % [tick, hero.global_position.x, hero.global_position.y, hero.is_on_floor(),
			str((dbg as Object).get(&"_log_phase")) if dbg != null else "-", str((lgs[0] as Node2D).global_position) if not lgs.is_empty() else "-"])
	if tick % 600 == 0:
		print("R31B FOREST POS t=%d x=%.0f y=%.0f floor=%s" % [tick, hero.global_position.x, hero.global_position.y, hero.is_on_floor()])
	if tick > MAX_TICKS or bool(room.get(&"left")) or hero.global_position.x > end_x:
		_finish()
		return
	_think()


func _enemies() -> Array[IchorEnemy]:
	var out_e: Array[IchorEnemy] = []
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		if n is IchorEnemy and not (n as IchorEnemy).dead and (n as IchorEnemy).is_inside_tree():
			out_e.append(n as IchorEnemy)
	return out_e


func _react(e: IchorEnemy) -> bool:
	## True once the tell has been visible REACT_F ticks (it started earlier than that, as a player would notice it).
	var id: int = e.get_instance_id()
	if e.state != &"tell":
		seen_tell.erase(id)
		return false
	if not seen_tell.has(id):
		seen_tell[id] = tick
	return tick - int(seen_tell[id]) >= react_f + rng.randi_range(-2, 2)


func _think() -> void:
	var p: Vector2 = hero.global_position
	var db: Variant = room.get(&"_deep_bot")
	var near_gap: bool = false
	for gv: Variant in ((room.get(&"rd") as Dictionary).get("bot_gaps", []) as Array):
		var g: Array = gv as Array
		if p.x > float(g[0]) - 90.0 and p.x < float(g[0]) + 140.0 and absf(p.y - float(g[1])) < 40.0:
			near_gap = true  # Run 31 B: at a canopy gap the room's bot jumps it (the dash-jump); this bot never steers there
	if db != null and (near_gap or int((db as Object).get(&"_gap_f")) >= 0):
		room.call(&"bot_tick")
		return
	if db != null and int((db as Object).get(&"_log_phase")) in [1, 2]:
		room.call(&"bot_tick")  # Run 31 B: at the Deep's river the room's own bot waits for the ferry and rides it (a person waits too)
		return
	var ranged: bool = klass != &"ferrum"
	var want_x: float = 1.0e9
	var target: IchorEnemy = null
	var best: float = 1.0e9
	for e: IchorEnemy in _enemies():
		var dx: float = e.global_position.x - p.x
		if _water_between(p.x, e.global_position.x):
			continue  # Run 31 B: never walk into the Deep's river after a foe on the far bank
		if dx > -60.0 and dx < 260.0 and absf(dx) < best:
			best = absf(dx)
			target = e
		# dangers first
		if _react(e):
			if e is Mawroot and absf(dx) < 80.0:
				if (e as Mawroot).gold_now() and e.state_f >= int((e.atk as Dictionary).get("tell_f", 36)) - 6 and not ranged:
					_tap(&"parry")
				elif ranged:
					want_x = e.global_position.x - signf(dx) * 110.0
			elif e is RotCrow and absf(dx) < 160.0 and e.state_f >= int(e.data.get("lock_f", 26)) and dash_cd == 0:
				_hold(&"move_right", false)
				_hold(&"move_left", false)
				_tap(&"dash")  # off the locked line
				dash_cd = 30
			elif e is HangingHusk and absf(dx) < 40.0:
				want_x = e.global_position.x + 50.0
			elif e is Logroller and (e as IchorEnemy).atk_id == &"swat" and absf(dx) < 60.0 and dash_cd == 0:
				_tap(&"dash")
				dash_cd = 30
	for n: Node in get_tree().get_nodes_in_group(&"enemy_shots"):
		if n is RollingLog and not (n as RollingLog).resting:
			var lx: float = (n as RollingLog).global_position.x - p.x
			if signf(lx) == -float((n as RollingLog).dir) and absf(lx) < 56.0 and hero.is_on_floor() and jump_hold == 0:
				_hold(&"jump", true)
				jump_hold = 18
	if target != null:
		var dx2: float = target.global_position.x - p.x
		var reach: float = 150.0 if ranged else 30.0
		if want_x > 1.0e8:
			want_x = target.global_position.x - signf(dx2 if dx2 != 0.0 else 1.0) * reach
		hero.input.mouse_override = target.global_position + Vector2(0.0, -20.0)
		if absf(dx2) <= reach + 30.0 and swing_cd == 0 and target.state != &"spawn":
			_tap(&"attack_a")
			swing_cd = 7 if not ranged else 12
	if want_x < 1.0e8:
		var rk: Dictionary = room.get(&"_bot_keys") as Dictionary
		if not rk.is_empty():  # the room's walk had the keys: hand them back before steering
			for a: StringName in rk.keys():
				Input.action_release(a)
			rk.clear()
		var mx: float = want_x - p.x
		_hold(&"move_right", mx > 6.0)
		_hold(&"move_left", mx < -6.0)
	else:
		_hold(&"move_right", false)  # Run 31 B: hand the walk to the room with none of this bot's own keys still held
		_hold(&"move_left", false)
		room.call(&"bot_tick")  # no enemy near: the room's own walk (climbs screen 3, jumps walls)


func _shot(name: String) -> void:
	DirAccess.make_dir_recursive_absolute(shots_dir)
	var img: Image = (get_viewport().get_texture().get_image()).duplicate() as Image
	ColliderDump.to_srgb8(img)
	img.save_png(shots_dir.path_join(name + ".png"))


func _finish() -> void:
	set_physics_process(false)
	for a: StringName in keys.keys():
		Input.action_release(a)
	var res: Dictionary = {"class": String(klass), "seconds": snappedf(float(tick) / 60.0, 0.1), "deaths": deaths, "kills": kills,
		"reached_end": hero.global_position.x > end_x or bool(room.get(&"left")), "screens": per_screen, "room": room_path, "person": person, "assists": assists, "ferry_assists": ferry_assists}
	var f: FileAccess = FileAccess.open(out, FileAccess.WRITE)
	f.store_string(JSON.stringify(res, " "))
	f.close()
	print("R28F FOREST BOT ", JSON.stringify(res))
	get_tree().quit()


var _water: Array[Vector2] = []  ## Run 31 B: the rooms' river spans (world x), found once
var _water_done: bool = false


func _water_between(a: float, b: float) -> bool:
	if not _water_done:
		_water_done = true
		for n: Node in room.find_children("*", "Node2D", true, false):
			if n is WaterBand:
				var w: WaterBand = n as WaterBand
				var gx: float = w.global_position.x
				_water.append(Vector2(gx + w.x_from, gx + w.x_to))
	for r: Vector2 in _water:
		if (a < r.x and b > r.x) or (a > r.y and b < r.y) or (b >= r.x and b <= r.y):
			return true
	return false
