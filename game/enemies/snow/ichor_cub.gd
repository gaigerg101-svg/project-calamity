class_name IchorCub
extends IchorEnemy
## Run 37 lane E, ENEMIES.md E5 (data/enemies/snow_cub.json). One of Rimefang's young, lean and fast, hunting in pairs. Question: DASH between them.
## It circles the hero at orbit_min_px .. orbit_max_px. When no cub is in the middle of an attack (the pair shares `busy_until`: the other waits pair_gap_f ticks after this one's strike ends),
## it crouches crimson for 30 ticks (aim locked at tick 20), then pounces in an arc to where he stood: dash through it (the dash's i-frames) or jump it. 8 HP each.

static var busy_until: int = 0  ## the physics frame before which no cub starts a tell (the pair takes turns)

var pounces: int = 0  ## tests
var _aim_vx: float = 0.0


func _setup() -> void:
	if not SnowEnemies.gate(self):
		return


func _think() -> void:
	if hero == null:
		return
	face_hero()
	var dist: float = hero_dist()
	var lo: float = float(data.get("orbit_min_px", 120))
	var hi: float = float(data.get("orbit_max_px", 200))
	if dist > hi:
		velocity.x = float(facing) * speed()
		if state != &"move":
			set_state(&"move")
	elif dist < lo:
		velocity.x = -float(facing) * speed() * 0.8
		if state != &"move":
			set_state(&"move")
	else:
		velocity.x = idle_step()
		if state == &"move" and velocity.x == 0.0:
			set_state(&"idle")
	SnowEnemies.hold_edge(self)  # Run 40 E: a cub circles on its own ground (it followed him off ledges into the Ichor pits); a pounce may still leap a gap
	var now: int = Engine.get_physics_frames()
	if cooldown_f <= 0 and now >= busy_until and SnowEnemies.ready() and dist <= hi + 40.0 and dist >= 80.0 and absf(hero.global_position.y - global_position.y) < 60.0 and is_on_floor():
		var a: Dictionary = attack_data(&"pounce")
		busy_until = now + int(a.get("tell_f", 30)) + 28 + int(data.get("pair_gap_f", 40))
		SnowEnemies.claim(int(a.get("tell_f", 30)) + 28)
		begin_attack(&"pounce")


func _tell_tick(_id: StringName, f: int) -> void:
	if hero != null and f < 20:
		var t_air: float = 2.0 * absf(float(data.get("pounce_vy", -330))) / GRAVITY_PX_S2  # seconds in the air
		_aim_vx = clampf(hero_dx() / t_air, -float(data.get("pounce_vx", 250)) * 1.2, float(data.get("pounce_vx", 250)) * 1.2)
		facing = 1 if _aim_vx >= 0.0 else -1


func _on_attack_start(_id: StringName) -> void:
	pounces += 1
	velocity = Vector2(_aim_vx, float(data.get("pounce_vy", -330)))


func _attack_tick(_id: StringName, f: int) -> void:
	if is_on_floor() and f > 6:
		velocity.x = 0.0


func _on_attack_end(_id: StringName) -> void:
	if is_on_floor():
		velocity.x = 0.0


## The Snow's death puff: solid ice shards, no ring (lead 05:00).
func _death_burst(at: Vector2) -> void:
	SnowEnemies.death_puff(get_parent(), at)
