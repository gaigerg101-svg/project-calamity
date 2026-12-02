class_name EmptyHands
extends RefCounted
## Run 28 lane F: the empty-handed kit (data/attacks/unarmed_*.tres: punch, punch, kick on the ground, an air kick in the air; drawn by
## the rig-driven skeleton, assets/hero/unarmed/). F2 FEEL > R28 EMPTY HANDS (ON). HeroCombat fights with it instead of the weapon:
##   * before the awakening on the R28 route (Story.unarmed(), lane O: from BEGIN until the pick), every attack press;
##   * whenever the weapon has no mana for the attack: a held repeat past the free swings that the bar cannot pay (it used to come out
##     slowed at the empty pace), or a move with its own mana cost (AttackData.mana_cost) while the bar holds less than that.
## A special (right click) keeps its refusal and bar flash; the dash, parry and grapple are untouched. The weapon layer is hidden while
## Story.unarmed() (HeroPLVisual) and during every unarmed move (its clips have no sword keys). OFF = Run 27 exactly.

const TYPE: StringName = &"unarmed"
const TAB: String = "FEEL"
const ROW: StringName = &"r28_empty_hands"

static var log: Array[Dictionary] = []  ## {why, weapon, tick}: tests
static var force_story_unarmed: int = -1  ## tests: 1 / 0 overrides Story.unarmed() (-1 = ask Story)
static var _story_has: int = -1  ## cached: does game/story/story.gd define unarmed() yet (lane O's hook)


static func register_f2() -> void:
	if F2Tunables.has(ROW):
		return
	F2Tunables.add_toggle(TAB, ROW, "R28 EMPTY HANDS", "ON (Run 28): before the awakening, and whenever your weapon has no mana for the attack, you fight bare-handed: punch, punch, kick, and an air kick. OFF: Run 27 (the weapon always; an empty bar slows the swing)", true)


static func on() -> bool:
	register_f2()
	return F2Tunables.get_b(ROW, true)


## Story.unarmed() (lane O): true on the R28 route from BEGIN until the awakening's pick. Read by name: the hook may not be merged yet.
static func story_unarmed() -> bool:
	if force_story_unarmed >= 0:
		return force_story_unarmed == 1
	if not Kit.has(&"weapon"):
		return true  # Run 30 S: no weapon earned yet in BEGIN's story
	if _story_has < 0:
		_story_has = 0
		var sc: Script = Story
		for m: Dictionary in sc.get_script_method_list():
			if String(m.get("name", "")) == "unarmed":
				_story_has = 1
				break
	if _story_has == 0:
		return false
	var sc2: Script = Story
	return bool(sc2.call(&"unarmed"))


## The type HeroCombat should fight with for this press: TYPE (bare hands) or the weapon itself. `d` = the weapon's move for the press
## (null: no move), `held` = a held repeat (`hold_swings` is the count before this swing).
static func type_for(weapon: StringName, d: AttackData, held: bool, hold_swings: int, free_swings: int, mana: float, repeat_cost: float, infinite: bool) -> StringName:
	if not on():
		return weapon
	var why: String = ""
	if story_unarmed():
		why = "story"
	elif not infinite and held and hold_swings + 1 > free_swings and repeat_cost > 0.0 and mana < repeat_cost:
		why = "no_mana_repeat"
	elif not infinite and d != null and d.mana_cost > 0 and mana < float(d.mana_cost):
		why = "no_mana_cost"
	if why == "":
		return weapon
	log.append({"why": why, "weapon": weapon, "tick": Engine.get_physics_frames()})
	if log.size() > 60:
		log.pop_front()
	return TYPE
