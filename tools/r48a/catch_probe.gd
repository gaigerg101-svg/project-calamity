extends Node
## Run 48 lane A item 4 (for GG's APPROVE page only, no art change): THE CATCH PROBE. How many ticks is the world's Desire (OpeningFall.desire,
## look C's r15 `catch` clip) on screen and NOT under the hand-catch close-up (HandCatchShot, a full-screen CanvasLayer 50, 132 ticks)?
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r48a/catch_probe.tscn -- --out=<abs dir>
## The opening room is built as the SHOWCASE builds it (rooms/finale/opening.tscn as /root/World); its lessons are skipped by setting the stage to
## "done" (what a Bridge tape with skip_lessons does: "captures of the catch alone"), so _reach() starts the same beat (data/beats/opening_catch.json)
## and the same catch clip as the full opening. Per tick: the close-up alive or not, Desire present / visible / inside the camera's view, its drawing.
## Saves c_<t>.png (sRGB) on the first and last visible ticks and one tick under the close-up; prints one summary line. Persist switches off first.

var out: String = ""
var room: Node = null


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
	await get_tree().physics_frame
	room = (load("res://rooms/finale/opening.tscn") as PackedScene).instantiate()
	room.name = "World"
	get_tree().root.add_child(room)
	for i: int in 3:
		await get_tree().physics_frame
	room.call(&"_set_stage", &"done")
	var rows: PackedStringArray = PackedStringArray()
	var vis: int = 0
	var under: int = 0
	var catch_ticks: int = 0
	var first_vis: int = -1
	var last_vis: int = -1
	var shot_under: bool = false
	var n: int = 0
	var drawings: Dictionary = {}
	while n < 600:
		await RenderingServer.frame_post_draw
		var stage: String = String(room.get(&"stage"))
		var hc: bool = false
		for c: Node in get_tree().root.get_children():
			if c is HandCatchShot and (c as HandCatchShot).visible:
				hc = true
		var d: DesireVisual = room.get(&"desire") as DesireVisual
		var present: bool = d != null and is_instance_valid(d) and d.is_inside_tree() and d.is_visible_in_tree()
		var on_screen: bool = false
		if present:
			var ct: Transform2D = get_viewport().get_canvas_transform()
			var p: Vector2 = ct * d.global_position
			on_screen = p.x > -80.0 and p.x < 720.0 and p.y > -8.0 and p.y < 488.0  # its 160x128 cell around the feet anchor
		if stage == "catch" or hc:
			catch_ticks += 1
		var seen: bool = present and on_screen and not hc
		if present and hc:
			under += 1
		if seen:
			vis += 1
			drawings[d.drawing] = int(drawings.get(d.drawing, 0)) + 1
			if first_vis < 0:
				first_vis = n
				_save(n)
			last_vis = n
		if hc and not shot_under and n > 40:
			shot_under = true
			_save(n)
		rows.append("%d:%s%s%s" % [n, "H" if hc else "-", "D" if present else "-", "v" if seen else "-"])
		n += 1
		if stage == "over" and n > 20:
			break
		await get_tree().physics_frame
	if last_vis >= 0 and last_vis != first_vis:
		pass  # the last visible frame was not kept as a still: the first is the one GG needs
	print("catch_probe: world Desire visible (not under the close-up) %d ticks; present under the close-up %d ticks; catch section %d ticks; first visible t%d, last t%d; drawings seen %s" % [vis, under, catch_ticks, first_vis, last_vis, str(drawings)])
	print("catch_probe: ticks ", " ".join(rows))
	get_tree().quit(0)


func _save(n: int) -> void:
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	img.save_png(out.path_join("c_%04d.png" % n))
