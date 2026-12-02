class_name TierUpFx
extends Node
## Run 22 lane A (item 4, GG_WANTS A11/F5: "pixelfx much more, for attacks AND upgrades"): the look of a weapon tier-up. Lane B's tier-up moment (Loadout.tier_moment(weapon, tier),
## fired when a tier is bought and he is on screen) hands the look to this node, a child of the hero: a distinct pixelfx look per weapon, in the weapon's own ramp, behind him,
## never gold (tools/r22/a_fx_build.py, picks in data/fx_picks.json row r22a_tierup):
##   Ferrum    embers and sparks rising round his boots (calamity/tier-burst "embers")   Arcanum   two strands of violet motes winding up round him ("helix")
##   Sagitta   a column of pale-teal dots rising (holy/blessing, Sagitta's own ramp only)
## the BIG tiers (4 and 8: the big weapon) add a ring-less pulse (a spoked star at the chest, motes thrown out and up: "rise") in the same ramp. Nothing is a ring or a cross, nothing is painted over his body. While the row is ON the node turns lane B's own burst off
## (TierUpMoment.default_fx = false); OFF = lane B's burst. F2 FX > R22 TIER-UP LOOKS. Sheets are one-shot world effects under /World/Effects (FxSpawner).

const ROW: StringName = &"r22a_tierup_looks"
const BIG_TIERS: Array[int] = [4, 8]
const LOOKS: Dictionary[StringName, StringName] = {&"ferrum": &"hit_r22a_tierup_ferrum", &"arcanum": &"hit_r22a_tierup_arcanum", &"sagitta": &"hit_r22a_tierup_sagitta"}
const BIG: Dictionary[StringName, StringName] = {&"ferrum": &"hit_r22a_tierbig_ferrum", &"arcanum": &"hit_r22a_tierbig_arcanum", &"sagitta": &"hit_r22a_tierbig_sagitta"}
const MOMENT_SCRIPT: String = "res://game/progression/tier_up_moment.gd"  ## lane B's (absent in a tree without it)

static var plays: int = 0  ## tests
static var last: Array[StringName] = []  ## tests: the sheets of the last play

var hero: Node2D = null


static func register_f2() -> void:
	WeaponMoment.register_f2()  # Run 24 A: F2 FX > R24 WEAPON MOMENTS (in setup, with the tier-up rows)
	if F2Tunables.has(ROW):
		return
	F2Tunables.add_toggle("FX", ROW, "R22 TIER-UP LOOKS", "ON (Run 22, GG: pixelfx for upgrades): buying a weapon tier plays its own look on you in the weapon's colour (Ferrum rising embers, Arcanum a violet helix, Sagitta a column of teal light; the big tiers 4 and 8 add a ring-less pulse). OFF: the tier-up moment's plain burst", true)


static func on() -> bool:
	return F2Tunables.get_b(ROW, true)


## The sheets a tier-up of `weapon` to `tier` shows, in play order ([] = this weapon has none: the burst of the moment stays).
static func looks_for(weapon: StringName, tier: int) -> Array[StringName]:
	var out: Array[StringName] = []
	if not LOOKS.has(weapon):
		return out
	out.append(LOOKS[weapon] as StringName)
	if BIG_TIERS.has(tier):
		out.append(BIG[weapon] as StringName)
	return out


static func attach(h: Node2D) -> TierUpFx:
	var n: TierUpFx = TierUpFx.new()
	n.name = "TierUpFx"
	n.hero = h
	h.add_child(n)
	return n


func _ready() -> void:
	if Loadout.has_signal(&"tier_moment") and not Loadout.is_connected(&"tier_moment", _on_moment):
		Loadout.connect(&"tier_moment", _on_moment)
	hand_over()


func _exit_tree() -> void:
	if Loadout.has_signal(&"tier_moment") and Loadout.is_connected(&"tier_moment", _on_moment):
		Loadout.disconnect(&"tier_moment", _on_moment)


## Lane B's moment draws its own burst unless a look took over: turn it off while this row is ON.
static func hand_over() -> void:
	if ResourceLoader.exists(MOMENT_SCRIPT):
		var gd: Script = load(MOMENT_SCRIPT) as Script
		if gd != null:
			gd.set(&"default_fx", not on())


func _on_moment(weapon: StringName, tier: int) -> void:
	play(weapon, tier)
	TierCarry.on_moment(weapon, tier)  # Run 23 A: his next 3 swings carry the tier-up colour


## Plays the tier-up look(s) on the hero (the sheets' pivots on his feet, behind him). Returns the sheets played.
func play(weapon: StringName, tier: int) -> Array[StringName]:
	hand_over()
	var played: Array[StringName] = []
	if not on() or hero == null or not is_instance_valid(hero) or not hero.is_inside_tree():
		last = played
		return played
	var face: int = int(hero.get(&"facing")) if hero.get(&"facing") != null else 1
	for id: StringName in looks_for(weapon, tier):
		if not FxSpawner.has_fx(id):
			continue
		var spr: AnimatedSprite2D = FxSpawner.spawn_in(hero.get_tree(), id, hero.global_position, face, 0.0)
		if spr != null:
			spr.z_index = -1  # behind him: the flames and the orb frame his body, they never cover it
			played.append(id)
	plays += 1
	last = played
	return played
