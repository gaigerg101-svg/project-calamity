extends Node
## Run 38 lane E: a look stage on the REAL Snow room (or the Forest). The hero stands (held, unhurtable) at x:y, the enemies named in --spawn are dropped beside him, and a 1x still is taken
## every --every ticks for --secs. Used for the 6 stills at 1x before every visible head (docs/goal38/LANE_RULES.md).
##   python tools/godot_slot.py --timeout 200 -- --path . --windowed --resolution 640x360 --audio-driver Dummy res://tools/r38/e_stage.tscn -- \
##     --scene=res://rooms/snow/ridge.tscn --x=1300 --y=320 --spawn=warden:220,wisp:-200 --every=12 --secs=8 --out=proofs/r38/e/gg6_head1 --f2.r38e_shot_looks=true
## --spawn=<kind>:<dx>[,..]: kinds from data/snow/enemies.json (+ "bloom" = the Forest's Lantern Bloom). --noenemies drops the room's own spawns.

const EXTRA: Dictionary = {"bloom": "res://game/enemies/forest/lantern_bloom.tscn", "maw": "res://game/enemies/forest/burrow_maw.tscn", "miner": "res://game/enemies/gullet_miner/gullet_miner.tscn", "grenadier": "res://game/enemies/wasteland/grenadier.tscn"}  # Run 39 E: the three thrown looks

var out: String = "proofs/r38/e/stage"
var scene_path: String = "res://rooms/snow/ridge.tscn"
var spawn: Array[String] = []
var every: int = 12
var secs: float = 8.0
var pos: Vector2 = Vector2(1300.0, 320.0)
var from_s: float = 0.0
var _room: Node = null
var _hero: Hero = null
var _t: int = 0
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
			out = a.substr(6)
		elif a.begins_with("--scene="):
			scene_path = a.substr(8)
		elif a.begins_with("--spawn="):
			spawn.assign(a.substr(8).split(",", false))
		elif a.begins_with("--every="):
			every = int(a.substr(8))
		elif a.begins_with("--secs="):
			secs = float(a.substr(7))
		elif a.begins_with("--from="):
			from_s = float(a.substr(7))
		elif a.begins_with("--x="):
			pos.x = float(a.substr(4))
		elif a.begins_with("--y="):
			pos.y = float(a.substr(4))
		elif a == "--noenemies":
			SnowRoom.spawn_on = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + out) if not out.is_absolute_path() else out)
	await get_tree().process_frame
	HeroHud.card_seen = true
	Kit.force_active = 1
	Kit.reset_story()
	for k: String in ["weapon", "parry", "ichor", "dash", "double_jump", "grapple"]:
		Kit.unlock(StringName(k))
	SnowRoom.scene_handler = func(p: String) -> void: print("STAGE LEFT ", p)
	SnowRoom.entry = pos
	var sc: Node = (load(scene_path) as PackedScene).instantiate()
	get_tree().root.add_child(sc)
	get_tree().current_scene = sc
	_room = sc
	await get_tree().physics_frame
	await get_tree().physics_frame
	_hero = _room.get(&"hero") as Hero


func _physics_process(_d: float) -> void:
	if _room == null or not is_instance_valid(_room) or _hero == null:
		return
	_t += 1
	_hero.invulnerable = true
	if _t == 1:
		_hero.global_position = pos
		_hero.velocity = Vector2.ZERO
		var st: Variant = _room.get(&"stream")
		if st != null:
			st.warm(pos.x)
			st.step(pos.x)
		var cam: Variant = _room.get(&"cam")
		if cam != null:
			cam.reset()
		var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/snow/enemies.json")) as Dictionary
		for s: String in spawn:
			var kv: PackedStringArray = s.split(":")
			var path: String = String(EXTRA.get(kv[0], all.get(kv[0], "")))
			if path == "":
				continue
			var e: Node2D = (load(path) as PackedScene).instantiate() as Node2D
			e.position = pos + Vector2(float(kv[1]), 0.0)
			_hero.get_parent().add_child(e)
	if _t < 70:
		_hero.global_position = pos  # held while the room settles
		_hero.velocity = Vector2.ZERO
	if float(_t) / 60.0 >= from_s and _t % every == 0:
		_shot("%03d" % _n)
	if float(_t) / 60.0 >= secs:
		get_tree().quit(0)


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	ColliderDump.to_srgb8(img)
	img.save_png((out if out.is_absolute_path() else ProjectSettings.globalize_path("res://" + out)).path_join("%s.png" % tag))
	_n += 1
