extends RefCounted
## Run 61 lane B, N11 on THE REAL CHAIN: a read-only probe the walkthrough carries (`--probe=res://tools/r61b/n11_walk_probe.gd`). The walk plays
## the route from the title on a fresh profile (its Loadout never reads or writes a file, as a first session's: autoapply false). At every NEW
## hero (a scene change), 30 ticks after he appears, one line: the weapon in his hand, the class's weapon, the loadout's, the story bar and
## whether the special could start now (its node owned, mana enough). "R61B N11 WALK {...}"; a hand that is not the class's after the pick is
## "R61B N11 WALK_WRONG {...}". It presses nothing.

var walk: Node = null
var _hero_id: int = 0
var _seen_t: int = 0
var _reported: bool = false
var scenes: int = 0
var wrong: int = 0


func attach(w: Node) -> void:
	walk = w


func tick(scene: Node) -> void:
	if scene == null:
		return
	var h: Hero = scene.get_tree().get_first_node_in_group(&"hero") as Hero
	if h == null or not h.is_inside_tree() or h.combat == null:
		return
	if h.get_instance_id() != _hero_id:
		_hero_id = h.get_instance_id()
		_seen_t = 0
		_reported = false
	_seen_t += 1
	if _reported or _seen_t < 30:
		return
	_reported = true
	scenes += 1
	var c: HeroCombat = h.combat
	var cls_w: String = String(Story.weapon_of(Story.picked)) if Story.picked != &"" else ""
	var def: Dictionary = SkillTree.special_def(c.weapon)
	var row: Dictionary = {
		"n": scenes, "scene": scene.name, "file": scene.scene_file_path.get_file(), "picked": String(Story.picked), "class_weapon": cls_w,
		"in_hand": String(c.weapon), "loadout": String(Loadout.weapon), "autoapply": Loadout.autoapply, "kit_active": Kit.active(),
		"kit_weapon": Kit.has(&"weapon"), "scarce": ManaMomentum.scarce(), "mana": snappedf(c.mana, 0.1), "max": c.mana_max,
		"special_owned": not def.is_empty() and SkillTree.is_unlocked(StringName(String(def.get("id", "")))), "cost": c.special_cost(),
		"unarmed": EmptyHands.story_unarmed(), "step": String(Story.step),
		"xp": Loadout.xp, "level": Loadout.level(), "max_hp": h.max_hp, "t_s": snappedf(float(Engine.get_physics_frames()) / 60.0, 0.1),
	}
	var bad: bool = cls_w != "" and not bool(row["unarmed"]) and String(c.weapon) != cls_w
	if bad:
		wrong += 1
	print("R61B N11 %s %s" % ["WALK_WRONG" if bad else "WALK", JSON.stringify(row)])
