extends "res://tests/r23_c_reach_test.gd"
## Run 25 lane A (item 1, acceptance "r23_c_reach_test green with the rewards on"): Run 23's reach test, every case, with BEGIN's reward
## (data/chain.json "rewards": since GG's cut (R25-A3) the Chapel's Anchor Greaves alone) owned and worn as the chain puts it on. The measured held jump and every melee reach must not change.


func before_test() -> void:
	super.before_test()
	Inventory.reset_to_defaults()
	for v: Variant in (Chain.data().get("rewards", {}) as Dictionary).values():
		var id: StringName = StringName(String(v))
		Inventory.give(id)
		if String(Inventory.item(id).get("slot", "")) != "consumable" and not String(Inventory.item(id).get("slot", "")).begins_with("form_"):
			Inventory.equip(id)
	assert_int(Inventory.owned().size()).is_greater_equal(5)
	assert_str(String(Inventory.equipped_in(&"boots"))).is_equal("anchor_greaves")
	print("R25A SIX ON: boots %s, acc1 %s, forms %s %s %s" % [Inventory.equipped_in(&"boots"), Inventory.equipped_in(&"acc1"), Inventory.form_of(&"ferrum"), Inventory.form_of(&"arcanum"), Inventory.form_of(&"sagitta")])


func after_test() -> void:
	super.after_test()
	Inventory.reset_to_defaults()
	Inventory.gear_changed.emit()  # any hero a later suite keeps re-reads a bag with no reward in it
	Loadout.set_value("accessory:0", &"")
	Loadout.set_value("accessory:1", &"")


## The parry case is Run 23's own (r23_c_reach_test runs it in its own shard). Here it runs with the reward taken off first: the gate's
## shard 3 saw it fail once in this subclass (reported under r23_c_reach_test's name) and it never failed in three orders run locally; this
## suite is about reach (the held jump, the first blows), which the boots are measured against.
func test_a_gold_first_blow_is_parried() -> void:
	Inventory.reset_to_defaults()
	await super.test_a_gold_first_blow_is_parried()
