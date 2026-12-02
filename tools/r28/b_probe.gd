extends Node
## Run 28 B: a capture-free probe of the Sapheart's whole fight (Run 22 lesson: a probe before a walk). Headless, fixed fps: the arena runs
## with GOD on; the probe chips the boss every 2 s so it plays phase 1, the tear, phase 2 and the plea; then a blow kills it. Prints the moves
## it played, the states it went through and "R28B PROBE DONE moves=<n> phase=<p> result=<r>". Any SCRIPT ERROR shows in the log.
##   python tools/godot_slot.py --timeout 200 -- --headless --fixed-fps 60 --path . res://tools/r28/b_probe.tscn

const SCENE: String = "res://rooms/boss/forest_boss.tscn"
const MAX_F: int = 60 * 150


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	await get_tree().process_frame
	CheatsPage.register_f2()
	F2Tunables.set_value(CheatsPage.GOD, true)
	GameState.reset()
	var r: Node2D = (load(SCENE) as PackedScene).instantiate() as Node2D
	r.name = "World"
	get_tree().root.add_child(r)
	get_tree().current_scene = r
	var hero: Hero = r.get(&"hero") as Hero
	var boss: Sapheart = r.get(&"boss") as Sapheart
	hero.invulnerable = true
	var states: Dictionary[StringName, int] = {}
	var chip: int = maxi(1, boss.health.max_hp / 40)
	for f: int in MAX_F:
		await get_tree().physics_frame
		states[boss.state] = int(states.get(boss.state, 0)) + 1
		if f % 120 == 60 and boss.started and boss.state in [&"idle", &"attack", &"open"]:
			var info: HitInfo = HitInfo.new()
			info.attacker = hero
			info.team = &"hero"
			info.damage = chip
			boss.hurtbox.receive(info)
		if boss.state == &"plea" and boss.state_f > 60:
			var k: HitInfo = HitInfo.new()
			k.attacker = hero
			k.team = &"hero"
			k.damage = 1
			boss.hurtbox.receive(k)
		if boss.state == &"done":
			break
	var ids: Array[String] = []
	for m: Dictionary in boss.move_log:
		ids.append(String(m["id"]))
	print("R28B PROBE moves: %s" % ", ".join(ids))
	print("R28B PROBE states: %s" % str(states))
	print("R28B PROBE DONE moves=%d phase=%d result=%s" % [boss.move_log.size(), boss.phase, String(boss.result)])
	get_tree().quit(0)
