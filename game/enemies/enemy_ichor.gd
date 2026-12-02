class_name EnemyIchor
extends Node2D
## Run 11 lane B: the Ichor an Ichor-warped enemy drops. Lead (b1 critic): the pick-10 crystal (38 x 60, ~36 ticks) is taller than the
## hero; an enemy's drop stays small and quick: one 5 x 7 Ichor shard per 1-2 Ichor (at most 4), popping out of the body, hanging
## HANG_F ticks, then flying to the hero's chest within FLY_MAX_F. The LAST shard to arrive pays the whole amount the way IchorDrop does
## (Inventory.add_ichor, the pick-11 pickup flash on his chest, the ichor_pickup sound). Whole pixels, ichor ramp, alpha 0 / 255.

const GOLD: Array[Color] = [Color("8a4410"), Color("e08a14"), Color("ffc934"), Color("fff08a")]
const INK: Color = Color("0b0912")
const HANG_F: int = 8
const FLY_MAX_F: int = 20
const CHEST: Vector2 = Vector2(0.0, -28.0)

var amount: int = 0  ## paid on arrival (only the last shard carries it)
var hero: Node2D = null
var t: int = 0
var _vel: Vector2 = Vector2.ZERO
var _pos: Vector2 = Vector2.ZERO
static var paid_total: int = 0  ## tests


static func spawn(tree: SceneTree, at: Vector2, n: int) -> void:
	if n <= 0:
		return  # Run 25: nothing to drop draws nothing (OPEN DOORS clears a room with no Ichor; a scaled wave may drop none)
	var h: Node2D = tree.get_first_node_in_group(&"hero") as Node2D
	var count: int = clampi(ceili(float(n) / 2.0), 1, 4)
	for i: int in count:
		var s: EnemyIchor = EnemyIchor.new()
		s.name = "EnemyIchor"
		s.hero = h
		s.amount = n if i == count - 1 else 0
		var ang: float = -PI * 0.5 + (float(i) - float(count - 1) * 0.5) * 0.7
		s._vel = Vector2(cos(ang), sin(ang)) * 2.2
		s._pos = at
		s.position = at.round()
		IchorDrop.layer(tree).add_child(s)


func _ready() -> void:
	add_to_group(&"light_sources")
	z_index = 1


var light_color: Color = Color("ffc934")
var light_energy: float = 0.3
var light_radius_px: int = 10


func _physics_process(_delta: float) -> void:
	t += 1
	if hero == null or not is_instance_valid(hero):
		if amount > 0:
			Inventory.earn_ichor(amount)
		queue_free()
		return
	if t <= HANG_F:
		_vel *= 0.8
		_pos += _vel
	else:
		var to: Vector2 = IchorTarget.aim(hero) - _pos  # Run 22 B: the HUD counter where it is shown, else his chest
		var step: float = IchorTarget.step(lerpf(3.0, 12.0, clampf(float(t - HANG_F) / 10.0, 0.0, 1.0)), to.length(), FLY_MAX_F - (t - HANG_F), hero)
		if to.length() <= step or t - HANG_F >= FLY_MAX_F:
			_arrive()
			return
		_pos += to.normalized() * step
	position = _pos.round()
	queue_redraw()


func _arrive() -> void:
	if amount > 0:
		var tree: SceneTree = get_tree()
		if not IchorTarget.arrived(hero, amount):  # Run 22 B: on the counter the HUD ticks up instead of the flash on his chest
			IchorDrop.play_once(tree, &"pickup", CHEST, false, hero)
		Inventory.earn_ichor(amount)
		SoundCues.play_id(tree, &"ichor_pickup")
		paid_total += amount
	queue_free()


func _draw() -> void:
	EnemyIchor.draw_shard(self, t)


## Run 45 M: the shard's drawing as a static (IchorPickup draws the same one): a 5 x 7 shard: ink rim, two golds, a bright core; it twinkles every 4 ticks.
static func draw_shard(ci: CanvasItem, tick: int) -> void:
	if IchorIcon.on():  # Run 45 M: F2 R45 ICHOR ON = the new faceted gold crystal (7 x 9) on every shard
		IchorIcon.draw_shard(ci, tick)
		return
	for p: Vector2i in [Vector2i(0, -3), Vector2i(-1, -2), Vector2i(1, -2), Vector2i(-2, -1), Vector2i(2, -1), Vector2i(-2, 0), Vector2i(2, 0),
			Vector2i(-2, 1), Vector2i(2, 1), Vector2i(-1, 2), Vector2i(1, 2), Vector2i(0, 3)]:
		ci.draw_rect(Rect2(Vector2(p), Vector2.ONE), INK)
	for y: int in range(-2, 3):
		var w: int = 1 if absi(y) == 2 else 3
		for x: int in range(-(w / 2), w / 2 + 1):
			ci.draw_rect(Rect2(Vector2(x, y), Vector2.ONE), GOLD[2] if x <= 0 else GOLD[1])
	ci.draw_rect(Rect2(Vector2(-1, -1), Vector2.ONE), GOLD[3] if (tick / 4) % 2 == 0 else GOLD[2])
