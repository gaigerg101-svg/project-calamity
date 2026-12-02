class_name DesireFall
extends RefCounted
## Run 16 lane A, Session 4: the Fall on the brain (the finale's `fall` phase), with no Run 15 picker left in it: how it plans between blows in
## free fall (`idle`) and what its body does on each tick of the Plunge, the Broken Wing, the Shard Ring, the Hurl, the Sky Lance and the Clash
## (`events`; docs/design/DESIRE_FIGHT.md 3.3, rules F15-F19). WHEN is the contract's (data/bosses/desire_moves.json, resolved into `d.mv`);
## DesireFinale owns the state. Lane E owns the fall's movement, footholds and camera: nothing here touches them.
## Like every blow of the contract, a body blow's travel runs one tick ahead of its hit ticks.

const SHARD_LOCK_F: int = 8  ## each shard's aim is fixed this long before it leaves, and it glints for those ticks
const SHARD_GLINT: Color = Color(2.4, 2.2, 1.6, 1.0)


## Between blows in the fall: it drifts beside him (Run 15's drift, unchanged), waits out its link or its breath, plans, and goes when it is in
## the frame and in the move's band (F8). The Clash is forced once at half health, the Rain of Shards once at a fifth.
static func idle(d: DesireFinale) -> void:
	var hero: Hero = d.hero
	var brain: DesireBrain = d.brain
	d._face_hero()
	if not F2Tunables.get_b(&"desire_ai", true):
		d._play_loop(&"idle")
		return
	if d.fall_open_left > 0:  # Run 17 A: the opening: it falls beside him, nothing attacks, he steers
		d.fall_open_left -= 1
		d._fall_move(float((DesireMoves.finale_json().get("fall", {}) as Dictionary).get("move_px_f", 2)))
		d._play_loop(&"fall_idle" if d.visual.has_anim(&"fall_idle") else &"idle")  # lane B's falling loop: hair and cape blown up
		return
	d._fall_move(float((DesireMoves.finale_json().get("fall", {}) as Dictionary).get("move_px_f", 2)))
	d._play_loop(&"fall_idle" if d.visual.has_anim(&"fall_idle") else &"drift")  # Run 17: lane B's falling loop between its blows too (hair and cape blown up)
	var mid_string: bool = not brain.plan.is_empty() and bool(brain.plan[0].get("in_string", false))
	if d.gap_f > 0 or (brain.mercy() and not mid_string):
		d.gap_f = maxi(0, d.gap_f - 1)
		return
	if d.forced_next != &"" or (not d.forced_queue.is_empty() and brain.plan.is_empty()):  # tests and tapes
		var fid: StringName = d.forced_next if d.forced_next != &"" else d.forced_queue.pop_front()
		d.forced_next = &""
		brain.record(DesireMoves.base_of(fid), d.hp_ratio())
		brain.plan.clear()
		if (DesireMoves.move_json(fid).get("sequence", []) as Array).is_empty():
			brain.plan.append({"move": fid, "link": 0, "in_string": false, "cut": -1})
			brain.place_f = 0
		else:
			d._plan_sequence(fid)
	var c: Dictionary = DesireMoves.brain_json()
	var sp: Dictionary = (c.get("setpiece", {}) as Dictionary).get("fall", {}) as Dictionary
	var sp_id: StringName = StringName(String(sp.get("id", "")))
	if not d.gifts_forced and brain.plan.is_empty() and DesireMoves.built(sp_id) and d.hp_ratio() <= float(sp.get("at", 0.5)):
		d.gifts_forced = true  # the Clash, forced once at half health
		brain.record(sp_id, d.hp_ratio())
		brain.plan.append({"move": sp_id, "link": 0, "in_string": false, "cut": -1})
		brain.place_f = 0
	var dp: Dictionary = (c.get("desperation", {}) as Dictionary).get("fall", {}) as Dictionary
	if d.gifts_forced and not d.starved and brain.plan.is_empty() and not dp.is_empty() and d.hp_ratio() <= float(dp.get("at", 0.2)) and DesireMoves.built(&"shards"):
		d.starved = true  # the Rain of Shards, once at a fifth of its health: two Shard Rings back to back, then it hangs open
		brain.record(&"shards", d.hp_ratio())
		brain.plan.append({"move": &"shards", "link": 0, "in_string": false, "cut": 8})
		brain.plan.append({"move": &"shards", "link": 8, "in_string": true, "cut": -1, "rec": int(DesireMoves.move_json(&"rain_of_shards").get("recovery_ticks", 90))})
		brain.place_f = 0
	if not brain.plan.is_empty() and bool(brain.plan[0].get("in_string", false)):
		var step: Dictionary = brain.plan.pop_front()  # a later hit of a string: from where it is
		d._start_move(StringName(String(step["move"])), int(step.get("cut", -1)), int(step.get("rec", -1)))
		return
	var dist: float = absf(hero.global_position.x - d.global_position.x)
	if brain.plan.is_empty():
		var wall: float = minf(hero.global_position.x - d.bounds.x, d.bounds.y - hero.global_position.x) + 40.0
		brain.make_plan(d.hp_ratio(), brain.situation(dist, hero.global_position.y - (d.global_position.y - 40.0), wall))
		if brain.plan.is_empty():
			d.gap_f = 20
			return
	var id: StringName = StringName(String(brain.plan[0]["move"]))
	var band: Vector2 = brain.band_of(id)
	brain.place_f += 1
	# F8: a tell starts only when it is in the frame; in its band, or after a second of drifting toward it
	if d.in_frame() and ((dist >= band.x and dist <= band.y) or brain.place_f > 60):
		var first: Dictionary = brain.plan.pop_front()
		d._start_move(id, int(first.get("cut", -1)), int(first.get("rec", -1)))


## True when `base` is one of the Fall's moves and its tick was handled.
static func events(d: DesireFinale, base: StringName, f: int) -> bool:
	match base:
		&"plunge":
			_plunge(d, f)
		&"scythe_air":
			_scythe_air(d, f)
		&"shards":
			_shards(d, f)
		&"hurl":
			_hurl(d, f)
		&"lance":
			_lance(d, f)
		&"grab":
			_grab(d, f)
		_:
			return false
	return true


static func _hz(d: DesireFinale) -> Dictionary:
	var a: Array = d.mv.get("hazards", []) as Array
	return (a[0] as Dictionary) if not a.is_empty() else {}


static func _clamp_y(d: DesireFinale, y: float) -> float:
	return clampf(y, d.box.position.y + 196.0, d.box.end.y - 60.0)  # its head and wings stay clear of the boss bar (Run 15's rule)


## The Plunge: the Snatch in free fall. It coils above and to one side of him; at the lock its line is fixed (through his chest, 60 px past, 340 at
## most); it throws itself along it on the hit ticks. Gold: parry it, or dash across its line.
static func _plunge(d: DesireFinale, f: int) -> void:
	var mv: Dictionary = d.mv
	var mo: Dictionary = mv["motion"] as Dictionary
	var hero: Hero = d.hero
	var lock: int = int(mv["aim_lock"])
	var hit_on: int = int(mv["hit_on"])
	var hit_off: int = int(mv["hit_off"])
	if f < lock and hero != null:
		d._face_hero()
		d.runner.facing = d.facing
		var side: float = 1.0 if d._fx >= hero.global_position.x else -1.0
		var across: float = clampf(absf(d._fx - hero.global_position.x), 150.0, 260.0)
		# it makes its room fast (6 px a tick): a hero who stays on it must not be inside its body when it launches (the pilot: 5 parries failed at 16-52 px)
		d._fx = move_toward(d._fx, clampf(hero.global_position.x + side * across, d.bounds.x, d.bounds.y), 6.0)
		d._fy = move_toward(d._fy, _clamp_y(d, hero.global_position.y - 60.0), 3.0)
	if f == lock and hero != null:
		var from: Vector2 = Vector2(d._fx, d._fy)
		var aim: Vector2 = hero.global_position + Vector2(0.0, 5.0)  # its blow (16-72 px ahead, 8-50 px over its feet) crosses his chest
		var line: Vector2 = aim - from
		var reach: float = minf(line.length() + float(mo.get("overshoot_px", 60)), float(mo.get("max_travel_px", 340)))
		var to: Vector2 = from + (line.normalized() if line.length() > 1.0 else Vector2(float(d.facing), 0.0)) * reach
		mv["aim"] = aim
		mv["step"] = (to - from) / float(maxi(1, hit_off - hit_on))
		d.facing = 1 if to.x >= from.x else -1
		d.runner.facing = d.facing
		d.visual.set_flipped(d.facing < 0)
	if f >= hit_on - 1 and f < hit_off - 1 and mv.has("step"):
		var st: Vector2 = mv["step"]
		d._fx = clampf(d._fx + st.x, d.bounds.x, d.bounds.y)
		d._fy = clampf(d._fy + st.y, d.box.position.y + 100.0, d.box.end.y - 20.0)


## The Broken Wing: the Scythe in free fall. It comes level with him, side-on; at the lock its height and its side are fixed; it cuts flat across
## the box. Red: rise or drop out of its height.
static func _scythe_air(d: DesireFinale, f: int) -> void:
	var mv: Dictionary = d.mv
	var mo: Dictionary = mv["motion"] as Dictionary
	var hero: Hero = d.hero
	var lock: int = int(mv["aim_lock"])
	var hit_on: int = int(mv["hit_on"])
	var hit_off: int = int(mv["hit_off"])
	if f < lock and hero != null:
		d._face_hero()
		d.runner.facing = d.facing
		var side: float = 1.0 if d._fx >= hero.global_position.x else -1.0
		var across: float = clampf(absf(d._fx - hero.global_position.x), 150.0, 260.0)
		d._fx = move_toward(d._fx, clampf(hero.global_position.x + side * across, d.bounds.x, d.bounds.y), 3.0)
		d._fy = move_toward(d._fy, _clamp_y(d, hero.global_position.y), 4.0)  # its feet level with his
	if f == lock:
		mv["stepx"] = float(d.facing) * float(mo.get("travel_px", 360)) / float(maxi(1, hit_off - hit_on))
	if f >= hit_on - 1 and f < hit_off - 1 and mv.has("stepx"):
		d._fx = clampf(d._fx + float(mv["stepx"]), d.bounds.x, d.bounds.y)


## The Shard Ring: the shards spin up round it through the curl, then leave one at a time. Build 4 (lane E's pilot was hit by 39 of 56): they
## leave `release_every` ticks apart (9, was 7) and fly 4.2 px a tick, each one's aim is fixed SHARD_LOCK_F ticks before it leaves (it used to be aimed on the tick it
## left) and it glints white for those ticks: he sees which one is next and where it will go, and moves across that line. Gold: parry them back.
static func _shards(d: DesireFinale, f: int) -> void:
	var mv: Dictionary = d.mv
	var hz: Dictionary = _hz(d)
	var hero: Hero = d.hero
	var n: int = int(hz.get("count", 6))
	var every: int = maxi(1, int(hz.get("release_every", 9)))
	var from: int = int(hz.get("release_from", int(mv["hit_on"])))
	if f == 1:
		d.fan_landed = false
		d.shards.clear()
		mv["aims"] = {}
		for i: int in n:
			d.shards.append(DesireFinaleHazards.Shard.make(d.get_tree(), d, TAU * float(i) / float(n), float(hz.get("orbit_px", 34)), float(hz.get("speed_px_t", 3.2)), int(hz.get("life_ticks", 140)), int(d.runner.data.damage), int(hz.get("reflect_damage", 14))))
	if hero == null or f < from - SHARD_LOCK_F:
		return
	var k_lock: int = (f - (from - SHARD_LOCK_F)) / every
	if (f - (from - SHARD_LOCK_F)) % every == 0 and k_lock < d.shards.size():
		(mv["aims"] as Dictionary)[k_lock] = hero.global_position + Vector2(0.0, -24.0)
		d.shard_locks += 1
		var sl: DesireFinaleHazards.Shard = d.shards[k_lock]
		if is_instance_valid(sl):
			sl.sprite.self_modulate = SHARD_GLINT
	if f < from:
		return
	var k: int = (f - from) / every
	if (f - from) % every == 0 and k < d.shards.size() and (mv["aims"] as Dictionary).has(k):
		var s: DesireFinaleHazards.Shard = d.shards[k]
		d.fan_landed = false
		if is_instance_valid(s):
			s.sprite.self_modulate = Color.WHITE
			var aim: Vector2 = (mv["aims"] as Dictionary)[k] as Vector2
			s.launch(aim)
			# it dies a little past the point it was aimed at: a shard does not cross the whole box to find him somewhere else
			s.life = mini(s.life, ceili((s.global_position.distance_to(aim) + float(hz.get("past_aim_px", 60))) / maxf(0.1, s.launch_speed)))
			d.shard_launches += 1


## The Hurl, with EMPTY hands (GG's addendum; F18): it points. A crack of crimson light shows at the edge of the view behind it from tick 16 (F15:
## 36 ticks before anything flies); its aim is fixed at the lock (12 ticks before the release) on where his chest is THEN; on the release a slab
## tears loose from the crack and flies along that line. It stays in the debris field as a foothold (lane E's).
static func _hurl(d: DesireFinale, f: int) -> void:
	var mv: Dictionary = d.mv
	var hz: Dictionary = _hz(d)
	var hero: Hero = d.hero
	if hero == null or d.field == null:
		return
	var lock: int = int(mv["aim_lock"])
	var rel: int = int(hz.get("release", int(mv["hit_on"])))
	var w: int = int(hz.get("width", 72))
	if f < lock:
		d._face_hero()
		d.runner.facing = d.facing
	if f == int(hz.get("crack_from", 16)):
		var cam: Camera2D = d.get_viewport().get_camera_2d() if d.get_viewport() != null else null
		var mid_x: float = cam.get_screen_center_position().x if cam != null else d._fx
		var edge: float = mid_x - float(d.facing) * 280.0  # behind it, inside the view: the slab is never thrown from off screen
		edge = clampf(edge, d.box.position.x + 40.0, d.box.end.x - 40.0)
		mv["from"] = Vector2(edge, d._fy - 60.0)
		DesireFinaleHazards.FloorMark.spawn(d.get_tree(), (mv["from"] as Vector2) + Vector2(0.0, 8.0), w / 2, rel - f)
		d.hurl_crack_tick = f
	if f == lock:
		mv["aim"] = hero.global_position + Vector2(0.0, -24.0)
		d.hurl_lock_tick = f
	if f == rel and mv.has("from") and mv.has("aim"):
		var from: Vector2 = mv["from"]
		var to: Vector2 = (mv["aim"] as Vector2) - from
		var speed: float = float(hz.get("speed_px_t", 3.75))
		var v: Vector2i = Vector2i((to.normalized() * speed).round())
		if v == Vector2i.ZERO:
			v = Vector2i(d.facing, 0)
		var flight: int = ceili(to.length() / maxf(1.0, Vector2(v).length())) + 12
		var p: FallDebris = d.field.add_thrown(from - Vector2(float(w) * 0.5, 6.0), v, flight, w)
		DesireFinaleHazards.Thrown.spawn(d.get_tree(), p, d, int(d.runner.data.damage), 1 if v.x >= 0 else -1)
		d.hurl_release_tick = f
		d.hurl_v = v


## The Sky Lance: it points up; the marks show over where he is at the lock (tick 30) and the hollow column stands there 30 ticks later. Below 40%
## a second one follows 28 ticks after the first, 90 px to the side he moved to, with its own 30 ticks of marks.
static func _lance(d: DesireFinale, f: int) -> void:
	var mv: Dictionary = d.mv
	var hz: Dictionary = _hz(d)
	var hero: Hero = d.hero
	if hero == null:
		return
	var lock: int = int(mv["aim_lock"])
	var tell: int = int(mv["hit_on"]) - lock
	var stand: int = int(hz.get("stand_ticks", 14))
	var half: int = int(hz.get("half_px", 12))
	if f == lock:
		mv["lx"] = hero.global_position.x
		DesireFinaleHazards.Lance.spawn(d.get_tree(), Vector2(hero.global_position.x, d.box.position.y), int(d.box.size.y), half, d, int(d.runner.data.damage), tell, stand)
		d.lances += 1
	if String(mv["id"]) == "lance_twin" and f == lock + 28 and mv.has("lx"):
		var moved: float = hero.global_position.x - float(mv["lx"])
		var side: float = (1.0 if moved >= 0.0 else -1.0) if absf(moved) > 4.0 else (1.0 if d.rng.randf() < 0.5 else -1.0)
		var x2: float = clampf(float(mv["lx"]) + side * 90.0, d.box.position.x + 20.0, d.box.end.x - 20.0)
		DesireFinaleHazards.Lance.spawn(d.get_tree(), Vector2(x2, d.box.position.y), int(d.box.size.y), half, d, int(d.runner.data.damage), tell, stand)
		d.lances += 1


## The Clash's rush: it pulls back with both hands open and closes on him from tick 20 until the blow. Parried, they clash (DesireFinale._clash).
static func _grab(d: DesireFinale, f: int) -> void:
	var mv: Dictionary = d.mv
	var mo: Dictionary = mv["motion"] as Dictionary
	var hero: Hero = d.hero
	if hero == null or f >= int(mv["hit_on"]) or f < int(mo.get("rush_from", 20)):
		return
	var px: float = float(mo.get("rush_px_t", 6))
	var want: Vector2 = hero.global_position + Vector2(-float(d.facing) * 44.0, 0.0)
	d._fx = clampf(move_toward(d._fx, want.x, px), d.bounds.x, d.bounds.y)
	d._fy = move_toward(d._fy, want.y, px)
