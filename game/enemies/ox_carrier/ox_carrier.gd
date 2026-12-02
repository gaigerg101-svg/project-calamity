class_name OxCarrier
extends IchorEnemy
## ENEMIES.md row 7, the Ox-Carrier (amalgam: two miners grown into one ox-like body). One verb: it plods at you with an ARMOURED FRONT
## (a frontal blow does front_mult, 10 %: mostly a "tink") and, close in, REARS UP (red tell, 30 ticks) and SLAMS a shockwave along
## the floor 70 px each way (2 dmg; jump it). It turns slowly (turn_delay_f).
## The answer: its WEAK BACK. The Ichor sac on its back takes back_mult (x2): jump the shockwave, dash through it while it rears, or
## grapple past, then hit it from behind before it turns. A stun does not cancel the slam (stun_breaks_tell false).

var _turn_wait: int = 0
var back_hits: int = 0  ## tests
var slams: int = 0


func _setup() -> void:
	light_radius_px = 28


## Run 22 C (the all-types review: the Ox held ONE drawing for 89 ticks of its 90-tick stagger, its hurt clip being a single drawing): the
## stagger shakes its head: 10 ticks of the hurt drawing, then 6 ticks of the next drawing of its idle clip (a lowered, swaying head), over
## and over. Whole drawings of its own sheet, no new art; nothing holds over 10 ticks.
const SHAKE_HURT_F: int = 10
const SHAKE_IDLE_F: int = 6


const COLLAPSE_STEP_F: int = 6  ## Run 31 F: ticks per drawing of its collapse


## Run 31 F (R31 ENEMY DEATHS ON): the Ox has no death drawing; it collapses on the second half of its rear clip (the slam down onto its
## front, played once), and lies still on the lowest drawing. OFF: Run 30's shudder until the blink.
func _collapse_pose() -> Array:
	var n: int = art.frame_count(&"rear")
	var top: int = maxi(1, n / 2)
	return [&"rear", mini(n - 1, top + 1 + clip_t / COLLAPSE_STEP_F)]


func death_clip_f() -> int:
	if IchorEnemy.deaths_on() and art != null and art.ok and art.has_clip(&"rear"):
		var n: int = art.frame_count(&"rear")
		return (n - 1 - (maxi(1, n / 2) + 1)) * COLLAPSE_STEP_F + COLLAPSE_STEP_F
	return super.death_clip_f()


func _pose_override() -> Array:
	if dead and IchorEnemy.deaths_on() and art.has_clip(&"rear"):
		return _collapse_pose()
	if clip != &"hurt" or not art.has_clip(&"idle"):
		return []
	if state == &"die":  # no death clip of its own: it shudders, drawing by drawing, until the blink takes it (the Ox's death held one drawing 33 ticks)
		return [] if (clip_t / SHAKE_IDLE_F) % 2 == 0 else [&"idle", (clip_t / (SHAKE_IDLE_F * 2) * 2 + 3) % art.frame_count(&"idle")]
	if state != &"stagger":
		return []
	var cycle: int = SHAKE_HURT_F + SHAKE_IDLE_F
	var t: int = clip_t % cycle
	if t < SHAKE_HURT_F:
		return []
	return [&"idle", (clip_t / cycle * 2 + 3) % art.frame_count(&"idle")]


func _think() -> void:
	if hero == null:
		return
	var want: int = 1 if hero_dx() > 0.0 else -1
	if want != facing:
		_turn_wait += 1
		velocity.x = 0.0
		if _turn_wait >= int(data.get("turn_delay_f", 70)):
			facing = want
			_turn_wait = 0
		if state != &"idle":
			set_state(&"idle")
		return
	_turn_wait = 0
	if cooldown_f <= 0 and hero_dist() <= float(data.get("slam_range_px", 90)) and absf(hero.global_position.y - global_position.y) < 60.0:
		begin_attack(&"slam")
		return
	if hero_dist() > 40.0:
		walk_to_x(hero.global_position.x, 40.0)
		if state != &"move":
			set_state(&"move")
	else:
		velocity.x = 0.0


func _on_attack_start(_id: StringName) -> void:
	slams += 1
	Events.camera_shake.emit(3, 10)
	if not EnemyFx.r25_on() and not EnemyFx.r26_on():  # Run 25 C (the critic: the slam's sparks read pale gold): with R25 ENEMY FX its own stone crack (en25_ox) is the slam
		FxSpawner.spawn_in(get_tree(), &"impacts_ground_slam", global_position + Vector2(float(facing) * 20.0, 0.0), facing, 0.0)


func _modify_damage(info: HitInfo) -> int:
	if from_front(info):
		var d: int = floori(float(info.damage) * float(data.get("front_mult", 0.1)))
		return d if d > 0 else -1
	back_hits += 1
	return roundi(float(info.damage) * float(data.get("back_mult", 2.0)))


## The rear clip: up on its hind legs over the tell, down on the slam.
func _frame_index() -> int:
	if clip == &"rear" and art.has_clip(&"rear"):
		var n: int = art.frame_count(&"rear")
		var tell_f: int = maxi(int(atk.get("tell_f", 30)), min_tell())
		var top: int = maxi(1, n / 2)
		match state:
			&"tell":
				return mini(top, (state_f * (top + 1)) / tell_f)
			&"attack":
				return mini(n - 1, top + 1 + (state_f * (n - top - 1)) / maxi(int(atk.get("active_f", 8)), 1))
	return super._frame_index()
