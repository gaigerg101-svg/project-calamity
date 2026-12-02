class_name GiltDuelist
extends IchorEnemy
## ENEMIES.md row 4, the Gilt Duelist (human: an academy fencer, Ichor in the veins). One verb: a fast THREE-THRUST STRING, each thrust
## shining GOLD on the blade 18 / 15 / 15 ticks before it lands (parryable). Between strings it GUARDS: a frontal blow does only
## guard_mult (25 %) and after riposte_after guarded blows it RIPOSTES (a RED thrust, 15 ticks: dodge it).
## The answer: PARRY (F) a gold thrust. A perfect parry staggers it parry_stagger_f (90) ticks and it takes x2 while staggered.

var guarded: int = 0  ## guarded blows since its last riposte
var guards: int = 0  ## tests
var _parried_open: bool = false  ## staggered by a parry: blows land x2


func _think() -> void:
	if hero == null:
		return
	face_hero()
	if guarded >= int(data.get("riposte_after", 3)) and hero_dist() < 80.0:
		guarded = 0
		begin_attack(&"riposte")
		play_sound(&"riposte")
		return
	var engage: float = float(data.get("engage_px", 58))
	if cooldown_f <= 0 and hero_dist() <= engage and absf(hero.global_position.y - global_position.y) < 40.0:
		begin_attack(&"thrust1")
		return
	if hero_dist() > engage - 8.0:
		walk_to_x(hero.global_position.x, engage - 8.0)
	else:
		velocity.x = 0.0
	var want: StringName = &"move" if absf(velocity.x) > 0.0 else &"idle"
	if state != want:
		set_state(want)


func _tell_tick(_id: StringName, _f: int) -> void:
	face_hero()


## The lunge carries it forward a little while the blade is out.
func _attack_tick(_id: StringName, f: int) -> void:
	velocity.x = float(facing) * float(data.get("lunge_px_f", 2.5)) * 60.0 if f < 4 else 0.0


func _on_attack_end(_id: StringName) -> void:
	velocity.x = 0.0


## The string: thrust1 -> thrust2 -> thrust3 (each its own gold tell); the last one has the long recovery (the punish window).
func _end_attack() -> void:
	var nxt: String = String(atk.get("next", ""))
	if nxt != "" and not dead:
		begin_attack(StringName(nxt))
		return
	super._end_attack()


## Guard: a frontal blow while it is not attacking does 25 % (at least 0) and counts toward the riposte; a parried, staggered duelist
## takes x2.
func _modify_damage(info: HitInfo) -> int:
	if state == &"stagger" and _parried_open:
		return roundi(float(info.damage) * float(data.get("parried_dmg_mult", 2.0)))
	if state in [&"idle", &"move", &"hurt", &"recover", &"spawn"] and from_front(info) and info.kind != &"blast":
		guarded += 1
		guards += 1
		var d: int = floori(float(info.damage) * float(data.get("guard_mult", 0.25)))
		if d > 0:
			_on_blocked(info)  # a chip through the guard: the spark and the clang too (a full block gets them from the base)
		return d if d > 0 else -1
	return info.damage


func _on_parried() -> void:
	_parried_open = true
	guarded = 0
	stagger(int(data.get("parry_stagger_f", 90)))


func _end_stagger() -> void:
	_parried_open = false
	super._end_stagger()


## Run 23 C (leftover 1): standing between strings its front is guarded (a blow does 25 %): it holds the blade en garde, the thrust row's drawings
## 0 and 1 trading every GUARD_SWAY_F ticks, so the guard reads as a pose (the tell, the thrust and the stagger are its open moments).
const GUARD_SWAY_F: int = 8  ## i23c: was 10 (+ the tell's first drawing, the same pose: 13-14 ticks held; now <= 12)


func _pose_override() -> Array:
	if not dead and state == &"idle" and clip == &"idle" and flinch_f <= 0 and art.has_clip(&"thrust"):
		return [&"thrust", (clip_t / GUARD_SWAY_F) % 2]
	return []


## The lunge clip: frames 0-4 draw back (the tell), 5-7 the thrust, 8 back to guard.
func _frame_index() -> int:
	if clip == &"thrust":
		var tell_f: int = maxi(int(atk.get("tell_f", 15)), IchorEnemy.MIN_TELL_F)
		match state:
			&"tell":
				return mini(4, (state_f * 5) / tell_f)
			&"attack":
				return 5 + mini(2, (state_f * 3) / maxi(int(atk.get("active_f", 6)), 1))
			&"recover":
				if state_f < 12:  # Run 21 B: the last thrust's 30-tick recovery held drawing 8; now it strains, then draws back to guard
					return 8 if (state_f / 6) % 2 == 0 else 7
				return [4, 2, 1, 0][mini(3, (state_f - 12) / 5)]
			_:
				return 8
	return super._frame_index()
