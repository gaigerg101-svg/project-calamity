extends "res://tools/r60m/render_seam.gd"
## Run 61 lane S (the add-on's B3): lane M's seam render (Movie Maker, the Music bus recorded in the same mix) + every sound this run's layers
## sent, with its tick: R61Sfx.log (GG's set and this run's takes), R60Sfx.log, SoundCues.id_log (the data sounds), the boss's moments
## (Events.boss_*), written to <out>/sounds.json beside music.json. tools/r61s/boss_render.py reads both.


func _launch() -> void:
	set_process(false)
	set_physics_process(false)
	if "--flags=ship" in OS.get_cmdline_user_args():
		var lead: Dictionary = CombatConfig.section("lead")
		lead["mute_all"] = true
		lead["music_off"] = false
	var k: Node = Node.new()
	k.set_script(load("res://tools/r61s/boss_render.gd"))
	k.set(&"keeper", true)
	k.name = "SeamKeeper"
	get_tree().root.add_child.call_deferred(k)
	F2Tunables.persist = false
	var d: Node = Node.new()
	d.set_script(load("res://tools/bots/walkthrough.gd"))
	d.set(&"driver", true)
	d.name = "Walkthrough"
	get_tree().root.add_child.call_deferred(d)


var _heard: Array[Dictionary] = []
var _seen: Dictionary = {}
var _t0: int = -1


func _physics_process(d: float) -> void:
	if keeper:
		if _t0 < 0:
			_t0 = Engine.get_physics_frames()
		_tail(R61Sfx.log, "r61")
		_tail(R60Sfx.log, "r60")
		_tail(SoundCues.id_log, "data")
		var fr: int = Engine.get_physics_frames() - _t0
		if fr % 6 == 0:
			var i: int = AudioServer.get_bus_index(&"SFX")
			_buses.append([snappedf(float(fr) / 60.0, 0.01), snappedf(AudioServer.get_bus_volume_db(i), 0.1) if i >= 0 else 0.0, snappedf(Engine.time_scale, 0.01)])
	super._physics_process(d)


var _buses: Array = []  ## [s, SFX bus dB, time_scale] every 6 ticks


func _tail(arr: Array, layer: String) -> void:
	var t: int = Engine.get_physics_frames()
	var i: int = arr.size() - 1
	while i >= 0:
		var e: Dictionary = arr[i] as Dictionary
		var tk: int = int(e.get("tick", 0))
		if tk < t - 2:
			break
		var key: String = "%s|%s|%d|%s" % [layer, String(e.get("id", "")), tk, str(e.get("went", ""))]
		if not _seen.has(key):
			_seen[key] = true
			_heard.append({"s": snappedf(float(tk - _t0) / 60.0, 0.01), "layer": layer, "id": String(e.get("id", "")), "kind": String(e.get("kind", "")),
				"what": String(e.get("what", "")), "went": bool(e.get("went", true))})
		i -= 1


func _write() -> void:
	super._write()
	_heard.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["s"]) < float(b["s"]))
	var f: FileAccess = FileAccess.open(out_dir.path_join("sounds.json"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"sounds": _heard, "r61_sfx": R61Scope.sfx(), "sfx_bus": _buses}, " "))
		f.close()
