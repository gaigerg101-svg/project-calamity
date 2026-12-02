class_name TreeLook
extends RefCounted
## Run 06 C2: the look of the grimoire skill screen. Dark parchment and iron, candle-gold highlights, fonts m6x11 (text) and Not Jam
## Blackletter (titles) at their native sizes. Everything is whole-pixel rectangles and one pre-made parchment image: no scaling,
## no rotation, alpha 0 or 255 (the fills are opaque).

const FONT_BODY: String = UiStyle.FONT_BODY  ## Run 29 D (one text family): m5x7 at its native 16 (m6x11 was drawn at 16, resampled)
const FONT_TITLE: String = UiStyle.FONT_TITLE
const FONT_SMALL: String = UiStyle.FONT_BODY  ## Run 29 D (one text family): small labels in the body font (was Not Jam Blackletter 13)
const BODY_SIZE: int = UiStyle.BODY_SIZE  ## Run 10 (lead, b1): the skill pages use the one UI body font at its native size (UiStyle)
const TITLE_SIZE: int = 16
const SMALL_SIZE: int = 16  ## m5x7's native size

const INK: Color = Color("0b0912")
const IRON_DARK: Color = Color("23222d")
const IRON: Color = Color("3d3c4b")
const IRON_LIGHT: Color = Color("5f5e73")
const IRON_SHINE: Color = Color("8d8ca6")
const PARCH_0: Color = Color("1b1520")
const PARCH_1: Color = Color("272029")
const PARCH_2: Color = Color("33292c")
const PARCH_3: Color = Color("42342f")
const PLATE_LOCKED: Color = Color("1f1a26")
const PLATE_READY: Color = Color("2e2838")
const PLATE_OWNED: Color = Color("4d3414")
const PLATE_OTHER: Color = Color("2b2022")
const GOLD: Color = Color("ffc934")
const GOLD_SOFT: Color = Color("e0a030")
const GOLD_LOW: Color = Color("8a4410")
const CANDLE: Color = Color("ffe28a")
const CREAM: Color = Color("f8f2e0")
const SOFT: Color = Color("b5b4d0")
const DIM: Color = Color("766c98")
const BROWN: Color = Color("6b4230")
const WARN: Color = Color("e0314a")
const GOOD: Color = Color("86e03a")  ## Run 09 C3: a stat that gets better (green), WARN when worse (red)

static var _body: FontFile = null
static var _title: FontFile = null
static var _small: FontFile = null
static var _parchment: ImageTexture = null


static func _pixel(path: String) -> FontFile:
	var base: FontFile = load(path) as FontFile
	if base == null:
		return null
	var f: FontFile = base.duplicate() as FontFile
	f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	f.hinting = TextServer.HINTING_NONE
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	f.oversampling = 1.0
	return f


static func body() -> Font:
	return UiStyle.body()  # Run 10: m6x11 drawn at 11 was resampled ("3" and "S" looked alike); one style with the HUD and the gear side


static func title() -> Font:
	if _title == null:
		_title = _pixel(FONT_TITLE)
	return _title if _title != null else DamageNumber.pixel_font()


static func small() -> Font:
	if _small == null:
		_small = _pixel(FONT_SMALL)
	return _small if _small != null else DamageNumber.pixel_font()


static func text_width(font: Font, s: String, size: int) -> float:
	return font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## Cuts `s` to the words that fit in `width`, line by line.
static func wrap(font: Font, s: String, size: int, width: float) -> PackedStringArray:
	var lines: PackedStringArray = []
	var line: String = ""
	for word: String in s.split(" ", false):
		var trial: String = word if line == "" else line + " " + word
		if line != "" and text_width(font, trial, size) > width:
			lines.append(line)
			line = word
		else:
			line = trial
	if line != "":
		lines.append(line)
	return lines


## One opaque 640 x 360 image of dark parchment: a slow warm stain, a vignette and an ordered dither between four browns.
static func parchment() -> ImageTexture:
	if _parchment != null:
		return _parchment
	var img: Image = Image.create(640, 360, false, Image.FORMAT_RGBA8)
	var tones: Array[Color] = [PARCH_0, PARCH_1, PARCH_2, PARCH_3]
	var bayer: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
	for y: int in 360:
		for x: int in 640:
			var fx: float = float(x)
			var fy: float = float(y)
			var stain: float = 0.5 + 0.22 * sin(fx * 0.031 + sin(fy * 0.021) * 2.2) + 0.16 * sin(fy * 0.052 + fx * 0.012 + 1.3) + 0.08 * sin((fx + fy) * 0.11)
			var dx: float = (fx - 320.0) / 340.0
			var dy: float = (fy - 180.0) / 210.0
			var vig: float = clampf(1.15 - (dx * dx + dy * dy) * 0.9, 0.0, 1.0)
			var v: float = clampf(stain * vig, 0.0, 0.999) * 3.0
			var base: int = int(v)
			var frac: float = v - float(base)
			var t: float = (float(bayer[(y % 4) * 4 + (x % 4)]) + 0.5) / 16.0
			var tone: int = base + (1 if frac > t else 0)
			img.set_pixel(x, y, tones[clampi(tone, 0, 3)])
	_parchment = ImageTexture.create_from_image(img)
	return _parchment


# ------------------------------------------------------------------ drawing helpers (c = the Control that draws)
static func frame(c: CanvasItem, r: Rect2) -> void:
	c.draw_rect(r, INK)
	c.draw_rect(r.grow(-1.0), IRON_DARK)
	c.draw_rect(r.grow(-2.0), IRON)
	c.draw_rect(Rect2(r.position.x + 2.0, r.position.y + 2.0, r.size.x - 4.0, 1.0), IRON_SHINE)
	c.draw_rect(Rect2(r.position.x + 2.0, r.position.y + 2.0, 1.0, r.size.y - 4.0), IRON_LIGHT)
	c.draw_rect(Rect2(r.position.x + 2.0, r.end.y - 3.0, r.size.x - 4.0, 1.0), IRON_DARK)
	c.draw_rect(Rect2(r.end.x - 3.0, r.position.y + 2.0, 1.0, r.size.y - 4.0), IRON_DARK)


## A hollow rectangle `t` pixels thick (the parchment stays visible inside it).
static func ring(c: CanvasItem, r: Rect2, t: float, col: Color) -> void:
	c.draw_rect(Rect2(r.position.x, r.position.y, r.size.x, t), col)
	c.draw_rect(Rect2(r.position.x, r.end.y - t, r.size.x, t), col)
	c.draw_rect(Rect2(r.position.x, r.position.y + t, t, r.size.y - 2.0 * t), col)
	c.draw_rect(Rect2(r.end.x - t, r.position.y + t, t, r.size.y - 2.0 * t), col)


## The big border over the parchment: iron with a light top-left edge, a gold-low inner line and a rivet at each corner and the middle of each side.
static func page_frame(c: CanvasItem) -> void:
	var r: Rect2 = Rect2(0.0, 0.0, 640.0, 360.0)
	ring(c, r, 1.0, INK)
	ring(c, r.grow(-1.0), 4.0, IRON)
	c.draw_rect(Rect2(1.0, 1.0, 638.0, 1.0), IRON_SHINE)
	c.draw_rect(Rect2(1.0, 1.0, 1.0, 358.0), IRON_LIGHT)
	c.draw_rect(Rect2(1.0, 358.0, 638.0, 1.0), IRON_DARK)
	c.draw_rect(Rect2(638.0, 1.0, 1.0, 358.0), IRON_DARK)
	ring(c, r.grow(-5.0), 1.0, INK)
	ring(c, r.grow(-6.0), 1.0, GOLD_LOW)
	ring(c, r.grow(-7.0), 1.0, INK)
	for p: Vector2 in [Vector2(3.0, 3.0), Vector2(636.0, 3.0), Vector2(3.0, 356.0), Vector2(636.0, 356.0), Vector2(320.0, 3.0), Vector2(320.0, 356.0), Vector2(3.0, 180.0), Vector2(636.0, 180.0)]:
		c.draw_rect(Rect2(p.x - 1.0, p.y - 1.0, 3.0, 3.0), INK)
		c.draw_rect(Rect2(p.x - 1.0, p.y - 1.0, 2.0, 2.0), IRON_SHINE)


## A node plate. state: owned | ready | short | locked | other. selected: the cursor is on it. worn: a move that is equipped.
## Run 09 C2/C3: plates are the kit's bevelled button parts (assets/ui/kit): taken = dark gold, ready = raised cloth, locked or the
## other path = sunk, the cursor = the bright hover face (the screen draws its text in ink). Ready plates pulse with a gold edge pixel row.
static func plate(c: CanvasItem, r: Rect2, state: StringName, selected: bool, worn: bool, pulse: bool) -> void:
	var part: String = "button_disabled_9s"
	match state:
		&"owned":
			part = "button_gold_pressed_9s"
		&"ready", &"short":
			part = "button_normal_9s"
	if selected:
		part = "button_hover_9s"
	GearPanel.nine(c, GearPanel.kit(part), r, 4)
	if state == &"ready" and pulse and not selected:
		c.draw_rect(Rect2(r.position.x + 2.0, r.position.y + 2.0, r.size.x - 4.0, 1.0), GOLD)
	if state == &"short" and not selected:
		c.draw_rect(Rect2(r.position.x + 2.0, r.position.y + 2.0, r.size.x - 4.0, 1.0), WARN)
	if state == &"owned":  # a gem at the left end: lit
		c.draw_rect(Rect2(r.position.x + 4.0, r.position.y + r.size.y * 0.5 - 2.0, 4.0, 4.0), INK)
		c.draw_rect(Rect2(r.position.x + 5.0, r.position.y + r.size.y * 0.5 - 1.0, 2.0, 2.0), CANDLE if worn else GOLD)
	if worn:  # Run 10 (lead, b2 critic): ONE equipped mark in the whole Grimoire: the gold EQUIPPED corner tab
		UiStyle.badge_equipped(c, Vector2(r.end.x - 2.0, r.position.y + 2.0))


## A candle flame (4 x 8), for the purse.
static func flame(c: CanvasItem, p: Vector2, bright: bool) -> void:
	c.draw_rect(Rect2(p.x + 1.0, p.y, 1.0, 2.0), GOLD_SOFT)
	c.draw_rect(Rect2(p.x, p.y + 2.0, 3.0, 3.0), GOLD if bright else GOLD_SOFT)
	c.draw_rect(Rect2(p.x + 1.0, p.y + 3.0, 1.0, 2.0), CANDLE)
	c.draw_rect(Rect2(p.x, p.y + 5.0, 3.0, 1.0), CREAM)
	c.draw_rect(Rect2(p.x + 1.0, p.y + 6.0, 1.0, 3.0), BROWN)
