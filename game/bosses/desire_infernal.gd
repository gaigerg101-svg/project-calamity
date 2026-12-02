class_name DesireInfernal
extends Node2D
## Run 21 D (GG, 13 Nov 20:46: "attack are too easy to doge need to feel like terraria calamity or infernum"): one F2 row,
## F2 DESIRE > R21 INFERNAL (ON; OFF = Run 20 exactly), numbers in data/bosses/infernal.json. It raises the pressure of every form:
##   - every crimson shot flies SHOT SPEED x faster (gold shots keep Run 20's speed: the parry reads the same);
##   - the main volleys carry COUNT x more shots, the per-phase budgets (10/12/16) grow SHOTS CAP x;
##   - the breath between attacks is GAP x as long;
##   - curving shots turn up to TURN (deg/s), steer until HOME STOP (s) before reach, at up to SPEED x RUN of his run;
##   - a second pattern overlaps the first (a LAYER): after a move starts, a short flare at its halo/head/chest (TELL ticks, the
##     fan's own shape: a flare where it leaves), then an aimed fan from that other point while the main move plays;
##   - the Fall keeps on him: it closes in when he is farther than SKY FAR (px) for SKY FAR ticks.
## Danger stays crimson-magenta with the 1 px dark outline (DesireShot draws both); gold still means parry only.

const TAB: String = "DESIRE"
const PATH: String = "res://data/bosses/infernal.json"

static var _cfg: Dictionary = {}
static var layers_started: int = 0  ## tests
static var layer_shots: int = 0  ## tests
static var _k: int = 0

var owner_d: Node2D = null
var hero: Node2D = null
var offset: Vector2 = Vector2.ZERO
var phase: int = 1
var n: int = 5
var px_t: float = 2.6
var delay: int = 26
var tell: int = 20
var t: int = 0
var look: StringName = &"feather"


static func register_f2() -> void:
	F2Tunables.add_toggle(TAB, &"r21_infernal", "R21 INFERNAL", "Run 21 (GG: attacks too easy to dodge, like Calamity/Infernum): faster shots (x1.4), +50% volleys, 40% shorter gaps, a second pattern overlapping the first, sharper homing (150 deg/s), the Fall stays on you. Off: Run 20 exactly", true)


static func on() -> bool:
	return F2Tunables.get_b(&"r21_infernal", true)


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		var txt: String = FileAccess.get_file_as_string(PATH)
		var parsed: Variant = JSON.parse_string(txt)
		if parsed is Dictionary:
			_cfg = parsed as Dictionary
	return _cfg


static func f(key: String, dflt: float) -> float:
	# R63Z begin
	var z: Dictionary = R63ZLast.infernal()  # Z1 lever 2 (the lead, 02:08; row ON, the last fight after the door): wider gaps, fewer and slower-told layers; never more damage or less
	if z.has(key):
		return float(z[key])
	# R63Z end
	return float(cfg().get(key, dflt))


static func per_phase(key: String, p: int, dflt: float) -> float:
	var a: Variant = cfg().get(key, [])
	if a is Array and (a as Array).size() >= 3:
		return float((a as Array)[clampi(p - 1, 0, 2)])
	return dflt


## A volley's count under the row (OFF: unchanged).
static func count(base: int) -> int:
	if not on():
		return base
	return int(ceil(float(base) * f("count_x", 1.5)))


## The breath between attacks under the row (OFF: unchanged; never under 12 ticks).
static func gap(base: int) -> int:
	if not on():
		return base
	return maxi(12, int(round(float(base) * f("gap_x", 0.6))))


## A crimson shot's speed factor (applied by DesireShot on its first tick); gold keeps its speed.
static func speed_x(is_gold: bool) -> float:
	if not on():
		return 1.0
	return f("gold_speed_x", 1.0) if is_gold else f("shot_speed_x", 1.4)


## A deterministic roll (golden-ratio sequence): the brains' own random streams stay exactly Run 20's.
static func roll() -> float:
	_k += 1
	return fposmod(float(_k) * 0.6180339887, 1.0)


## After a move starts: maybe a layer (a second pattern from another point of its body). Returns the layer or null.
static func maybe_layer(tree: SceneTree, from: Node2D, him: Node2D, off: Vector2, p: int, dice: float, kind_look: StringName) -> DesireInfernal:
	if not on() or tree == null or from == null or him == null:
		return null
	if dice >= f("layer_chance", 0.7):
		return null
	var l: DesireInfernal = DesireInfernal.new()
	l.owner_d = from
	l.hero = him
	l.offset = off
	l.phase = p
	l.n = int(per_phase("layer_n", p, 5.0))
	l.px_t = per_phase("layer_px_t", p, 2.6)
	l.delay = int(f("layer_delay", 26.0))
	l.tell = maxi(12, int(f("layer_tell", 20.0)))
	l.look = kind_look
	FxSpawner.fx_root(tree).add_child(l)
	layers_started += 1
	return l


func origin() -> Vector2:
	return owner_d.global_position + offset


func _physics_process(_delta: float) -> void:
	if owner_d == null or not is_instance_valid(owner_d) or hero == null or not is_instance_valid(hero):
		queue_free()
		return
	t += 1
	if t == delay:
		var o: Vector2 = origin()
		DesireFinaleHazards.DangerMark.spawn(get_tree(), [Rect2(o - Vector2(3.0, 3.0), Vector2(6.0, 6.0))] as Array[Rect2], tell, DesireFinaleHazards.DangerMark.FLARE)
	elif t == delay + tell:
		_fire()
		queue_free()


func _fire() -> void:
	var o: Vector2 = origin()
	var aim: float = (hero.global_position + Vector2(0.0, -22.0) - o).angle()
	var spread: float = deg_to_rad(f("layer_spread_deg", 13.0))
	var sv: int = DesireShot.new_salvo()
	for i: int in n:
		var a: float = aim + (float(i) - float(n - 1) * 0.5) * spread
		var s: DesireShot = DesireShot.fire(get_tree(), owner_d, o, Vector2.from_angle(a) * px_t, look, false, phase)
		if s == null:
			continue
		s.infernal_x = 1.0  # its speed is already the layer's own
		s.life = 220
		s.half = Vector2(3.0, 3.0)
		s.salvo = sv
		layer_shots += 1
