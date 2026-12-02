extends "res://tools/bots/human_run.gd"
## Run 25 lane A (A1 acceptance: the Hall's win rate with the six BEGIN rewards not above the rate without): Run 16's human_run with one more
## flag, --rewards: the six data/chain.json "rewards" given as the chain gives them (worn where the chain wears them; the form owned only).
##   python tools/godot_slot.py --timeout 280 -- --headless --fixed-fps 60 --path . res://tools/r25/a_hall_run.tscn -- --style=parry --seed=3 --level=9 [--rewards]
## Real damage, the screen bot, never god mode. The batch: tools/r25/a_hall_batch.py.


func _ready() -> void:
	var with_rewards: bool = OS.get_cmdline_user_args().has("--rewards")
	Inventory.reset_to_defaults()
	if with_rewards:
		for v: Variant in (Chain.data().get("rewards", {}) as Dictionary).values():
			var id: StringName = StringName(String(v))
			Inventory.give(id)
			var slot: String = String(Inventory.item(id).get("slot", ""))
			if slot != "consumable" and not slot.begins_with("form_"):
				Inventory.equip(id)
	print("A_HALL_REWARDS %s boots=%s acc1=%s mana+%d" % [str(with_rewards), Inventory.equipped_in(&"boots"), Inventory.equipped_in(&"acc1"), int(Inventory.stat(&"max_mana", 0.0))])
	super._ready()
