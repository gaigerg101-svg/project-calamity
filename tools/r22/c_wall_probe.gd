extends Node
## Run 22 lane C: can anything push the hero (or an enemy) out through a room's left or right wall? In each Trials room the hero stands 14 px
## from the left wall with a Gilt Duelist, a Thrall Lancer and a Bloat Hound on him for 10 s (real damage, 999 HP, he never fights back), then
## the same at the right wall; prints the smallest and largest x the hero and the enemies reached.
##   python tools/godot_slot.py --timeout 200 -- --headless --path . res://tools/r22/c_wall_probe.tscn

const ROOM: String = "res://rooms/trials/trials_room.tscn"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	await get_tree().process_frame
	F2Tunables.set_value(Trials.ROOM4_ROW, true)
	var worst_l: float = 1e9
	var worst_r: float = -1e9
	for i: int in 1:
		for side: int in [-1]:
			Trials.room_index = i
			var r: TrialsRoom = (load(ROOM) as PackedScene).instantiate() as TrialsRoom
			r.name = "World"
			get_tree().root.add_child(r)
			r.wave = 99
			await _phys(3)
			var hx: float = 14.0 if side < 0 else r.room_w - 14.0
			r.hero.global_position = Vector2(hx, float(r.floor_y))
			r.hero.hp = 999
			r.hero.max_hp = 999
			var ex: float = hx - float(side) * -70.0  # the enemies come from the room's side
			var es: Array[IchorEnemy] = []
			for id: StringName in [&"gilt_duelist", &"thrall_lancer", &"bloat_hound"]:
				es.append(r.spawn(id, hx + (-float(side)) * (70.0 + float(es.size()) * 40.0)))
			var minx_e: float = 1e9
			var who: String = ""
			var hero_min: float = 1e9
			var flagged: bool = false
			var min_x: float = 1e9
			var max_x: float = -1e9
			for t: int in 600:
				await _phys(1)
				min_x = minf(min_x, r.hero.global_position.x)
				hero_min = minf(hero_min, r.hero.global_position.x)
				if r.hero.global_position.x < 5.0 and not flagged:
					flagged = true
					_log("R22C WALL hero x %.1f at tick %d state %s vel %s on_floor %s facing %d" % [r.hero.global_position.x, t, r.hero.state, str(r.hero.velocity), str(r.hero.is_on_floor()), r.hero.facing])
				max_x = maxf(max_x, r.hero.global_position.x)
				for e: IchorEnemy in es:
					if is_instance_valid(e) and not e.dead:
						if e.global_position.x < minx_e:
							minx_e = e.global_position.x
							who = String(e.enemy_id)
						min_x = minf(min_x, e.global_position.x)
						max_x = maxf(max_x, e.global_position.x)
			_log("R22C WALL room %d (%s) side %d: x range %.1f .. %.1f (room 0 .. %.0f), hero hp %d, min enemy x %.1f (%s), hero min x %.1f" % [i, Trials.room(i)["id"], side, min_x, max_x, r.room_w, r.hero.hp, minx_e, who, hero_min])
			worst_l = minf(worst_l, min_x)
			worst_r = maxf(worst_r, max_x - r.room_w)
			r.get_parent().remove_child(r)
			r.queue_free()
			await _phys(3)
	_log("R22C WALL worst left %.1f, worst right overshoot %.1f" % [worst_l, worst_r])
	get_tree().quit()


func _log(line: String) -> void:
	print(line)
	var f: FileAccess = FileAccess.open("res://proofs/r22/c/wall_probe.txt", FileAccess.READ_WRITE if FileAccess.file_exists("res://proofs/r22/c/wall_probe.txt") else FileAccess.WRITE)
	if f != null:
		f.seek_end()
		f.store_line(line)
		f.close()


func _phys(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame
