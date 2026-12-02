class_name CheatsRuntime
extends RefCounted
## Run 07 B0: what the Esc > CHEATS switches do to the hero every tick. Loadout (an autoload) calls tick() from its _physics_process, so it
## reaches every hero in the tree and runs before the hero's own tick (a hit never lands in the gap).
##
##   GOD MODE        the hero cannot be hurt (extra i-frames on, health full)
##   INFINITE MANA   the mana pool stays full (HeroCombat option infinite_mana)
##   NO COOLDOWNS    the dash and the grapple are ready at once (the tuning values are set to 0 and put back when the switch goes off)
##
## Each reads its F2 row (CheatsPage.GOD / INF_MANA / NO_CD). A switch that is off touches nothing, so a hero is never changed by a cheat
## that was never on; turning one off puts back what it took.

const META_CD: StringName = &"r7_cheat_cd_saved"
const META_GOD: StringName = &"r7_cheat_god_on"
const META_MANA: StringName = &"r7_cheat_mana_on"


static func tick(tree: SceneTree) -> void:
	if tree == null:
		return
	for n: Node in tree.get_nodes_in_group(&"hero"):
		var h: Hero = n as Hero
		if h != null:
			apply(h)


## One hero, one tick. Public so a test can drive it without a running tree.
static func apply(h: Hero) -> void:
	var god: bool = F2Tunables.get_b(CheatsPage.GOD, false)
	if god:
		h.invulnerable = true
		if h.hp < h.max_hp:
			h.hp = h.max_hp
		h.set_meta(META_GOD, true)
	elif h.has_meta(META_GOD):
		h.remove_meta(META_GOD)
		h.invulnerable = false  # only the cheat's own flag (extra_iframes); the dash keeps its own
	var combat: HeroCombat = h.combat
	if combat != null:
		var mana_on: bool = F2Tunables.get_b(CheatsPage.INF_MANA, false)
		if mana_on:
			combat.set_option(&"infinite_mana", true)
			h.set_meta(META_MANA, true)
		elif h.has_meta(META_MANA):
			h.remove_meta(META_MANA)
			combat.set_option(&"infinite_mana", false)
	_cooldowns(h, F2Tunables.get_b(CheatsPage.NO_CD, false))


static func _cooldowns(h: Hero, on: bool) -> void:
	if h.tuning == null:
		return
	if on:
		if not h.has_meta(META_CD):
			h.set_meta(META_CD, [h.tuning.dash_cd_f, h.tuning.grapple_cd_f])
		h.tuning.dash_cd_f = 0
		h.tuning.grapple_cd_f = 0
	elif h.has_meta(META_CD):
		var saved: Array = h.get_meta(META_CD) as Array
		h.remove_meta(META_CD)
		h.tuning.dash_cd_f = int(saved[0])
		h.tuning.grapple_cd_f = int(saved[1])
