extends Node
## Run 24 lane B (item 3): a death in a chain room, for real (windowed, real scene changes, lane A's death hold): the chain in the Gallery,
## the hero killed by real hits, then: the same room comes back, a fresh room (not the old node), the hero whole and in control, his xp
## back at the room's checkpoint, the restart counted once, no SCRIPT ERROR. Prints DEATH_RESULT {...}.
##   python tools/godot_slot.py --timeout 120 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r24/b_death_probe.tscn

var driver: bool = false
var _f: int = 0
var _room0: Node = null
var _room0_id: int = 0
var _died_f: int = -1
var _xp_in: int = 0


func _ready() -> void:
	if not driver:
		var d: Node = Node.new()
		d.set_script(load("res://tools/r24/b_death_probe.gd"))
		d.set(&"driver", true)
		d.process_mode = Node.PROCESS_MODE_ALWAYS
		get_tree().root.add_child.call_deferred(d)
		return
	Loadout.persist = false
	Loadout.save_path = ""
	F2Tunables.persist = false
	Chain.chain_path = "user://tests/r24_b_death_probe.cfg"
	Chain._begin_common()
	Loadout.xp = 30
	Chain.start_rooms(get_tree(), 1)


func _physics_process(_d: float) -> void:
	_f += 1
	var room: TrialsRoom = get_tree().current_scene as TrialsRoom
	if _room0_id == 0:
		if room != null and _f > 30:
			_room0 = room
			_room0_id = room.get_instance_id()
			if Chain.log.is_empty() or not String(Chain.log.back()).begins_with("room:"):
				Trials.on_room_entered(room)  # until lane C's TrialsRoom._ready makes this call itself
			_xp_in = Loadout.xp
			for e: IchorEnemy in room.spawned:
				if is_instance_valid(e):
					e.queue_free()
			room.spawned.clear()
			room.wave = room.waves.size()
		return
	if _died_f < 0:
		Loadout.xp = _xp_in + 12  # Ichor earned in the try that fails
		var h: Hero = room.hero
		for i: int in 12:
			h.take_hit(1, h.global_position + Vector2(20, 0))
			h.set(&"_hurt_safe_until", -1)
			h.hurt_iframes = false
			if h.hp <= 0 or bool(h.get(&"death_hold")):
				break
		_died_f = _f
		print("DEATH probe: died at tick %d, hold %s, hp %d" % [_f, str(h.get(&"death_hold")), h.hp])
		return
	if _f - _died_f == 150:
		var r2: TrialsRoom = get_tree().current_scene as TrialsRoom
		var res: Dictionary = {
			"fresh_room": r2 != null and r2.get_instance_id() != _room0_id,
			"room_id": Chain.room_id(Trials.room_index),
			"restarts": Chain.restarts,
			"hp_full": r2 != null and r2.hero.hp == r2.hero.max_hp,
			"in_control": r2 != null and r2.hero.input.enabled and not bool(r2.hero.get(&"death_hold")),
			"xp_back": Loadout.xp == _xp_in,
			"xp": Loadout.xp,
		}
		res["ok"] = bool(res["fresh_room"]) and String(res["room_id"]) == "gallery" and int(res["restarts"]) == 1 and bool(res["hp_full"]) and bool(res["in_control"]) and bool(res["xp_back"])
		print("DEATH dbg: scene %s id %d (was %d), log %s" % [r2.scene_file_path if r2 != null else "-", r2.get_instance_id() if r2 != null else 0, _room0_id, str(Chain.log)])
		print("DEATH_RESULT " + JSON.stringify(res))
		Chain.leave()
		get_tree().quit(0 if bool(res["ok"]) else 1)
