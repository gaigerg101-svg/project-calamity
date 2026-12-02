class_name TierCarry
extends RefCounted
## Run 23 lane A (item 3, the critic: "the tier-up in play is small sparks + a card"): a tier-up you can see. After Loadout.tier_moment(weapon,
## tier) his next SWINGS moves of that weapon carry the tier-up look: the arc of each swing (Ferrum) or the shot (Arcanum's bolt, Sagitta's
## arrow) is recoloured into a carry ramp of the weapon's own colours (game/hero/tier_carry.gdshader: luminance into 4 steps, the ink kept).
## No new drawing, no body tint, nothing gold. Ramps picked by eye from 3 per weapon (proofs/r23/a/fx_pick/tier_<weapon>.png,
## data/fx_picks.json r23a_tier_carry). F2 FX > R23 TIER-UP CARRY; OFF = Run 22 (the arcs keep their tier palette).

const ROW: StringName = &"r23a_tier_carry"
const SWINGS: int = 3
const SHADER: Shader = preload("res://game/hero/tier_carry.gdshader")
const META: StringName = &"r23a_tier_carry"
## The carry ramps (dark .. bright), picked by eye (A / C / C of tools/r23/a_tier_cands.py).
const RAMPS: Dictionary[StringName, Array] = {
	&"ferrum": ["#9a1d3c", "#e0314a", "#ff7a66", "#f8f2e0"],
	&"arcanum": ["#8f80f0", "#b0a4ff", "#f8f2e0", "#ffffff"],
	&"sagitta": ["#2ed0be", "#9af5dc", "#f8f2e0", "#ffffff"],
}

static var left: Dictionary = {}  ## weapon -> swings still to carry
static var current: Dictionary = {}  ## weapon -> the move running now carries the look
static var painted: int = 0  ## tests: effects recoloured so far
static var carried_moves: int = 0  ## tests: moves started with the look
static var beams: int = 0  ## tests: beam specials drawn in the carry ramp
static var _mats: Dictionary = {}


static func register_f2() -> void:
	if F2Tunables.has(ROW):
		return
	F2Tunables.add_toggle("FX", ROW, "R23 TIER-UP CARRY", "ON (Run 23): after a weapon tier-up your next 3 swings or shots of that weapon carry its tier-up colour (the sword's arc a hot crimson, the bolt a white-violet core, the arrow white-teal), so the upgrade is something you see in your attacks. OFF: Run 22 (the tier-up look plays once, the arcs keep their colours)", true)


static func on() -> bool:
	return F2Tunables.get_b(ROW, true)


## Loadout.tier_moment (through TierUpFx): the next SWINGS moves of `weapon` carry the look.
static func on_moment(weapon: StringName, _tier: int) -> void:
	if RAMPS.has(weapon):
		left[weapon] = SWINGS
		current[weapon] = false


## A hero move of weapon d.type starts (MoveRunner.start): it carries the look while swings are left.
static func on_move_start(d: AttackData) -> void:
	if d == null or not RAMPS.has(d.type):
		return
	var n: int = int(left.get(d.type, 0))
	current[d.type] = n > 0 and on()
	if bool(current[d.type]):
		carried_moves += 1
	if n > 0:
		left[d.type] = n - 1


static func carrying(weapon: StringName) -> bool:
	return on() and bool(current.get(weapon, false))


## The carry ramp as colours (dark .. bright): the beam special's BeamLine bands (core, then the ramp from its top down).
static func ramp_colors(weapon: StringName) -> Array[Color]:
	var out: Array[Color] = []
	for h: Variant in RAMPS.get(weapon, []):
		out.append(Color(String(h)))
	return out


static func material_for(weapon: StringName) -> ShaderMaterial:
	var m: ShaderMaterial = _mats.get(weapon) as ShaderMaterial
	if m == null:
		m = ShaderMaterial.new()
		m.shader = SHADER
		var ramp: Array = RAMPS[weapon]
		for i: int in 4:
			m.set_shader_parameter(StringName("to_%d" % i), Color(String(ramp[i])))
		_mats[weapon] = m
	return m


## Puts the carry look on `sprite` (an effect of a carried move) or takes it off a sprite this class painted before (a pooled shot).
static func paint(sprite: CanvasItem, carry: bool, weapon: StringName) -> void:
	if sprite == null:
		return
	if carry and RAMPS.has(weapon):
		sprite.material = material_for(weapon)
		sprite.set_meta(META, true)
		painted += 1
	elif sprite.has_meta(META):
		sprite.material = null
		sprite.remove_meta(META)


static func reset_for_test() -> void:
	left.clear()
	current.clear()
	painted = 0
	carried_moves = 0
	beams = 0
