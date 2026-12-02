extends Node
## Run 17 lane B (GG: "a lot of the animations don't work while in the sky"): the Fall in the real game. The finale room at checkpoint 3,
## the opening, then Desire's three Fall moves forced one after another (shards, plunge, lance); the hero invulnerable, pressing attack,
## parry and dash in turn (air). Full 640x360 frames every 5 ticks (12 fps) for SECONDS, plus a log line per frame: Desire's anim and drawing,
## the hero's state and move state. Never writes GG's files: every persist switch is off first.
##   python tools/godot_slot.py --timeout 400 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r17b/sky_shots.tscn -- --out=<abs dir>

const TICKS: int = 900
var out: String = ""


func _ready() -> void:
	Loadout.persist = false
	Loadout.save_path = ""
	F2Tunables.persist = false
	SkillNodes.persist = false
	GrimoireHelp.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	HeroHud.card_seen = true
	Loadout.reset_to_defaults()
	FinaleRoom.start_checkpoint = 3
	FinaleRoom.skip_beats = true
	var room: FinaleRoom = (load("res://rooms/finale/finale.tscn") as PackedScene).instantiate() as FinaleRoom
	add_child(room)
	await get_tree().physics_frame
	var d: DesireFinale = room.desire as DesireFinale
	for m: StringName in [&"shards", &"plunge", &"lance", &"shards", &"plunge", &"lance"]:
		d.forced_queue.append(m)
	var log: PackedStringArray = PackedStringArray()
	var acts: Array[StringName] = [&"attack_a", &"parry", &"dash", &"attack_a", &"attack_a"]
	for t: int in TICKS:
		room.hero.invulnerable = true
		room.hero.hp = room.hero.max_hp
		var k: int = (t / 20) % acts.size()
		var phase: int = t % 20
		for a: StringName in acts:
			if Input.is_action_pressed(a):
				Input.action_release(a)
		if phase < 3:
			Input.action_press(acts[k])
		await get_tree().physics_frame
		if t % 5 != 0:
			continue
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		img.save_png(out.path_join("s_%04d.png" % t))
		log.append("%d stage=%s desire=%s anim=%s drawing=%d state=%s | hero state=%s move=%s act=%s" % [t, room.stage, d.state, d.visual.anim, d.visual.drawing,
			String(d.get(&"move_id")) if d.get(&"move_id") != null else "-", room.hero.state, String(room.hero.get(&"move_state")) if room.hero.get(&"move_state") != null else "-", acts[k] if phase < 3 else "-"])
	FileAccess.open(out.path_join("log.txt"), FileAccess.WRITE).store_string("\n".join(log))
	get_tree().quit()
