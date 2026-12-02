class_name GulletMiner
extends IchorEnemy
## ENEMIES.md row 3, the Gullet Miner (amalgam: a miner fused with a cave toad). One verb: it keeps keep_min_px..keep_max_px away and
## SPITS arcing acid globs (red tell 22 ticks: its throat swells, it rears back) that leave acid PUDDLES for puddle_f ticks.
## The answer: close the gap. It backs off, but slowly (60 px/s); dash in, or grapple its helmet lamp (a hook point: the rope pulls
## you to it), then hit it. From range, shots angled over the puddles.

var hook: HookPoint = null
var globs_spat: int = 0  ## tests


func _setup() -> void:
	hook = HookPoint.new()
	hook.name = "LampHook"
	hook.anchor_radius = float(data.get("hook_radius", 10))
	add_child(hook)
	light_radius_px = 18


func _tick() -> void:
	super._tick()
	if hook != null and not dead:
		hook.position = Vector2(float(facing) * 2.0, -42.0)


func _think() -> void:
	if hero == null:
		return
	face_hero()
	var d: float = hero_dist()
	var near_floor: bool = absf(hero.global_position.y - global_position.y) < 120.0
	# point blank it does not spit (it would hit itself): the answer, closing in, is safe (b2 critic: the answer cost 3 HP)
	if cooldown_f <= 0 and d >= float(data.get("min_spit_px", 70)) and d <= float(data.get("keep_max_px", 220)) + 60.0 and near_floor and is_on_floor():
		begin_attack(&"spit")
		return
	var lo: float = float(data.get("keep_min_px", 140))
	var hi: float = float(data.get("keep_max_px", 220))
	if d < lo:
		velocity.x = -signf(hero_dx()) * speed()  # backs off (it still faces him)
	elif d > hi:
		velocity.x = signf(hero_dx()) * speed()
	else:
		velocity.x = idle_step()  # Run 24 C: a small step now and then while it keeps its distance (never a stand of 1-2 s)
	if is_on_wall():
		velocity.x = 0.0
	var want: StringName = &"move" if absf(velocity.x) > 0.0 else &"idle"
	if state != want:
		set_state(want)


func _tell_tick(_id: StringName, _f: int) -> void:
	face_hero()


## The glob leaves the mouth on the first active tick, aimed to land where the hero stands now (a fixed-height arc).
func _on_attack_start(_id: StringName) -> void:
	if hero == null:
		return
	var mouth: Vector2 = global_position + Vector2(float(facing) * 12.0, -26.0)
	var target: Vector2 = hero.global_position + Vector2(0.0, -6.0)
	var g: float = float(data.get("glob_gravity", 0.16))
	var dx: float = target.x - mouth.x
	var t: float = clampf(absf(dx) / 3.2, 26.0, 60.0)  # ticks in flight
	var vx: float = dx / t
	var vy: float = (target.y - mouth.y - 0.5 * g * t * t) / t
	var glob: AcidGlob = AcidGlob.spawn(get_tree(), self, mouth, Vector2(vx, vy), g)
	if ShotLooks.thrown_on() and String(ShotLooks.look_of(enemy_id)) in ["root_glob", "ore_chunk", "bomb"]:  # Run 39 E: its own thrown look (OFF = Run 11's glob)
		glob.set_look(ShotLooks.look_of(enemy_id))
	globs_spat += 1


## The spit clip: frames 0-4 swell (the tell), 5-6 the spit, 7-8 settle.
func _frame_index() -> int:
	if clip == &"spit":
		var tell_f: int = maxi(int(atk.get("tell_f", 22)), IchorEnemy.MIN_TELL_F)
		match state:
			&"tell":
				return mini(4, (state_f * 5) / tell_f)
			&"attack":
				return 5 + mini(1, (state_f * 2) / maxi(int(atk.get("active_f", 10)), 1))
			_:
				return 7 + (state_f / 8) % 2  # i23c: the recovery's two drawings trade every 8 ticks (each was held 13)
	return super._frame_index()


func _on_died() -> void:
	if hook != null:
		hook.remove_from_group(Grapple.RING_GROUP)


## A grapple hook point (same shape as GrappleRing: group grapple_ring + anchor_radius), drawn as nothing: the lamp is in the drawing.
class HookPoint extends Node2D:
	var anchor_radius: float = 10.0

	func _ready() -> void:
		add_to_group(Grapple.RING_GROUP)
