extends Control
## Run 29 lane D: a specimen of every text surface's font + colour as the game draws it (the real getters: UiStyle, TreeLook,
## DamageNumber.pixel_font, BossNameCard.spaced, StoryLines' colours), one row per surface, at 1x. Before/after for the text family.
## usage: --path . --resolution 640x360 --windowed res://tools/r29/d_text_strip.tscn -- --out=<png>

var out: String = ""
var t: int = 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	size = Vector2(640, 360)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _row(y: float, label: String) -> void:
	UiStyle.text(self, Vector2(8, y), label, UiStyle.DIM, false)


func _draw() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color("1a1526"))
	var y: float = 8.0
	_row(y, "1 speech (Seren)")
	UiStyle.text_outline(self, Vector2(160, y + UiStyle.BODY_ASCENT), "Get up. You're late again.", UiStyle.CREAM)
	y += 22
	_row(y, "2 speech (Desire)")
	UiStyle.text_outline(self, Vector2(160, y + UiStyle.BODY_ASCENT), "There you are. Let me help.", StoryLines.DESIRE_COL)
	y += 22
	_row(y, "3 room card")

	var f: Font = UiStyle.title()
	draw_string(f, Vector2(160, y + 12), "The Sapheart's Hollow", HORIZONTAL_ALIGNMENT_LEFT, -1, UiStyle.TITLE_SIZE, HeroHud.room_card_col())
	y += 26
	_row(y, "4 boss bar name")
	BossNameCard.spaced(self, 300.0, y, "THE SAPHEART", Color("d9cbb0"))
	y += 22
	_row(y, "5 boss card / beat card")
	var pf: Font = DamageNumber.pixel_font()
	draw_string(pf, Vector2(160, y + 12), "THE SAPHEART   Two weeks later", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UiStyle.CREAM)
	y += 26
	_row(y, "6 HUD numbers")
	draw_string(UiStyle.num(), Vector2(160, y + 12), "LV 1   0 12 345", HORIZONTAL_ALIGNMENT_LEFT, -1, UiStyle.NUM_SIZE, UiStyle.CREAM)
	y += 26
	_row(y, "7 Grimoire title")
	draw_string(TreeLook.title(), Vector2(160, y + 12), "Grimoire", HORIZONTAL_ALIGNMENT_LEFT, -1, TreeLook.TITLE_SIZE, UiStyle.CREAM)
	y += 26
	_row(y, "8 Grimoire body")
	draw_string(TreeLook.body(), Vector2(160, y + 10), "Ferrum: a practice blade. 12 damage.", HORIZONTAL_ALIGNMENT_LEFT, -1, TreeLook.BODY_SIZE, UiStyle.CREAM)
	y += 22
	_row(y, "9 Grimoire small")
	draw_string(TreeLook.small(), Vector2(160, y + 10), "SWORD  MAGIC  BOW", HORIZONTAL_ALIGNMENT_LEFT, -1, TreeLook.SMALL_SIZE, UiStyle.CREAM)
	y += 22
	_row(y, "10 death / titles")
	draw_string(UiStyle.title(), Vector2(160, y + 12), "You fall", HORIZONTAL_ALIGNMENT_LEFT, -1, UiStyle.TITLE_SIZE, UiStyle.WARN)


func _process(_d: float) -> void:
	t += 1
	queue_redraw()
	if t == 6:
		var img: Image = get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		img.linear_to_srgb()
		img.save_png(out)
		get_tree().quit()
