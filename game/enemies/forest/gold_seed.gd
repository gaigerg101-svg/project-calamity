class_name GoldSeed
extends Node2D
## Run 45 lane M, item 5 (GG 22 Nov: "the parry should be an enemy that shoots a slow projectile"): the Gold Bloom's seed, the PARRY lesson. A slow, gold, drawn-in-flight seed that flies at where the
## hero stood when its tell began, straight with a gentle sag, slow enough to read from the first tick (flight_f ticks for the whole way, never faster than MAX_PX_F). It is the only gold thing on the
## screen (gold means parry). It hurts once (ForestHazards.hit_hero with gold: true, shot: self: HitInfo.parryable, kind gold): a perfect parry (F as it reaches him) sends it back at the Bloom, which it
## kills (parried_dmg), the seed bursting in gold chips; a miss costs one hit (damage 1) and the seed bursts on him. It never lives past life_f and leaves with the room. Group `forest_hazard`.
## Looks: the pixelfx seed class (assets/enemies/fx/shots/gold_seed.png, picked by eye on proofs/fx_pick/r45_m_seed.html) when the sheet exists; until then a code-drawn almond with a halo.

const GROUP: StringName = &"forest_hazard"
const MAX_PX_F: float = 1.9  ## never faster than this (114 px a second): a slow shot
const GOLD: Array[Color] = [Color("8a5a1e"), Color("e08a14"), Color("ffc934"), Color("fff08a")]
const INK: Color = Color("12081a")

var owner_node: Node = null
var from_pos: Vector2 = Vector2.ZERO
var to_pos: Vector2 = Vector2.ZERO
var flight_f: int = 100
var damage: int = 1
var parried_dmg: int = 5
var life_f: int = 360
var age: int = 0
var parried: bool = false
var hits: int = 0
var _marked: Array[Hurtbox] = []
var _back_f: int = 0
var _back_from: Vector2 = Vector2.ZERO
var _pos: Vector2 = Vector2.ZERO


## Spawns the seed at `at` flying to `target` over `flight_f` ticks (raised to the slowest flight the speed cap allows).
static func spawn(parent: Node, at: Vector2, target: Vector2, flight: int, dmg: int, from: Node, parried_damage: int = 5) -> GoldSeed:
	var s: GoldSeed = GoldSeed.new()
	s.name = "GoldSeed"
	s.owner_node = from
	s.from_pos = at.round()
	s.to_pos = target.round()
	s.flight_f = maxi(flight, ceili(at.distance_to(target) / MAX_PX_F))
	s.damage = dmg
	s.parried_dmg = parried_damage
	s.z_index = 40
	s._pos = at
	parent.add_child(s)
	s.global_position = at.round()
	s.add_to_group(GROUP)
	return s


func _ready() -> void:
	add_to_group(&"light_sources")


var light_color: Color = Color("ffc934")
var light_energy: float = 0.5
var light_radius_px: int = 26


## The shot is in its gold window the whole way in (it is the lesson: gold from the first tick).
func is_gold() -> bool:
	return not parried


## The hero's perfect parry (HeroCombat calls it through info.projectile): it goes back at the Bloom.
func on_parried(_by: Node) -> void:
	if parried:
		return
	parried = true
	_back_f = 0
	_back_from = _pos
	# R56A begin (BUGS L1 / A1: a Bloom killed while its seed is in the air)
	if is_instance_valid(owner_node) and owner_node.has_method(&"on_seed_parried"):
	# R56A end
		owner_node.call(&"on_seed_parried", self)


func _physics_process(_delta: float) -> void:
	age += 1
	if parried:
		_back_f += 1
		# R56A begin (BUGS L1 / A1: test validity before `is` (a freed left operand is a SCRIPT ERROR))
		var home: Vector2 = (owner_node as Node2D).global_position + Vector2(0.0, -34.0) if is_instance_valid(owner_node) and owner_node is Node2D else from_pos
		# R56A end
		var k: float = minf(1.0, float(_back_f) / 16.0)
		_pos = _back_from.lerp(home, k)
		global_position = _pos.round()
		queue_redraw()
		if k >= 1.0:
			if owner_node != null and is_instance_valid(owner_node) and owner_node.has_method(&"on_seed_returned"):
				owner_node.call(&"on_seed_returned", self, parried_dmg)
			FxSpawner.spawn_in(get_tree(), &"hit_spark", global_position, 1, 0.0)
			queue_free()
		return
	var k2: float = clampf(float(age) / float(flight_f), 0.0, 1.0)
	_pos = from_pos.lerp(to_pos, k2)
	_pos.y += 14.0 * sin(k2 * PI)  # a gentle sag toward the middle of the flight (never a lob: it stays readable)
	global_position = _pos.round()
	queue_redraw()
	var r: Rect2 = Rect2(_pos - Vector2(5.0, 6.0), Vector2(10.0, 12.0))
	# R56A begin (BUGS L1 / A1)
	if ForestHazards.hit_hero(get_tree(), r, owner_node if is_instance_valid(owner_node) else null, damage, _pos, Vector2(float(signi(int(to_pos.x - from_pos.x))) * 70.0, -50.0), _marked, true, self):
	# R56A end
		hits += 1
		FxSpawner.spawn_in(get_tree(), &"hit_spark", _pos.round(), 1, 0.0)
		if not parried:
			queue_free()
			return
	if age >= life_f or (age > flight_f + 40):
		queue_free()


func _draw() -> void:
	var dir: Vector2 = (to_pos - from_pos) if not parried else (from_pos - to_pos)
	if ShotLooks.draw_frame(self, &"gold_seed", Vector2.ZERO, age, dir):  # the picked pixelfx comet (data/shot_looks.json gold_seed), aimed along its flight
		return
	# an almond 12 tall with a halo that breathes: ink rim, gold ramp, the hot core one pixel (the parry colours; nothing else on screen is gold)
	var pulse: int = (age / 5) % 2
	for y: int in range(-6, 7):
		var hw: int = 3 - (absi(y) * 3) / 7
		for x: int in range(-hw - 1, hw + 2):
			if absi(x) == hw + 1:
				draw_rect(Rect2(Vector2(x, y), Vector2.ONE), INK)
			elif absi(x) == hw:
				draw_rect(Rect2(Vector2(x, y), Vector2.ONE), GOLD[1])
			else:
				draw_rect(Rect2(Vector2(x, y), Vector2.ONE), GOLD[2] if absi(y) > 1 else GOLD[3])
	draw_rect(Rect2(Vector2(-1, -1), Vector2(2, 3)), GOLD[3])
	for d: Vector2i in [Vector2i(-6, 0), Vector2i(6, 0), Vector2i(0, -9), Vector2i(0, 9)] if pulse == 0 else [Vector2i(-5, -5), Vector2i(5, -5), Vector2i(-5, 5), Vector2i(5, 5)]:
		draw_rect(Rect2(Vector2(d), Vector2.ONE), GOLD[2])
