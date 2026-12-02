class_name RimeFencer
extends IchorEnemy
## Run 54 lane E part 3 (docs/goal54/ENEMY_ATTACKS.md "Part 3 design"; data/enemies/r54/fencer_r54.json; art assets/enemies/fencer_r54, tools/r54e/fencer54.py):
## the Rime Fencer, a duellist the pass froze mid-lesson. It fills role gap 1: a GOLD STRING finisher on the Snow side. Two verbs, alternating:
##   * the string: thrust 1 (red, tell 30) -> thrust 2 (red, tell 14) -> the FINISHER (GOLD, tell 30, the blade wound far back; 50 ticks after
##     thrust 2's blow, RULES_E E3) with a 40-tick over-extended recovery (the punish window). Parry the gold (RULES_E E1: stagger 100, open x3);
##   * the sweep: red, LOW (ankle height), tell 36 from a deep crouch: jump it.
## Enemy Hall only this run, behind F2 WORLD > R54 ENEMY ATTACKS.

var strings: int = 0  ## tests
var sweeps: int = 0  ## tests
var _next_sweep: bool = false


func _think() -> void:
	if hero == null:
		return
	face_hero()
	var engage: float = float(data.get("engage_px", 62))
	if cooldown_f <= 0 and hero_dist() <= engage and absf(hero.global_position.y - global_position.y) < 40.0:
		if _next_sweep:
			sweeps += 1
			begin_attack(&"sweep")
		else:
			strings += 1
			begin_attack(&"thrust1")
		_next_sweep = not _next_sweep
		return
	if hero_dist() > engage - 8.0:
		walk_to_x(hero.global_position.x, engage - 8.0)
	else:
		velocity.x = 0.0
	R55Kit.hold_edge(self)  # Run 55 N: never off a ledge
	var want: StringName = &"move" if absf(velocity.x) > 0.0 else &"idle"
	if state != want:
		set_state(want)


func _tell_tick(_id: StringName, _f: int) -> void:
	face_hero()


## The lunge carries it forward a little while the blade goes out (the finisher farther).
func _attack_tick(id: StringName, f: int) -> void:
	var px_f: float = 2.2 if id == &"finisher" else 1.5
	velocity.x = float(facing) * px_f * 60.0 if f < 3 else 0.0
	R55Kit.hold_edge(self)  # Run 55 N: the lunge's slide stops at an edge


func _on_attack_end(_id: StringName) -> void:
	velocity.x = 0.0


## The string: thrust1 -> thrust2 -> finisher (data "next"); the finisher's long recovery is the punish window.
func _end_attack() -> void:
	var nxt: String = String(atk.get("next", ""))
	if nxt != "" and not dead:
		begin_attack(StringName(nxt))
		return
	super._end_attack()


## Run 55 N: the knock stops at an edge (R55Kit.strike_edge = IchorEnemy.strike + SnowEnemies.edge_knock for this kind too).
func strike(hb: Hurtbox, dmg: int, kind: StringName, at: Vector2) -> bool:
	return R55Kit.strike_edge(self, hb, dmg, kind, at)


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
	return parried_count
