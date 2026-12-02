extends Node
## Run 06 lane B proof scene (session 3). One scene for the five proofs: it loads a lab, sets the loadout and plays a few scripted tricks; the Bridge tape drives the keys.
##   capture.py --scene res://tools/r6b_s3_proof.tscn --tape tests/tapes/r6/<tape>.json --out proofs/r6/<dir>/<name>_silent --extra "--lab=combat --weapon=ferrum --acc=storm_choker --clap=60,150,240"
## User args:  --lab=combat|movement   --weapon=ferrum|arcanum|umbra|sagitta   --acc=<id>,<id> (slots 0 and 1)
##             --clap=T1,T2,..   at each tick the hero presses parry and 2 ticks later a gold blow lands on him: a PERFECT parry (Storm Choker releases the thunderclap)
##             --lift=T:Y[:X]     at tick T he is placed at height Y (and x X when given) for a long fall: the hard landing (a proof-scene trick, not a move)
##             --relics=sigh,line (the tape's own "relics" key wins when it has one)
## The joypad bindings are taken off for this run only (a plugged-in Switch Pro Controller drops a tape's held keys); the game's InputMap on disk is untouched.

const LABS: Dictionary = {"combat": "res://rooms/combat/combat_lab.tscn", "movement": "res://rooms/test/movement_lab.tscn"}

var _tick: int = 0
var _clap: Array[int] = []
var _lift_t: int = -1
var _lift_y: float = 0.0
var _lift_x: float = NAN
var _opts: Dictionary = {}


func _ready() -> void:
	for a: StringName in InputMap.get_actions():
		for e: InputEvent in InputMap.action_get_events(a):
			if e is InputEventJoypadMotion or e is InputEventJoypadButton:
				InputMap.action_erase_event(a, e)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--") and arg.contains("="):
			var kv: PackedStringArray = arg.substr(2).split("=", true, 1)
			_opts[kv[0]] = kv[1]
	Loadout.persist = false
	if _opts.has("weapon"):
		Loadout.set_value("weapon", StringName(String(_opts["weapon"])))
	if _opts.has("acc"):
		var accs: PackedStringArray = String(_opts["acc"]).split(",")
		for i: int in accs.size():
			Loadout.set_value("accessory:%d" % i, StringName(accs[i]))
	for t: String in String(_opts.get("clap", "")).split(",", false):
		_clap.append(int(t))
	if _opts.has("lift"):
		var lv: PackedStringArray = String(_opts["lift"]).split(":")
		_lift_t = int(lv[0])
		_lift_y = float(lv[1])
		if lv.size() > 2:
			_lift_x = float(lv[2])
	var lab_path: String = String(LABS.get(String(_opts.get("lab", "combat")), LABS["combat"]))
	add_child((load(lab_path) as PackedScene).instantiate())


func _hero() -> Hero:
	for h: Node in get_tree().get_nodes_in_group("hero"):
		if h is Hero:
			return h as Hero
	return null


func _physics_process(_delta: float) -> void:
	_tick += 1
	var hero: Hero = _hero()
	if hero == null or hero.combat == null:
		return
	hero.combat.mana = 100.0
	if _tick == 3:
		Loadout.apply_to(hero, false)  # a lab made by a capture has no saved loadout (autoapply is off): the worn accessories go onto the hero by hand
	if _tick == _lift_t:
		hero.global_position.y = _lift_y
		if not is_nan(_lift_x):
			hero.global_position.x = _lift_x
		hero.velocity.y = 0.0
	for t: int in _clap:
		if _tick == t:
			Input.action_press(&"parry")
		elif _tick == t + 1:
			Input.action_release(&"parry")
		elif _tick == t + 3:
			var info: HitInfo = HitInfo.new()
			info.damage = 2
			info.kind = &"gold"
			info.parryable = true
			info.source_pos = hero.global_position + Vector2(30.0, 0.0)
			info.contact = hero.global_position + Vector2(10.0, -26.0)
			info.knockback = Vector2(-160.0, -120.0)
			hero.combat.hurtbox.receive(info)
