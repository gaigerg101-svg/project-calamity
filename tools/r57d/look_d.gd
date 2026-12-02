extends Node
## Run 57 lane D: the Iron Procession's drawings IN GAME, per tick at 1x (the method: "a before is filmed IN GAME", Run 55 lesson 1). The Wasteland's
## own place (WastelandRoom.place_scene(), lights and bands as played), its enemies removed, the hero standing still (invulnerable), and the rig player
## (game/bosses/wasteland/r57/art/r57_rig_player.gd, exactly what W's boss holds) stood on his floor `--dx` px ahead of him, facing him. It plays the
## pose list (each pose for its holds' length, loops twice; walk / ram by px at --speed px/tick, the node moving as W's boss moves it) and saves
## one 640x360 shot per tick (tick_NNNN.png) + states.txt ("tick pose drawing facing"), for tools/r50/tick_strip.py --shots=<dir> --crop=...
##   CALAMITY_RUN_DIR=r57 CALAMITY_USER_TAG=calamity-demo-3-r57d CALAMITY_GODOT_SLOT='Local\CalamityGodotR57D' python tools/godot_slot.py --timeout 290 -- \
##     --path . --resolution 640x360 --windowed --fixed-fps 60 --audio-driver Dummy res://tools/r57d/look_d.tscn -- --out=<abs dir> \
##     [--poses=stand,walk,brace,...] [--dx=150] [--speed=1.2] [--every=1] [--aim=-20] [--glow=plate:red,vents:amber] [--break=turret,pod]

var out: String = ""
var poses: PackedStringArray = ["stand", "walk", "brace", "stomp", "ram", "ram_skid", "ram_recover", "aim", "kneel", "kneel_rise", "coil", "air", "squat", "squat_rise"]
var dx: float = 150.0
var speed: float = 1.2
var every: int = 1
var aim_deg: float = -20.0
var glows: Dictionary = {}
var breaks: PackedStringArray = []
var room: Node = null
var hero: Node2D = null
var art: R57RigPlayer = null
var holder: Node2D = null


var wear_level: int = 0  ## --wear=1: the worn armour (phase 2)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--poses="):
			poses = a.substr(8).split(",")
		elif a.begins_with("--dx="):
			dx = float(a.substr(5))
		elif a.begins_with("--speed="):
			speed = float(a.substr(8))
		elif a.begins_with("--every="):
			every = maxi(1, int(a.substr(8)))
		elif a.begins_with("--aim="):
			aim_deg = float(a.substr(6))
		elif a.begins_with("--glow="):
			for kv: String in a.substr(7).split(","):
				var p: PackedStringArray = kv.split(":")
				if p.size() == 2:
					glows[StringName(p[0])] = StringName(p[1])
		elif a.begins_with("--break="):
			breaks = a.substr(8).split(",")
		elif a.begins_with("--wear="):
			wear_level = int(a.substr(7))
	DirAccess.make_dir_recursive_absolute(out)
	WastelandRoom.register_f2()
	WastelandRoom.killed.clear()
	await _phys(1)
	room = (load(WastelandRoom.place_scene()) as PackedScene).instantiate()
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	await _phys(120)
	if not (room is WastelandRoom) or (room as WastelandRoom).hero == null:
		push_error("R57D LOOK: no WastelandRoom / hero in %s" % WastelandRoom.place_scene())
		get_tree().quit(1)
		return
	hero = (room as WastelandRoom).hero
	_only()
	(hero as Actor).set(&"invulnerable", true)
	for i: int in 300:  # the place's arrival may still be dropping him in
		if hero is CharacterBody2D and (hero as CharacterBody2D).is_on_floor():
			break
		await _phys(1)
	for h: Node in get_tree().root.find_children("*", "HeroHud", true, false):
		(h as HeroHud).dismiss_card()
	holder = Node2D.new()
	holder.name = "R57LookBoss"
	holder.position = Vector2(roundf(hero.global_position.x + dx), _floor_at(hero.global_position.x + dx, hero.global_position.y))
	room.add_child(holder)
	art = R57RigPlayer.new()
	art.name = "Art"
	holder.add_child(art)
	await _phys(2)
	art.set_facing(-1 if dx > 0.0 else 1)
	art.aim_turret(PI - deg_to_rad(aim_deg) if dx > 0.0 else deg_to_rad(aim_deg))  # aim_deg < 0 = up; mirrored when it faces left
	for k: StringName in glows:
		art.set_glow(k, glows[k] as StringName)
	for b: String in breaks:
		if b != "":
			art.break_part(StringName(b))
	if wear_level > 0:
		art.set_wear(wear_level)  # phase 2's worn armour (X7)
	await _film()
	print("R57D LOOK ", poses.size(), " poses -> ", out)
	get_tree().quit()


func _film() -> void:
	var log: PackedStringArray = []
	var tick: int = 0
	var x0: float = holder.position.x
	for p: String in poses:
		var pd: Dictionary = (art.data.get("poses", {}) as Dictionary).get(p, {}) as Dictionary
		var holds: Array = pd.get("holds", [10]) as Array
		var total: int = 0
		for h: Variant in holds:
			total += int(h)
		var by_px: float = float(pd.get("by_px", 0))
		var n: int = total * (2 if int(pd.get("loop_from", -1)) >= 0 else 1)
		if by_px > 0.0:
			n = int(ceil(by_px * 2.0 / maxf(0.1, speed)))
		var walked: float = 0.0
		for t: int in n:
			if by_px > 0.0:
				walked += speed
				holder.position.x = roundf(x0 - walked * signf(dx))  # it walks toward him
				art.set_pose(StringName(p), int(walked))
			else:
				art.set_pose(StringName(p), t)
			await _phys(1)
			log.append("%d %s %d %d" % [tick, String(art.drawn_pose()), art.frame_shown, art.facing])
			if tick % every == 0:
				await RenderingServer.frame_post_draw
				var img: Image = ColliderDump.to_srgb8(get_viewport().get_texture().get_image())
				img.save_png("%s/tick_%04d.png" % [out, tick])
			tick += 1
		holder.position.x = x0
	var f: FileAccess = FileAccess.open(out.path_join("states.txt"), FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(log) + "\n")


## The floor's y under x (a ray from 160 px above his feet to 160 below); his own y if nothing is hit.
func _floor_at(x: float, y0: float) -> float:
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(Vector2(x, y0 - 160.0), Vector2(x, y0 + 160.0))
	var hit: Dictionary = (room as Node2D).get_world_2d().direct_space_state.intersect_ray(q)
	return roundf(float((hit["position"] as Vector2).y)) if not hit.is_empty() else roundf(y0)


func _only() -> void:
	for e: Node in get_tree().get_nodes_in_group(&"enemies"):
		if is_instance_valid(e):
			e.queue_free()
	for s: Node in get_tree().get_nodes_in_group(&"enemy_shots"):
		s.queue_free()


func _phys(k: int) -> void:
	for i: int in k:
		await get_tree().physics_frame
