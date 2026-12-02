extends "res://tools/r22/a_live_trials.gd"
## Run 24 lane A (item 2): LIVE stills of a chain-room death (windowed): Trials.chain on, the hero fights 5 s, dies (a real blow), then lane B's
## restart reloads the room 1.5 s later. A still at death + 0, 8, 16, 24, 32, 44, 56, 70, 92, 100, 106, 112 ticks; every tick one line
## (state, on floor, the DeathFall level); SCRIPT ERRORs show in the log.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r24/a_live_death.tscn -- --out=<dir> --room=0

const AT: Array[int] = [0, 8, 16, 24, 32, 44, 56, 70, 92, 100, 106, 112]


func _fight() -> void:
	Trials.chain = true
	hero.invulnerable = false
	for t: int in 300:  # 5 s of play first (the hot-path check: one room, a fight)
		_bot(t)
		await _phys(1)
	for a: StringName in [&"move_left", &"move_right", &"attack_a", &"jump"]:
		Input.action_release(a)
	hero.hp = 1
	hero._hurt_safe_until = 0
	hero.hurt_iframes = false
	hero.take_hit(5, hero.global_position + Vector2(-20.0, -10.0))
	for t: int in 130:
		var h: Node = get_tree().get_first_node_in_group(&"hero")
		var d: DeathFall = DeathFall.current
		print("R24A DEATH t%d state %s floor %s level %d mode %s same_hero %s" % [t, String(h.get(&"state")) if h != null else "-", str((h as CharacterBody2D).is_on_floor()) if h != null else "-", d.level if d != null else -1, String(d.mode) if d != null else "-", str(h == hero)])
		if AT.has(t):
			await _shot("death_%03d" % t)
		await _phys(1)
	print("R24A DEATH black_at %d opened_at %d restarts %d" % [DeathFall.black_at_f, DeathFall.opened_at_f, Chain.restarts])
