extends Node2D
## Run 18 lane B: the HUD's opal orb (HeroHud.draw_opal_orb) in the special slot at the four hues, one still.
##   python tools/godot_slot.py --timeout 120 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r18b/orb_stills.tscn -- --out=<abs png>

var out: String = ""


func _ready() -> void:
	F2Tunables.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	var bg: ColorRect = ColorRect.new()
	bg.color = Color("2e2742")
	bg.size = Vector2(640, 360)
	add_child(bg)
	for k: int in 4:
		var c: Control = Control.new()
		c.position = Vector2(20 + k * 30, 20)
		c.size = Vector2(22, 22)
		c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var tk: int = k * EyeTrail.HUE_F + 10
		c.draw.connect(func() -> void:
			c.draw_texture(UiStyle.hud("slot_special"), Vector2.ZERO)
			HeroHud.draw_opal_orb(c, tk))
		add_child(c)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image().get_region(Rect2i(16, 16, 124, 30))
	img.resize(124 * 8, 30 * 8, Image.INTERPOLATE_NEAREST)
	img.save_png(out)
	get_tree().quit(0)
