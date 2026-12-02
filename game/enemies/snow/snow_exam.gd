class_name SnowExam
extends Node2D
## Run 41 lane E (brief item 2, F2 BOSSES > R41 SNOW EXAM): THE EXAM, the Snow's set piece before Rimefang. A spawn of kind `exam` (data/snow/enemies.json maps it to this scene) stands at the yard's
## near end; its block `_exam.<spawn id>` in the same file says the waves: each wave is a few enemies of kinds he has already met, one thing more than the wave before. EVERY member stands in the
## yard from the first frame, ASLEEP and visible (no pop-in, the whole exam can be read before it starts); wave 0 stirs when he crosses `trigger_dx` past the post, wave n + 1 `gap_f` ticks after the
## last of wave n is down. A wave stirs (frost rises at each member's feet for STIR_F ticks, then it wakes), so at most one wave is awake: never more than `max_awake` (3) on screen.
## A death sends the awake wave back asleep to its places at full health (he restarts from the post; a member put down stays down while the place lasts). OFF: nothing stands in the yard.

signal exam_cleared()  ## Run 42 E (lane A's ice seal): the last member of the last wave is down
static var cleared_flag: bool = false  ## Run 42 E: true once an exam has been cleared in this place (reset when a new exam is built and by reset_for_test)

const ROW: StringName = &"r41e_snow_exam"
const ASLEEP_PX: float = 0.001  ## IchorEnemy.wake_px that never wakes by distance (asleep() needs the hero inside it); a blow still wakes one
const STIR_F: int = 18
const FALL_PX: float = 96.0  ## lower than its place by this much = gone off the yard

var cfg: Dictionary = {}
var waves: Array[Array] = []  ## [wave][member] -> IchorEnemy (or null once freed)
var home: Dictionary[int, Vector2] = {}  ## instance id -> where it stands
var wave_i: int = -1  ## the wave awake (-1 = none yet)
var cleared: bool = false
var ticks: int = 0
var _gap: int = 0
var _stir: int = -1  ## STIR_F counting down while a wave stirs
var _hero: Hero = null
var _key: String = ""
var _died_cb: Callable = Callable()
var _awake_peak: int = 0  ## tests / the probe: the most members awake at once
var first_tick: int = -1  ## physics frame the first wave stirred (the probe: the exam's length)
var clear_tick: int = -1  ## physics frame the last member went down


func _ready() -> void:
	SnowEnemies.register_f2()
	if not SnowEnemies.exam_on() or not SnowRoom.spawn_on:
		set_physics_process(false)
		visible = false
		queue_free.call_deferred()
		return
	add_to_group(&"snow_exam")
	cleared_flag = false
	_key = String(get_meta(&"snow_key", "exam:exam"))
	cfg = SnowEnemies.exam_cfg(_key.get_slice(":", 1))
	_died_cb = _on_hero_died
	Events.hero_died.connect(_died_cb)
	_populate.call_deferred()  # the chunk is still adding its children: the members join it one frame later


static func reset_for_test() -> void:
	cleared_flag = false


func _exit_tree() -> void:
	if _died_cb.is_valid() and Events.hero_died.is_connected(_died_cb):
		Events.hero_died.disconnect(_died_cb)


func _populate() -> void:
	var par: Node = get_parent()
	if par == null or not is_inside_tree():
		return
	var wv: Array = cfg.get("waves", []) as Array
	for wi: int in wv.size():
		var row: Array[IchorEnemy] = []
		var members: Array = wv[wi] as Array
		for mi: int in members.size():
			var m: Dictionary = members[mi] as Dictionary
			var mkey: String = "%s:m%d_%d" % [_key, wi, mi]
			if SnowRoom.killed.has(mkey):
				row.append(null)
				continue
			var path: String = SnowRoom.enemy_scene_path(String(m.get("kind", "")))
			if path == "" or not ResourceLoader.exists(path):
				row.append(null)
				continue
			var ps: PackedScene = SnowRoom.enemy_cache.get(path, null) as PackedScene
			if ps == null:
				ps = load(path) as PackedScene
				SnowRoom.enemy_cache[path] = ps
			var e: IchorEnemy = ps.instantiate() as IchorEnemy
			if e == null:
				row.append(null)
				continue
			e.set_meta(&"snow_key", mkey)
			e.position = position + Vector2(float(m.get("dx", 0.0)), float(m.get("dy", 0.0)))
			e.wake_px = ASLEEP_PX
			if int(m.get("face", 0)) != 0:
				e.facing = signi(int(m["face"]))
			par.add_child(e)
			Crust.attach(e)
			home[e.get_instance_id()] = e.position
			row.append(e)
		waves.append(row)
	wave_i = _first_open()
	if wave_i >= waves.size():
		cleared = true
		cleared_flag = true
		exam_cleared.emit()
	wave_i = -1


## A member as an enemy, or null when it was freed (a typed loop variable errors on a freed instance, so members are read as Variants).
static func _m(v: Variant) -> IchorEnemy:
	if v == null or not is_instance_valid(v):
		return null
	return v as IchorEnemy


## The first wave that still has a member standing (waves.size() = all down).
func _first_open() -> int:
	for wi: int in waves.size():
		if _alive(wi) > 0:
			return wi
	return waves.size()


func _alive(wi: int) -> int:
	var n: int = 0
	if wi < 0 or wi >= waves.size():
		return 0
	for v: Variant in waves[wi]:
		var e: IchorEnemy = _m(v)
		if e != null and not e.dead:
			n += 1
	return n


## Members awake now (stirred, standing, not asleep).
func awake_count() -> int:
	var n: int = 0
	for row: Array in waves:
		for v: Variant in row:
			var e: IchorEnemy = _m(v)
			if e != null and not e.dead and e.wake_px <= 0.0:
				n += 1
	return n


## A member that has left the yard's floor (a cub's pounce over a lip, a knock) is put down where it is: the exam is never held open by a foe he cannot reach.
func _cull_fallen() -> void:
	for row: Array in waves:
		for v: Variant in row:
			var e: IchorEnemy = _m(v)
			if e != null and not e.dead and home.has(e.get_instance_id()) and e.position.y > float(home[e.get_instance_id()].y) + FALL_PX:
				e.die()


## Every member awake and standing (the probe's foes).
func awake_members() -> Array[IchorEnemy]:
	var out: Array[IchorEnemy] = []
	for row: Array in waves:
		for v: Variant in row:
			var e: IchorEnemy = _m(v)
			if e != null and not e.dead and e.wake_px <= 0.0:
				out.append(e)
	return out


func _physics_process(_d: float) -> void:
	ticks += 1
	if waves.is_empty() or cleared:
		return
	if _hero == null or not is_instance_valid(_hero):
		_hero = get_tree().get_first_node_in_group(&"hero") as Hero
		return
	_awake_peak = maxi(_awake_peak, awake_count())
	_cull_fallen()
	if _stir >= 0:
		_stir -= 1
		if _stir < 0:
			_wake(wave_i)
		return
	if wave_i < 0:
		var wi: int = _first_open()
		if wi >= waves.size():
			_finish()
			return
		if _hero.global_position.x >= global_position.x + float(cfg.get("trigger_dx", 60.0)) and absf(_hero.global_position.y - global_position.y) < 140.0:
			_begin(wi)
		return
	if _alive(wave_i) > 0:
		return
	_gap += 1
	if _gap >= int(cfg.get("gap_f", 180)):
		var nx: int = _first_open()
		if nx >= waves.size():
			_finish()
			return
		_begin(nx)


func _finish() -> void:
	cleared = true
	cleared_flag = true
	exam_cleared.emit()
	if clear_tick < 0:
		clear_tick = Engine.get_physics_frames()


func _begin(wi: int) -> void:
	if first_tick < 0:
		first_tick = Engine.get_physics_frames()
	wave_i = wi
	_gap = 0
	_stir = STIR_F
	SnowEnemies.claim(STIR_F + 24)  # no tell starts while the wave rises
	for v: Variant in waves[wi]:
		var e: IchorEnemy = _m(v)
		if e != null and not e.dead:
			Stir.puff(get_parent(), e.global_position)


func _wake(wi: int) -> void:
	if wi < 0 or wi >= waves.size():
		return
	for v: Variant in waves[wi]:
		var e: IchorEnemy = _m(v)
		if e != null and not e.dead:
			e.wake_px = 0.0


## A death: the awake wave goes back to its places, asleep, at full health; he begins again from the post (a member put down stays down).
func _on_hero_died(_p: Vector2) -> void:
	for row: Array in waves:
		for v: Variant in row:
			var e: IchorEnemy = _m(v)
			if e == null or e.dead or not home.has(e.get_instance_id()):
				continue
			e.position = home[e.get_instance_id()]
			e.velocity = Vector2.ZERO
			e.wake_px = ASLEEP_PX
			if e.health != null:
				e.health.hp = e.health.max_hp
			if e.state != &"idle":
				e.set_state(&"idle")
	wave_i = -1
	_stir = -1
	_gap = 0


## Frost rising at a member's feet when its wave stirs: whole-pixel shards that climb a few px and are gone (alpha 0 / 255, no ring, no flash), STIR_F ticks.
class Stir extends Node2D:
	const ICE: Color = Color("9cc4de")
	const HOT_ICE: Color = Color("e6f0ff")
	const SHARDS: Array[Vector3] = [Vector3(-9, 0, 3), Vector3(-5, 0, 5), Vector3(-1, 0, 4), Vector3(3, 0, 6), Vector3(7, 0, 4), Vector3(11, 0, 3), Vector3(-7, 0, 2), Vector3(5, 0, 2)]
	var t: int = 0

	static func puff(host: Node, at: Vector2) -> void:
		if host == null or not host.is_inside_tree():
			return
		var s: Stir = Stir.new()
		s.position = at.round()
		s.z_index = 3
		host.add_child(s)

	func _physics_process(_d: float) -> void:
		t += 1
		if t >= SnowExam.STIR_F + 6:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var k: float = minf(1.0, float(t) / float(SnowExam.STIR_F))
		for sh: Vector3 in SHARDS:
			var h: int = int(roundf(sh.z * k * 2.0)) + 1
			var x: int = int(sh.x)
			var fade: bool = t >= SnowExam.STIR_F  # the last frames: the shards thin out (one in two)
			if fade and (int(sh.x) + t) % 2 == 0:
				continue
			draw_rect(Rect2(float(x), float(-h), 1.0, float(h)), ICE if t < SnowExam.STIR_F - 5 else HOT_ICE)


## The crust a member stands in until its wave stirs (it says "not yet" at a glance): pale ice facets along its feet and over its shoulders, whole solid pixels (no blink, no glow, nothing translucent), gone the
## tick it wakes.
class Crust extends Node2D:
	const ICE_MID: Color = Color("9cc4de")
	const ICE_HI: Color = Color("e6f0ff")
	const ICE_LO: Color = Color("5f86b0")
	var host: IchorEnemy = null

	static func attach(e: IchorEnemy) -> void:
		var c: Crust = Crust.new()
		c.name = "Crust"
		c.host = e
		c.z_index = 2
		e.add_child(c)

	func _physics_process(_d: float) -> void:
		if host == null or not is_instance_valid(host) or host.dead or host.wake_px != SnowExam.ASLEEP_PX:
			queue_free()

	func _draw() -> void:
		var r: Rect2 = Rect2(-14.0, -34.0, 28.0, 34.0)
		if host != null and host.hurtbox != null:
			r = host.hurtbox.rect
		var x0: int = int(r.position.x) - 2
		var x1: int = int(r.end.x) + 2
		var base: int = int(r.end.y)
		var x: int = x0
		while x < x1:  # the feet: a jagged rim of facets
			var h: int = 2 + ((x * 7 + 3) % 3)
			draw_rect(Rect2(x, base - h, 2, h), ICE_MID)
			draw_rect(Rect2(x, base - h, 1, 1), ICE_HI)
			draw_rect(Rect2(x + 1, base - 1, 1, 1), ICE_LO)
			x += 2
		var top: int = int(r.position.y)  # the shoulders: three shards
		for k: int in 3:
			var sx: int = x0 + 2 + k * maxi(4, (x1 - x0 - 6) / 2)
			draw_rect(Rect2(sx, top - 1, 2, 4 + (k % 2)), ICE_MID)
			draw_rect(Rect2(sx, top - 1, 1, 2), ICE_HI)
		# Run 42 E (the lead's "frozen reads not yet" note): the whole body sits in a block of ice: a 2 px frame round the hurtbox (lit top and left, shaded bottom and right), corner facets, a gleam,
		# solid pale pixels, the member plainly visible inside; it goes the tick it wakes
		var bx0: int = x0 - 1
		var bx1: int = x1 + 1
		var bt: int = top - 4
		var bb: int = base + 1
		draw_rect(Rect2(bx0, bt, bx1 - bx0, 2), ICE_HI)
		draw_rect(Rect2(bx0, bt, 2, bb - bt), ICE_MID)
		draw_rect(Rect2(bx1 - 2, bt, 2, bb - bt), ICE_LO)
		draw_rect(Rect2(bx0, bb - 2, bx1 - bx0, 2), ICE_LO)
		for cx: int in [bx0, bx1 - 3]:
			for cy: int in [bt, bb - 3]:
				draw_rect(Rect2(cx, cy, 3, 3), ICE_HI)
		for g: int in 3:  # the gleam: three short diagonal glints inside the block
			draw_rect(Rect2(bx0 + 5 + g, bt + 6 + g, 1, 1), ICE_HI)
			draw_rect(Rect2(bx1 - 9 - g, bb - 12 - g, 1, 1), ICE_HI)

