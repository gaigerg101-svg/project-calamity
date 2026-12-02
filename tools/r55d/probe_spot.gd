extends Node
## Run 55 lane D (BUGS W rows): drop the hero at one spot of a Snow room and log, every 5 ticks for --ticks, where he is, whether he stands (is_on_floor),
## his velocity and state: a walk bot's ASSIST at a spot is a game fault only if a person standing there cannot stand / jump.
##   python tools/godot_slot.py --timeout 120 -- --headless --fixed-fps 60 --path . res://tools/r55d/probe_spot.tscn -- --scene=ridge --at=10425,120 --ticks=120 [--jump_at=60]

const SCENES: Dictionary = {"trail": "res://rooms/snow/trail.tscn", "falls": "res://rooms/snow/falls.tscn", "ridge": "res://rooms/snow/ridge.tscn", "mountain": "res://rooms/snow/mountain.tscn"}
var scene: String = "ridge"
var at: Vector2 = Vector2.ZERO
var ticks: int = 120
var jump_at: int = -1
var right_from: int = -1
var keep: bool = false  ## --keep=1: the room's enemies stay (W5: the exam yard's frozen members)


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--scene="):
			scene = a.substr(8)
		elif a.begins_with("--at="):
			var xy: PackedStringArray = a.substr(5).split(",")
			at = Vector2(float(xy[0]), float(xy[1]))
		elif a.begins_with("--ticks="):
			ticks = int(a.substr(8))
		elif a.begins_with("--jump_at="):
			jump_at = int(a.substr(10))
		elif a == "--keep=1":
			keep = true
		elif a.begins_with("--right_from="):
			right_from = int(a.substr(13))
	await get_tree().process_frame
	HeroHud.card_seen = true
	HeroHud.enabled = false
	GameState.reset()
	SnowEnemies.register_f2()
	SnowRoom.register_f2()
	SnowRoom.killed.clear()
	SnowRoom.entry = at
	Kit.force_active = 1
	Kit.reset_story()
	for k: StringName in [&"weapon", &"parry", &"dash", &"double_jump", &"grapple"]:
		Kit.unlock(k)
	WalkFirst.force = -1
	R35Move.approach_seen = true
	var room: Node = (load(String(SCENES.get(scene, scene))) as PackedScene).instantiate()
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	await get_tree().physics_frame
	var hero: Hero = (room as SnowRoom).hero
	hero.invulnerable = true
	hero.global_position = at
	if not keep:
		for e: Node in get_tree().get_nodes_in_group(&"enemies"):
			e.queue_free()
	for t: int in ticks:
		if t == right_from:
			Input.action_press(&"move_right")
		if t == jump_at:
			Input.action_press(&"jump")
		elif t == jump_at + 8:
			Input.action_release(&"jump")
		await get_tree().physics_frame
		if not is_instance_valid(hero):
			print("R55D SPOT t=%d the room was left (the hero reached its exit)" % t)
			break
		if t % 5 == 0:
			var under: String = "-"
			var col: KinematicCollision2D = hero.get_last_slide_collision()
			if col != null and col.get_collider() != null:
				under = String((col.get_collider() as Node).name)
			print("R55D SPOT t=%d pos=(%d,%d) floor=%s v=(%d,%d) state=%s under=%s" % [t, int(hero.global_position.x), int(hero.global_position.y), hero.is_on_floor(), int(hero.velocity.x), int(hero.velocity.y), String(hero.state), under])
	Input.action_release(&"move_right")
	get_tree().quit()
