class_name ElementMark
extends Node2D
## Run 12 C6 (GG: "more elemental style attacks for all three types, with more visual clarity"): ONE colour and ONE shape per element,
## drawn in code with whole pixels and opaque palette colours around a skill's body (the vortex, a falling arrow, the plunging blade):
##   fire  orange (umbra ramp)    flame tongues licking UP, flickering every 2 ticks
##   frost cold blue (soul_ink)   a ring of 4-point crystals, still, a white glint walking round
##   storm violet-white           zigzag sparks jumping out and back, re-rolled every 3 ticks
##   void  ink violet             dots spiralling INWARD (it sucks)
##   blood crimson (ferrum ramp)  drops falling off it
## Behind the hero (z -1). `radius` is the size of the body it marks.

const RAMPS: Dictionary = {
	&"fire": ["#8a4410", "#bf5700", "#e8823a", "#ffc890"],
	&"frost": ["#4a4166", "#766c98", "#9af5dc", "#f8f2e0"],
	&"storm": ["#1a1526", "#4666e0", "#4666e0", "#f8f2e0"],
	&"void": ["#0b0912", "#1a1526", "#4a4166", "#766c98"],
	&"blood": ["#4e1030", "#9a1d3c", "#e0314a", "#ff7a66"],
}
const STATUS: Dictionary = {&"fire": &"burning", &"blood": &"bleeding", &"storm": &"shocked"}  ## StatusEffects kinds; frost freezes, void pulls harder
const SILHOUETTE: Dictionary = {&"fire": 1, &"frost": 2, &"storm": 3, &"void": 4, &"blood": 5}  ## element_arc.gdshader modes
const ELEMENTS: Array[StringName] = [&"fire", &"frost", &"storm", &"void", &"blood"]

var element: StringName = &""
var radius: float = 14.0
var t: int = 0
var cols: Array[Color] = []


static func make(el: StringName, r: float) -> ElementMark:
	var m: ElementMark = ElementMark.new()
	m.element = el
	m.radius = r
	m.name = "ElementMark"
	return m


## Critic b2 (GG: more visual clarity): the element's SHAPE, one picked pixelfx sheet each: fire a wall of licking flames and embers (calamity/path-ember),
## frost hard shards bursting up (ice/ice-spikes), storm a forked bolt (calamity/path-storm), void dark tendrils (shadow/shadow-flames), blood a crescent and
## falling drops (calamity/path-blood). `at` is a point on the floor; it centres on it, drawn behind him (z -1). No element: nothing.
static func burst(tree: SceneTree, el: StringName, at: Vector2, face: int) -> AnimatedSprite2D:
	if el == &"" or tree == null:
		return null
	var id: StringName = StringName("skill_burst_%s" % el)
	if not FxSpawner.has_fx(id):
		return null
	var e: Dictionary = FxSpawner.fx_entry(id)
	var size: Array = e.get("size", [0, 0])
	var piv: Array = e.get("pivot", [0, 0])
	var off: float = float(int(size[0]) / 2 - int(piv[0]))  # the sheet's middle over `at`
	var s: AnimatedSprite2D = FxSpawner.spawn_in(tree, id, at - Vector2(float(face) * off, 0.0), face, 0.0)
	if s != null:
		s.z_index = -1
		s.material = LightRoom.emissive_material()
		bursts += 1
	return s


static var bursts: int = 0  ## tests


static func colors_of(el: StringName) -> Array[Color]:
	var out: Array[Color] = []
	for h: Variant in (RAMPS.get(el, RAMPS[&"storm"]) as Array):
		out.append(Color(String(h)))
	return out


## A mark that rides a pooled shot (never its child: the pool reuses the node) and goes when the shot does.
static func follow_shot(p: Projectile, el: StringName) -> void:
	if p == null or el == &"":
		return
	var m: ElementMark = make(el, 9.0)  # pass 1 catch: 3 px could not be seen on a flying arrow
	m.follow = p
	m.follow_data = p.data
	m.follow_swap = swap_material(p.data.type, el)  # the arrow itself takes the element's colour (a teal arrow with orange sparks did not read as fire)
	p.light_energy = 0.0  # and no teal glow round it
	if p.is_in_group(&"light_sources"):
		p.remove_from_group(&"light_sources")
	FxSpawner.fx_root(p.get_tree()).add_child(m)
	m.global_position = p.global_position.round()


var follow: Projectile = null
var follow_data: AttackData = null
var follow_swap: ShaderMaterial = null
static var _swaps: Dictionary = {}


## An exact palette swap of a school's sheet to an element's ramp (the tiers' shader: nothing blended). Null when the school has no source ramp.
static func swap_material(school: StringName, el: StringName, shaped: bool = false) -> ShaderMaterial:
	var key: String = "%s_%s_%s" % [school, el, shaped]
	if _swaps.has(key):
		return _swaps[key] as ShaderMaterial
	var from: Array[Color] = WeaponTiers.fx_source(school) if school != &"" else ([Color("ff00ff"), Color("ff00fe"), Color("ff00fd"), Color("ff00fc")] as Array[Color])  # no school: the sheet is already in the element's colours
	var to: Array[Color] = colors_of(el)
	if from.size() < 4 or to.size() < 4:
		return null
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load("res://game/combat/element_arc.gdshader") as Shader
	for i: int in 4:
		mat.set_shader_parameter(StringName("from_%d" % i), from[i])
		mat.set_shader_parameter(StringName("to_%d" % i), to[i])
	mat.set_shader_parameter(&"mode", int(SILHOUETTE.get(el, 0)) if shaped else 0)
	mat.set_shader_parameter(&"rim", Color("b5b4d0"))
	_swaps[key] = mat
	return mat


## Tints the sheets a sword skill spawns (names starting with `prefix`) in the element's colours for `ticks`.
class Tint extends Node:
	var mat: ShaderMaterial = null
	var prefix: String = ""
	var left: int = 0

	func _physics_process(_delta: float) -> void:
		left -= 1
		if left <= 0 or mat == null:
			queue_free()
			return
		for c: Node in get_parent().get_children():
			_paint(c)
			for g: Node in c.get_children():  # a finisher keeps its sheet one level down
				_paint(g)

	func _paint(c: Node) -> void:
		if not (c is AnimatedSprite2D):
			return
		var n: String = String(c.name).trim_prefix("@")  # same-named siblings are "@name@2"
		for p: String in prefix.split(","):
			if n.begins_with(p):
				(c as AnimatedSprite2D).material = mat
				return


static func tint_arcs(tree: SceneTree, school: StringName, el: StringName, prefix: String, ticks: int, shaped: bool = false) -> void:
	if el == &"":
		return
	var t: Tint = Tint.new()
	t.mat = swap_material(school, el, shaped)
	t.prefix = prefix
	t.left = ticks
	FxSpawner.fx_root(tree).add_child(t)


func _ready() -> void:
	cols = colors_of(element)
	z_index = -1
	material = LightRoom.emissive_material()


func _physics_process(_delta: float) -> void:
	t += 1
	if follow_data != null:
		if follow == null or not is_instance_valid(follow) or not follow.active or follow.data != follow_data:
			if follow != null and is_instance_valid(follow) and follow._sprite != null and follow._sprite.material == follow_swap:
				follow._sprite.material = null  # the pool reuses the node: never pass the colour on
			queue_free()
			return
		global_position = follow.global_position.round()
		if follow_swap != null and follow._sprite != null and follow._sprite.material != follow_swap:
			follow._sprite.material = follow_swap
	queue_redraw()


func _px(p: Vector2, c: Color) -> void:
	draw_rect(Rect2(roundi(p.x), roundi(p.y), 1, 1), c)


func _draw() -> void:
	if element == &"" or cols.size() < 4:
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	match element:
		&"fire":  # tongues rising from the rim
			rng.seed = hash(Vector2i(get_instance_id(), t / 2))
			for i: int in 7:
				var a: float = TAU * float(i) / 7.0 + float(t) * 0.05
				var base: Vector2 = Vector2(cos(a), sin(a) * 0.6) * radius
				var h: int = rng.randi_range(6, 12)
				for k: int in h:
					_px(base + Vector2(0, -k), cols[3] if k == 0 else (cols[2] if k < h / 2 + 1 else cols[1]))
		&"frost":  # a still ring of crystals, a glint walking round
			for i: int in 6:
				var a: float = TAU * float(i) / 6.0
				var c: Vector2 = Vector2(cos(a), sin(a) * 0.7) * radius
				var glint: bool = (t / 6) % 6 == i
				for d: Vector2 in [Vector2.ZERO, Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
					_px(c + d, cols[3] if glint else (cols[3] if d == Vector2.ZERO else cols[2]))
				for k: int in range(2, 5):
					_px(c + Vector2(0, -k), cols[2])
					_px(c + Vector2(0, k), cols[2])
				_px(c + Vector2(-2, 0), cols[1])
				_px(c + Vector2(2, 0), cols[1])
		&"storm":  # zigzag sparks out and back
			rng.seed = hash(Vector2i(get_instance_id(), t / 3))
			for i: int in 4:
				var a: float = rng.randf() * TAU
				var p: Vector2 = Vector2(cos(a), sin(a)) * radius * 0.6
				for k: int in 7:
					var q: Vector2 = p + Vector2(cos(a), sin(a)) * 3.0 + Vector2(rng.randf_range(-1.5, 1.5), rng.randf_range(-1.5, 1.5))
					var n: int = maxi(absi(roundi(q.x - p.x)), absi(roundi(q.y - p.y)))
					for s: int in n + 1:
						_px(p.lerp(q, float(s) / float(maxi(1, n))), cols[3] if k < 2 else cols[2])
					p = q
		&"void":  # dots spiralling inward
			for i: int in 10:
				var life: float = fmod(float(t) * 0.025 + float(i) / 10.0, 1.0)
				var r: float = radius * 1.3 * (1.0 - life)
				var a: float = float(i) * 2.4 + life * 5.0
				_px(Vector2(cos(a), sin(a) * 0.7) * r, cols[3] if life > 0.7 else cols[2])
				_px(Vector2(cos(a), sin(a) * 0.7) * r + Vector2(1, 0), cols[2])
				_px(Vector2(cos(a), sin(a) * 0.7) * r + Vector2(0, 1), cols[2])
				_px(Vector2(cos(a), sin(a) * 0.7) * r + Vector2(1, 1), cols[1])
		&"blood":  # drops falling off it
			for i: int in 6:
				var life: int = (t + i * 7) % 24
				var x: float = (float(i) - 2.5) * radius / 3.0
				var y: float = radius * 0.3 + float(life) * 0.6
				_px(Vector2(x, y), cols[3] if life < 4 else cols[2])
				_px(Vector2(x + 1, y), cols[2])
				_px(Vector2(x, y + 1), cols[2])
				_px(Vector2(x + 1, y + 1), cols[2])
				_px(Vector2(x, y - 1), cols[1])
