extends Node
## Run 51 lane Q: what the floor guard's one read per texture costs (Texture2D.get_image on each Rimefang clip sheet), windowed (the real renderer).
##   python tools/godot_slot.py --timeout 120 -- --path . res://tools/r51q/getimage_cost.tscn


func _ready() -> void:
	await get_tree().process_frame
	var worst: int = 0
	var total: int = 0
	var n: int = 0
	for dir: String in ["res://assets/bosses/rimefang_r50/", "res://assets/bosses/rimefang_r49/", "res://assets/bosses/rimefang_r51/", "res://assets/bosses/rimefang_r45/"]:
		var d: DirAccess = DirAccess.open(dir)
		if d == null:
			continue
		for f: String in d.get_files():
			if not f.ends_with(".png"):
				continue
			var tex: Texture2D = load(dir + f) as Texture2D
			if tex == null:
				continue
			var t0: int = Time.get_ticks_usec()
			var img: Image = tex.get_image()
			var us: int = Time.get_ticks_usec() - t0
			var t1: int = Time.get_ticks_usec()
			if img != null:
				img.get_region(Rect2i(0, 0, mini(256, img.get_width()), mini(176, img.get_height()))).get_used_rect()
			var us2: int = Time.get_ticks_usec() - t1
			n += 1
			total += us
			if us > worst:
				worst = us
			if us > 4000:
				print("R51Q GETIMAGE slow %s %dx%d %d us (region+used %d us)" % [dir + f, tex.get_width(), tex.get_height(), us, us2])
	print("R51Q GETIMAGE %d textures, total %d us, worst %d us" % [n, total, worst])
	get_tree().quit(0)
