class_name SpecialAim
extends RefCounted
## Run 07 lane B (B2): the Rune Pillar goes where the mouse is. HeroCombat._start_special hands the resolved twin of a special to retarget(); for the Rune Pillar it returns a COPY whose
## hit boxes and effect sit under the pointer (horizontally, on his own floor): the pointer's distance from him, 30 to 220 px, on the side the pointer is on. With no mouse or stick on the
## aim (a tape, the keys) it stays where the move was made: 80 px in front. Every other move comes back unchanged. The .tres is never changed (a copy), nothing is rotated or scaled.

const PILLAR_ID: StringName = &"arcanum_rune_pillar_pl"
const HOME_X: float = 80.0  ## where the twin's boxes and sheet are made (px in front of him)
const MIN_X: float = 30.0
const MAX_X: float = 220.0

static var last_x: float = HOME_X  ## the distance the last pillar was put at (tests read it)


static func retarget(hero: Hero, d: AttackData) -> AttackData:
	if d == null or d.id != PILLAR_ID or hero == null:
		return d
	var x: float = HOME_X
	if hero.input.aim_analog:
		var dx: float = hero.input.aim_offset.x
		hero.facing = 1 if dx >= 0.0 else -1
		x = clampf(absf(dx), MIN_X, MAX_X)
	x = roundf(x)
	last_x = x
	var a: AttackData = d.duplicate() as AttackData
	var shifted: Array[Rect2] = []
	for r: Rect2 in d.hit_rects:
		shifted.append(Rect2(r.position + Vector2(x - HOME_X, 0.0), r.size) if r.has_area() else r)
	a.hit_rects = shifted
	a.fx_offset = Vector2(d.fx_offset.x + (x - HOME_X), d.fx_offset.y)  # the sheet is placed from the chest socket (8 px in front of him): the offset moves with the boxes
	return a


## Run 10 C3 (STAR SEEKER): a COPY of an area special (Starfall) whose hit boxes and effect move to the pointer (its horizontal distance from him,
## 0 to MAX_X px, on the side the pointer is on). No pointer on the aim: unchanged.
static func to_pointer(hero: Hero, d: AttackData) -> AttackData:
	if d == null or hero == null or not hero.input.aim_analog:
		return d
	var dx: float = hero.input.aim_offset.x
	hero.facing = 1 if dx >= 0.0 else -1
	var x: float = roundf(clampf(absf(dx), 0.0, MAX_X))
	last_seek_x = x
	var a: AttackData = d.duplicate() as AttackData
	var shifted: Array[Rect2] = []
	for r: Rect2 in d.hit_rects:
		shifted.append(Rect2(r.position + Vector2(x, 0.0), r.size) if r.has_area() else r)
	a.hit_rects = shifted
	a.fx_offset = Vector2(d.fx_offset.x + x, d.fx_offset.y)
	return a


static var last_seek_x: float = 0.0  ## the distance the last seeking Starfall was put at (tests)
