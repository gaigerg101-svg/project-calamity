extends Node
## Run 24 lane B: GG closes the game mid-chain and starts it again (two real processes, windowed so Loadout saves like live play; this
## checkout's own user://, never GG's: run through tools/godot_slot.py). Phase 1: his file says xp 41 / purse 9; BEGIN, the Yard entered,
## the chain's numbers saved (120 / 55), then the process quits without leaving the chain. Phase 2: a fresh start of the LAB (init.ps1's
## scene, not the title): a few frames in, his file and memory must say 41 / 9 again. Prints CLOSED_P1 / CLOSED_RESULT {...}.
##   python tools/godot_slot.py --timeout 60 -- --path . --windowed --audio-driver Dummy res://tools/r24/b_closed_game.tscn -- --phase=1

var _f: int = 0
var _phase: int = 1


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--phase="):
			_phase = int(a.trim_prefix("--phase="))
	if _phase == 1:
		Loadout.xp = 41
		Inventory.add_ichor(9 - Inventory.ichor())
		Loadout.save()
		Chain._begin_common()
		Chain._keep_outside()
		Loadout.xp = 120
		Inventory.add_ichor(55 - Inventory.ichor())
		Trials.active = true
		Trials.chain = true
		Trials.room_index = 0
		Chain.room_entered(0, null)
		Loadout.save()
		print("CLOSED_P1 persist %s xp %d purse %d" % [str(Loadout.persist), Loadout.xp, Inventory.ichor()])
		get_tree().quit(0)  # closed mid-chain: nothing runs leave()


func _physics_process(_d: float) -> void:
	if _phase != 2:
		return
	_f += 1
	if _f == 10:
		var cf: ConfigFile = ConfigFile.new()
		cf.load(Loadout.save_path)
		var res: Dictionary = {"xp": Loadout.xp, "purse": Inventory.ichor(), "file_xp": int(cf.get_value(Loadout.SECTION, "xp", -1)), "file_purse": int(cf.get_value(Loadout.SECTION, "ichor", -1)), "continue": Chain.has_checkpoint()}
		res["ok"] = res["xp"] == 41 and res["purse"] == 9 and res["file_xp"] == 41 and res["file_purse"] == 9 and bool(res["continue"])
		print("CLOSED_RESULT " + JSON.stringify(res))
		get_tree().quit(0 if bool(res["ok"]) else 1)
