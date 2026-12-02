extends Node
## Run 22 lane C: a hard shove at a Trials room's left and right wall: where does the hero stop? (headless, ~10 s)
##   python tools/godot_slot.py --timeout 120 -- --headless --path . res://tools/r22/c_push_probe.tscn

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
	for i: int in 3:
		for side: int in [-1, 1]:
			Trials.room_index = i
			var r: TrialsRoom = (load(ROOM) as PackedScene).instantiate() as TrialsRoom
			r.name = "World"
			get_tree().root.add_child(r)
			r.wave = 99
			await get_tree().physics_frame
			await get_tree().physics_frame
			var hx: float = 60.0 if side < 0 else r.room_w - 60.0
			r.hero.global_position = Vector2(hx, float(r.floor_y))
			r.hero.invulnerable = true
			var extreme: float = hx
			for t: int in 40:
				r.hero.velocity.x = float(side) * 900.0
				await get_tree().physics_frame
				extreme = minf(extreme, r.hero.global_position.x) if side < 0 else maxf(extreme, r.hero.global_position.x)
			print("R22C PUSH room %d side %d: hero reached x %.1f (the wall is at %s)" % [i, side, extreme, "0" if side < 0 else str(int(r.room_w))])
			r.get_parent().remove_child(r)
			r.queue_free()
			await get_tree().physics_frame
	get_tree().quit()
