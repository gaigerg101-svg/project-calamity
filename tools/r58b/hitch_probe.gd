extends Node
## Run 58 lane B (item 4): THE FIRST BLOW'S HITCH, measured windowed (the GPU's first draws are the suspects: headless cannot see them). The Run 57
## arena as the probe kit builds it (its JUMP TO's own setup: the entrance skipped), the boss parked (no move), the hero 70 px in front; on tick 40 he
## presses ATTACK for 3 ticks, again on 100 and 160. Each frame's wall time is logged; "R58B HITCH" prints the worst frame of each window round each
## press, the frame the first hit_landed fired, and what was first seen on it. --warm=a,b: things warmed before tick 1 (bisect):
##   fx (the hero sword's hit effect frames), flash (HitReaction's materials drawn once), sfx (its hit sounds loaded), num (a damage number spawned and freed)
##   python tools/godot_slot.py --timeout 120 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r58b/hitch_probe.tscn -- [--warm=fx,flash]

var warm: Array[String] = []
var _last_us: int = 0
var _frames: Array[Array] = []  ## [frame, ms, tick-note]
var _note: String = ""
var _tick: int = 0


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--warm="):
			for w: String in a.substr(7).split(",", false):
				warm.append(w)
	await get_tree().process_frame
	F2Tunables.clear_for_test()
	R57Scope.register_f2()
	F2Tunables.set_value(R57Scope.ROW_BOSS, true)
	Kit.force_active = 1
	Kit.reset_story()
	for k: StringName in [&"weapon", &"parry", &"dash", &"double_jump"]:
		Kit.unlock(k)
	var room: R57Arena = R57ProbeKit.make(get_tree())
	get_tree().current_scene = room
	for i: int in 3:
		await get_tree().physics_frame
	var b: R57Boss = room.boss
	var h: Hero = room.hero
	b.global_position = Vector2(800.0, b.floor_y)
	b.facing = -1
	b.gap_f = 99999
	h.global_position = Vector2(730.0, 296.0)
	h.max_hp = 50
	h.hp = 50
	Events.hit_landed.connect(func(_a: Node, _v: Node, _p: Vector2, _d: int) -> void: _note += "hit_landed ")
	_do_warm(room)
	_last_us = Time.get_ticks_usec()
	for t: int in 220:
		_tick = t
		b.gap_f = 99999
		h.input.mouse_override = b.global_position + Vector2(0.0, -80.0)
		if t in [40, 100, 160]:
			Input.action_press(&"attack_a")
		if t in [43, 103, 163]:
			Input.action_release(&"attack_a")
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		_frames.append([t, float(now - _last_us) / 1000.0, _note])
		_note = ""
		_last_us = now
	for w0: Array in [[0, 39], [40, 99], [100, 159], [160, 219]]:
		var worst: Array = [0, 0.0, ""]
		for f: Array in _frames:
			if int(f[0]) >= int(w0[0]) and int(f[0]) <= int(w0[1]) and float(f[1]) > float(worst[1]):
				worst = f
		var hit_f: int = -1
		for f2: Array in _frames:
			if int(f2[0]) >= int(w0[0]) and int(f2[0]) <= int(w0[1]) and String(f2[2]).contains("hit_landed"):
				hit_f = int(f2[0])
				break
		print("R58B HITCH window %d-%d worst %.1f ms at frame %d (first hit_landed frame %d) warm=%s" % [int(w0[0]), int(w0[1]), float(worst[1]), int(worst[0]), hit_f, ",".join(warm)])
	var line: String = ""
	for f3: Array in _frames.slice(36, 60):
		line += "%d:%.0f%s " % [int(f3[0]), float(f3[1]), "*" if String(f3[2]) != "" else ""]
	print("R58B HITCH frames 36-59 ", line)
	get_tree().quit(0)


func _do_warm(room: R57Arena) -> void:
	if "flash" in warm:
		var m: Material = HitReaction.material_for(false)
		var spr: Sprite2D = Sprite2D.new()
		spr.texture = load("res://icon.svg") as Texture2D if ResourceLoader.exists("res://icon.svg") else null
		spr.material = m
		spr.position = Vector2(-500.0, -500.0)
		room.add_child(spr)
	if "fx" in warm:
		for fid: StringName in [&"hit_impact_steel", &"hit_spark", &"hit_slash", &"hit_impact"]:
			var tmp: AnimatedSprite2D = AnimatedSprite2D.new()
			FxSpawner.configure(tmp, fid, 1, 0.0)
			tmp.position = Vector2(-500.0, -500.0)
			room.add_child(tmp)
