extends Node
## Run 18 lane B: the hand catch in the REAL opening (rooms/finale/opening.tscn): 40 ticks of the fall, then its own _reach() (the beat
## opening_catch: the cut to the drawn close-up and back), saved as full 640x360 frames.
##   python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r18b/catch_shots.tscn -- --out=<abs dir> [--every=2] [--ticks=220]
## Never writes GG's files: every persist switch is off first.

var out: String = ""
var every: int = 2
var ticks: int = 220
var shot: String = ""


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
		elif a.begins_with("--shot="):
			shot = a.substr(7)
		elif a.begins_with("--ticks="):
			ticks = int(a.substr(8))
	DirAccess.make_dir_recursive_absolute(out)
	HeroHud.card_seen = true
	Loadout.reset_to_defaults()
	if shot != "":  # just the close-up over an empty frame
		await get_tree().process_frame
		HandCatchShot.show_shot(get_tree(), StringName(shot), ticks)
		for t: int in ticks:
			await RenderingServer.frame_post_draw
			if t % every == 0:
				get_viewport().get_texture().get_image().save_png(out.path_join("ca_%04d.png" % t))
			await get_tree().physics_frame
		get_tree().quit(0)
		return
	var room: Node = (load("res://rooms/finale/opening.tscn") as PackedScene).instantiate()
	add_child(room)
	for _i: int in 40:
		await get_tree().physics_frame
	room.call(&"_reach")
	print("catch_shots: beat ", Beats.current())
	for t: int in ticks:
		await RenderingServer.frame_post_draw
		if t % every == 0:
			get_viewport().get_texture().get_image().save_png(out.path_join("ca_%04d.png" % t))
		await get_tree().physics_frame
	print("catch_shots: end beat ", Beats.current(), " shots ", HandCatchShot.shown)
	get_tree().quit(0)
