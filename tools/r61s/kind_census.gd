extends Node
## Run 61 lane S (N10, GG: "all enemies need some basic sound effect and sound effects for ethir attacks"): WHICH SOUND each enemy kind makes, as
## a walk fights it. Run windowed by tools/r61s/kind_census.py (a keeper + the walkthrough's own driver, as tools/r60m/render_seam.gd; --nocap).
## Every enemy event of the walk (an IchorEnemy entering tell / attack, Events.hit_feedback on it, Events.enemy_died; Rimefang's tell / strike /
## death) is matched with the sound logs of the same physics tick (+-1): SoundCues.id_log (a kind's data sound), R60Sfx.log (Run 60's family
## sounds), R53Sound.log (the Snow / Wasteland bank and material layer), R61Sfx.log (this run's own sounds). A cell with no sound = silent.
##   args after "--": the walkthrough's (--start --max --dmg --nocap --f2.*) + --secs=<s> --out=<abs dir>

var keeper: bool = false
var secs: float = 240.0
var out_dir: String = ""
var _f: int = 0
var _states: Dictionary = {}  ## instance id -> last state
var _events: Array[Dictionary] = []  ## {tick, kind, what}
var _written: bool = false
var _rime_state: StringName = &""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--secs="):
			secs = float(a.trim_prefix("--secs="))
		elif a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
	if not keeper:
		_launch()
		return
	process_physics_priority = 5000  # after every enemy's tick: the state it entered this tick is read the same tick
	Events.hit_feedback.connect(func(victim: Node, _p: Vector2, _d: int, _w: StringName) -> void:
		if victim is IchorEnemy:
			_events.append({"tick": Engine.get_physics_frames(), "kind": String((victim as IchorEnemy).enemy_id), "what": "hurt"})
		elif victim is Rimefang:
			_events.append({"tick": Engine.get_physics_frames(), "kind": "rimefang", "what": "hurt"}))
	Events.enemy_died.connect(func(enemy: Node2D, _p: Vector2, _i: int) -> void:
		if enemy is IchorEnemy:
			_events.append({"tick": Engine.get_physics_frames(), "kind": String((enemy as IchorEnemy).enemy_id), "what": "die"}))


func _launch() -> void:
	set_process(false)
	set_physics_process(false)
	var lead: Dictionary = CombatConfig.section("lead")  # the shipped flags in memory (data/config.json is never written)
	lead["mute_all"] = true
	lead["music_off"] = false
	var k: Node = Node.new()
	k.set_script(load("res://tools/r61s/kind_census.gd"))
	k.set(&"keeper", true)
	k.name = "R61SKindCensus"
	get_tree().root.add_child.call_deferred(k)
	F2Tunables.persist = false
	var d: Node = Node.new()
	d.set_script(load("res://tools/bots/walkthrough.gd"))
	d.set(&"driver", true)
	d.name = "Walkthrough"
	get_tree().root.add_child.call_deferred(d)


func _physics_process(_d: float) -> void:
	if not keeper:
		return
	_f += 1
	var t: int = Engine.get_physics_frames()
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		if not (n is IchorEnemy):
			continue
		var en: IchorEnemy = n as IchorEnemy
		var k: int = en.get_instance_id()
		var st: StringName = en.state
		var was: StringName = StringName(String(_states.get(k, "")))
		if st != was:
			_states[k] = String(st)
			if st == &"tell" or st == &"attack":
				_events.append({"tick": t, "kind": String(en.enemy_id), "what": String(st)})
	for b: Node in get_tree().get_nodes_in_group(&"bosses"):
		if b is Rimefang:
			var fsm: Variant = b.get(&"fsm")
			var cur: Variant = (fsm as Object).get(&"current") if fsm is Object else null
			var st2: StringName = StringName(String((cur as Object).get(&"name"))) if cur is Object else &""
			if st2 != _rime_state:
				_rime_state = st2
				if st2 == &"tell" or st2 == &"strike":
					_events.append({"tick": t, "kind": "rimefang", "what": "tell" if st2 == &"tell" else "attack"})
	_gather(t)
	if float(_f) >= secs * 60.0:
		_write()
		get_tree().quit()


var _heard: Array[Dictionary] = []  ## every sound of the four logs, gathered each tick (the logs themselves are capped)
var _seen_keys: Dictionary = {}


## The logs are appended in tick order and capped: read their tails each tick (ticks t-2 .. t) and keep each entry once.
func _gather(t: int) -> void:
	_tail(SoundCues.id_log, "data", t)
	_tail(R60Sfx.log, "r60", t)
	_tail(R53Sound.log, "r53", t)
	_tail(R61Sfx.log, "r61", t)


func _tail(arr: Array, layer: String, t: int) -> void:
	var i: int = arr.size() - 1
	while i >= 0:
		var e: Dictionary = arr[i] as Dictionary
		var tk: int = int(e.get("tick", 0))
		if tk < t - 2:
			break
		var key2: String = "%s|%s|%d" % [layer, String(e.get("id", "")), tk]
		if not _seen_keys.has(key2 + "|" + str(_count_same(arr, i))):
			_seen_keys[key2 + "|" + str(_count_same(arr, i))] = true
			_heard.append({"tick": tk, "id": String(e.get("id", "")), "layer": layer, "kind": String(e.get("kind", "")), "what": String(e.get("what", "")),
				"went": bool(e.get("went", true))})
		i -= 1
	return


## How many entries with the same id and tick come before index i (two identical sounds on one tick count twice).
func _count_same(arr: Array, i: int) -> int:
	var e: Dictionary = arr[i] as Dictionary
	var n: int = 0
	var j: int = i - 1
	while j >= 0:
		var o: Dictionary = arr[j] as Dictionary
		if int(o.get("tick", 0)) != int(e.get("tick", 0)):
			break
		if String(o.get("id", "")) == String(e.get("id", "")):
			n += 1
		j -= 1
	return n


func _exit_tree() -> void:
	if keeper and not _written:
		_write()


func _write() -> void:
	_written = true
	DirAccess.make_dir_recursive_absolute(out_dir)
	var rec: Dictionary = {"seconds": snappedf(float(_f) / 60.0, 0.01), "r61_sfx": R61Scope.sfx(), "r60_sfx": R60Scope.sfx(), "r53_audio": R53Scope.audio(),
		"events": _events, "sounds": _heard, "r60_dropped": R60Sfx.dropped}
	var f: FileAccess = FileAccess.open(out_dir.path_join("kinds.json"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(rec, " "))
		f.close()
