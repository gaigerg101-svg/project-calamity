class_name R63Weapons
extends RefCounted
## Run 63 lane K (C3, SKILLS > R63 THREE WEAPONS; GG 1 Dec: "you unlock all wepaons at the start from sister you just click each of the 3 to activate
## and game should remind you to siwtch"). With the row ON the three weapons (sword, magic, bow) are his for the whole game once he has taken them at the
## spar's end; keys 1 / 2 / 3 switch (HeroCombat.select_weapon, unchanged); Tab shows no ANOTHER CLASS lock (it reads Progression.unlocked).
## Nothing is written to a save: OWNING all three is a rule read from the kit ("weapon" in his kit and no pick in progress), so every old save past the
## pick gains the other two at once, and every JUMP TO / SKIP past the spar too. OFF: Run 62 exactly (one class, the shrines' grants).
## The yard's stage (lane W, training.gd / ClassPickView) calls take() for each of the three; the first take is the story's pick (Story.pick: his hand
## and the checkpoint's class).

const CLASSES: Array[StringName] = [&"sword", &"magic", &"bow"]
const WEAPONS: Array[StringName] = [&"ferrum", &"arcanum", &"sagitta"]

static var taken_keys: Array[StringName] = []  ## the classes taken at the stage, in order
static var picking: bool = false  ## true between the first take and the third: only the taken ones are his meanwhile


static func on() -> bool:
	return R63Scope.three_weapons()


static func weapon_of(class_key: StringName) -> StringName:
	var i: int = CLASSES.find(class_key)
	return WEAPONS[i] if i >= 0 else class_key


static func class_of(weapon: StringName) -> StringName:
	var i: int = WEAPONS.find(weapon)
	return CLASSES[i] if i >= 0 else weapon


## The stage: he takes `class_key` (&"sword" / &"magic" / &"bow"). The first take is the story's pick; each take puts that weapon in his hand.
static func take(class_key: StringName) -> void:
	if not CLASSES.has(class_key) or taken_keys.has(class_key):
		return
	var first: bool = taken_keys.is_empty()
	taken_keys.append(class_key)
	picking = taken_keys.size() < CLASSES.size()
	if first:
		Story.pick(class_key)
	var w: StringName = weapon_of(class_key)
	if Chain.gates():
		Chain.grant(w)
	Loadout.set_value("weapon", w)
	# No Events.step_granted here: the stage's own tween puts each self in his hand (the old single pick played no moment either), and the shrine
	# moment's art loads (WeaponMoment reads its icons back from the GPU) cost W's walk a 1698 ms frame at the takes.


static func taken(class_key: StringName) -> bool:
	return taken_keys.has(class_key)


static func taken_n() -> int:
	return taken_keys.size()


static func all_taken() -> bool:
	return taken_keys.size() >= CLASSES.size()


## JUMP TO / SKIP / an old save: all three are his (the rule below makes this the default; this also ends a stage in progress).
static func grant_all() -> void:
	for c: StringName in CLASSES:
		if not taken_keys.has(c):
			taken_keys.append(c)
	picking = false


## A new game: nothing taken.
static func reset() -> void:
	taken_keys.clear()
	picking = false


## Progression's question with the row ON: is weapon `key` his? (null-free: false for a key that is not one of the three weapons.)
## Every weapon once his kit holds "weapon" (the pick is behind him), except during the stage, where only the taken ones are.
static func owns(key: StringName) -> bool:
	if not on() or not WEAPONS.has(key):
		return false
	if picking:
		return taken_keys.has(class_of(key))
	return Kit.has(&"weapon") or not Kit.active()
