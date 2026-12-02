class_name RimeWisp
extends IchorEnemy
## Run 37 lane E, ENEMIES.md E4 (data/enemies/snow_wisp.json). A cold spirit of the pass, seen only in the aurora's light. Question: READ THE DARK.
## It hovers a body-length over the ground and orbits the hero at orbit_px. How much of it shows is how much aurora light reaches it (lane A's SnowAurora.lit_at(world_pos) 0..1, found by
## class name; no aurora in the room = fully lit, so labs and tests see it): whole pixels dissolve by the ordered-dither shader (alpha stays 0 / 255). While `lit` < lit_min a blow passes
## through it (no damage, no spark) and its drawing is a dithered ghost, but its EYES are always drawn (two cyan pixels, crimson on a tell). Its tell: the eyes flare crimson for 40 ticks,
## then it throws a frost needle: a WarnedShot (game/combat/warned_shot.gd: a flash at its hand, an impact glow on the floor where the needle will land, a light), slow, an arc.
## Answer: fight in the light; in the dark read the eyes, step out of the glow, step into the light.

const CYAN: Color = Color("aaf0ff")
const CRIMSON: Color = Color("e0314a")
const HOT: Color = Color("ff5a5a")

static var _aurora_script: Script = null
static var _aurora_checked: bool = false

var lit: float = 1.0
var needles: int = 0  ## tests
var eyes: Node2D = Node2D.new()
var _pending: WarnedShot = null
var _shots: Array[WarnedShot] = []  ## every needle in the air: they outlive the wisp and must not keep a freed owner
var _orbit_side: float = 1.0
var _mat: ShaderMaterial = null


func _setup() -> void:
	if not SnowEnemies.gate(self):
		return
	collision_mask = 0  # a spirit: it passes through stone
	_orbit_side = 1.0 if int(absf(global_position.x)) % 2 == 0 else -1.0
	eyes.name = "Eyes"
	eyes.z_index = 2
	eyes.draw.connect(_draw_eyes)
	add_child(eyes)
	_mat = ShaderMaterial.new()
	_mat.shader = DITHER_SHADER
	_mat.set_shader_parameter(&"cut", 0.0)
	_dither = _mat
	body_sprite.material = _mat
	aura_sprite.material = _mat


## How much aurora light reaches `p` (0..1). SnowAurora is lane A's class; absent (a lab, a test, any room without the aurora) = 1.
static func lit_at(tree: SceneTree, p: Vector2) -> float:
	if tree.get_nodes_in_group(&"aurora_light").is_empty():
		return 1.0
	if not _aurora_checked:
		_aurora_checked = true
		for c: Dictionary in ProjectSettings.get_global_class_list():
			if String(c.get("class", "")) == "SnowAurora":
				_aurora_script = load(String(c.get("path", ""))) as Script
	if _aurora_script == null:
		return 1.0
	return clampf(float(_aurora_script.call(&"lit_at", p)), 0.0, 1.0)


func _think() -> void:
	if hero == null:
		return
	# the orbit: a point about orbit_px to one side of him and hover_px + 24 above his feet; it drifts there
	var want: Vector2 = Vector2(hero.global_position.x + _orbit_side * float(data.get("orbit_px", 170)), hero.global_position.y - float(data.get("hover_px", 62)) - 14.0)
	var d: Vector2 = want - global_position
	velocity = d.limit_length(speed()) if d.length() > 6.0 else Vector2.ZERO
	face_hero()
	# R52 begin: lane E (Run 52, W's audit #9): with R52 SNOW ENEMIES ON a wisp's FIRST tell waits until it has been inside the view (<= 300 px of the hero) for 40 ticks: no attack from the screen edge
	if hero_dist() <= R52_SEEN_PX:
		_r52_near_f += 1
	if cooldown_f <= 0 and hero_dist() <= float(data.get("needle_range_px", 340)) and absf(hero.global_position.y - global_position.y) < 200.0 and SnowEnemies.ready() and _r52_seen_ok():
	# R52 end
		var a: Dictionary = attack_data(&"needle")
		SnowEnemies.claim(int(a.get("tell_f", 40)) + int(a.get("active_f", 4)) + 20)  # its needle is in the air for 74 more ticks: the turn covers part of it
		begin_attack(&"needle")


func _tick() -> void:
	lit = lit_at(get_tree(), global_position + Vector2(0.0, -16.0))
	if not dead:
		_mat.set_shader_parameter(&"cut", clampf(1.0 - lit, 0.0, 1.0) * 0.92)
		hurtbox.enabled = lit >= float(data.get("lit_min", 0.5))
	super._tick()
	eyes.queue_redraw()


func _move_body() -> void:
	if absf(_kb) > 1.0:
		velocity.x = _kb
		_kb = move_toward(_kb, 0.0, 900.0 * DT)
	elif state in [&"stagger", &"spawn", &"tell", &"attack"]:
		velocity = Vector2.ZERO
	move_and_slide()


func _on_tell_start(_id: StringName) -> void:
	var j: Dictionary = attack_data(&"needle")
	var from: Vector2 = global_position + (Vector2(float(facing) * 18.0, -30.0) if r45_on else Vector2(float(facing) * 10.0, -22.0))  # Run 45 M: the redone throw leaves from its hand
	var tgt: Vector2 = hero.global_position + Vector2(0.0, -8.0)
	var t: float = float(data.get("needle_flight_f", 74))
	var g: float = float(data.get("needle_gravity", 0.02))
	ShotLooks.register_f2()
	var look: StringName = ShotLooks.look_of(&"snow_wisp") if ShotLooks.enabled() else &""
	if look != &"":  # Run 38 E (rule P1): a shard flies fast and STRAIGHT (no arc), along the line it showed
		t = float(data.get("shard_flight_f", 46))
		g = 0.0
	var v: Vector2 = Vector2((tgt.x - from.x) / t, (tgt.y - from.y) / t - 0.5 * g * t)
	_pending = WarnedShot.spawn(get_parent(), from.round(), v, g, int(j.get("tell_f", 40)), int(j.get("damage", 1)), self, tgt.y, Rect2(-4000.0, -1600.0, 12000.0, 4000.0), look)
	if look != &"":
		_pending.life_f = int(j.get("tell_f", 40)) + int(t) + int(data.get("shard_life_extra_f", 30))
		_pending.line_to = from + v * (t + 14.0)
	needles += 1
	_shots.append(_pending)


func _on_interrupted(_id: StringName) -> void:
	if _pending != null and is_instance_valid(_pending):
		_pending.queue_free()  # a wisp struck in its tell throws nothing
	_pending = null


func _on_attack_end(_id: StringName) -> void:
	_pending = null


## Run 41 E (lead 02:55, R40 SNOW FAIR): a Wisp that covers another kind (awake within 380 px) throws more slowly, data paired_extra_f ticks longer between needles: "the shard covers the chain" is a gap in the
## other's tell, not a needle every second on top of it (S5 trio 1: 0.67 needle hits a run, 'other' in the probe's table).
func _end_attack() -> void:
	super._end_attack()
	if SnowEnemies.fair_on() and _covers_another():
		cooldown_f += int(data.get("paired_extra_f", 70))


func _covers_another() -> bool:
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e: IchorEnemy = n as IchorEnemy
		if e == null or e == self or e is RimeWisp or e.dead or e.wake_px > 0.0:
			continue
		if absf(e.global_position.x - global_position.x) < 380.0 and absf(e.global_position.y - global_position.y) < 160.0:
			return true
	return false


func _exit_tree() -> void:
	for sh: WarnedShot in _shots:
		if is_instance_valid(sh):
			sh.owner_node = null  # a needle in flight when the wisp goes keeps flying, owner-less (WarnedShot passes the owner to the hit)
	_shots.clear()


## A blow passes through it while it is in the dark.
func on_hit(info: HitInfo) -> bool:
	if lit < float(data.get("lit_min", 0.5)):
		return false
	return super.on_hit(info)


func _draw_eyes() -> void:
	if dead:
		return
	var tell: bool = state == &"tell" and state_f >= 6
	var c: Color = (HOT if state_f >= int(atk.get("tell_f", 40)) - 12 else CRIMSON) if tell else CYAN
	var dx: int = facing * 3
	eyes.draw_rect(Rect2(dx - 5, -25, 3, 1), c)
	eyes.draw_rect(Rect2(dx + 1, -25, 3, 1), c)
	if tell:
		eyes.draw_rect(Rect2(dx - 4, -26, 1, 3), c)
		eyes.draw_rect(Rect2(dx + 2, -26, 1, 3), c)


## The Snow's death puff: solid ice shards, no ring (lead 05:00).
func _death_burst(at: Vector2) -> void:
	SnowEnemies.death_puff(get_parent(), at)


# R52 begin: lane E (Run 52)
const R52_SEEN_PX: float = 300.0
const R52_SEEN_F: int = 40
var _r52_near_f: int = 0


## True once this wisp has been inside the view for R52_SEEN_F ticks (or has already thrown one); always true with F2 WORLD > R52 SNOW ENEMIES OFF.
func _r52_seen_ok() -> bool:
	return (F2Tunables.r52_enemy_rows() & 1) == 0 or needles > 0 or _r52_near_f >= R52_SEEN_F
# R52 end
