extends Actor
## Run 57 lead (tools): a FAKE boss that keeps the R57 hook contract (docs/goal57/BOSS_DESIGN.md section 8) so the balance stage, its reader and its person
## bot are proven before lane W's boss lands. Never shipped, never in a room: tools/r57/fake_arena.gd builds it. Four moves with real tell / live / recovery
## ticks and drawn marks: mortar (floor rings), ram (a stripe, then the plate: GOLD at its end, parryable), leg_sweep (a low kick: jump it), belly_drop
## (a bracket under the hull: get out from under it). Every live rect hurts through the game's own hit path (ForestHazards.hit_hero -> his hurtbox).
## Its own drawing (_draw: grey boxes + the marks) exists for --film only.

signal fight_started()
signal move_started(id: StringName)
signal phase_changed(phase: int)
signal part_broken(id: StringName)
signal fight_ended(result: StringName)

const MAX_HP: int = 60
const MOVES: Array[StringName] = [&"mortar", &"ram", &"leg_sweep", &"belly_drop"]
const GAP: Array[int] = [0, 64, 52, 44]
const HULL: Rect2 = Rect2(-80.0, -116.0, 160.0, 116.0)  ## hull + legs (one hurt zone)
const TURRET: Rect2 = Rect2(-24.0, -146.0, 40.0, 30.0)
const POD: Rect2 = Rect2(-72.0, -132.0, 32.0, 28.0)
const RED: Color = Color("e0314a")
const GOLD: Color = Color("ffc934")

var health: Health = null
var phase: int = 1
var move_id: StringName = &""
var hits_log: Array[Dictionary] = []
var move_log: Array[Dictionary] = []
var arena: Node = null
var hero: Hero = null
var floor_y: float = 296.0
var trench: Vector2 = Vector2(232.0, 1512.0)
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var force_moves: Array[StringName] = []  ## tests: these moves first, in order
var pose: StringName = &"stand"
var pose_t: int = 0
var mt: int = 0
var mv: Dictionary = {}
var gap_left: int = 60
var no_tell_until: int = 0
var parts: Dictionary = {&"turret": 12, &"pod": 12}
var parries: int = 0
var _broken: Array[StringName] = []
var _marks: Array[Dictionary] = []
var _hb: Dictionary = {}
var _marked: Array[Hurtbox] = []
var _last: StringName = &""
var _spare_f: int = 0
var _end_f: int = -1


func setup(a: Node, h: Hero) -> void:
	arena = a
	hero = h
	if a != null and a.get(&"floor_y") != null:
		floor_y = float(a.get(&"floor_y"))
	if a != null and a.get(&"trench") != null:
		trench = a.get(&"trench") as Vector2
	health = Health.new()
	health.name = "Health"
	health.max_hp = MAX_HP
	health.floor_hp = 1
	add_child(health)
	health.hp = MAX_HP
	for id: StringName in [&"hull", &"turret", &"pod"]:
		var hb: Hurtbox = Hurtbox.new()
		hb.name = "Hurt_" + String(id)
		hb.team = &"enemy"
		hb.actor = self
		hb.on_hit = _on_hit.bind(id)
		add_child(hb)
		_hb[id] = hb
	_place_hurtboxes()
	set_state(&"dormant")
	collision_layer = 0
	collision_mask = 0


func begin_fight() -> void:
	set_state(&"idle")
	gap_left = 50
	fight_started.emit()


func drawn_pose() -> StringName:
	return pose


func danger_marks() -> Array[Dictionary]:
	return _marks.duplicate()


func part_hp(id: StringName) -> int:
	return int(parts.get(id, 0))


func broken_parts() -> Array[StringName]:
	return _broken.duplicate()


func _set_pose(p: StringName) -> void:
	if p != pose:
		pose = p
		pose_t = 0


func _tick() -> void:
	pose_t += 1
	_marks.clear()
	match state:
		&"idle":
			_idle()
		&"move":
			_move_tick()
		&"kneel":
			_set_pose(&"kneel")
			if state_f >= 90:
				set_state(&"idle")
				gap_left = GAP[phase]
		&"plea":
			_set_pose(&"kneel")
			if hero != null and absf(hero.global_position.x - global_position.x) < 110.0 and Input.is_action_pressed(&"interact"):
				_spare_f += 1
				if _spare_f >= 60:
					_end(&"spare", &"spared")
			else:
				_spare_f = 0
		&"kill", &"spare":
			if state_f >= 30:
				set_state(&"done")
	state_f += 1
	_place_hurtboxes()
	queue_redraw()


func _end(st: StringName, result: StringName) -> void:
	set_state(st)
	_marks.clear()
	fight_ended.emit(result)


func _idle() -> void:
	move_id = &""
	var dx: float = hero.global_position.x - global_position.x
	facing = 1 if dx >= 0.0 else -1
	if absf(dx) > 150.0:
		_set_pose(&"walk")
		global_position.x = clampf(global_position.x + signf(dx) * 1.2, trench.x + 100.0, trench.y - 100.0)
	else:
		_set_pose(&"stand")
	_phase_check()
	if state != &"idle":
		return
	gap_left -= 1
	if gap_left <= 0 and tick >= no_tell_until and absf(dx) <= 500.0:
		_begin(_pick())


func _phase_check() -> void:
	var r: float = float(health.hp) / float(health.max_hp)
	var want: int = 1 if r > 0.6 else (2 if r > 0.25 else 3)
	if want > phase:
		phase = want
		phase_changed.emit(phase)
	if health.hp <= 1:
		set_state(&"plea")


func _pick() -> StringName:
	if not force_moves.is_empty():
		return force_moves.pop_front()
	var c: Array[StringName] = []
	for m: StringName in MOVES:
		if m != _last:
			c.append(m)
	return c[rng.randi() % c.size()]


func _begin(id: StringName) -> void:
	move_id = id
	_last = id
	mt = 0
	mv = {"dir": facing}
	_marked.clear()
	set_state(&"move")
	var tell: int = {&"mortar": 40, &"ram": 40, &"leg_sweep": 32, &"belly_drop": 34}[id]
	move_log.append({"id": id, "start": tick, "tell_f": tell, "phase": phase})
	move_started.emit(id)
	Events.boss_move_started.emit(self, id)


func _done_move(rec: int) -> void:
	if mt >= rec:
		set_state(&"idle")
		move_id = &""
		gap_left = GAP[phase]
		_set_pose(&"stand")


## World rect of a local box (facing right), mirrored for facing left.
func _w(r: Rect2, dir: int) -> Rect2:
	var x0: float = r.position.x if dir > 0 else -(r.position.x + r.size.x)
	return Rect2(global_position + Vector2(x0, r.position.y), r.size)


func _mark(rect: Rect2, kind: StringName, stage: StringName, shape: StringName) -> void:
	_marks.append({"rect": rect, "kind": kind, "stage": stage, "shape": shape})


func _hurt(rect: Rect2, mark: StringName, gold: bool = false) -> void:
	var src: Vector2 = global_position + Vector2(0.0, -60.0)
	var knock: Vector2 = Vector2(160.0 * signf(hero.global_position.x - global_position.x + 0.01), -120.0)
	if ForestHazards.hit_hero(get_tree(), rect, self, 1, src, knock, _marked, gold):
		hits_log.append({"tick": tick, "move": move_id, "mark": mark, "marked": true})
		no_tell_until = tick + 45


func _move_tick() -> void:
	mt += 1
	var dir: int = int(mv["dir"])
	match move_id:
		&"mortar":
			_set_pose(&"brace")
			if mt == 8:
				var hx: float = hero.global_position.x
				mv["xs"] = [hx - 72.0, hx, hx + 72.0]
			if mt >= 8 and mv.has("xs"):
				for i: int in 3:
					var x: float = float((mv["xs"] as Array)[i])
					var r: Rect2 = Rect2(x - 16.0, floor_y - 40.0, 32.0, 40.0)
					var land: int = 40 + 6 * i
					if mt < land:
						_mark(r, &"red", &"warn", &"rings")
					elif mt < land + 6:
						_mark(r, &"red", &"live", &"rings")
						_hurt(r, &"rings")
			_done_move(58 + 30)
		&"ram":
			if mt <= 40:
				_set_pose(&"brace")
				if mt == 8:
					var stop: float = hero.global_position.x + float(dir) * 24.0
					mv["stop"] = clampf(stop, trench.x + 72.0, trench.y - 72.0)
				if mt >= 8:
					_ram_marks(dir, &"red", &"warn")
				return
			_set_pose(&"ram")
			var stop_x: float = float(mv["stop"])
			var front: float = global_position.x + float(dir) * 96.0
			var left: float = (stop_x - front) * float(dir)
			if left > 0.0 and not mv.has("at_stop"):
				var step: float = minf(6.0, left)
				global_position.x += float(dir) * step
				var ticks_left: int = ceili((left - step) / 6.0)
				var gold: bool = ticks_left < 14
				_ram_marks(dir, &"gold" if gold else &"red", &"live")
				_hurt(_plate_rect(dir), &"plate", gold)
			else:
				if not mv.has("at_stop"):
					mv["at_stop"] = mt
				var since: int = mt - int(mv["at_stop"])
				if since < 6:
					_ram_marks(dir, &"gold", &"live")
					_hurt(_plate_rect(dir), &"plate", true)
				if since >= 40:
					_done_move(0)
		&"leg_sweep":
			_set_pose(&"stomp")
			var r2: Rect2 = _w(Rect2(-30.0, -20.0, 170.0, 20.0), dir)
			if mt >= 8 and mt < 32:
				_mark(r2, &"red", &"warn", &"kick")
			elif mt >= 32 and mt < 48:
				_mark(r2, &"red", &"live", &"kick")
				_hurt(r2, &"kick")
			_done_move(48 + 34)
		&"belly_drop":
			_set_pose(&"squat")
			var r3: Rect2 = _w(Rect2(-60.0, -60.0, 120.0, 60.0), dir)
			if mt >= 8 and mt < 34:
				_mark(r3, &"red", &"warn", &"belly")
			elif mt >= 34 and mt < 44:
				_set_pose(&"kneel")
				_mark(r3, &"red", &"live", &"belly")
				_hurt(r3, &"belly")
			_done_move(44 + 30)


func _plate_rect(dir: int) -> Rect2:
	return _w(Rect2(76.0, -112.0, 20.0, 112.0), dir)


func _ram_marks(dir: int, plate_kind: StringName, stage: StringName) -> void:
	var stop_x: float = float(mv["stop"])
	var front: float = global_position.x + float(dir) * 96.0
	var x0: float = minf(front, stop_x)
	var x1: float = maxf(front, stop_x)
	if x1 - x0 > 1.0:
		_mark(Rect2(x0, floor_y - 52.0, x1 - x0, 52.0), &"red", &"warn", &"stripe")
	_mark(_plate_rect(dir), plate_kind, stage, &"plate")


func _place_hurtboxes() -> void:
	for id: StringName in _hb.keys():
		var hb: Hurtbox = _hb[id] as Hurtbox
		var r: Rect2 = {&"hull": HULL, &"turret": TURRET, &"pod": POD}[id]
		var x0: float = r.position.x if facing > 0 else -(r.position.x + r.size.x)
		hb.position = Vector2.ZERO
		hb.rect = Rect2(Vector2(x0, r.position.y), r.size)
		hb.enabled = state != &"dormant" and not (id != &"hull" and _broken.has(id))


func _on_hit(info: HitInfo, id: StringName) -> bool:
	if state in [&"done", &"kill", &"spare", &"dormant"]:
		return false
	if state == &"plea":
		_end(&"kill", &"killed")
		return true
	var dmg: int = info.damage * (2 if state == &"kneel" else 1)
	health.take(dmg)
	if id != &"hull" and not _broken.has(id):
		parts[id] = maxi(0, int(parts[id]) - dmg)
		if int(parts[id]) == 0:
			_broken.append(id)
			part_broken.emit(id)
	if state == &"idle":
		_phase_check()
	return true


## The hero's perfect parry on the gold plate (hero_combat calls attacker.on_parried): it kneels 90 ticks, blows x2.
func on_parried(_by: Node) -> void:
	if move_id == &"ram":
		parries += 1
		_marks.clear()
		move_id = &""
		set_state(&"kneel")


func _draw() -> void:
	var d: int = facing
	var body: Color = Color("5c5868") if state != &"kneel" and state != &"plea" else Color("4a4656")
	var hr: Rect2 = Rect2(-80.0, -116.0 + (14.0 if pose == &"kneel" else (10.0 if pose == &"brace" else 0.0)), 160.0, 56.0)
	draw_rect(hr, body)
	for lx: float in [-50.0, -40.0, 40.0, 50.0]:
		draw_rect(Rect2(lx - 6.0, -64.0, 12.0, 64.0), Color("3a3646"))
	if not _broken.has(&"turret"):
		var t: Rect2 = TURRET
		draw_rect(Rect2((t.position.x if d > 0 else -(t.position.x + t.size.x)), t.position.y, t.size.x, t.size.y), Color("7a7488"))
	if not _broken.has(&"pod"):
		var p: Rect2 = POD
		draw_rect(Rect2((p.position.x if d > 0 else -(p.position.x + p.size.x)), p.position.y, p.size.x, p.size.y), Color("7a7488"))
	for m: Dictionary in _marks:
		var r: Rect2 = m["rect"] as Rect2
		var c: Color = GOLD if m["kind"] == &"gold" else RED
		var lr: Rect2 = Rect2(r.position - global_position, r.size)
		if m["stage"] == &"live":
			draw_rect(lr, c)
		else:
			draw_rect(lr, c, false, 1.0)
