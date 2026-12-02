class_name AimMove
extends RefCounted
## Run 05 lane C (C1): the rules for aiming and moving at once, data first (data/aim_move.json, keyed by attack id).
## Every ground move of every weapon is move_mode "free" (HeroCombat._free): he runs at full speed while he casts or shoots. Three small commitments sit
## on top, each an F2 row (tab AIM, default ON, OFF = the old behaviour exactly):
##   * the bow draw slows him to 60 % of his run speed (speed_mult),
##   * the Arcanum beam roots him on the ground while it charges and fires (root),
##   * a shot kicks the drawing of the upper body back 1-3 px for 3 ticks (recoil_px): a whole-pixel shift, the hero is never pushed.
## HeroCombat._free() calls root_tick() before the free move and slow_tick() after it; HeroRigVisual reads recoil_px().
const PATH: String = "res://data/aim_move.json"
const TAB: String = "AIM"
static var _data: Dictionary = {}


static func register_f2() -> void:
	F2Tunables.add_number(TAB, &"r5c_bow_slow_pct", "DRAW SPEED (%)", "his speed while the bow is drawn, as a share of his run speed", 20.0, 100.0, 5.0, 60.0)
	# Run 10 (lead, lane A's probe: the magic right click took him from 240 to 0 px/s in 6 ticks; locked rule "no attack stops or slows him"): OFF by default


static func _load() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if parsed is Dictionary:
			_data = parsed as Dictionary
	return _data


## The row of an attack ({} for none). The PixelLab twin "<id>_pl" shares its base move's row.
static func entry(id: StringName) -> Dictionary:
	var rows: Dictionary = _load().get("attacks", {}) as Dictionary
	return rows.get(String(id).trim_suffix("_pl"), {}) as Dictionary


## Share of his run speed that `d` allows on the ground (1.0 = no limit). Reads the F2 row.
static func speed_mult(_d: AttackData) -> float:
	return 1.0  # Run 22 (R22-L14): AIM > BOW DRAW SLOWS HIM retired (OFF: no attack slows him, GG 9 Nov)


static func roots(d: AttackData) -> bool:
	return false  # Run 22 (R22-L14): AIM > BEAM ROOTS HIM retired (OFF)


## A grounded rooted move: he brakes to a stop and stays there (no run, no jump this tick: a buffered jump waits). True = handled, skip the free move.
static func root_tick(hero: Hero, d: AttackData, on_floor: bool) -> bool:
	if not on_floor or not roots(d):
		return false
	hero.velocity.x = move_toward(hero.velocity.x, 0.0, float(_load().get("root_stop_px_s_per_tick", 80.0)))
	hero.velocity.y = 10.0
	return true


## After the free move: a slowing move caps his ground speed (eased in, so the cap is not a wall: the free move speeds him up again each tick, so the ease must beat his acceleration).
static func slow_tick(hero: Hero, d: AttackData, on_floor: bool) -> void:
	if not on_floor:
		return
	var m: float = speed_mult(d)
	if m >= 0.999:
		return
	var cap: float = hero.tuning.run_speed_px_s * m
	hero.velocity.x = move_toward(hero.velocity.x, clampf(hero.velocity.x, -cap, cap), float(_load().get("ease_px_s_per_tick", 240.0)))


## Px the upper body is shifted back (against the way he faces) on this frame of a move that just released a shot; 0 outside the 3 recoil ticks.
static func recoil_px(d: AttackData, frame: int) -> int:
	if d == null or d.release_f < 0:
		return 0
	var rows: Array = entry(d.id).get("recoil_px", []) as Array
	var i: int = frame - d.release_f
	if i < 0 or i >= rows.size():
		return 0
	return int(rows[i])
