class_name IchorPickup
extends Node2D
## Run 45 lane M (items 2 and 6; GG 22 Nov: "some enemies need to drop it and have an animation when you pick it up", "it just stays smiling and stays up"): the ONE
## "a body turns into Ichor and it flies to him" animation. Lane B's boss death (game/bosses/boss_death.gd) calls it where a boss dissolves; the named enemies' drop table
## (data/ichor_drops.json, EnemyIchorDrops) can too.
##   IchorPickup.burst(at, amount) -> int      (amount 0 = a VISUAL-ONLY spray of VISUAL_SHARDS shards that fly to the counter and pay nothing, no hop, no sound: lane B's boss
##                                              death where a kill pays no Ichor in the rooms; a negative amount = nothing)  a spray of golden shards leaves `at` (world px), each carrying a share of `amount`; they spread, hang, then fly to the
##                                              HUD counter (IchorTarget.aim: the counter where it is shown, else his chest), one after another; each landing pays its share
##                                              (Inventory.earn_ichor), the counter hops (HeroHud.ichor_landed), the LAST one plays the sound. Returns the shard count.
## Whole pixels only (positions rounded, drawn rects, palette ichor ramp, alpha 0 / 255). No hero in the tree: the amount is paid at once (a headless test, a cutscene).
## The shard's drawing is IchorIcon.draw_shard (game/ui/ichor_icon.gd) when that file exists; until then the 5 x 7 shard of EnemyIchor.

const MAX_SHARDS: int = 14
const VISUAL_SHARDS: int = 10  ## the spray of burst(at, 0): it pays nothing
const FLY_MAX_F: int = 54  ## every shard lands within hang + this
const SPREAD_F: int = 10  ## ticks the burst keeps its speed before it damps
const STAGGER_F: int = 2  ## the k-th shard hangs this much longer: they leave one after another, never as one blob
const HANG_F: int = 12
const GOLDEN: float = 2.39996

static var paid_total: int = 0  ## tests
static var bursts: int = 0  ## tests
static var landed: int = 0  ## tests: shards that have landed
static var _seq: int = 0

var amount: int = 0  ## this shard's share
var hero: Node2D = null
var t: int = 0
var last_one: bool = false
var _paid_any: bool = false  ## this burst pays Ichor (false = the visual-only spray: no sound)
var shard_k: int = 0
var _pos: Vector2 = Vector2.ZERO
var _vel: Vector2 = Vector2.ZERO
var _hang: int = HANG_F
var _trail: Array[Vector2] = []


## Spawns the burst. Returns how many shards were made (0 = nothing to pay).
static func burst(at: Vector2, amount: int) -> int:
	if amount < 0:
		return 0
	var visual: bool = amount == 0
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null:
		Inventory.earn_ichor(amount)
		paid_total += amount
		return 0
	bursts += 1
	var h: Node2D = tree.get_first_node_in_group(&"hero") as Node2D
	if h == null:
		Inventory.earn_ichor(amount)  # nobody to fly to: paid at once (Run 25: nothing is ever lost)
		paid_total += amount
		return 0
	var count: int = VISUAL_SHARDS if visual else mini(amount, clampi(amount / 2 + 3, 3, MAX_SHARDS))
	var parent: Node = IchorDrop.layer(tree)
	var base: int = amount / count
	var extra: int = amount - base * count
	for k: int in count:
		var s: IchorPickup = IchorPickup.new()
		s.name = "IchorPickup"
		s.hero = h
		s.shard_k = _seq + k
		s.amount = base + (1 if k < extra else 0)
		s.last_one = k == count - 1
		s._paid_any = not visual
		var a: float = float(_seq + k) * GOLDEN
		var sp: float = 2.6 + 1.6 * absf(sin(float(k) * 1.9))
		s._vel = Vector2(cos(a), sin(a) * 0.75 - 0.45) * sp  # sprays up and out, never straight down into the floor
		s._pos = at.round()
		s._hang = HANG_F + k * STAGGER_F
		s.position = at.round()
		parent.add_child(s)
	_seq += count
	return count


static func reset_for_test() -> void:
	paid_total = 0
	bursts = 0
	landed = 0
	_seq = 0


func _ready() -> void:
	z_index = 2


func _physics_process(_delta: float) -> void:
	if hero == null or not is_instance_valid(hero):
		_pay()
		queue_free()
		return
	t += 1
	if t <= _hang:
		if t > SPREAD_F:
			_vel *= 0.8
		_vel.y += 0.06  # a little weight: the spray falls back as it hangs
		_pos += _vel
		position = _pos.round()
		return
	var f: int = t - _hang
	var to: Vector2 = IchorTarget.aim(hero) - _pos
	var k: float = clampf(float(f) / 14.0, 0.0, 1.0)
	var step: float = IchorTarget.step(lerpf(2.0, 11.0, k * k), to.length(), FLY_MAX_F - f, hero)
	if to.length() <= step or f >= FLY_MAX_F:
		_arrive()
		return
	_trail.push_front(_pos)
	if _trail.size() > 3:
		_trail.pop_back()
	_pos += to.normalized() * step
	position = _pos.round()
	queue_redraw()


func _arrive() -> void:
	_pay()
	landed += 1
	if last_one and _paid_any:
		SoundCues.play_id(get_tree(), &"ichor_pickup")
	queue_free()


func _pay() -> void:
	if amount <= 0:
		return  # a visual shard: no payment, no hop
	if hero != null and is_instance_valid(hero) and not IchorTarget.arrived(hero, amount) and last_one:
		IchorDrop.play_once(get_tree(), &"pickup", IchorDrop.CHEST, true, hero)  # no counter shown: the one flash on his chest, once per burst
	Inventory.earn_ichor(amount)
	paid_total += amount
	amount = 0


func _draw() -> void:
	for i: int in _trail.size():  # a short tail of whole pixels behind a flying shard (the colder the older)
		var q: Vector2 = (_trail[i] - _pos).round()
		draw_rect(Rect2(q, Vector2.ONE), EnemyIchor.GOLD[2 - mini(i, 2)])
	EnemyIchor.draw_shard(self, t)
