extends Node
## Run 44 E (item 7, NEXT 6): 1x stills of the Warden's Eye searchlight in its arena: the hero stands in the trench (invulnerable), the Eye's own AI sweeps and locks; a still at the
## first two locks (the crimson landing pool under the shaft, data/light_wasteland.json searchlight r43.locked) and one every --every ticks as a fallback.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --fixed-fps 60 --audio-driver Dummy res://tools/r44e/eye_still.tscn -- --out=<abs dir> [--x=400 --y=336 --secs=40 --every=300]

var out_dir: String = ""
var start: Vector2 = Vector2(400.0, 336.0)
var secs: float = 40.0
var every: int = 300
var _room: WastelandRoom = null
var _t: int = 0
var _locks: int = 0
var _was_locked: bool = false
var _n: int = 0


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a.begins_with("--x="):
			start.x = float(a.substr(4))
		elif a.begins_with("--y="):
			start.y = float(a.substr(4))
		elif a.begins_with("--secs="):
			secs = float(a.substr(7))
		elif a.begins_with("--every="):
			every = int(a.substr(8))
	await get_tree().process_frame
	HeroHud.card_seen = true
	GameState.reset()
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"hero_body_new", true)  # GG's body in a window
	Kit.force_active = 1
	Kit.reset_story()
	for k: StringName in [&"weapon", &"parry", &"ichor", &"tab", &"dash", &"double_jump", &"grapple"]:
		Kit.unlock(k)
	WastelandRoom.entry = start
	WastelandRoom.scene_handler = func(_p: String) -> void: pass
	var sc: Node = (load("res://rooms/boss/wasteland_eye.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(sc)
	get_tree().current_scene = sc
	_room = sc as WastelandRoom
	DirAccess.make_dir_recursive_absolute(out_dir)
	var max_f: int = int(secs * 60.0)
	while _t < max_f and _locks < 2:
		await get_tree().physics_frame
		_t += 1
		if is_instance_valid(_room.hero):
			_room.hero.invulnerable = true
		if _t == 90:  # a mid-trench start skips the approach beat: start the fight as the beat's end would
			var ey: Node = _room.get(&"eye") as Node
			if ey != null and ey.has_method(&"begin_fight") and not bool(ey.get(&"started")):
				_room.hero.input.set_lock(&"eye_approach", false)
				ey.call(&"begin_fight")
		var locked: bool = false
		for n: Node in get_tree().get_nodes_in_group(&"light_sources"):
			if n is WardenShaft and (n as WardenShaft).visible and bool(n.get(&"locked")):
				locked = true
		if locked and not _was_locked:
			_locks += 1
			for _i: int in 8:  # the pool settles a few ticks into the lock
				await get_tree().physics_frame
			await _shot("lock%d" % _locks)
		elif every > 0 and _t % every == 0:
			await _shot("t%05d" % _t)
		_was_locked = locked
	print("R44E EYE STILLS locks=%d t=%d" % [_locks, _t])
	get_tree().quit(0)


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	ColliderDump.to_srgb8(img)
	img.save_png(out_dir.path_join("eye_%02d_%s.png" % [_n, tag]))
	_n += 1
