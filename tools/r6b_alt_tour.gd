extends Node
## Run 06 lane B proof scene (B2): the combat lab, Test Mode loadout, and one right-click press per alternate (7 of the 10 here: the three Arcanum ones are in
## r6b_sound_proof): Ferrum spin slash, charged cleave, reaper; Umbra grasping hands, life steal; Sagitta ice lance, spirit arrows. This script switches the weapon
## and the equipped alternate at fixed ticks; the tape presses attack_b. Mana is kept full.

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const STEPS: Dictionary = {
	20: [&"ferrum", &"spin_slash"], 100: [&"ferrum", &"charged_cleave"], 180: [&"ferrum", &"reaper"],
	260: [&"umbra", &"grasping_hands"], 340: [&"umbra", &"life_steal"],
	420: [&"sagitta", &"ice_lance"], 500: [&"sagitta", &"spirit_arrows"]}

var _tick: int = 0


func _ready() -> void:
	F2Tunables.set_value(SkillTree.ALL_ID, true)
	HeroCombat.showcase_only = false
	Loadout.persist = false
	Loadout.set_value("test_mode", true)
	add_child((load(LAB) as PackedScene).instantiate())


func _physics_process(_delta: float) -> void:
	_tick += 1
	for h: Node in get_tree().get_nodes_in_group("hero"):
		var hero: Hero = h as Hero
		if hero != null and hero.combat != null:
			hero.combat.mana = 100.0
	if STEPS.has(_tick):
		var s: Array = STEPS[_tick]
		Loadout.set_value("weapon", s[0])
		Loadout.set_value("rmb_alt:" + String(s[0]), s[1])
