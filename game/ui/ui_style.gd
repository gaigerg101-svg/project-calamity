class_name UiStyle
extends RefCounted
## Run 10 lane D: THE one UI style. The HUD, the Grimoire (both halves), the pause menu, settings, toasts, prompts and damage
## numbers all draw through these fonts, colours, frames and helpers, so every screen looks like one game.
##
## Rules (zero-mixel, CLAUDE.md): fonts at their native sizes only (BODY 11 = m6x11, 8 px tall capitals; TITLE 16 = Not Jam
## Blackletter 16; NUM 16 = Alkhemikal); whole-pixel positions; 9-slices tile their edges at source size (never stretch, never scale
## a node); colours come from art/palette.json (master list) and are opaque; translucency only by ordered dither (`dither_rect`).
## Art: assets/ui/kit (Grimoire frames, tools/ui/build_ui_kit.py) and assets/ui/hud (HUD frames, tools/ui/build_hud_kit.py).
##
## Lane C (skill pages): use `body()`, `title()`, `text()`, `nine()`, `panel()`, `header()` and the STATE colours below, so a
## node that is owned / equipped / can-buy / locked reads the same as an item in the gear half.

# ------------------------------------------------------------------ fonts
const FONT_BODY: String = "res://assets/ui/fonts/m5x7.ttf"  ## Run 10: m5x7 (CC0) at its NATIVE 16 (m6x11 at 11 was resampled)
const FONT_TITLE: String = "res://assets/approved/fonts/NotJamBlkltr16.ttf"
const FONT_NUM: String = FONT_BODY  ## Run 29 D (one text family, data/ui/text_family.json): numbers in the body font (was Alkhemikal)
const BODY_SIZE: int = 16  ## m5x7's native size: 1 font pixel = 1 game pixel, capitals 7 px tall (GG: "small, 7-8 px text")
const TITLE_SIZE: int = 16
const NUM_SIZE: int = 16
const BODY_CAP: int = 7  ## ink height of a capital in the body font (px)
const BODY_ASCENT: int = 7  ## baseline offset: draw_string(pos.y = top + BODY_ASCENT) puts the capitals' top at `top`
const LINE: int = 10  ## line pitch of the body font

# ------------------------------------------------------------------ colours (art/palette.json master, by name)
const INK: Color = Color("0b0912")  ## ink
const NIGHT: Color = Color("1a1526")  ## night
const DUSK: Color = Color("2e2742")  ## dusk
const CLOTH: Color = Color("4a4166")  ## cloth_mid
const DIM: Color = Color("766c98")  ## lavender: hints, disabled text
const SOFT: Color = Color("b5b4d0")  ## steel: secondary text
const CREAM: Color = Color("f8f2e0")  ## white: main text
const GOLD_LOW: Color = Color("8a4410")  ## ichor_1
const GOLD_MID: Color = Color("e08a14")  ## ichor_2
const GOLD: Color = Color("ffc934")  ## ichor_3: titles, equipped, the selection
const GOLD_HI: Color = Color("fff08a")  ## ichor_4: highlights, prices you can pay
const WARN: Color = Color("e0314a")  ## ferrum_3: can't afford, worse stats, low health
const WARN_DARK: Color = Color("9a1d3c")  ## ferrum_2
const GOOD: Color = Color("86e03a")  ## enemy_3: better stats
const LEATHER_DARK: Color = Color("3b221f")
const LEATHER: Color = Color("6b4230")
const LEATHER_TAN: Color = Color("9c6a42")
## Bars: a dark well, a body, a shade row, a light row (each a master ramp, dark -> light).
const HP_RAMP: Array[Color] = [Color("4e1030"), Color("9a1d3c"), Color("e0314a"), Color("ff7a66")]  ## ferrum
const MANA_RAMP: Array[Color] = [Color("2e2273"), Color("5b47c9"), Color("8f80f0"), Color("d0c8ff")]  ## arcanum
const SKY_RAMP: Array[Color] = [Color("0c3f4c"), Color("14808a"), Color("2ed0be"), Color("9af5dc")]  ## sagitta (flight)
const ICHOR_RAMP: Array[Color] = [Color("8a4410"), Color("e08a14"), Color("ffc934"), Color("fff08a")]
## The four weapon schools' signature colour (ramp step 3).
const SCHOOL: Dictionary[StringName, Color] = {
	&"ferrum": Color("e0314a"), &"sagitta": Color("2ed0be"), &"arcanum": Color("8f80f0"), &"umbra": Color("e8823a"),
}

# ------------------------------------------------------------------ item / node states (Grimoire, skill pages, shop)
## owned = yours, not in use; equipped = in use (gold frame + badge); can_buy = for sale and you can pay; short = for sale, too
## dear; locked = needs something first (padlock).
const STATE_TEXT: Dictionary[StringName, Color] = {
	&"owned": CREAM, &"equipped": GOLD, &"can_buy": GOLD_HI, &"short": WARN, &"locked": DIM,
}

# ------------------------------------------------------------------ art
const KIT: String = "res://assets/ui/kit/"
const HUD: String = "res://assets/ui/hud/"
const BAYER4: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

static var _fonts: Dictionary = {}
static var _tex: Dictionary = {}


static func _pixel_font(path: String) -> Font:
	if not _fonts.has(path):
		var base: FontFile = load(path) as FontFile if ResourceLoader.exists(path) else null
		if base == null:
			_fonts[path] = ThemeDB.fallback_font
		else:
			var f: FontFile = base.duplicate() as FontFile
			f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
			f.hinting = TextServer.HINTING_NONE
			f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
			f.oversampling = 1.0
			_fonts[path] = f
	return _fonts[path] as Font


## The body font (m6x11 at BODY_SIZE): every label, value and line of text.
static func body() -> Font:
	return _pixel_font(FONT_BODY)


## The title font (blackletter at TITLE_SIZE): screen and box titles only.
static func title() -> Font:
	return _pixel_font(FONT_TITLE)


## Run 63 A (L3, GG 1 Dec: "the mian header font is a little hard to read"): the title screen's name and the map panel's header.
## The lead's pick (00:52) from tools/r63a/fonts_shots.gd's sheet (proofs/r63/a/fonts.png): B, alagard capitals, the big area titles' own
## face (the map panel's names are lane D's alagard PNGs already). FONT_TITLE stays for every other title(). At 2x the name does not fit
## the title's plate (278 + 7 px vs 260): it stays at the native 16. (header() below is the panel header drawing, an older name.)
const FONT_HEADER: String = "res://assets/approved/fonts/alagard.ttf"
static var header_path: String = FONT_HEADER
static var header_caps: bool = true  ## the header in capitals (the big area titles' own way)


static func header_font() -> Font:
	return _pixel_font(header_path)


static func header_text(s: String) -> String:
	return s.to_upper() if header_caps else s


## One letter of the header. alagard's capital I carries a flag at its top left and reads as a 1 (tools/r62d/lettering.py drew the big
## titles' I by hand for that): the same plain serif I here, 4 px wide, its 11 rows on alagard's cap line, in whole-pixel rects.
static func header_char(ci: CanvasItem, at: Vector2, ch: String, col: Color, shadow: bool, size: int = TITLE_SIZE) -> void:
	if ch == "I" and header_path == FONT_HEADER and size == 16:
		var base: Vector2 = (at + Vector2(0.0, float(size - 4))).round()  # the baseline, as text() puts it
		var c2: Color = R54Ui.text_col(col)
		for k: int in ([1, 0] if shadow else [0]):
			var o: Vector2 = base + Vector2(float(k), float(k))
			var cc: Color = INK if k == 1 else c2
			# alagard's caps stand 16..6 px above text()'s baseline in Godot (measured on the title still: rows 120-130, baseline 136)
			ci.draw_rect(Rect2(o + Vector2(0.0, -16.0), Vector2(4.0, 1.0)), cc)
			ci.draw_rect(Rect2(o + Vector2(1.0, -15.0), Vector2(2.0, 9.0)), cc)
			ci.draw_rect(Rect2(o + Vector2(0.0, -6.0), Vector2(4.0, 1.0)), cc)
		return
	text(ci, at, ch, col, shadow, header_font(), size)


## The number font (Alkhemikal at NUM_SIZE): damage numbers and big counters.
static func num() -> Font:
	return _pixel_font(FONT_NUM)


static func tex(path: String) -> Texture2D:
	if not _tex.has(path):
		_tex[path] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _tex[path] as Texture2D


static func kit(part: String) -> Texture2D:
	return tex(KIT + part + ".png")


static func hud(part: String) -> Texture2D:
	return tex(HUD + part + ".png")


## An item's icon (16x16): the Run 10 one-style icon (assets/ui/icons/r10/<id>.png) when there is one, else its gear row's icon.
static func item_icon(id: StringName) -> Texture2D:
	if id == &"":
		return null
	var t: Texture2D = tex("res://assets/ui/icons/r10/%s.png" % String(id))
	if t != null:
		return t
	var p: String = str(Inventory.item(id).get("icon", ""))
	return tex(p) if p != "" else null


# ------------------------------------------------------------------ text
static func width(s: String, font: Font = null, size: int = BODY_SIZE) -> int:
	# R62F begin
	s = R62Frame.w(s)  # Run 62 F (D5, STORY > R62 CONCISE): data/ui/r62_words.json's word for it (the same map as text(): layouts stay true)
	# R62F end
	var f: Font = font if font != null else body()
	return int(f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)


## Text with its TOP-LEFT at `at` (capitals' top), whole pixels, a 1 px ink shadow down-right (readable on any room).
static func text(ci: CanvasItem, at: Vector2, s: String, col: Color, shadow: bool = true, font: Font = null, size: int = BODY_SIZE) -> void:
	# R62F begin
	s = R62Frame.w(s)  # Run 62 F (D5, STORY > R62 CONCISE): data/ui/r62_words.json's word for it
	# R62F end
	var f: Font = font if font != null else body()
	var p: Vector2 = (at + Vector2(0.0, float(BODY_ASCENT if size == BODY_SIZE else size - 4))).round()
	# R54 begin
	col = R54Ui.text_col(col)  # Run 54 Q (UI_AUDIT U1, R54 UI): hint / disabled text at 4.5:1
	# R54 end
	if shadow:
		ci.draw_string(f, p + Vector2(1.0, 1.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, INK)
	ci.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


## Right-aligned: the text ENDS at at.x.
static func text_right(ci: CanvasItem, at: Vector2, s: String, col: Color, shadow: bool = true, font: Font = null, size: int = BODY_SIZE) -> void:
	text(ci, Vector2(at.x - float(width(s, font, size)), at.y), s, col, shadow, font, size)


## Centred on at.x.
static func text_mid(ci: CanvasItem, at: Vector2, s: String, col: Color, shadow: bool = true, font: Font = null, size: int = BODY_SIZE) -> void:
	text(ci, Vector2(at.x - floorf(float(width(s, font, size)) * 0.5), at.y), s, col, shadow, font, size)


## Text with a full 1 px ink outline (8 neighbours): for words over the world (damage numbers, prompts).
static func text_outline(ci: CanvasItem, baseline: Vector2, s: String, col: Color, font: Font = null, size: int = BODY_SIZE) -> void:
	# R62F begin
	s = R62Frame.w(s)  # Run 62 F (D5, STORY > R62 CONCISE)
	# R62F end
	var f: Font = font if font != null else body()
	var p: Vector2 = baseline.round()
	# R54 begin
	col = R54Ui.text_col(col)  # Run 54 Q (UI_AUDIT U1, R54 UI)
	# R54 end
	for o: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		ci.draw_string(f, p + o, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, INK)
	ci.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


## Cuts `s` into lines that fit `w` px.
static func wrap(s: String, w: float, font: Font = null, size: int = BODY_SIZE) -> PackedStringArray:
	var lines: PackedStringArray = []
	var line: String = ""
	for word: String in s.split(" ", false):
		var trial: String = word if line == "" else line + " " + word
		if line != "" and float(width(trial, font, size)) > w:
			lines.append(line)
			line = word
		else:
			line = trial
	if line != "":
		lines.append(line)
	return lines


# ------------------------------------------------------------------ frames
## Blits a 9-slice texture over `r` WITHOUT scaling: corners once, edges and centre tiled in source-sized pieces (margin `m` px).
static func nine(ci: CanvasItem, t: Texture2D, r: Rect2, m: int) -> void:
	if t == null:
		return
	var sw: int = t.get_width()
	var sh: int = t.get_height()
	var mid_w: int = sw - 2 * m
	var mid_h: int = sh - 2 * m
	var x0: int = int(r.position.x)
	var y0: int = int(r.position.y)
	var w: int = int(r.size.x)
	var h: int = int(r.size.y)
	var xs: Array[Array] = [[0, m, x0, m]]  # [src x, src w, dst x, dst w]
	var x: int = x0 + m
	while x < x0 + w - m:
		var cw: int = mini(mid_w, x0 + w - m - x)
		xs.append([m, cw, x, cw])
		x += cw
	xs.append([sw - m, m, x0 + w - m, m])
	var ys: Array[Array] = [[0, m, y0, m]]
	var y: int = y0 + m
	while y < y0 + h - m:
		var ch: int = mini(mid_h, y0 + h - m - y)
		ys.append([m, ch, y, ch])
		y += ch
	ys.append([sh - m, m, y0 + h - m, m])
	for cx: Array in xs:
		for cy: Array in ys:
			ci.draw_texture_rect_region(t, Rect2(int(cx[2]), int(cy[2]), int(cx[1]), int(cy[1])), Rect2(int(cx[0]), int(cy[0]), int(cx[1]), int(cy[1])))


## The big leather-and-gold panel (screens, the gear half).
static func panel(ci: CanvasItem, r: Rect2) -> void:
	nine(ci, kit("panel_9s"), r, 8)


## The dark inset panel (info boxes, portrait frame, the pause menu's list).
static func panel_dark(ci: CanvasItem, r: Rect2) -> void:
	nine(ci, kit("panel_dark_9s"), r, 8)


## The small plate of toasts, prompts and the HUD's name tags (assets/ui/hud/plate_9s.png, margin 4).
static func plate(ci: CanvasItem, r: Rect2) -> void:
	var t: Texture2D = hud("plate_9s")
	if t != null:
		nine(ci, t, r, 4)
	else:
		ci.draw_rect(r, INK)
		ci.draw_rect(r.grow(-1.0), NIGHT)


## A button in the kit's style: gold when it is the one to press, iron otherwise, grey when it cannot be pressed.
static func button(ci: CanvasItem, r: Rect2, label: String, hot: bool, gold: bool = false, enabled: bool = true) -> void:
	var part: String = "button_disabled_9s"
	if enabled:
		part = ("button_gold_hover_9s" if hot else "button_gold_normal_9s") if gold else ("button_hover_9s" if hot else "button_normal_9s")
	nine(ci, kit(part), r, 4)
	var col: Color = (INK if gold or hot else CREAM) if enabled else DIM
	text_mid(ci, Vector2(r.get_center().x, r.position.y + floorf((r.size.y - float(BODY_CAP)) * 0.5)), label, col, false)


## A group header: the words in gold capitals and a 1 px rule to `w` px, with a dot at its end.
static func header(ci: CanvasItem, at: Vector2, label: String, w: int, col: Color = GOLD) -> void:
	text(ci, at, label, col)
	var x0: float = at.x + float(width(label)) + 4.0
	var y: float = at.y + 4.0
	if x0 < at.x + float(w) - 2.0:
		ci.draw_rect(Rect2(x0, y, at.x + float(w) - x0 - 2.0, 1.0), GOLD_LOW)
		ci.draw_rect(Rect2(at.x + float(w) - 2.0, y - 1.0, 2.0, 3.0), GOLD_LOW)


## Ordered-dither fill: `level` of 16 pixels in every 4x4 cell take `col` (0 = none, 16 = solid). The only translucency we allow.
static func dither_rect(ci: CanvasItem, r: Rect2, col: Color, level: int) -> void:
	if level <= 0:
		return
	if level >= 16:
		ci.draw_rect(r, col)
		return
	var x0: int = int(r.position.x)
	var y0: int = int(r.position.y)
	var w: int = int(r.size.x)
	var h: int = int(r.size.y)
	if w * h > 256:  # big areas: one cached texture (the screen-wide veil would be 100k rects a frame)
		ci.draw_texture(_dither_tex(w, h, col, level, posmod(x0, 4), posmod(y0, 4)), Vector2(x0, y0))
		return
	for y: int in h:
		for x: int in w:
			if BAYER4[((y0 + y) % 4) * 4 + ((x0 + x) % 4)] < level:
				ci.draw_rect(Rect2(x0 + x, y0 + y, 1, 1), col)


static var _dither_cache: Dictionary = {}


static func _dither_tex(w: int, h: int, col: Color, level: int, ox: int, oy: int) -> ImageTexture:
	var key: String = "%d,%d,%s,%d,%d,%d" % [w, h, col.to_html(), level, ox, oy]
	if not _dither_cache.has(key):
		var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
		for y: int in h:
			for x: int in w:
				if BAYER4[((oy + y) % 4) * 4 + ((ox + x) % 4)] < level:
					img.set_pixel(x, y, col)
		_dither_cache[key] = ImageTexture.create_from_image(img)
	return _dither_cache[key] as ImageTexture


## An interaction prompt over the world: a key cap ("E") and the verb ("OPEN"), on the toast plate, centred on `at` (its bottom middle).
## Doors, shrines, chests and NPCs should all use this one look.
static func prompt(ci: CanvasItem, at: Vector2, key_in: String, verb: String) -> void:
	var key: String = InputPrompts.cap(key_in)  # Run 11 D: on a pad the cap shows the pad button of the same action ("Q" -> "DPAD DOWN")
	var kw: int = width(key) + 6
	var w: int = kw + width(verb) + 14
	var r: Rect2 = Rect2(floorf(at.x - float(w) * 0.5), at.y - 16.0, float(w), 16.0)
	plate(ci, r)
	var cap: Rect2 = Rect2(r.position.x + 4.0, r.position.y + 3.0, float(kw), 10.0)
	ci.draw_rect(cap, CREAM)
	ci.draw_rect(Rect2(cap.position.x, cap.end.y - 1.0, cap.size.x, 1.0), SOFT)
	text(ci, Vector2(cap.position.x + 3.0, cap.position.y + 1.0), key, INK, false)
	text(ci, Vector2(cap.end.x + 5.0, r.position.y + 4.0), verb, CREAM, false)


## A row of key hints: [[key, verb], ...], each key in a cream cap, the verb after it in grey. `at` = the caps' top-left.
static func key_line(ci: CanvasItem, at: Vector2, pairs: Array) -> void:
	var x: float = at.x
	for pr: Variant in pairs:
		var key: String = String((pr as Array)[0])
		var verb: String = String((pr as Array)[1])
		var kw: float = float(width(key)) + 4.0
		ci.draw_rect(Rect2(x, at.y, kw, 9.0), CREAM)
		ci.draw_rect(Rect2(x, at.y + 8.0, kw, 1.0), SOFT)
		text(ci, Vector2(x + 2.0, at.y + 1.0), key, INK, false)
		x += kw + 3.0
		if verb != "":
			text(ci, Vector2(x, at.y + 1.0), verb, SOFT, false)
			x += float(width(verb))
		x += 9.0


# ------------------------------------------------------------------ marks (Grimoire, skill pages)
## The EQUIPPED badge: a 7x7 gold corner tab with an ink tick, its top-right corner at `top_right`.
static func badge_equipped(ci: CanvasItem, top_right: Vector2) -> void:
	var t: Texture2D = hud("badge_equipped")
	if t != null:
		ci.draw_texture(t, top_right - Vector2(float(t.get_width()), 0.0))
		return
	var o: Vector2 = top_right - Vector2(7.0, 0.0)
	ci.draw_rect(Rect2(o, Vector2(7, 7)), INK)
	ci.draw_rect(Rect2(o + Vector2(1, 0), Vector2(6, 6)), GOLD)


## A padlock (7x8), top-left at `at`.
static func padlock(ci: CanvasItem, at: Vector2) -> void:
	var t: Texture2D = hud("padlock")
	if t != null:
		ci.draw_texture(t, at)


## "12 (drop)" price: the Ichor icon after the number; gold-light when you can pay, red when you cannot. Returns its width.
static func price(ci: CanvasItem, at: Vector2, cost: int, can_pay: bool) -> int:
	var s: String = str(cost)
	text(ci, at, s, GOLD_HI if can_pay else WARN)
	var ic: Texture2D = kit("ichor_icon")
	var w: int = width(s)
	if ic != null:
		ci.draw_texture(ic, at + Vector2(float(w + 1), -1.0))
		w += 1 + ic.get_width()
	return w


## A wide thin highlight frame (1 px gold ring, 2 px gold corners) round `r`: the selected thing on any screen.
static func select_ring(ci: CanvasItem, r: Rect2, col: Color = GOLD) -> void:
	var x0: float = r.position.x
	var y0: float = r.position.y
	var x1: float = r.end.x - 1.0
	var y1: float = r.end.y - 1.0
	ci.draw_rect(Rect2(x0, y0, r.size.x, 1.0), col)
	ci.draw_rect(Rect2(x0, y1, r.size.x, 1.0), col)
	ci.draw_rect(Rect2(x0, y0, 1.0, r.size.y), col)
	ci.draw_rect(Rect2(x1, y0, 1.0, r.size.y), col)
	for c: Vector2 in [Vector2(x0 - 1.0, y0 - 1.0), Vector2(x1 - 1.0, y0 - 1.0), Vector2(x0 - 1.0, y1 - 1.0), Vector2(x1 - 1.0, y1 - 1.0)]:
		ci.draw_rect(Rect2(c, Vector2(3.0, 3.0)), col)
