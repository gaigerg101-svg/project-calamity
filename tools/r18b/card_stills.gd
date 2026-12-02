extends Node2D
## Run 18 lane B: Desire's name card (BossNameCard.paint) at a few ages on the night colour, 640x360, saved as stills.
##   python tools/godot_slot.py --timeout 120 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r18b/card_stills.tscn -- --out=<abs dir>

var out: String = ""
var age: int = 0
var ages: Array[int] = [4, 10, 16, 24, 40, 146]
var c: Control = null


func _ready() -> void:
	F2Tunables.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	var bg: ColorRect = ColorRect.new()
	bg.color = Color("2e2742")
	bg.size = Vector2(640, 360)
	add_child(bg)
	c = Control.new()
	c.size = Vector2(640, 360)
	c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	c.draw.connect(func() -> void: BossNameCard.paint(c, "DESIRE", age, BossNameCard.CARD_F))
	add_child(c)
	for a: int in ages:
		age = a
		c.queue_redraw()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out.path_join("card_%03d.png" % a))
	get_tree().quit(0)
