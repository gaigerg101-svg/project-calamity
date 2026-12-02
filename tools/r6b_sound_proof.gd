extends Node
## Run 06 lane B proof scene (B3): the combat lab with an Arcanum hero, the Test Mode loadout (so every alternate and accessory is open), Grave Lantern and
## Seraph Wings worn. The tape taps the magic combo, then casts the right-click alternates (Rune Pillar, Starfall, Void Orb: this script switches the
## equipped alternate at fixed ticks), then double-jumps (wing flap), is lifted to a ledge height and drops (a hard landing = the lantern's ground-slam shock). Mana is kept full.
## capture.py --scene res://tools/r6b_sound_proof.tscn --tape tests/tapes/r6/sound_proof.json ; then tools/sound/mix_events.py puts the REAL sound events on it.

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const SWITCH: Dictionary = {330: &"starfall", 430: &"void_orb"}
const DROP_TICK: int = 596  ## the double jump is low: he is lifted to a ledge height here so the fall reaches the lantern's 480 px/s (a proof-scene trick, not a move)

var _tick: int = 0


func _ready() -> void:
	F2Tunables.set_value(SkillTree.ALL_ID, true)
	HeroCombat.showcase_only = false
	Loadout.persist = false
	Loadout.set_value("test_mode", true)
	Loadout.set_value("weapon", &"arcanum")
	Loadout.set_value("rmb_alt:arcanum", &"rune_pillar")
	Loadout.set_value("accessory:0", &"grave_lantern")
	Loadout.set_value("accessory:1", &"seraph_wings")
	var lab: Node = (load(LAB) as PackedScene).instantiate()
	add_child(lab)


func _physics_process(_delta: float) -> void:
	_tick += 1
	for h: Node in get_tree().get_nodes_in_group("hero"):
		var hero: Hero = h as Hero
		if hero != null and hero.combat != null:
			hero.combat.mana = 100.0
	if _tick == DROP_TICK:
		for h: Node in get_tree().get_nodes_in_group("hero"):
			var hero: Hero = h as Hero
			if hero != null:
				hero.global_position.y = 130.0
				hero.velocity.y = 0.0
	if SWITCH.has(_tick):
		Loadout.set_value("rmb_alt:arcanum", SWITCH[_tick])
