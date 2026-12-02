extends Node
## Run 45 W: the float check (docs/goal45/ITER_W.md row 2). Loads a room scene, walks its chunk stream along x, and at every stop reads each NEW enemy and each prop in group &"float_checked":
##   mode stand  the feet (the drawing's lowest opaque row) rest on a collider within 2 px, else FAIL "N px over the floor" (a spawn 3-6 px up that drops is a WARN)
##   mode perch  (a bird that starts on its home perch, RotCrow) the same, and there MUST be a collider: the crow on air is the FAIL GG screenshotted
##   mode hang   (HangingHusk) a collider within 2 px of the drawing's top row (the cord's end), and the anchor prop must be itself held (float_anchor_supported())
##   mode fly    passes (a wisp, a moth, a kite: data `flies` true, or tools/r45w/float_rules.json classes)
## Rules: data/enemies/<id>.json `float_mode` (a W/M override) > `flies` true = fly > the class table in float_rules.json > stand.
##   python tools/godot_slot.py --timeout 300 -- --headless --path . res://tools/r45w/float_check.tscn -- --scene=res://rooms/snow/trail.tscn --out=<abs json> [--step=320] [--census=1]
## The python wrapper tools/r45w/float_check.py runs the Forest, Snow and Wasteland rooms and prints one GREEN / RED line. Exit code 1 on any FAIL.

const SETTLE_F: int = 8
const RULES_PATH: String = "res://tools/r45w/float_rules.json"

var out: String = ""
var scene_path: String = ""
var step_x: float = 320.0
var census_on: bool = false
var kit: String = "weapon,parry,dash,double_jump,grapple"
var _room: Node = null
var _xs: Array[float] = []
var _i: int = 0
var _f: int = 0
var _hero_y: float = INF
var _seen: Dictionary = {}
var _rules: Dictionary = {}
var checked: int = 0
var fails: Array[String] = []
var warns: Array[String] = []
var census: Array[String] = []
var rows_log: Array[String] = []  ## every body read: mode, label, place (the proof that the hive and the crows were reached)
var _done: bool = false
var _enc: Node = null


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
		elif a.begins_with("--step="):
			step_x = float(a.substr(7))
		elif a.begins_with("--census="):
			census_on = a.substr(9) == "1"
		elif a.begins_with("--kit="):
			kit = a.substr(6)
	if FileAccess.file_exists(RULES_PATH):
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(RULES_PATH))
		if v is Dictionary:
			_rules = v
	await get_tree().process_frame
	HeroHud.card_seen = true
	Kit.force_active = 1
	Kit.reset_story()
	for k: String in kit.split(",", false):
		Kit.unlock(StringName(k))
	WastelandRoom.register_f2()
	var sc: Node = (load(scene_path) as PackedScene).instantiate()
	get_tree().root.add_child(sc)
	get_tree().current_scene = sc
	_room = sc


func _physics_process(_d: float) -> void:
	if _done or _room == null or not is_instance_valid(_room):
		return
	var h: Hero = _room.get("hero") as Hero
	if h == null:
		return
	h.invulnerable = true
	var st: Variant = _room.get("stream")
	if _xs.is_empty():
		_hero_y = h.global_position.y
		if st != null and not (st as AreaStream).chunks.is_empty():
			var ch: Array[Dictionary] = (st as AreaStream).chunks
			var x0: float = float(ch[0].get("x0", 0.0))
			var x1: float = float(ch[ch.size() - 1].get("x1", 0.0))
			var x: float = x0 + 40.0
			while x < x1:
				_xs.append(x)
				x += step_x
			_xs.append(x1 - 40.0)
		else:
			_xs.append(h.global_position.x)
	if _i >= _xs.size():
		_finish()
		return
	_f += 1
	h.global_position = Vector2(_xs[_i], _hero_y)
	h.velocity = Vector2.ZERO
	if _f == 1:
		if st != null:
			(st as AreaStream).warm(_xs[_i])
			(st as AreaStream).step(_xs[_i])
		var cm: Variant = _room.get("cam")
		if cm != null:
			(cm as PixelCamera).reset()
		_spawn_wave_probes()
	elif _f == SETTLE_F:
		_scan(_xs[_i])
	elif _f == SETTLE_F + 1:
		for n: Node in get_tree().get_nodes_in_group(&"enemies"):
			if n.has_meta(&"float_probe"):
				n.queue_free()  # a probe has been read: it is not part of the room
	elif _f > SETTLE_F + 1:
		_f = 0
		_i += 1


## The Deep Forest keeps its later waves in rooms/forest/deep_encounters.json (a locked arena: the gate closes, each wave enters by drop or burrow and ends at its row). A wave 1+ enemy is not
## in the room until the fight, so it is placed at its row (chunk x0 + x, y or the floor) for the settle frames and read like any other body, then freed.
func _spawn_wave_probes() -> void:
	if _enc == null:
		for c: Node in _room.get_children():
			var s: Script = c.get_script() as Script
			if s != null and String(s.get_global_name()) == "DeepEncounters":
				_enc = c
	if _enc == null:
		return
	var st: Variant = _room.get("stream")
	var rd: Dictionary = _room.get("rd") as Dictionary
	var fy: float = float(rd.get("floor_y", 320.0))
	for e: Dictionary in (_enc.get("encs") as Array):
		var ci: int = int((_enc.get("_chunk_index") as Dictionary).get(String(e.get("chunk", "")), -1))
		if st == null or not (st as AreaStream).live.has(ci):
			continue
		var waves: Array = e.get("waves", []) as Array
		for w: int in range(1, waves.size()):
			var list: Array = waves[w] as Array
			for k: int in list.size():
				var key: String = "probe:%s:%d:%d" % [String(e.get("id", "")), w, k]
				if _seen.has(key):
					continue
				_seen[key] = true
				var row: Dictionary = list[k] as Dictionary
				var en: IchorEnemy = (load(String(row["scene"])) as PackedScene).instantiate() as IchorEnemy
				if en == null:
					continue
				en.set_meta(&"float_probe", "%s wave %d #%d" % [String(e.get("id", "")), w, k])
				en.position = Vector2(float(e["x0"]) + float(row.get("x", 0.0)), float(row.get("y", fy)))
				_enc.add_child(en)


func _space() -> PhysicsDirectSpaceState2D:
	return (_room as Node2D).get_world_2d().direct_space_state


func _mode_of(e: IchorEnemy) -> StringName:
	if e.data.has("float_mode"):
		return StringName(String(e.data["float_mode"]))
	var cls: String = ""
	var sc: Script = e.get_script() as Script
	if sc != null:
		cls = String(sc.get_global_name())
	var classes: Dictionary = _rules.get("classes", {}) as Dictionary
	if classes.has(cls):
		return StringName(String(classes[cls]))
	if bool(e.data.get("flies", false)):
		return &"fly"
	return &"stand"


func _scan(x: float) -> void:
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e: IchorEnemy = n as IchorEnemy
		if e == null or e.dead or _seen.has(e.get_instance_id()):
			continue
		if not _ground_in(e.global_position.x):
			continue  # placed one screen ahead of its chunk (the ground is not streamed in yet): read it at a later stop, never as a float
		if absf(e.velocity.y) > 30.0 and _mode_of(e) != &"fly":
			continue  # in a fall (a walker over a pit, a plate that is not there yet): read it when it rests, never as a float
		_seen[e.get_instance_id()] = true
		_check_enemy(e)
	for n2: Node in get_tree().get_nodes_in_group(&"float_checked"):
		if _seen.has(n2.get_instance_id()) or not n2.has_method(&"float_sprite"):
			continue
		if not _ground_in((n2 as Node2D).global_position.x):
			continue
		_seen[n2.get_instance_id()] = true
		var s: Sprite2D = n2.call(&"float_sprite") as Sprite2D
		var m: StringName = StringName(String(n2.call(&"float_mode"))) if n2.has_method(&"float_mode") else &"stand"
		if m == &"anchored":
			checked += 1
			rows_log.append("prop %s at (%d, %d) [anchored]" % [n2.name, roundi((n2 as Node2D).global_position.x), roundi((n2 as Node2D).global_position.y)])
			if not bool(n2.call(&"float_anchor_supported")):
				fails.append("FLOAT prop %s at (%d, %d) is anchored to nothing: its root joins no trunk (the data row says trunk false)" % [n2.name, roundi((n2 as Node2D).global_position.x), roundi((n2 as Node2D).global_position.y)])
			continue
		_judge(String(n2.name), "prop", s, m, (n2 as Node2D).global_position)
	for n3: Node in get_tree().get_nodes_in_group(&"grapple_ring"):  # a hook ring hangs from something drawn: a chain / rope / arm / post whose anchor a collider holds (RingHangers)
		var rr: Node2D = n3 as Node2D
		if rr == null or _seen.has(rr.get_instance_id()) or not RingHangers._is_ours(rr) or not _ground_in(rr.global_position.x):
			continue
		_seen[rr.get_instance_id()] = true
		checked += 1
		var hg: RingHangers = _room.get_node_or_null(^"RingHangers") as RingHangers
		var rw: String = "ring at (%d, %d)" % [roundi(rr.global_position.x), roundi(rr.global_position.y)]
		rows_log.append(rw + " [hang]")
		if hg == null:
			fails.append("FLOAT %s: the room has no RingHangers (F2 R45 POWER TEACH off?)" % rw)
		elif not hg.ensure(rr):
			fails.append("FLOAT %s: nothing within reach holds it (no overhang, no wall on either side, no ground for a post)" % rw)
		if hg != null:
			var pl: Dictionary = hg.plan_of(rr)  # the audit reads the kind: a lone post in open sky is what the lead wants moved (docs/goal45/ITER_W.md SNOW AUDIT)
			if not pl.is_empty():
				var extra: String = ""
				if String(pl["kind"]) == "post" and pl.has("base"):
					extra = " mast %d px" % roundi((pl["base"] as Vector2).y - rr.global_position.y)
				rows_log[rows_log.size() - 1] = "%s [hang:%s%s]" % [rw, String(pl["kind"]), extra]
	var r46: Variant = _room.get("rings")  # Run 46 R (one hook): the frozen shaft's rings hang on their own drawn chains (Ring46): each chain's top must sit in a collider
	if r46 is Dictionary:
		_check_rings46(r46 as Dictionary)
	if census_on:
		_census(x)


## Run 46 R: every ring of the frozen shaft (live or waiting for its phase) hangs from its chain's top: a solid or plank within 2 px of it, or a FLOAT.
func _check_rings46(rs: Dictionary) -> void:
	var q: PhysicsPointQueryParameters2D = PhysicsPointQueryParameters2D.new()
	q.collide_with_bodies = true
	q.collision_mask = Actor.L_WORLD | Actor.L_ONEWAY
	for k: Variant in rs.keys():
		var r: Node2D = rs[k] as Node2D
		if r == null or _seen.has(r.get_instance_id()):
			continue
		_seen[r.get_instance_id()] = true
		checked += 1
		var pv: Vector2 = r.get(&"pivot") as Vector2
		var top: Vector2 = pv if pv != Vector2.INF else Vector2(r.global_position.x, float(r.get(&"top_y")))
		var hit: bool = false
		for dy: int in [-2, -1, 0, 1, 2]:
			q.position = top + Vector2(0.0, float(dy))
			if not _space().intersect_point(q, 1).is_empty():
				hit = true
				break
		var rw: String = "ring46 %s at (%d, %d), chain top (%d, %d)" % [String(k), roundi(r.global_position.x), roundi(r.global_position.y), roundi(top.x), roundi(top.y)]
		rows_log.append(rw + " [hang:chain]")
		if not hit:
			fails.append("FLOAT %s: its chain's top is on nothing" % rw)


## Is the chunk holding world x streamed in (its solids exist)? Rooms without a stream are one piece: always.
func _ground_in(x: float) -> bool:
	var st: Variant = _room.get("stream")
	if st == null or (st as AreaStream).chunks.is_empty():
		return true
	var s: AreaStream = st as AreaStream
	return s.live.has(s.index_at(x))


func _check_enemy(e: IchorEnemy) -> void:
	var m: StringName = _mode_of(e)
	var label: String = String(e.enemy_id) if e.enemy_id != &"" else String(e.name)
	if e.has_meta(&"float_probe"):
		label += " (" + String(e.get_meta(&"float_probe")) + ")"
	_judge(label, "enemy", e.body_sprite, m, e.global_position)


func _judge(label: String, kind: String, s: Sprite2D, mode: StringName, at: Vector2) -> void:
	checked += 1
	var where: String = "%s %s at (%d, %d)" % [kind, label, roundi(at.x), roundi(at.y)]
	rows_log.append("%s [%s]" % [where, mode])
	if mode == &"fly":
		return
	var r: Dictionary = FloatProbe.rows(s)
	if r.is_empty():
		warns.append("%s: its drawing could not be read (no opaque pixel), not checked" % where)
		return
	if mode == &"hang":
		var hg: Dictionary = FloatProbe.hangs(_space(), r)
		if not bool(hg["ok"]):
			fails.append("FLOAT %s hangs from nothing: no collider within 2 px of its top row (y %d)" % [where, roundi(float(r["top_y"]))])
		elif not bool(hg["anchor_supported"]):
			fails.append("FLOAT %s hangs from an anchor that is itself on nothing" % where)
		return
	var st: Dictionary = FloatProbe.stands(_space(), r)
	if bool(st["ok"]):
		if float(st["gap"]) < -FloatProbe.SINK_PX + 3.0:
			warns.append("%s: feet sunk %d px into the surface" % [where, roundi(-float(st["gap"]))])
		return
	var gap: float = float(st["gap"])
	if gap == INF:
		fails.append("FLOAT %s (%s): nothing under its feet for 600 px (lowest drawn row y %d)" % [where, mode, roundi(float(r["foot_y"]))])
	elif mode == &"stand" and gap <= 6.0 + FloatProbe.TOL_PX and gap > 0.0:
		warns.append("%s: spawns %d px over the floor and drops" % [where, roundi(gap)])
	elif gap < 0.0:
		warns.append("%s: surface %d px above its feet (buried)" % [where, roundi(-gap)])
	else:
		fails.append("FLOAT %s (%s): %d px over the nearest surface (lowest drawn row y %d)" % [where, mode, roundi(gap), roundi(float(r["foot_y"]))])


## Every sprite under the room that is not a chunk's painted band and not a registered body: name, texture, size, place (a list to look at, never a verdict).
func _census(_x: float) -> void:
	for n: Node in _room.find_children("*", "Sprite2D", true, false):
		var s: Sprite2D = n as Sprite2D
		if s == null or s.texture == null or not s.is_visible_in_tree() or _seen.has(s.get_instance_id()):
			continue
		_seen[s.get_instance_id()] = true
		var sz: Vector2 = s.texture.get_size()
		if sz.x > 200.0 or sz.y > 200.0 or sz.x * sz.y < 64.0:
			continue  # a painted band or a speck
		if s.get_parent() is IchorEnemy or s.is_in_group(&"hero"):
			continue
		census.append("%s | %s | %dx%d | at (%d, %d)" % [s.get_path(), s.texture.resource_path.get_file(), int(sz.x), int(sz.y), roundi(s.global_position.x), roundi(s.global_position.y)])


func _finish() -> void:
	_done = true
	var d: Dictionary = {"scene": scene_path, "stops": _xs.size(), "checked": checked, "fails": fails, "warns": warns, "census": census, "rows": rows_log}
	if out != "":
		DirAccess.make_dir_recursive_absolute(out.get_base_dir())
		var fa: FileAccess = FileAccess.open(out, FileAccess.WRITE)
		if fa != null:
			fa.store_string(JSON.stringify(d, "  "))
			fa.close()
	print("[float_check] %s: %d stops, %d checked, %d FAIL, %d warn" % [scene_path, _xs.size(), checked, fails.size(), warns.size()])
	for f: String in fails:
		print("[float_check] " + f)
	get_tree().quit(1 if not fails.is_empty() else 0)
