extends Node
## Run 58 lane B: Rimefang's entrance filmed IN GAME at fixed ticks (the den as a player enters it: rooms/snow/boss46/arena46.tscn, the entrance's
## own beats), BOSSES > R58 BOSS STANDARD pinned --on=0|1. One 640x360 sRGB PNG at each tick of --ticks (default 600-1300 every 50) and
## "R58B DEN <tick> lum=<mean luminance 0-255>" per shot.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --fixed-fps 60 --audio-driver Dummy res://tools/r58b/den_film.tscn -- --out=<abs dir> --on=1

var out: String = ""
var on: bool = true
var shots: Array[int] = []


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	for t: int in range(600, 1301, 50):
		shots.append(t)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--on="):
			on = a.substr(5) == "1"
	await get_tree().process_frame
	R58Scope.register_f2()
	F2Tunables.set_value(R58Scope.ROW_BOSS_STD, on)
	Beats.reset_for_test()  # a fresh den: the entrance is not "seen" or inside another beat's gap
	var room: Node = (load("res://rooms/snow/boss46/arena46.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	var dir: String = out.path_join("den_%s" % ("on" if on else "off"))
	DirAccess.make_dir_recursive_absolute(dir)
	var last: int = shots[shots.size() - 1]
	for t: int in last + 1:
		await get_tree().physics_frame
		if t in shots:
			await RenderingServer.frame_post_draw
			var img: Image = ColliderDump.to_srgb8(get_viewport().get_texture().get_image())
			img.save_png(dir.path_join("%04d.png" % t))
			var sum: float = 0.0
			var n: int = 0
			for y: int in range(0, img.get_height(), 4):
				for x: int in range(0, img.get_width(), 4):
					var c: Color = img.get_pixel(x, y)
					sum += 0.299 * c.r + 0.587 * c.g + 0.114 * c.b
					n += 1
			print("R58B DEN %d lum=%.1f" % [t, 255.0 * sum / float(maxi(1, n))])
	print("R58B DEN log ", str(room.get(&"log")).left(400))
	get_tree().quit(0)
