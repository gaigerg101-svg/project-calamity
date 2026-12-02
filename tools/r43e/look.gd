extends Node
## Run 43 lane E: 1x stills (native 640x360, lights ON, the real room's picture) of a new enemy beside the hero on its real floor: rest, walk or hover, the tell at tick 8 / 20 / the last, the strike, the recovery.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --fixed-fps 60 --audio-driver Dummy res://tools/r43e/look.tscn -- --kind=tort|kite|lurker --out=<abs dir>
## The hero is invulnerable and stands in the enemy's engage range; the enemy's own AI runs the tell and the strike.

var kind: String = "tort"
var out: String = ""
var room: Node
var hero: Hero
var foe: IchorEnemy
var n: int = 0
var pins: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--kind="):
			kind = a.substr(7)
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--f2."):
			var kv: PackedStringArray = a.substr(5).split("=")
			pins[StringName(kv[0])] = kv[1] == "true"
	DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	HeroHud.card_seen = true
	HeroHud.enabled = false
	GameState.reset()
	# (no clear_for_test: the rows keep their registered defaults, so the room renders as the game does; the Run 43 lead: stills_probe lights)
	F2Tunables.set_value(&"hero_body_new", true)
	R42Enemies.register_f2()
	for k0: StringName in pins.keys():
		F2Tunables.set_value(k0, bool(pins[k0]))
	Kit.force_active = 1
	Kit.reset_story()
	for k: StringName in [&"weapon", &"parry", &"ichor", &"tab", &"dash"]:
		Kit.unlock(k)
	WalkFirst.force = -1
	R35Move.approach_seen = true
	match kind:
		"tort":
			await _tort()
		"kite":
			await _kite()
		"lurker":
			await _lurker()
		"trooper", "grenadier", "mule":
			await _soldier()
	print("R43E LOOK ", kind, " ", n, " -> ", out)
	get_tree().quit()


func _enter(scene: Node, floor_hint: float) -> void:
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	room = scene
	await _phys(120)


func _only(keep: IchorEnemy) -> void:
	for e: Node in get_tree().get_nodes_in_group(&"enemies"):
		if e != keep and is_instance_valid(e):
			e.queue_free()
	for g: StringName in [&"enemy_shots"]:
		for s: Node in get_tree().get_nodes_in_group(g):
			s.queue_free()


func _find(id: String) -> IchorEnemy:
	for e: Node in get_tree().get_nodes_in_group(&"enemies"):
		var ie: IchorEnemy = e as IchorEnemy
		if ie != null and String(ie.enemy_id) == id and not ie.dead:
			return ie
	return null


func _tort() -> void:
	SnowEnemies.busy_until = 0
	SnowRoom.register_f2()
	Rimefang.register_f2()
	SnowRoom.killed.clear()
	SnowRoom.entry = Vector2(5000.0, 320.0)
	await _enter((load("res://rooms/snow/ridge.tscn") as PackedScene).instantiate(), 320.0)
	hero = (room as SnowRoom).hero
	hero.invulnerable = true
	foe = _find("snow_tortoise")
	if foe == null:
		print("R43E LOOK no tortoise in the ridge")
		return
	_only(foe)
	foe.cooldown_f = 100000
	hero.global_position = Vector2(foe.global_position.x - 170.0, foe.global_position.y - 2.0)
	hero.facing = 1
	await _phys(30)
	await _shot("rest")
	for i: int in 2:  # a plod: two stills of the walk toward him
		await _phys(24)
		await _shot("walk")
	foe.cooldown_f = 0
	hero.global_position.x = foe.global_position.x - 80.0
	await _states(foe, "snap")


func _kite() -> void:
	SnowEnemies.register_f2()
	WastelandRoom.killed.clear()
	HotVent.ridden_once = false
	WastelandRoom.entry = Vector2(7380.0, 320.0)
	var sc: Node = (load("res://rooms/wasteland/place41.tscn") as PackedScene).instantiate()
	await _enter(sc, 320.0)
	hero = (room as WastelandRoom).hero
	hero.invulnerable = true
	foe = (load("res://game/enemies/wasteland/flare_kite.tscn") as PackedScene).instantiate() as IchorEnemy
	foe.position = Vector2(7567.0, 320.0)
	room.add_child(foe)
	await _phys(60)
	_only(foe)
	foe.cooldown_f = 100000
	hero.global_position = Vector2(foe.global_position.x - 120.0, 318.0)
	await _phys(30)
	await _shot("rest")
	await _phys(20)
	await _shot("hover")
	foe.cooldown_f = 0
	hero.global_position.x = foe.global_position.x - 4.0
	await _states(foe, "flare")


func _soldier() -> void:
	SnowEnemies.register_f2()
	WastelandRoom.killed.clear()
	HotVent.ridden_once = false
	var spec: Array = {"trooper": ["res://game/enemies/wasteland/trooper.tscn", "wl_trooper", "lunge", 130.0], "grenadier": ["res://game/enemies/wasteland/grenadier.tscn", "wl_grenadier", "spit", 200.0],
		"mule": ["res://game/enemies/wasteland/mule.tscn", "wl_mule", "slam", 150.0]}[kind] as Array
	WastelandRoom.entry = Vector2(7240.0, 320.0)
	await _enter((load("res://rooms/wasteland/place41.tscn") as PackedScene).instantiate(), 320.0)
	hero = (room as WastelandRoom).hero
	hero.invulnerable = true
	for old: Node in get_tree().get_nodes_in_group(&"enemies"):
		old.queue_free()
	foe = (load(String(spec[0])) as PackedScene).instantiate() as IchorEnemy
	foe.position = Vector2(7369.0, 319.0)
	room.add_child(foe)
	await _phys(60)
	_only(foe)
	foe.cooldown_f = 100000
	hero.global_position = Vector2(foe.global_position.x - float(spec[3]) - 50.0, 318.0)
	hero.facing = 1
	await _phys(30)
	await _shot("rest")
	for i: int in 2:
		await _phys(20)
		await _shot("move")
	foe.cooldown_f = 0
	hero.global_position.x = foe.global_position.x - float(spec[3]) * (0.5 if kind != "grenadier" else 1.0)
	await _states(foe, String(spec[2]))


func _lurker() -> void:
	ForestRoom.register_f2()
	ForestRoom.killed.clear()
	ForestRoom.enemy_cache["res://game/enemies/forest/sap_lurker.tscn"] = load("res://game/enemies/forest/sap_lurker.tscn") as PackedScene
	await _enter((load("res://rooms/forest/forest.tscn") as PackedScene).instantiate(), 320.0)
	hero = (room as ForestRoom).hero
	JumpPlacer.place(room as ForestRoom, {"x": 1800.0, "clear_chunks": 3})
	hero.invulnerable = true
	await _phys(60)
	foe = _find("forest_sap_lurker")
	if foe == null:
		print("R43E LOOK no lurker in the Forest")
		return
	_only(foe)
	foe.cooldown_f = 100000
	hero.global_position = Vector2(foe.global_position.x - 130.0, 318.0)
	hero.facing = 1
	await _phys(40)
	await _shot("rest")
	await _phys(20)
	await _shot("idle")
	foe.cooldown_f = 0
	hero.global_position.x = foe.global_position.x - 50.0
	await _states(foe, "geyser")


## Runs the enemy's own attack and stills it at tell 8, 20, the last tick, the strike and the recovery.
func _states(e: IchorEnemy, attack: String) -> void:
	var tell_f: int = int(e.attack_data(StringName(attack)).get("tell_f", 36))
	var g: int = 0
	var want: Array = [["tell", 8, "tell_08"], ["tell", 20, "tell_20"], ["tell", tell_f - 1, "tell_last"], ["attack", 3, "strike_3"], ["attack", 8, "strike_8"], ["recover", 20, "recover_20"], ["recover", 50, "recover_50"]]
	var wi: int = 0
	while wi < want.size() and g < 600:
		await _phys(1)
		g += 1
		var w: Array = want[wi] as Array
		if e.state == StringName(String(w[0])) and e.state_f >= int(w[1]):
			await _shot(String(w[2]))
			wi += 1
		if e.state == &"attack" or e.state == &"recover":
			hero.global_position.x = minf(hero.global_position.x, e.global_position.x - 150.0) if kind == "tort" else hero.global_position.x


func _shot(stop: String) -> void:
	if is_instance_valid(foe) and kind != "kite":
		_only(foe)
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.save_png("%s/%s_%02d_%s.png" % [out, kind, n, stop])
	n += 1


func _phys(k: int) -> void:
	for i: int in k:
		await get_tree().physics_frame
