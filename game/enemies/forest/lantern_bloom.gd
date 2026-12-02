class_name LanternBloom
extends IchorEnemy
## Run 36 lane B, the Forest's new enemy #1 (data game/enemies/forest/forest_lantern_bloom.json; docs/goal36/ITER_B.md has the table). A rooted flower whose bulb is a
## lantern: it never moves. Within `range_px` (and farther than `min_px`) its bulb rises, swells and goes crimson (the tell); the tell's spawn flash IS a WarnedShot waiting
## at the bulb (game/combat/warned_shot.gd: a flash, then an impact glow on the floor where the seed will land, a light on both), which leaves at the tell's end. The seed
## arcs slowly toward where he stood when the tell began: he steps out of the glow; he can shoot the bloom (5 hp) or run in and cut it. Question: SHOOT.
## F2 FX > R36 NEW ENEMIES (OFF = the enemy is not placed: the rooms' encounter data only spawns it when the row is ON).

const ROW: StringName = &"r36_new_enemies"

var seeds: int = 0  ## tests
var _pending: WarnedShot = null


static func register_f2() -> void:
	F2Tunables.add_toggle("FX", ROW, "R36 NEW ENEMIES", "ON (Run 36 B, GG 19 Nov: 'new enemy spawns for each environment'): the Lantern Bloom (a rooted lantern flower that spits a slow seed at where you stand, its glow showing where it lands) stands in the Deep Forest's rooms. OFF: Run 35's enemies only", true)


static func enabled() -> bool:
	return F2Tunables.get_b(ROW, true)


func _setup() -> void:
	register_f2()
	if not enabled():
		set_physics_process(false)
		visible = false
		queue_free.call_deferred()  # F2 R36 NEW ENEMIES OFF: the encounter data stands empty
		return
	if motes != null:
		motes.color = aura_color


func _think() -> void:
	if hero == null:
		return
	velocity.x = 0.0
	face_hero()
	var d: float = hero_dist()
	if cooldown_f <= 0 and d <= float(data.get("range_px", 320)) and d >= float(data.get("min_px", 70)) and absf(hero.global_position.y - global_position.y) < 220.0:
		begin_attack(&"seed")
		return
	if state != &"idle":
		set_state(&"idle")


func _on_tell_start(_id: StringName) -> void:
	var j: Dictionary = attack_data(&"seed")
	var from: Vector2 = global_position + Vector2(float(facing) * 3.0, -40.0)
	var tgt: Vector2 = hero.global_position
	var T: float = float(data.get("seed_flight_f", 74))
	var g: float = float(data.get("seed_gravity", 0.034))
	var v: Vector2 = Vector2((tgt.x - from.x) / T, (tgt.y - from.y) / T - 0.5 * g * T)
	ShotLooks.register_f2()
	_pending = WarnedShot.spawn(get_parent(), from.round(), v, g, int(j.get("tell_f", 32)), int(j.get("damage", 1)), self, tgt.y, Rect2(-4000.0, -1600.0, 12000.0, 4000.0), ShotLooks.look_of(&"forest_lantern_bloom"))
	seeds += 1


func _on_interrupted(_id: StringName) -> void:
	if _pending != null and is_instance_valid(_pending):
		_pending.queue_free()  # a bloom cut in its tell never spits
	_pending = null


func _on_attack_end(_id: StringName) -> void:
	_pending = null

