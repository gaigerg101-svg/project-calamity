class_name HeatLob
extends Node2D
## Run 41 lane E (item 4, F2 BOSSES > R41 SNOW EXAM): the Wasteland Grenadier's own shot, HEAT LOB. A gout of burning Ichor thrown at where he stands; a BLOWING column of heat (B's HotVent, group `hot_vent`,
## duck-typed: state() == 2 and a `column` Rect2) it crosses CARRIES it up (the vent's numbers: lift 3000 px/s2 = 0.83 px/tick2, to 210 px/s = 3.5 px/tick), so it lands late and far where the first arc said
## it would not. Rule P9: ONE solid crimson ring on the first floor its path meets, from the throw, RECOMPUTED EVERY TICK through the columns (the ring slides while the heat has it; it never lies). It hurts like the
## Grenadier's acid (1 damage), and leaves the same puddle (amber) where it lands. Its own shape: a teardrop of fire (ink rim, amber body, a pale-hot core), not a glob and not a bomb (P2).

const LIFT: float = 0.84
const RISE: float = 3.5
const LIFE_F: int = 420
const AMBER: Array[Color] = [Color("3b221f"), Color("8a4410"), Color("bf5700"), Color("ffb040")]
const DANGER: Color = Color("c02a5a")
const HOT: Color = Color("ff5a5a")
const INK: Color = Color("12081a")
const PALE: Color = Color("ffe8c0")

var owner_enemy: IchorEnemy = null
var light_color: Color = Color("ffb040")  ## the room's LightRig reads these from every node in group light_sources (every glow has a source)
var light_energy: float = 0.5
var light_radius_px: int = 24
var vel: Vector2 = Vector2.ZERO
var gravity: float = 0.16
var age: int = 0
var damage: int = 1
var landing: Vector2 = Vector2.INF  ## where it will land NOW (recomputed every tick)
var lifted_ticks: int = 0  ## tests: ticks inside a blowing column
var lift: bool = true  ## Run 44 E: false = the heat never carries it (the Grenadier's show lob: its ring stays on the empty pit point even if a vent starts to blow mid-flight)
var landed_at: Vector2 = Vector2.INF  ## where it really burst
static var last_landed_at: Vector2 = Vector2.INF  ## tests: where the last one burst (the node is gone a frame later)
var _pos: Vector2 = Vector2.ZERO
var _done: bool = false


static func spawn(tree: SceneTree, from: IchorEnemy, at: Vector2, v: Vector2, g: float, lift_on: bool = true) -> HeatLob:
	var h: HeatLob = HeatLob.new()
	h.lift = lift_on
	h.name = "HeatLob"
	h.owner_enemy = from
	h.vel = v
	h.gravity = g
	h.damage = int(from.data.get("glob_dmg", 1)) if from != null else 1
	h._pos = at
	h.position = at.round()
	IchorDrop.layer(tree).add_child(h)
	return h


func _ready() -> void:
	add_to_group(&"light_sources")
	add_to_group(&"enemy_shots")
	z_index = 3
	landing = _predict()


## The blowing columns now, in world px.
static func columns(tree: SceneTree) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for n: Node in tree.get_nodes_in_group(&"hot_vent"):
		var v: Node2D = n as Node2D
		if v == null or not v.has_method(&"state") or int(v.call(&"state")) != 2:
			continue
		var c: Rect2 = v.get(&"column") as Rect2
		out.append(Rect2(v.global_position + c.position, c.size))
	return out


static func advance(cols: Array[Rect2], p: Vector2, v: Vector2, g: float) -> Array[Vector2]:
	var nv: Vector2 = Vector2(v.x, v.y + g)
	for c: Rect2 in cols:
		if c.has_point(p):
			nv.y = maxf(nv.y - LIFT, -RISE)
			break
	return [p + nv, nv]


## Where the path meets the first floor, flown by the same steps _physics_process takes.
func _predict() -> Vector2:
	var cols: Array[Rect2] = columns(get_tree()) if lift else ([] as Array[Rect2])
	var p: Vector2 = _pos
	var v: Vector2 = vel
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	for _i: int in LIFE_F:
		var nx: Array[Vector2] = advance(cols, p, v, gravity)
		var to: Vector2 = nx[0]
		var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(p, to, Actor.L_WORLD | (Actor.L_ONEWAY if nx[1].y > 0.0 else 0))
		var hit: Dictionary = space.intersect_ray(q)
		if not hit.is_empty():
			return (hit["position"] as Vector2).round()
		p = to
		v = nx[1]
	return Vector2.INF


func _physics_process(_d: float) -> void:
	if _done:
		return
	age += 1
	if age > LIFE_F:
		queue_free()
		return
	var cols: Array[Rect2] = columns(get_tree()) if lift else ([] as Array[Rect2])
	var from: Vector2 = _pos
	var nx: Array[Vector2] = advance(cols, from, vel, gravity)
	for c: Rect2 in cols:
		if c.has_point(from):
			lifted_ticks += 1
			break
	vel = nx[1]
	var to: Vector2 = nx[0]
	var sweep: Rect2 = Rect2(from - Vector2(4, 4), Vector2(8, 8)).merge(Rect2(to - Vector2(4, 4), Vector2(8, 8)))
	for n: Node in get_tree().get_nodes_in_group(Hurtbox.GROUP):
		var hb: Hurtbox = n as Hurtbox
		if hb == null or not hb.enabled or hb.team != &"hero" or not hb.is_inside_tree():
			continue
		if sweep.intersects(hb.global_rect()):
			var info: HitInfo = HitInfo.new()
			info.attacker = owner_enemy if is_instance_valid(owner_enemy) else null
			info.damage = damage
			info.team = &"enemy"
			info.kind = &"red"
			info.parryable = false
			info.source_pos = from
			info.contact = to.round()
			info.knockback = Vector2(signf(vel.x) * 140.0, -100.0)
			# R55D begin: lane D (Run 55, RULES R5): the knock stops at an edge (R55AttackSets.edge_stop: SnowEnemies.edge_knock for a shot too)
			R55AttackSets.edge_stop(hb, info)
			# R55D end
			if hb.receive(info):
				if is_instance_valid(owner_enemy):
					owner_enemy.damage_dealt += damage
				_burst(to, false)
				return
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(from, to, Actor.L_WORLD | (Actor.L_ONEWAY if vel.y > 0.0 else 0))
	var hit: Dictionary = space.intersect_ray(q)
	if not hit.is_empty():
		_burst(hit["position"] as Vector2, true)
		return
	_pos = to
	position = _pos.round()
	landing = _predict()
	queue_redraw()


## It lands: the ground burns where it lands (the Grenadier's amber puddle).
func _burst(at: Vector2, on_world: bool) -> void:
	_done = true
	landed_at = at.round()
	HeatLob.last_landed_at = landed_at
	if on_world:
		# R55D begin: lane D (Run 55, BUGS_D D5): a lob whose thrower died in its flight hands on null, never a freed enemy
		var p: AcidGlob.AcidPuddle = AcidGlob.AcidPuddle.spawn(get_tree(), owner_enemy if is_instance_valid(owner_enemy) else null, at.round())
		# R55D end
		p.ramp = WlGrenadier.ICHOR_RAMP
	queue_free()


func _draw() -> void:
	if landing != Vector2.INF:
		var c: Vector2 = landing - position
		var cells: Array[Vector2i] = AcidGlob.ring_cells(12, 4)
		for cell: Vector2i in cells:
			draw_rect(Rect2(c + Vector2(cell) + Vector2(0.0, 1.0), Vector2.ONE), INK)
		for cell2: Vector2i in cells:
			draw_rect(Rect2(c + Vector2(cell2), Vector2.ONE), DANGER)
	# a teardrop of fire: a round head (ink rim, amber body, pale-hot core) with a pointed tail of embers along its path (never a square block)
	var dir_back: Vector2 = (-vel.normalized()) if vel.length() > 0.1 else Vector2(0.0, 1.0)
	for k: int in 4:  # the tail, thinning out
		var e: Vector2 = (dir_back * float(3 + k * 3)).round()
		var rr: int = 3 - k / 2 if k < 3 else 1
		HeatLob.disc(self, Vector2i(int(e.x), int(e.y)), rr + 1, INK)
	HeatLob.disc(self, Vector2i.ZERO, 6, INK)
	for k2: int in 4:
		var e2: Vector2 = (dir_back * float(3 + k2 * 3)).round()
		HeatLob.disc(self, Vector2i(int(e2.x), int(e2.y)), (3 - k2 / 2 if k2 < 3 else 1), AMBER[1] if k2 > 1 else AMBER[2])
	HeatLob.disc(self, Vector2i.ZERO, 5, AMBER[1])
	HeatLob.disc(self, Vector2i.ZERO, 4, AMBER[2])
	HeatLob.disc(self, Vector2i(-1, -1), 2, AMBER[3])
	draw_rect(Rect2(-1, -1, 2, 2), PALE if (age / 3) % 2 == 0 else HOT)


## A filled disc of whole pixels (rows of runs), centred c, radius r.
static func disc(ci: CanvasItem, c: Vector2i, r: int, col: Color) -> void:
	for dy: int in range(-r, r + 1):
		var w: int = int(floor(sqrt(maxf(0.0, float(r * r) - float(dy * dy)) + 0.25)))
		ci.draw_rect(Rect2(float(c.x - w), float(c.y + dy), float(2 * w + 1), 1.0), col)
