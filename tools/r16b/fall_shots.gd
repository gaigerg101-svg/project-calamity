extends Node
## Run 16 lane B, session 4: the true form in the real game at the end of the Fall. The finale room is loaded at checkpoint 3 (the Fall),
## Desire is brought to the spent state the way the fight does it (begin_spent(), what happens under 10% health), and full 640x360 frames
## are saved while look C changes into the true form and hangs below the falling hero.
##   python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r16b/fall_shots.tscn -- --out=<abs dir>
## Writes <out>/fall_<tick>.png every 6 ticks from the spent tick for 150 ticks, and a 220x190 crop round it as <out>/crop_<tick>.png.
## Never writes GG's files: every persist switch is off first.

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
	if out == "":
		out = ProjectSettings.globalize_path("res://proofs/r16b/s4/fall_game")
	DirAccess.make_dir_recursive_absolute(out)
	HeroHud.card_seen = true
	Loadout.reset_to_defaults()
	FinaleRoom.start_checkpoint = 3
	FinaleRoom.skip_beats = true
	var room: FinaleRoom = (load("res://rooms/finale/finale.tscn") as PackedScene).instantiate() as FinaleRoom
	add_child(room)
	for _i: int in 160:
		await get_tree().physics_frame
	var d: DesireFinale = room.desire as DesireFinale
	print("fall_shots: stage ", room.stage, " desire state ", d.state, " form before '", d.visual.form, "'")
	d.health.hp = 1  # under 10%: the fight's own check brings it to the spent state (as tests/r13a_finale_test.gd does)
	d.call(&"_check_end")
	print("fall_shots: after its health went under 10%: state ", d.state, " form '", d.visual.form, "' anim ", d.visual.anim)
	for t: int in 151:
		await get_tree().physics_frame
		if t % 6 != 0:
			continue
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		img.save_png(out.path_join("fall_%03d.png" % t))
		var sp: Vector2 = d.get_global_transform_with_canvas().origin
		var at: Vector2i = Vector2i(int(sp.x) - 110, int(sp.y) - 170).clamp(Vector2i.ZERO, Vector2i(640 - 220, 360 - 190))
		img.get_region(Rect2i(at, Vector2i(220, 190))).save_png(out.path_join("crop_%03d.png" % t))
	var seen: PackedInt32Array = PackedInt32Array()  # last session: the wing beat through the hold (Desire itself is not ticking by now)
	for _k: int in 40:
		await get_tree().physics_frame
		seen.append(d.visual.drawing)
	print("fall_shots: the hold: desire ticking ", d.is_physics_processing(), ", its drawing over 40 ticks ", seen)
	print("fall_shots: end: state ", d.state, " form '", d.visual.form, "' anim ", d.visual.anim)
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	get_tree().quit(0)
