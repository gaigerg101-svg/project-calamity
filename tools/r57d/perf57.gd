extends Node
## Run 57 lane D: where the arena's worst frames come from (the lane check's walk reported 189 / 354 ms in wasteland:r57). Builds the arena the way
## lane W's tools do (R57ProbeKit.make, the row pinned ON, the art dressed with --r57d_arena=1), keeps the hero alive, lets the boss fight, deals a
## blow every 90 ticks (the hull, the turret, the pod in turn) so the parts break, the phases change and the armour sheds, and logs every frame's
## wall time with what was on screen. Prints the 12 worst frames: "R57D PERF <tick> <ms> <state> <drawn pose> <phase> <events this tick>".
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --fixed-fps 60 --audio-driver Dummy res://tools/r57d/perf57.tscn -- --r57d_arena=1 [--ticks=2400]

var ticks: int = 2400
var room: R57Arena = null
var rows: Array[Array] = []
var _last_us: int = 0
var _events: PackedStringArray = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--ticks="):
			ticks = int(a.substr(8))
	R57Scope.register_f2()
	F2Tunables.set_value(R57Scope.ROW_BOSS, true)
	Kit.force_active = 1
	Kit.reset_story()
	for k: StringName in [&"weapon", &"parry", &"dash", &"double_jump", &"grapple"]:
		Kit.unlock(k)
	await get_tree().process_frame  # the root is busy while this scene's _ready runs
	var t0: int = Time.get_ticks_usec()
	room = R57ProbeKit.make(get_tree())
	get_tree().current_scene = room
	print("R57D PERF build ", (Time.get_ticks_usec() - t0) / 1000, " ms (the rig player's _ready ", R57RigPlayer.last_ready_us / 1000, " ms)")
	for i: int in 3:
		await get_tree().physics_frame
	if room.boss == null:
		push_error("R57D PERF: no boss")
		get_tree().quit(1)
		return
	room.boss.part_broken.connect(func(id: StringName) -> void: _events.append("part_broken:" + String(id)))
	room.boss.phase_changed.connect(func(p: int) -> void: _events.append("phase:" + str(p)))
	_last_us = Time.get_ticks_usec()
	var boxes: Array[Hurtbox] = [room.boss.hull_box, room.boss.turret_box, room.boss.pod_box]
	for t: int in ticks:
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		var ms: float = float(now - _last_us) / 1000.0
		_last_us = now
		room.hero.hp = room.hero.max_hp
		if t == 240 or t == 900:  # push its health to the next line so the phases, the shed and the plea all happen inside the trace
			room.boss.health.hp = int(room.boss.health.max_hp * (0.58 if t == 240 else 0.24))
		if t % 60 == 30 and room.boss.state != &"done":
			var hb: Hurtbox = boxes[(t / 60) % 3]
			if hb != null and is_instance_valid(hb):
				var info: HitInfo = HitInfo.new()
				info.team = &"hero"
				info.damage = 30
				info.attacker = room.hero
				info.hitstop_f = 4
				info.contact = hb.global_rect().get_center()
				hb.receive(info)
		rows.append([t, ms, String(room.boss.state), String(room.boss.drawn_pose()) if room.boss.has_method(&"drawn_pose") else "?", room.boss.phase, ",".join(_events)])
		_events.clear()
		if room.boss.state == &"done":
			break
	rows.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) > float(b[1]))
	for i: int in mini(12, rows.size()):
		var r: Array = rows[i]
		print("R57D PERF %d %.1f %s %s %d %s" % [r[0], r[1], r[2], r[3], r[4], r[5]])
	get_tree().quit(0)
