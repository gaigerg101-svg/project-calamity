extends GdUnitTestSuite
## Run 63 H (the kit bug, a plain fix with no row; docs/kickoff/V3_RUN_63.md "bow fires 3 and you cant double jump"): past the Cairnspire
## card (Kit.unlock_rest), JUMP TO's _full_kit, a SKIP past the card and CONTINUE past the card the story's own kit holds (Kit.story()):
## this run's skill / R38 nodes and never the lab's files, weapon tier 1, the Sapheart's air jump. active() still ends at the card (the
## tuned mana bar comes back). Outside the story (THE HALL from the lab, TRIALS) the lab's nodes count as before.
## The whole-flow repro on a fresh profile and on a copy of his folder: python tools/r63h/kit_repro.py

const HERO: String = "res://game/actors/hero.tscn"

var _holder: Node2D = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	GameState.reset()
	Kit.reset_for_test()
	SkillNodes.reset_for_test()
	R38Nodes.reset_for_test()
	WeaponTiers.clear_forced()
	Story.headless_on = true
	Chain.active = false


func after_test() -> void:
	if is_instance_valid(_holder):
		remove_child(_holder)
		_holder.free()
	_holder = null
	Chain.active = false
	Kit.reset_for_test()
	SkillNodes.reset_for_test()
	R38Nodes.reset_for_test()
	F2Tunables.clear_for_test()


## The lab's purchases as his saved files hold them (his copy: bow_triple, heart, ...).
func _lab_bought() -> void:
	SkillNodes._owned[&"bow_triple"] = true
	R38Nodes._owned[&"heart"] = true
	F2Tunables.set_value(&"tier_sagitta", 8.0)


func _story_past_card() -> void:
	Chain.active = true
	Kit.reset_story()
	Kit.unlock(&"double_jump")
	Kit.unlock_rest()


func _air() -> int:
	_holder = Node2D.new()
	add_child(_holder)
	var h: Node = (load(HERO) as PackedScene).instantiate()
	_holder.add_child(h)
	return int(h.call(&"air_jump_max"))


func test_past_the_card_the_story_kit_holds() -> void:
	_lab_bought()
	_story_past_card()
	assert_bool(Kit.active()).override_failure_message("the card still ends the gated keys (the tuned mana)").is_false()
	assert_bool(Kit.story()).override_failure_message("past the card it is still the story").is_true()
	assert_bool(SkillNodes.is_owned(&"bow_triple")).override_failure_message("the lab's TRIPLE SHOT came back past the card").is_false()
	assert_bool(R38Nodes.is_owned(&"heart")).override_failure_message("the lab's HEART came back past the card").is_false()
	assert_int(WeaponTiers.tier_of(&"sagitta")).is_equal(1)
	assert_int(_air()).override_failure_message("a clean profile lost the air jump past the card").is_equal(1)


func test_nodes_bought_in_the_run_still_count_past_the_card() -> void:
	_story_past_card()
	SkillNodes.story_owned[&"bow_triple"] = true
	assert_bool(SkillNodes.is_owned(&"bow_triple")).is_true()


func test_continue_past_the_card_keeps_the_story() -> void:
	_lab_bought()
	_story_past_card()
	SkillNodes.story_owned[&"bow_ice"] = true
	var cp: Dictionary = Kit.to_checkpoint()
	Kit.leave()
	Kit.from_checkpoint(cp)
	assert_bool(Kit.story()).is_true()
	assert_bool(Kit.active()).is_false()
	assert_bool(SkillNodes.is_owned(&"bow_triple")).is_false()
	assert_bool(SkillNodes.is_owned(&"bow_ice")).override_failure_message("the run's own node is kept through CONTINUE").is_true()


func test_outside_the_story_the_lab_counts_as_before() -> void:
	_lab_bought()
	Chain.active = false
	assert_bool(Kit.story()).is_false()
	assert_bool(SkillNodes.is_owned(&"bow_triple")).is_true()
	assert_bool(R38Nodes.is_owned(&"heart")).is_true()


func test_a_checkpoint_from_before_run_30_is_the_full_kit() -> void:
	_lab_bought()
	Chain.active = true
	Kit.from_checkpoint({"step": "cairnspire"})
	assert_bool(Kit.story()).is_false()
	assert_bool(SkillNodes.is_owned(&"bow_triple")).is_true()
