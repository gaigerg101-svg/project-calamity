class_name RimeCantor
extends IchorEnemy
## Run 55 lane N (docs/goal54/ENEMY_ATTACKS.md "Run 55"; data/enemies/r55/cantor_r55.json; art assets/enemies/cantor_r55 from tools/r55n/cantor55.py):
## the Rime Cantor, role gap 2: the slow GOLD shot outside the Forest. A grunt with ONE answer, the parry:
##   * the gold mote: in range (min_px .. range_px) it lifts its crook overhead; the lantern kindles gold from tell tick 12 (the whole rest of the
##     tell is gold); on the strike's first tick a GoldSeed (the Gold Bloom's slow shot: fx_picks r45m_gold_seed) leaves the lantern and crawls at
##     where he stood (>= 100 ticks on its way, one in flight). A perfect parry sends it home: it hits the Cantor (parried_dmg) and the Cantor is
##     staggered 100 and OPEN x3 (R54EnemyGold.reward, RULES_E E1). A miss costs one hit;
##   * the crook hook (red): closer than hook_px it sweeps the crook low at knee height and throws him back out to the mote's range.
## Enemy Hall key N behind F2 WORLD > R55 NEW ENEMIES (R55Hall); a room only through data/enemies/r55/placements.json (R55Spawn).

var mote_count: int = 0  ## tests
var hook_count: int = 0  ## tests
var returned: int = 0  ## tests: parried motes that came home
var _pending: GoldSeed = null


func _think() -> void:
	if hero == null:
		return
	face_hero()
	var d: float = hero_dist()
	var dy: float = absf(hero.global_position.y - global_position.y)
	if cooldown_f <= 0 and d <= float(data.get("hook_px", 56)) and dy < 40.0:
		hook_count += 1
		begin_attack(&"hook")
		return
	if cooldown_f <= 0 and d <= float(data.get("range_px", 250)) and d >= float(data.get("min_px", 70)) and dy < float(data.get("mote_dy", 200)) and not _mote_alive():
		begin_attack(&"mote")
		return
	# it keeps its distance: closer than min_px it backs off, farther than range_px it walks in
	if d < float(data.get("min_px", 70)) - 4.0:
		velocity.x = -float(facing) * float(data.get("speed_px_s", 34))
	elif d > float(data.get("range_px", 250)) - 10.0:
		walk_to_x(hero.global_position.x, float(data.get("range_px", 250)) - 20.0)
	else:
		velocity.x = 0.0
	R55Kit.hold_edge(self)
	var want: StringName = &"move" if absf(velocity.x) > 0.0 else &"idle"
	if state != want:
		set_state(want)


func _mote_alive() -> bool:
	return _pending != null and is_instance_valid(_pending)


func _tell_tick(id: StringName, _f: int) -> void:
	velocity.x = 0.0
	face_hero()
	# Run 55 balance (lane N): he came inside its hook reach during the mote's tell: it swaps to the red hook rather than release a gold mote
	# point-blank (a mote born at his head cannot be parried: the first-timer bot took it in 5 of 5 meetings on the ridge)
	if id == &"mote" and hero != null and hero_dist() < float(data.get("hook_px", 48)) and absf(hero.global_position.y - global_position.y) < 40.0:
		hook_count += 1
		begin_attack(&"hook")


func _on_attack_start(id: StringName) -> void:
	if id != &"mote" or hero == null:
		return
	var sa: Array = data.get("shot_at", [29, -48]) as Array
	var from: Vector2 = global_position + Vector2(float(facing) * float(sa[0]), float(sa[1]))
	var tgt: Vector2 = hero.global_position + Vector2(0.0, -16.0)
	_pending = GoldSeed.spawn(get_parent(), from.round(), tgt, int(data.get("seed_flight_f", 120)), int((atk as Dictionary).get("damage", 1)), self, int(data.get("parried_dmg", 4)))
	mote_count += 1


func _attack_tick(id: StringName, f: int) -> void:
	velocity.x = float(facing) * 1.2 * 60.0 if (id == &"hook" and f < 2) else 0.0
	R55Kit.hold_edge(self)


func _on_attack_end(_id: StringName) -> void:
	velocity.x = 0.0


## GoldSeed calls this on its owner when the hero parries it (it flies back now).
func on_seed_parried(_s: GoldSeed) -> void:
	pass


## The parried mote came home: its damage through the normal hit path, then the one parry reward (RULES_E E1: stagger 100, open x3).
func on_seed_returned(_s: GoldSeed, dmg: int) -> void:
	returned += 1
	if dead:
		return
	var info: HitInfo = HitInfo.new()
	info.attacker = hero
	info.damage = dmg
	info.team = &"hero"
	info.kind = &"red"
	info.source_pos = hero.global_position if hero != null else global_position
	info.contact = global_position + Vector2(0.0, -34.0)
	on_hit(info)
	if not dead:
		R54EnemyGold.reward(self)


## Run 55 N: the knock stops at an edge (R55Kit.strike_edge = IchorEnemy.strike + SnowEnemies.edge_knock for this kind too).
func strike(hb: Hurtbox, dmg: int, kind: StringName, at: Vector2) -> bool:
	return R55Kit.strike_edge(self, hb, dmg, kind, at)


## The mote's tell is gold from gold_from_f to its end (the lantern kindles then); before it the rim shows no colour (the Gold Bloom's rule).
func tell_kind_now() -> StringName:
	if state == &"tell" and atk_id == &"mote" and state_f < int(data.get("gold_from_f", 12)):
		return &""
	return super.tell_kind_now()


## Run 55 N: the parry's payoff reads: the first PARRIED_F ticks of a stagger a parry caused show the sheet's drawn "parried" clip (thrown open),
## then the hurt reel as before. _parry_count() counts the parries that staggered it (the Fencer: its parried gold finisher; the Cantor:
## its own mote come home).
const PARRIED_F: int = 30
var _parry_shown: int = 0
var _parried_until: int = -1


func _show(c: StringName) -> void:
	if state == &"stagger" and art != null and art.has_clip(&"parried"):
		if _parry_count() > _parry_shown:
			_parry_shown = _parry_count()
			_parried_until = state_f + PARRIED_F
		if state_f < _parried_until:
			c = &"parried"
	super._show(c)


func _parry_count() -> int:
	return returned


## Its mote never outlives it: a mote in flight (or flying home) when the Cantor dies or leaves the room goes with it (GoldSeed calls its
## owner every tick: a freed owner was a SCRIPT ERROR per tick in the lane check's walk).
func _exit_tree() -> void:
	if _mote_alive():
		_pending.owner_node = null  # null is a valid owner for GoldSeed; a freed one is not
		_pending.set_physics_process(false)
		_pending.queue_free()
	_pending = null
