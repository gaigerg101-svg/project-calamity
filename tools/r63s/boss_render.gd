extends "res://tools/r61s/boss_render.gd"
## Run 63 lane S (the add-on's proof): Run 61's boss render (Movie Maker: the audio goes to the file, never the speakers; the Music bus recorded
## in the same mix) + R63Sfx.log (GG's el63 set, layer "r63") in <out>/sounds.json. tools/r63s/boss_render.py reads it.


func _launch() -> void:
	set_process(false)
	set_physics_process(false)
	if "--flags=ship" in OS.get_cmdline_user_args():
		var lead: Dictionary = CombatConfig.section("lead")
		lead["mute_all"] = true
		lead["music_off"] = false
	var k: Node = Node.new()
	k.set_script(load("res://tools/r63s/boss_render.gd"))
	k.set(&"keeper", true)
	k.name = "SeamKeeper"
	get_tree().root.add_child.call_deferred(k)
	F2Tunables.persist = false
	var d: Node = Node.new()
	d.set_script(load("res://tools/bots/walkthrough.gd"))
	d.set(&"driver", true)
	d.name = "Walkthrough"
	get_tree().root.add_child.call_deferred(d)


func _physics_process(d: float) -> void:
	if keeper and _t0 >= 0:
		_tail63()
	super._physics_process(d)


var _seen63: Dictionary = {}


func _tail63() -> void:
	var t: int = Engine.get_physics_frames()
	var i: int = R63Sfx.log.size() - 1
	while i >= 0:
		var e: Dictionary = R63Sfx.log[i] as Dictionary
		var tk: int = int(e.get("tick", 0))
		if tk < t - 2:
			break
		var key: String = "%s|%d|%s" % [String(e.get("id", "")), tk, str(e.get("went", ""))]
		if not _seen63.has(key):
			_seen63[key] = true
			_heard.append({"s": snappedf(float(tk - _t0) / 60.0, 0.01), "layer": "r63", "id": String(e.get("id", "")), "kind": String(e.get("boss", "")),
				"what": String(e.get("what", "")), "went": bool(e.get("went", true)), "why": String(e.get("why", ""))})
		i -= 1
