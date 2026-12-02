class_name Aim
extends RefCounted
## Run 11 contract 1 (docs/design/R11_CONTRACTS.md): ONE aim for every ranged weapon (bow arrows, the magic bolt, the magic beam, the bow laser).
## GG (10 Nov): "with the mouse straight out to the right the arrow points and flies downward" and "slight downward angles are impossible" for magic.
## Causes found (Run 10 code, kept behind F2 AIM > EXACT AIM OFF):
##   1. the bow showed the forward drawing's OWN angle (bow_draw: step 1 = 11.25 degrees down) whenever the aim was within 2 steps of it, and the
##      arrow flew along the drawn bow: a level aim flew 11 degrees down;
##   2. the arrows had gravity (data/projectiles.json 0.03 px/tick^2 + the attack's 0.02): the flight bent further down;
##   3. the magic bolt was snapped to 45 degree bands (8 directions) and then swooped: anything between 0 and -22 flew level, -23..-67 flew at -45;
##   4. the angle was measured from the chest (28 px up) while the shot leaves the bow hand / the staff hand (8-14 px lower and forward).
## Now: the shot leaves `origin` (the socket of the drawing on screen THIS tick) and flies along `dir` = (point - origin), the EXACT angle, no bands,
## no snapping, no drop. The body drawing still shows the nearest band (InputSampler.index_for); the bow layer turns to the nearest of its 32 angles.

const FAR_PX: float = 200.0  ## no pointer (keys / facing): the aim point is this far along the key direction
const TAB: String = "AIM"


static func register_f2() -> void:
	pass  # Run 22: its F2 rows retired (RETIRE_LIST R22-L*)


static func exact_on() -> bool:
	return true


static func bolt_straight() -> bool:
	return true


## True when the mouse or the stick is the aim (a pointer), so a shot goes to a point; keys only keep the drawn directions.
static func has_pointer(hero: Hero) -> bool:
	return hero != null and hero.input != null and hero.input.aim_analog


## The world point the player aims at: the mouse / stick point, else origin + the key / facing direction * FAR_PX.
static func point(hero: Hero) -> Vector2:
	if hero == null:
		return Vector2.ZERO
	if has_pointer(hero):
		return hero.global_position + InputSampler.CHEST + hero.input.aim_offset
	var a: Vector2 = hero.input.aim if hero.input != null and hero.input.aim.length() > 0.5 else Vector2(float(hero.facing), 0.0)
	return origin(hero, &"") + a.normalized() * FAR_PX


## The socket a weapon's shot leaves from (the bow's arrow rest = the bow hand, the magic's casting hand).
static func socket_of(weapon: StringName) -> StringName:
	match weapon:
		&"sagitta":
			return &"bow_string"
		&"arcanum":
			return &"cast_r"
	return &"chest"


## The world point the shot leaves from: the socket of the drawing shown THIS tick (the bow layer's hand when the bow is on screen), not the chest.
static func origin(hero: Hero, weapon: StringName) -> Vector2:
	if hero == null:
		return Vector2.ZERO
	var w: StringName = weapon
	if w == &"" and hero.combat != null:
		w = hero.combat.weapon
	if hero.combat != null and hero.combat.has_method(&"aim_socket"):
		return hero.combat.call(&"aim_socket", socket_of(w)) as Vector2
	return hero.global_position + InputSampler.CHEST


## The exact unit direction from `from` (a real muzzle) to the aim point. A pointer on top of the muzzle keeps the facing.
static func dir_from(hero: Hero, from: Vector2) -> Vector2:
	var v: Vector2 = point(hero) - from
	if v.length() < 1.0:
		return Vector2(float(hero.facing if hero != null else 1), 0.0)
	return v.normalized()


static func dir(hero: Hero, weapon: StringName) -> Vector2:
	return dir_from(hero, origin(hero, weapon))


## Degrees, + up, either side (atan2 of the exact direction: 0 = level right, 180 = level left).
static func angle_deg(hero: Hero, weapon: StringName) -> float:
	var d: Vector2 = dir(hero, weapon)
	return rad_to_deg(atan2(-d.y, d.x))


## The nearest body drawing band (InputSampler.index_for): for the BODY only, never for the flight.
static func band(hero: Hero, grounded: bool) -> int:
	if hero == null or hero.input == null:
		return 8
	return hero.input.aim_index(grounded)


## The elevation (+ up, -90..90) of `d` relative to the side it points to.
static func elev_of(d: Vector2) -> float:
	return rad_to_deg(atan2(-d.y, absf(d.x)))


## A projectile_angle_deg (clockwise on screen, relative to `face`) that sends a shot along `d`.
static func move_angle(d: Vector2, face: int) -> float:
	return rad_to_deg(atan2(d.y, d.x * float(face)))
