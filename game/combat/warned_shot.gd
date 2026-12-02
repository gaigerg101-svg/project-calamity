class_name WarnedShot
extends Node2D
## Run 36 lane B, item 2 (rule D6): ONE projectile system for the new Forest boss and the new enemies. A shot that SHOWS where it will go before it can hit:
##   the spawn flash   for `warn_f` ticks the shot only charges at its spawn point: a square flash that shrinks onto a hot core (harmless, it does not move)
##   the impact glow   from the first tick a flat crimson glow lies on the floor where the shot will land (predicted by running its own arc), pulsing hotter as it
##                     comes; a straight shot (no gravity) shows a solid line to the arena edge instead; never dotted, never a ring of dots
##   the light         the shot and its impact glow carry a small light source (group light_sources, game/bosses/forest/glow_source.gd): it reads in a dark room and
##                     lights the floor where it lands (lane L's rooms)
## After the warn it flies (a sap glob: the Sapheart's dart shape recoloured, slow, drawn along its flight), hurts the hero once (ForestHazards.hit_hero), and
## bursts on the floor. Hit-stop is per entity: a hazard never freezes. Group `forest_hazard` (ForestHazards.clear removes it).
## Numbers come from the owner's data (data/bosses/rot_serpent.json "warn_f", "speed", "grav"); tests/r36_b_projectile_test.gd holds warn >= WARN_MIN.

const GROUP: StringName = &"forest_hazard"
const WARN_MIN: int = 14  ## the shortest warn a shot may have (0.23 s: the flash is small and the arc is slow; a tell of the move comes before it)
const INK: Color = Color("12081a")
const RED_LO: Color = Color("5a1e2e")
const RED_MID: Color = Color("c02a5a")
const RED_HOT: Color = Color("ff4f88")
const HOT_CORE: Color = Color("ffc890")  ## the wound's heat in the shot's core (never gold: gold is the parry)
const GLOW_SCRIPT: Script = preload("res://game/bosses/forest/glow_source.gd")

var kind: String = "glob"
var look: StringName = &""  ## Run 38 E (rule P2): the shooter's own look (data/shot_looks.json); "" = the shared dart (Run 37, and F2 R38 SHOT LOOKS OFF)
var vel: Vector2 = Vector2.ZERO
var grav: float = 0.0
var warn_f: int = 16
var life_f: int = 360
var damage: int = 1
var owner_node: Node = null
var floor_y: float = 320.0
var arena: Rect2 = Rect2(0, 0, 640, 360)
var age: int = 0
var impact: Vector2 = Vector2.ZERO  ## where it will land (ZERO = none: a straight shot)
var line_to: Vector2 = Vector2.ZERO  ## a straight shot: the end of its shown path
var landed: bool = false
var hits: int = 0
var _pos: Vector2 = Vector2.ZERO
var _marked: Array[Hurtbox] = []
var _light: Node2D = null
var _impact_light: Node2D = null


static func spawn(parent: Node, at: Vector2, v: Vector2, g: float, warn: int, dmg: int, from: Node, floor_line: float, bounds: Rect2, shot_look: StringName = &"") -> WarnedShot:
	var s: WarnedShot = WarnedShot.new()
	s.name = "WarnedShot"
	s.look = shot_look if ShotLooks.enabled() else &""
	s.vel = v
	s.grav = g
	s.warn_f = maxi(WARN_MIN, warn)
	s.damage = dmg
	s.owner_node = from
	s.floor_y = floor_line
	s.arena = bounds
	s._pos = at
	s.z_index = 40
	s.impact = s.predict() if g != 0.0 else Vector2.ZERO  # known before _ready: the impact point gets its own light
	if g == 0.0:
		s.line_to = at + v.normalized() * 600.0
	parent.add_child(s)
	s.global_position = at.round()
	s.add_to_group(GROUP)
	return s


## Where this arc meets the floor (run on its own numbers: the shown glow is the real landing).
func predict() -> Vector2:
	var p: Vector2 = _pos
	var v: Vector2 = vel
	for _i: int in 600:
		v.y += grav
		p += v
		if p.y >= floor_y:
			return Vector2(p.x, floor_y)
	return Vector2.ZERO


func _ready() -> void:
	_light = _glow(Color(1.0, 0.35, 0.3), 0.6, 40)
	if impact != Vector2.ZERO:
		_impact_light = _glow(Color(1.0, 0.25, 0.4), 0.35, 30)


func _glow(c: Color, e: float, r: int) -> Node2D:
	var g: Node2D = Node2D.new()
	g.set_script(GLOW_SCRIPT)
	g.set(&"light_color", c)
	g.set(&"light_energy", e)
	g.set(&"light_radius_px", r)
	add_child(g)
	return g


func is_warning() -> bool:
	return age <= warn_f


func _physics_process(_delta: float) -> void:
	age += 1
	if age > warn_f:
		vel.y += grav
		_pos += vel
		global_position = _pos.round()
		# R56A begin (BUGS L1 / A1: a shooter killed while its shot is live; the shot goes on with no owner)
		if ForestHazards.hit_hero(get_tree(), Rect2(_pos - Vector2(4, 4), Vector2(8, 8)), owner_node if is_instance_valid(owner_node) else null, damage, _pos, Vector2(signf(vel.x) * 60.0, -40.0), _marked):
		# R56A end
			hits += 1
			_burst()
			return
		if grav != 0.0 and _pos.y >= floor_y:
			landed = true
			_burst()
			return
		if age >= life_f or not arena.grow(24.0).has_point(_pos):
			queue_free()
			return
	if _impact_light != null:
		_impact_light.global_position = impact.round() + Vector2(0.0, -3.0)
	visible = true
	queue_redraw()


func _burst() -> void:
	FxSpawner.spawn_in(get_tree(), &"hit_spark", _pos.round(), 1, 0.0)
	queue_free()


## Pixels only (whole pixels, nothing scaled or rotated): the flash and the shot are drawn rects; the impact glow is a flat solid lens on the floor.
func _draw() -> void:
	var near: float = 1.0
	if impact != Vector2.ZERO:
		var to_go: float = maxf(0.0, impact.y - _pos.y)
		near = clampf(1.0 - to_go / 220.0, 0.0, 1.0)
		var m: Vector2 = impact.round() - global_position
		var hot: bool = age > warn_f or age % 8 < 4
		_lens(m, 7 + int(near * 4.0), RED_HOT if (near > 0.6 and hot) else RED_MID)
	elif line_to != Vector2.ZERO and age <= warn_f + 6 and look != &"":
		# Run 38 E (rule P4): a straight shot shows its path as ONE solid line (never dashes), from tick 8: a dark base under a crimson row, thicker as the flash gets hot
		var e2: Vector2 = (line_to - global_position)
		var n2: int = int(e2.length())
		var d2: Vector2 = e2.normalized()
		if age >= 8:
			for i2: int in range(8, n2, 1):
				var q2: Vector2 = (d2 * float(i2)).round()
				draw_rect(Rect2(q2 + Vector2(0, 1), Vector2.ONE), RED_LO)
				draw_rect(Rect2(q2, Vector2.ONE), RED_HOT if age >= warn_f - 5 else RED_MID)
	elif line_to != Vector2.ZERO and age <= warn_f + 6:
		var e: Vector2 = (line_to - global_position)
		var steps: int = int(e.length())
		var d: Vector2 = e.normalized()
		for i: int in range(6, steps, 1):
			var p: Vector2 = (d * float(i)).round()
			draw_rect(Rect2(p, Vector2.ONE), RED_LO if i % 6 < 3 else RED_MID)
	if age <= warn_f:
		var k: float = float(age) / float(maxi(1, warn_f))
		var r: int = roundi(lerpf(6.0, 2.0, k))
		var col: Color = RED_HOT if age >= warn_f - 5 else RED_MID
		draw_rect(Rect2(Vector2(-r - 1, -r - 1), Vector2(2 * r + 3, 2 * r + 3)), INK, false, 1.0)
		draw_rect(Rect2(Vector2(-r, -r), Vector2(2 * r + 1, 2 * r + 1)), col, false, 1.0)
		draw_rect(Rect2(Vector2(-1, -1), Vector2(3, 3)), HOT_CORE)
		return
	if look != &"" and ShotLooks.draw_frame(self, look, Vector2.ZERO, age - warn_f, vel):  # Run 38 E: the shooter's own drawing in flight (an ice shard spins, a mote trails)
		return
	var px: Dictionary[Vector2i, Color] = ForestHazards.dart_pixels(vel, true, 2)
	for q: Vector2i in px.keys():
		if px[q] == ForestHazards.DART_TRAIL:
			continue
		for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if not px.has(q + o):
				draw_rect(Rect2(Vector2(q + o), Vector2.ONE), INK)
	for q: Vector2i in px.keys():
		var c: Color = px[q]
		if c == ForestHazards.DART_CORE:
			c = HOT_CORE
		draw_rect(Rect2(Vector2(q), Vector2.ONE), c)


## A flat lens of `half` px either side of `at`, 3 rows deep, solid (the glow where it lands).
func _lens(at: Vector2, half: int, col: Color) -> void:
	draw_rect(Rect2(at + Vector2(-half - 1, -1), Vector2(2 * half + 2, 3)), INK)
	draw_rect(Rect2(at + Vector2(-half, -1), Vector2(2 * half, 1)), RED_LO)
	draw_rect(Rect2(at + Vector2(-half + 2, 0), Vector2(2 * half - 4, 1)), col)
	draw_rect(Rect2(at + Vector2(-half + 4, 1), Vector2(maxi(2, 2 * half - 8), 1)), RED_LO)
