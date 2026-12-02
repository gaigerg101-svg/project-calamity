class_name WireSapper
extends IchorEnemy
## Run 55 lane N (docs/goal54/ENEMY_ATTACKS.md "Run 55"; data/enemies/r55/sapper_r55.json; art assets/enemies/sapper_r55 from tools/r55n/sapper55.py):
## the Wire Sapper, role gap 3: the LOW sweep you jump while another enemy is up. Fodder with ONE answer, the jump:
##   * the sweep (red): at mid range (<= sweep_px) it rears up on its elbows and lifts the hook (tell 34), then drives the pole flat along the
##     floor (active 6, 0-8 px high: the only blow along the floor in the route), and lies flat with the pole dragged back (recover 30);
##   * the lunge (red): closer than lunge_px it flattens and darts 24 px at his shins (tell 30, active 4, recover 24).
## Every knock stops at an edge (R55Kit.strike_edge). Enemy Hall key M behind F2 WORLD > R55 NEW ENEMIES (R55Hall); a room only through
## data/enemies/r55/placements.json (R55Spawn).

var sweep_count: int = 0  ## tests
var lunge_count: int = 0  ## tests


func _think() -> void:
	if hero == null:
		return
	face_hero()
	var d: float = hero_dist()
	var dy: float = absf(hero.global_position.y - global_position.y)
	if cooldown_f <= 0 and dy < 36.0:
		if d <= float(data.get("lunge_px", 40)):
			lunge_count += 1
			begin_attack(&"lunge")
			return
		if d <= float(data.get("sweep_px", 56)):
			sweep_count += 1
			begin_attack(&"sweep")
			return
	if d > float(data.get("sweep_px", 56)) - 8.0:
		walk_to_x(hero.global_position.x, float(data.get("sweep_px", 56)) - 12.0)
	else:
		velocity.x = 0.0
	R55Kit.hold_edge(self)
	var want: StringName = &"move" if absf(velocity.x) > 0.0 else &"idle"
	if state != want:
		set_state(want)


func _tell_tick(_id: StringName, _f: int) -> void:
	velocity.x = 0.0
	face_hero()


func _attack_tick(id: StringName, f: int) -> void:
	velocity.x = float(facing) * 6.0 * 60.0 if (id == &"lunge" and f < 4) else 0.0
	R55Kit.hold_edge(self)


func _on_attack_end(_id: StringName) -> void:
	velocity.x = 0.0


## Run 55 N: the knock stops at an edge (R55Kit.strike_edge).
func strike(hb: Hurtbox, dmg: int, kind: StringName, at: Vector2) -> bool:
	return R55Kit.strike_edge(self, hb, dmg, kind, at)
