extends Node
## Run 18 lane B: the transformation in the REAL finale room: the Hall (checkpoint 1) with its beats ON, 150 ticks of the fight, then the room's
## own Last Snatch parry handler (_on_last_gift_parried: the beat finale_t1), and the whole scene saved as full 640x360 frames.
##   python tools/godot_slot.py --timeout 400 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r18b/transform_shots.tscn -- --out=<abs dir> [--every=2] [--ticks=640] [--off]
## --off: F2 FINALE > TRANSFORMATION OFF (Run 16's flight). --cp=2 --call=_start_t2: the Cloister-to-Fall scene (C3) instead. Never writes GG's files: every persist switch is off first.

var out: String = ""
var every: int = 2
var ticks: int = 640
var off: bool = false
var cp: int = 1
var call_name: String = "_on_last_gift_parried"
var log_all: bool = false  ## --logall: the clip on every tick, saved or not
var spare_at: int = -1  ## --spare_at=N: on capture tick N the room takes the spare (_choose(&"spared"))
var boss_x: float = 0.0  ## --bossx=N: Desire's x before the call (a dive that connects near the Fall's side wall)


func _ready() -> void:
	Loadout.persist = false
	Loadout.save_path = ""
	F2Tunables.persist = false
	SkillNodes.persist = false
	GrimoireHelp.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--every="):
			every = maxi(1, int(a.substr(8)))
		elif a.begins_with("--ticks="):
			ticks = int(a.substr(8))
		elif a == "--off":
			off = true
		elif a.begins_with("--cp="):
			cp = int(a.substr(5))
		elif a.begins_with("--spare_at="):
			spare_at = int(a.substr(11))
		elif a == "--logall":
			log_all = true
		elif a.begins_with("--bossx="):
			boss_x = float(a.substr(8))
		elif a.begins_with("--call="):
			call_name = a.substr(7)
	DirAccess.make_dir_recursive_absolute(out)
	HeroHud.card_seen = true
	Loadout.reset_to_defaults()
	Beats.persist = false
	Beats.set(&"_seen", {} as Dictionary[StringName, bool])  # every scene plays in full (a seen one plays its short version)
	FinaleTransform.register_f2()
	F2Tunables.set_value(FinaleTransform.ROW, not off)
	FinaleRoom.start_checkpoint = cp
	FinaleRoom.skip_beats = call_name != "intro"  # the entrance is skipped (--call=intro: it plays); the transformation's beat is asked for below with skip_beats back off
	var room: FinaleRoom = (load("res://rooms/finale/finale.tscn") as PackedScene).instantiate() as FinaleRoom
	add_child(room)
	for _i: int in (2 if call_name == "intro" else 150):
		await get_tree().physics_frame
	FinaleRoom.skip_beats = false
	var hero: Hero = room.get_node_or_null(^"Hero") as Hero
	if call_name == "_begin_freeze":
		room.desire.visual.set_form(&"true")  # the Fall's end: it is in its true form by then (a checkpoint jump skips the shift)
	if boss_x > 0.0:
		room.desire._fx = boss_x
		room.desire._snap()
	if call_name != "intro" and call_name != "fight":  # --call=fight: no beat, just the fight at the checkpoint (the Cloister crawl: --cp=2)
		room.call(StringName(call_name))
	print("transform_shots: stage ", room.stage, " beat ", Beats.current())
	for t: int in ticks:
		if hero != null:
			hero.hp = hero.max_hp
		if t == spare_at:
			room.call(&"_choose", &"spared")
		await RenderingServer.frame_post_draw
		if t % every == 0:
			var img: Image = get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			img.linear_to_srgb()  # Run 19 B: the 2D buffer is linear (HDR 2D): save what is on screen
			img.save_png(out.path_join("tr_%04d.png" % t))
		if room.desire != null and (t % every == 0 or log_all):  # which clip and where (the crawl check; --logall: every tick)
			print("frame %04d anim %s pos %s drawing %d form %s cam %s rect %s breached %s" % [t, room.desire.visual.anim, room.desire.global_position.round(), room.desire.visual.drawing, room.desire.visual.form, room.cam.get_screen_center_position().round(), room.cam.room_rect, room.dressing.breached])
		await get_tree().physics_frame
	print("transform_shots: end stage ", room.stage, " beat ", Beats.current(), " desire ", room.desire.global_position, " anim ", room.desire.visual.anim)
	get_tree().quit(0)
