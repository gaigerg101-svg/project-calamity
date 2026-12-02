extends Node
## Run 25 lane C: the hook ring's takes in game (TrialsRoom._HookRing style 0 = Run 24, 1..3 the takes), in the Gallery at its first hook
## (584, 112): one crop 200 x 120 round the ring per style into --out=<dir>/hook_<style>.png, the hero standing under it.
##   python tools/godot_slot.py --timeout 120 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r25/c_hook_still.tscn -- --out=<dir>

const ROOM: String = "res://rooms/trials/trials_room.tscn"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	var out: String = "user://c_hook"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	for style: int in 4:
		TrialsRoom.hook_style_override = style
		Trials.room_index = 1
		var r: TrialsRoom = (load(ROOM) as PackedScene).instantiate() as TrialsRoom
		r.name = "World"
		get_tree().root.add_child(r)
		get_tree().current_scene = r
		r.wave = 99
		r.hero.invulnerable = true
		r.hero.global_position = Vector2(540.0, 320.0)
		await _phys(2)
		r.cam.reset()
		await _phys(30)
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		img.linear_to_srgb()
		var cc: Vector2 = r.cam.get_screen_center_position()
		var c: Vector2i = Vector2i(int(584.0 - cc.x + 320.0), int(140.0 - cc.y + 180.0))
		var box: Rect2i = Rect2i(c - Vector2i(100, 60), Vector2i(200, 120)).intersection(Rect2i(0, 0, 640, 360))
		img.get_region(box).save_png("%s/hook_%d.png" % [out, style])
		print("R25C HOOK style ", style, " box ", box)
		r.get_parent().remove_child(r)
		r.queue_free()
		await _phys(2)
	TrialsRoom.hook_style_override = -1
	get_tree().quit()


func _phys(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame
