extends RefCounted
## Run 60 O (M11): the first five minutes' event probe. A walk loads it by path (`--probe=res://tools/r60o/probe.gd`) and calls tick(scene)
## each physics frame; every event is one walk note "R60O {json}" (tools/r60o/stopwatch.py reads them; tools/r60o/film.py turns a walk into
## events.jsonl with t = seconds since the NEW GAME press). The same events as the lead's baseline probe (room, gate, t58, line, control) plus
## hits by kind, parries, Desire's waking, the pick, max mana, the goal plate and the first enemy hit's feel. It reads, never drives.

var walk: Node = null
var _room: int = -2
var _open: int = 0
var _t58: String = ""
var _line: String = ""
var _ctrl: bool = false
var _waking: bool = false
var _picked: String = ""
var _mana_max: float = -1.0
var _mana_seen: float = -1.0
var _mana_f: int = 0
var _goal: String = ""
var _first: Dictionary = {}
var _trainers: Dictionary = {}  ## instance id -> true (struck connected)
var _feel: Dictionary = {}  ## the first enemy hit's per-tick read
var _feel_f: int = -1
var _f: int = 0


func attach(w: Node) -> void:
	walk = w
	Events.hit_landed.connect(_on_hit)
	Events.parried.connect(_on_parried)
	Events.hero_hurt.connect(_on_hurt)
	Events.camera_shake.connect(_on_shake)
	w.get_tree().node_added.connect(_on_node_added)


func note(d: Dictionary) -> void:
	if walk != null and walk.has_method(&"_note"):
		walk.call(&"_note", "R60O " + JSON.stringify(d))


func _kind(v: Node) -> String:
	if v == null:
		return "other"
	if v.is_in_group(&"r58t_trainer"):
		return "target"
	if v is SerenSpar:
		return "seren"
	if v.is_in_group(&"enemies") or v.is_in_group(&"enemy") or v is IchorEnemy:
		return "enemy"
	return "other"


func _on_hit(attacker: Node, victim: Node, _pos: Vector2, damage: int) -> void:
	if attacker == null or not attacker.is_in_group(&"hero"):
		return
	var k: String = _kind(victim)
	if not _first.has("hit_" + k):
		_first["hit_" + k] = true
		note({"ev": "hit", "kind": k, "victim": String(victim.name) if victim != null else "", "damage": damage})
		if k == "enemy" and _feel_f < 0 and victim is Node2D:
			_feel_start(victim as Node2D)


func _on_struck(_by: Node, id: String) -> void:
	if not _first.has("hit_target"):
		_first["hit_target"] = true
		note({"ev": "hit", "kind": "target", "victim": id})


func _on_parried(_victim: Node, _hit: HitInfo, perfect: bool) -> void:
	note({"ev": "danger", "kind": "parry", "answered": 1, "how": "parry", "perfect": int(perfect)})


func _on_hurt(_pos: Vector2, damage: int) -> void:
	note({"ev": "hurt", "damage": damage, "room": _room_id()})


func _room_id() -> String:
	var scene: Node = walk.get_tree().current_scene if walk != null else null
	if scene == null or scene.get(&"lessons") == null:
		return ""
	var ls: Object = scene.get(&"lessons")
	return str(ls.call(&"room_id", int(scene.get(&"cur_room"))))


var _last_us: int = 0


func tick(scene: Node) -> void:
	_f += 1
	var now: int = Time.get_ticks_usec()
	if _last_us > 0 and now - _last_us > 50000:  # U10: a frame over 50 ms, with where it fell (the scene's own tick when it has one)
		note({"ev": "slow", "ms": snappedf(float(now - _last_us) / 1000.0, 0.1), "ctx": str(walk.get(&"ctx")), "scene_f": int(scene.get(&"f")) if scene != null and scene.get(&"f") != null else -1})
	_last_us = now
	if scene == null:
		return
	_stills()
	if scene.get(&"room_open_f") != null:
		var lessons: Object = scene.get(&"lessons")
		var cr: int = int(scene.get(&"cur_room"))
		if cr != _room:
			_room = cr
			note({"ev": "scene", "id": "lesson:" + (str(lessons.call(&"room_id", cr)) if lessons != null and cr >= 0 else str(cr))})
			for n: Node in walk.get_tree().get_nodes_in_group(&"r58t_trainer"):
				var iid: int = n.get_instance_id()
				if not _trainers.has(iid) and n.has_signal(&"struck"):
					_trainers[iid] = true
					n.connect(&"struck", _on_struck.bind(str(n.get_meta(&"id", n.name))))
		var ro: Array = scene.get(&"room_open_f")
		while _open < ro.size() and int(ro[_open]) >= 0:
			note({"ev": "gate_open", "room": str(lessons.call(&"room_id", _open)) if lessons != null else str(_open)})
			_open += 1
		var t58s: String = str(scene.get(&"t58"))
		if t58s != _t58:
			_t58 = t58s
			note({"ev": "t58", "id": t58s})
			if t58s == "spar":
				note({"ev": "spar_start"})
	if scene.get(&"r57_waking") != null and bool(scene.get(&"r57_waking")) and not _waking:
		_waking = true
		note({"ev": "wow", "what": "Desire wakes (r57_waking)"})
	if String(Story.picked) != _picked:
		_picked = String(Story.picked)
		if _picked != "":
			note({"ev": "pick", "class": _picked})
	var cur: String = ""
	if StoryLines.busy() and StoryLines.current != null and is_instance_valid(StoryLines.current):
		cur = String(StoryLines.current.id)
	if cur != _line:
		if _line != "":
			note({"ev": "line_done", "id": _line})
		if cur != "":
			note({"ev": "line_shown", "id": cur})
		_line = cur
	var h: Hero = walk.get_tree().get_first_node_in_group(&"hero") as Hero
	var cut: bool = bool(walk.call(&"_cutscene")) if walk.has_method(&"_cutscene") else false
	if Story.step == &"training" and h != null:
		cut = h.input.is_locked() or (scene.get(&"r57_waking") == true and scene.get(&"r57_woke") != true)  # the yard is played (the walk calls it a cutscene); the waking is not
	var ctrl: bool = h != null and cur == "" and not cut and h.is_physics_processing()
	if ctrl != _ctrl:
		_ctrl = ctrl
		note({"ev": "control", "on": int(ctrl)})
	if h != null and h.combat != null:
		if h.combat.mana_max != _mana_seen:
			_mana_seen = h.combat.mana_max
			_mana_f = 0
		_mana_f += 1
		if _mana_f == 30 and _mana_seen != _mana_max:  # a max that stands half a second (a scene's first-tick set-up is not a flip)
			_mana_max = _mana_seen
			note({"ev": "mana_max", "v": _mana_max})
	var g: String = ""
	for n: Node in walk.get_tree().get_nodes_in_group(&"r60o_goal"):
		if (n is CanvasItem and (n as CanvasItem).is_visible_in_tree()) or (n is CanvasLayer and (n as CanvasLayer).visible):
			g = str(n.get_meta(&"text", "goal"))
	if g != _goal:
		_goal = g
		note({"ev": "goal" if g != "" else "goal_clear", "text": g})
	for n: Node in walk.get_tree().get_nodes_in_group(&"r60_thrall_step"):
		var k: int = n.get_instance_id()
		var was: Array = _thr.get(k, [0, 0]) as Array
		var dd: int = int(n.get_meta(&"dodges", 0))
		var lh: int = int(n.get_meta(&"lunge_hits", 0))
		if dd > int(was[0]):
			note({"ev": "danger", "kind": "thrall_lunge", "answered": 1, "how": str(n.get_meta(&"dodge_how", "?"))})
		if lh > int(was[1]):
			note({"ev": "danger", "kind": "thrall_lunge", "answered": 0, "how": "hurt (the JUMP caps shown)"})
		_thr[k] = [dd, lh]
	if _feel_f >= 0:
		_feel_tick(h)
	# the walked route in the Forest's first rooms (the way-lights' points): his feet every 20 ticks while he stands on a floor
	var cx: String = str(walk.get(&"ctx"))
	if h != null and cx.begins_with("forest:s") and _f % 20 == 0 and h.is_on_floor():
		note({"ev": "path", "ctx": cx, "x": roundi(h.global_position.x), "y": roundi(h.global_position.y)})


# ------------------------------------------------------------------ M8: the first enemy hit, read per tick for 12 ticks
func _feel_start(v: Node2D) -> void:
	_feel_f = 0
	_shake = 0
	_fx_new = 1 if Engine.get_physics_frames() - _fx_frame <= 1 else 0
	var cam: Camera2D = walk.get_viewport().get_camera_2d()
	_feel = {"v": v, "x0": v.global_position.x, "cam0": cam.get_screen_center_position() if cam != null else Vector2.ZERO, "hitstop": 0, "flash": 0, "knock": 0.0, "cam": 0.0, "fx0": _fx_count(), "spark": 0, "hero_v0": 0.0}
	var h: Hero = walk.get_tree().get_first_node_in_group(&"hero") as Hero
	if h != null:
		_feel["hero_v0"] = absf(h.velocity.x)


var _shake: int = 0
var _fx_new: int = 0
var _thr: Dictionary = {}  ## thrall step instance id -> [dodges, lunge_hits] already noted


func _on_shake(px: int, _frames: int) -> void:
	_shake = maxi(_shake, px)


var _fx_frame: int = -10


func _on_node_added(n: Node) -> void:
	var sp: String = (n.get_script() as Script).resource_path if n.get_script() != null else ""
	if sp.contains("fx") or sp.contains("spark") or sp.contains("burst") or n is GPUParticles2D or n is CPUParticles2D or n is AnimatedSprite2D:
		_fx_new += 1
		_fx_frame = Engine.get_physics_frames()  # the impact spark spawns BEFORE hit_landed is emitted (MoveRunner._impact): remember its frame


func _fx_count() -> int:
	var fx: Node = walk.get_tree().root.find_child("Effects", true, false)
	return fx.get_child_count() if fx != null else 0


func _feel_tick(h: Hero) -> void:
	_feel_f += 1
	var v: Node2D = _feel.get("v", null) as Node2D
	if v == null or not is_instance_valid(v):
		_feel_end(h)
		return
	if &"hitstop_f" in v and int(v.get(&"hitstop_f")) > 0:
		_feel["hitstop"] = int(_feel["hitstop"]) + 1
	for row: Dictionary in HitFeedback.log.slice(maxi(0, HitFeedback.log.size() - 4)):
		if str(row.get("victim", "")) == String(v.name):
			_feel["hitstop"] = maxi(int(_feel["hitstop"]), int(row.get("freeze", 0)))
			if int(row.get("flash", 0)) > 0:
				_feel["flash"] = 1
	var spr: CanvasItem = v.get(&"sprite") as CanvasItem if &"sprite" in v else null
	if (spr != null and spr.modulate.r > 1.2) or (v is CanvasItem and (v as CanvasItem).modulate.r > 1.2) or (&"flash_f" in v and int(v.get(&"flash_f")) > 0):
		_feel["flash"] = 1
	_feel["knock"] = maxf(float(_feel["knock"]), absf(v.global_position.x - float(_feel["x0"])))
	var cam: Camera2D = walk.get_viewport().get_camera_2d()
	if cam != null:
		_feel["cam"] = maxf(float(_feel["cam"]), maxf(cam.offset.length(), float(_shake)))  # the nudge (shake) only: the follow is not a nudge
	if _fx_count() > int(_feel["fx0"]) or _fx_new > 0:
		_feel["spark"] = 1
	if _feel_f >= 12:
		_feel_end(h)


func _feel_end(h: Hero) -> void:
	note({"ev": "hitfeel", "flash": _feel.get("flash", 0), "hitstop": _feel.get("hitstop", 0), "spark": _feel.get("spark", 0), "knock_px": snappedf(float(_feel.get("knock", 0.0)), 0.1), "cam_px": snappedf(float(_feel.get("cam", 0.0)), 0.1), "hero_slowed": 0 if h == null else int(absf(h.velocity.x) < float(_feel.get("hero_v0", 0.0)) * 0.5 and float(_feel.get("hero_v0", 0.0)) > 40.0)})
	_feel_f = -1
	_feel.clear()


# ------------------------------------------------------------------ the film's stills: every 2 s from the NEW GAME press, screen colours (sRGB)
var _t0: int = -1
var _still_dir: String = ""


func _stills() -> void:
	if _t0 < 0:
		if str(walk.get(&"ctx")) == "title:name":
			_t0 = _f
			_still_dir = str(walk.get(&"out_dir")).path_join("o_stills")
			DirAccess.make_dir_recursive_absolute(_still_dir)
		return
	var k: int = _f - _t0
	if k % 120 != 0 or k > 336 * 60:
		return
	RenderingServer.force_draw()
	var img: Image = walk.get_viewport().get_texture().get_image()
	if img == null:
		return
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()  # the 2D buffer is linear (Run 59 rule 2)
	img.convert(Image.FORMAT_RGB8)
	img.save_jpg(_still_dir.path_join("t%04d_%s.jpg" % [k / 60, str(walk.get(&"ctx")).replace(":", "-")]), 0.88)
