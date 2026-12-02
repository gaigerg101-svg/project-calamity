class_name R53Life
extends Node2D
## Run 53 lane A (F2 WORLD > R53 WORLD ANIM; R53Scope.world_anim()): the world answers him. Code motion on whole pixels, palette colours, alpha
## 0 or 255, behind the hero, never a hero or enemy drawing:
##   SNOW PUFFS  a run step on snow kicks 2-3 clumps back and up (3x2 / 2x2 / 1 px, the brightest snow tone for 4 ticks, 14-22 ticks, gravity);
##               a real landing (>= 10 ticks of air) throws 6-9 to both sides; at most one puff every 6 ticks;
##               nothing on stone, wood or ice (the surface is the collider's, the same rule as the footsteps);
##   LANTERNS    a rest lantern struck (an attack within reach of its cage) swings: the cage and its lamp step +/-2 px, then +/-1, then rest
##               (a damped swing on whole pixels, 40 ticks), and rattles (R53 AUDIO: lantern_rattle) once per strike.
##   FOREST      (R53 WORLD ANIM + R53 LOOK BEGIN, the BEGIN route) the same kick in leaf litter on the moss (the Forest's own leaf tones),
##               and a struck dead snag (Perch) shakes its broken top;
##   WASTELAND   ash kicked on the ash ground (AshDrift's tones); the hook rings' chains and ropes shiver when he runs under or reaches one;
##   FLAGS       the wind poles' prayer flags live: a taut flag's free end ripples (one row, every 6 ticks), a lifting one every 10, a slack
##               flag's hem breathes out 1 px (12 ticks in 60); a slack flag he runs past lifts toward his run for 24 ticks.
## One node under the room. The numbers are consts (the F2 row is the one switch).

const Z: int = -2  ## behind the hero (0), on the play picture
const GRAVITY: float = 0.12  ## px / tick^2
const RUN_CLUMPS: Vector2i = Vector2i(2, 3)  ## a run step kicks 2-3 clumps (3x2, 2x2, 1x1) back from the foot (the lead 00:53: read as a kick)
const LAND_CLUMPS: Vector2i = Vector2i(6, 9)  ## a real landing throws 6-9 to both sides
const LAND_AIR_F: int = 10  ## ticks of air before a landing counts as one
const PUFF_GAP_F: int = 6
const BRIGHT_F: int = 4  ## the first ticks of a clump in the brightest snow tone
const BRIGHT: Color = Color("c4d0f4")  ## the palette's brightest snow tone here (never white)
const LIFE_F: Vector2i = Vector2i(14, 22)
const LANTERN_REACH_PX: float = 44.0  ## his body's middle to the cage's middle
const SWING_F: int = 40
const SWING_PX: float = 2.0  ## the first swing's reach; a damped pendulum (period 20 ticks, decay 18): +1 +2 +1 0 -1 -2 -1 0 ... on whole pixels
const COLORS: Array[Color] = [Color("9ac4cc"), Color("b5b4d0"), Color("b5b4d0")]  ## kicked snow: SnowLife's heap and pale tones + the palette's steel (lit snow, never white)

var room: Node2D = null
var kick_surface: String = "snow"  ## the floor that throws a kick (the Snow: snow; the Forest: moss, its leaf litter)
var colors: Array[Color] = COLORS.duplicate()
var bright: Color = BRIGHT
var shakes: int = 0  ## tests / the probe: perches shaken
var area: String = ""
var surfaces: Dictionary = {}
var grains: Array[Dictionary] = []  ## {p: Vector2, v: Vector2, life: int, c: int}
var puffs: int = 0  ## tests: puffs thrown
var swings: int = 0  ## tests: lantern swings started
var lifts: int = 0  ## tests: flags lifted by his run
var poles_seen: int = 0  ## the probe
var _poles: Array[Node2D] = []
var _air_f: int = 0
var _air_before: int = 0  ## ticks of air before the last touch-down
var _last_puff: int = -100
var _lift: Dictionary = {}  ## pole instance id -> [until tick, dir]
var steps_seen: Dictionary = {}  ## tests and the probe: "<kind>:<surface>" -> steps heard
var _t: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


static func attach(r: Node2D, a: String, cfg: Dictionary) -> R53Life:
	if r == null:
		return null
	var n: R53Life = R53Life.new()
	n.name = "R53Life"
	n.room = r
	n.area = a
	n.surfaces = cfg.get("surfaces", {}) as Dictionary
	n.kick_surface = String(cfg.get("kick_surface", "snow"))
	var kc: Array = cfg.get("kick_colors", []) as Array
	if not kc.is_empty():
		n.colors.clear()
		for c: Variant in kc:
			n.colors.append(Color(String(c)))
		n.bright = Color(String(cfg.get("kick_bright", "9c6a42")))
	n.z_index = Z
	n._rng.seed = 5301
	r.add_child(n)
	return n


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not Events.hero_footstep.is_connected(_on_step):
		Events.hero_footstep.connect(_on_step)


func _exit_tree() -> void:
	if Events.hero_footstep.is_connected(_on_step):
		Events.hero_footstep.disconnect(_on_step)


func _hero() -> Hero:
	return room.get("hero") as Hero if room != null and "hero" in room else null


## The floor under him: the collider's meta "surface" (R53 AUDIO's tags), else the same rule R53Surfaces uses.
func floor_surface(h: Hero) -> String:
	var o: Object = R53Sound.floor_body(h)
	if not o is StaticBody2D:
		return "stone"
	var b: StaticBody2D = o as StaticBody2D
	if b.has_meta(&"surface"):
		return String(b.get_meta(&"surface"))
	var probe: R53Surfaces = R53Surfaces.new()
	probe.surfaces = surfaces
	var s: String = probe.surface_for(b)
	probe.free()
	return s if s != "" else "stone"


func _on_step(pos: Vector2, _foot: int, kind: StringName) -> void:
	if not R53Scope.world_anim():
		return
	var h: Hero = _hero()
	if h == null:
		return
	var surf: String = floor_surface(h)
	var sk: String = "%s:%s" % [kind, surf]
	steps_seen[sk] = int(steps_seen.get(sk, 0)) + 1
	var air: int = _air_f if _air_f > 0 else _air_before  # the touch-down may come before or after this node's own tick
	var pk: int = puff_kind(kind, "snow" if surf == kick_surface else surf, air, _t - _last_puff)
	if pk == 0:
		return
	var land: bool = pk == 2
	_last_puff = _t
	var n: int = _rng.randi_range(LAND_CLUMPS.x, LAND_CLUMPS.y) if land else _rng.randi_range(RUN_CLUMPS.x, RUN_CLUMPS.y)
	var back: float = -float(h.facing)
	for i: int in n:
		var dir: float = back if not land else (-1.0 if i % 2 == 0 else 1.0)
		var k: float = float(i / 2 if land else i)  # each clump of a kick flies a little further and higher than the one before: a fan, not a stack
		var v: Vector2 = Vector2(dir * (0.45 + 0.4 * k + _rng.randf_range(0.0, 0.3)), -(0.75 + 0.3 * k + _rng.randf_range(0.0, 0.35)))
		var sz: Vector2i = Vector2i(3, 2) if i == 0 else (Vector2i(2, 2) if i < (4 if land else 2) else Vector2i(1, 1))
		grains.append({"p": Vector2(roundf(pos.x + dir * _rng.randf_range(1.0, 4.0 if not land else 7.0)), roundf(pos.y - 2.0)), "v": v,
			"life": _rng.randi_range(LIFE_F.x, LIFE_F.y), "age": 0, "c": _rng.randi() % colors.size(), "w": sz.x, "h": sz.y})
	puffs += 1


## 0 = nothing, 1 = a run step's kick, 2 = a landing's burst. Snow only; at most one every PUFF_GAP_F ticks; a "landing" after fewer than
## LAND_AIR_F ticks of air is a step down a bumpy top (S2 fired 34 in 5 s), so it kicks like a step.
static func puff_kind(kind: StringName, surf: String, air_f: int, since_last_f: int) -> int:
	if surf != "snow" or since_last_f < PUFF_GAP_F:
		return 0
	return 2 if kind == &"land" and air_f >= LAND_AIR_F else 1


## The struck lantern's cage offset `since` ticks after the strike: a damped pendulum on whole pixels, away from him first.
static func swing_dx(since: int, away: float) -> int:
	return roundi(away * SWING_PX * exp(-float(since) / 18.0) * sin(TAU * float(since) / 20.0))


func _physics_process(_d: float) -> void:
	_t += 1
	if not R53Scope.world_anim():
		if not grains.is_empty():
			grains.clear()
			queue_redraw()
		for pl: Node2D in _poles:
			if is_instance_valid(pl) and pl.has_meta(&"r53_rip"):
				pl.remove_meta(&"r53_rip")
				pl.remove_meta(&"r53_lift")
				pl.queue_redraw()
		return
	var keep: Array[Dictionary] = []
	for g: Dictionary in grains:
		g["life"] = int(g["life"]) - 1
		g["age"] = int(g.get("age", 0)) + 1
		if int(g["life"]) <= 0:
			continue
		var v: Vector2 = g["v"] as Vector2
		v.y += GRAVITY
		g["v"] = v
		g["p"] = (g["p"] as Vector2) + v
		keep.append(g)
	grains = keep
	var hh: Hero = _hero()
	if hh != null:
		if hh.is_on_floor():
			if _air_f > 0:
				_air_before = _air_f
			_air_f = 0
		else:
			_air_f += 1
	_tick_lanterns()
	_tick_flags()
	_tick_perches()
	_tick_rings()
	queue_redraw()


func _tick_lanterns() -> void:
	var h: Hero = _hero()
	if h == null:
		return
	for n: Node in get_tree().get_nodes_in_group(&"snow_lantern"):
		var l: Node2D = n as Node2D
		if l == null or not room.is_ancestor_of(l):
			continue
		var since: int = _t - int(l.get_meta(&"r53_swing_t", -1000))
		if since > SWING_F:
			if l.has_meta(&"r53_swing_dx"):
				l.remove_meta(&"r53_swing_dx")
				_carry(l, 0)
				l.queue_redraw()
			if h.state == &"attack" and (h.global_position + Vector2(0.0, -20.0)).distance_to(l.global_position + Vector2(0.0, -38.0)) <= LANTERN_REACH_PX and since > SWING_F + 20:
				l.set_meta(&"r53_swing_t", _t)
				swings += 1
				if R53Scope.audio():
					R53Sound.play(get_tree(), &"lantern_rattle")
			continue
		var away: float = 1.0 if l.global_position.x >= h.global_position.x else -1.0
		var dx: int = swing_dx(since, away)
		if int(l.get_meta(&"r53_swing_dx", 0)) != dx or not l.has_meta(&"r53_swing_dx"):
			l.set_meta(&"r53_swing_dx", dx)
			_carry(l, dx)
			l.queue_redraw()


func _find_poles(n: Node, depth: int) -> void:
	for c: Node in n.get_children():
		if c is SnowPole:
			_poles.append(c as Node2D)
		elif depth < 3:
			_find_poles(c, depth + 1)


func _tick_flags() -> void:
	var h: Hero = _hero()
	if h == null:
		return
	if _t % 30 == 1:
		_poles.clear()
		var host: Node = null
		if "chunks_host" in room:
			host = room.get("chunks_host") as Node
		if host != null:
			_find_poles(host, 0)
		poles_seen = _poles.size()
	for pl: Node2D in _poles:
		if not is_instance_valid(pl) or absf(pl.global_position.x - h.global_position.x) > 420.0:
			continue
		var st: int = int(pl.get("_state"))
		var key: int = pl.get_instance_id()
		var off: int = posmod(int(pl.global_position.x), 60)
		var rip: int = 0
		match absi(st):
			2:
				rip = ((_t + off) / 6) % 2
			1:
				rip = ((_t + off) / 10) % 2
			_:
				rip = 1 if (_t + off) % 60 < 12 else 0
		var lift: int = 0
		if st == 0:
			var lv: Array = _lift.get(key, [0, 0]) as Array
			if _t < int(lv[0]):
				lift = int(lv[1])
			elif absf(pl.global_position.x - h.global_position.x) <= 26.0 and absf(h.velocity.x) > 150.0 and absf(pl.global_position.y - h.global_position.y) < 40.0:
				lift = 1 if h.velocity.x > 0.0 else -1
				_lift[key] = [_t + 24, lift]
				lifts += 1
		if int(pl.get_meta(&"r53_rip", -1)) != rip or int(pl.get_meta(&"r53_lift", 9)) != lift:
			pl.set_meta(&"r53_rip", rip)
			pl.set_meta(&"r53_lift", lift)
			pl.queue_redraw()


## The Forest's dead snags (Perch, group "perches", R45 PERCHES): struck (an attack within reach of the broken top), the top piece shakes on
## whole pixels (+1 -1 +1 -1 +1 0, 3 ticks each) when a blow lands on the trunk (he stands within 40 px of it, anywhere from its top to its
## root flare); the trunk below and the bird on it stay.
const SHAKE_STEPS: Array[int] = [1, -1, 1, -1, 1, 0]
const PERCH_REACH_PX: float = 40.0


func _tick_perches() -> void:
	var h: Hero = _hero()
	if h == null:
		return
	for n: Node in get_tree().get_nodes_in_group(&"perches"):
		var pc: Node2D = n as Node2D
		if pc == null or not room.is_ancestor_of(pc) or pc.get_child_count() == 0 or not pc.get_child(0) is Sprite2D:
			continue
		var top: Sprite2D = pc.get_child(0) as Sprite2D
		if not top.has_meta(&"r53_base_x"):
			top.set_meta(&"r53_base_x", top.position.x)
		var since: int = _t - int(pc.get_meta(&"r53_shake_t", -1000))
		if since >= SHAKE_STEPS.size() * 3:
			top.position.x = float(top.get_meta(&"r53_base_x"))
			var hy: float = h.global_position.y
			var on_trunk: bool = hy >= pc.global_position.y - 8.0 and hy - 56.0 <= float(pc.get("to_y")) + 8.0  # his body (and blade) overlaps the trunk's height: from its top down to the root flare, struck from a lower floor too
			if h.state == &"attack" and on_trunk and absf(h.global_position.x - pc.global_position.x) <= PERCH_REACH_PX and since > 40:
				pc.set_meta(&"r53_shake_t", _t)
				shakes += 1
				_bark(pc, top)
			continue
		top.position.x = float(top.get_meta(&"r53_base_x")) + float(SHAKE_STEPS[since / 3])


## The struck snag sheds bark and moss: 5-7 bits off both sides of its broken top, lit in the Forest's moss light for their first ticks (the lead
## 02:05: the 1 px shake alone does not read in the dark Forest), then bark and leaf tones, falling with gravity.
const BARK: Array[Color] = [Color("3b221f"), Color("6b4230"), Color("507a76")]
const BARK_LIT: Color = Color("8fc4b0")  ## FloorRim's lit moss (the Forest's own light colour)


func _bark(pc: Node2D, _top: Sprite2D) -> void:
	var at: Vector2 = pc.global_position + Vector2(0.0, 8.0)  # the trunk's column just under the broken top (the origin is the bird's feet on it)
	var n: int = _rng.randi_range(5, 7)
	for i: int in n:
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var v: Vector2 = Vector2(side * _rng.randf_range(0.3, 0.9), -_rng.randf_range(0.2, 0.9))
		grains.append({"p": Vector2(roundf(at.x + side * _rng.randf_range(6.0, 11.0)), roundf(at.y + _rng.randf_range(-4.0, 10.0))), "v": v,
			"life": _rng.randi_range(26, 40), "age": 0, "c": _rng.randi() % BARK.size(), "w": 2 if i < 3 else 1, "h": 1 if i < 3 else 1, "bark": true})
	pc.set_meta(&"r53_bark", n)


## The hook rings' drawn supports (RingHangers: chains, ropes, arms, gallows) shiver when he runs under a ring or comes within reach of it
## (a grapple pull ends there): +/-1 px, a fast damped shiver (period 6 ticks, ~24 ticks), the ring itself never moves.
const SHIVER_F: int = 24
var shivers: int = 0  ## tests / the probe


static func shiver_dx(since: int) -> int:
	if since < 0 or since >= SHIVER_F:
		return 0
	return roundi(1.4 * exp(-float(since) / 10.0) * sin(TAU * float(since) / 6.0))


func _tick_rings() -> void:
	var h: Hero = _hero()
	if h == null:
		return
	var hangers: Node2D = null
	for c: Node in room.get_children():
		if c is RingHangers:
			hangers = c as Node2D
	if hangers == null:
		return
	var any: bool = false
	var changed: bool = false
	var hc: Vector2 = h.global_position + Vector2(0.0, -20.0)
	for n: Node in get_tree().get_nodes_in_group(&"grapple_ring"):
		var r: Node2D = n as Node2D
		if r == null or not room.is_ancestor_of(r) or absf(r.global_position.x - h.global_position.x) > 400.0:
			continue
		var since: int = _t - int(r.get_meta(&"r53_shiver_t", -1000))
		if since > SHIVER_F + 20:
			var near: bool = hc.distance_to(r.global_position) <= 40.0  # a grapple pull ends here
			var under: bool = absf(h.global_position.x - r.global_position.x) <= 30.0 and h.global_position.y > r.global_position.y \
				and h.global_position.y - r.global_position.y < 230.0 and absf(h.velocity.x) > 150.0  # the gap rings hang high: the air he pushes past reaches them
			if near or under:
				r.set_meta(&"r53_shiver_t", _t)
				since = 0
				shivers += 1
		var dx: int = shiver_dx(since)
		if dx != 0 or since < SHIVER_F:
			any = true
		if int(r.get_meta(&"r53_shiver_dx", 0)) != dx:
			r.set_meta(&"r53_shiver_dx", dx)
			changed = true
	if any and not hangers.has_meta(&"r53_shiver"):
		hangers.set_meta(&"r53_shiver", true)
		changed = true
	elif not any and hangers.has_meta(&"r53_shiver"):
		hangers.remove_meta(&"r53_shiver")
		changed = true
	if changed:
		hangers.queue_redraw()


## The lamp's drawn flame (LivePlace's LiveSprite, a child of the lantern) rides with the cage.
func _carry(l: Node2D, dx: int) -> void:
	for c: Node in l.get_children():
		if c is LiveSprite:
			var ls: LiveSprite = c as LiveSprite
			if not ls.has_meta(&"r53_base_x"):
				ls.set_meta(&"r53_base_x", ls.position.x)
			ls.position.x = float(ls.get_meta(&"r53_base_x")) + float(dx)


func _draw() -> void:
	for g: Dictionary in grains:
		var p: Vector2 = (g["p"] as Vector2).round() - global_position.round()
		var big: bool = int(g["life"]) > 5  # the clumps break to single grains for their last ticks
		var sz: Vector2 = Vector2(int(g.get("w", 1)), int(g.get("h", 1))) if big else Vector2.ONE
		if bool(g.get("bark", false)):
			draw_rect(Rect2(p, sz), BARK_LIT if int(g.get("age", 99)) < 6 else BARK[int(g["c"]) % BARK.size()])
			continue
		draw_rect(Rect2(p, sz), bright if int(g.get("age", 99)) < BRIGHT_F else colors[int(g["c"]) % colors.size()])
