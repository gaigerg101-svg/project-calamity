class_name ClassPickView
extends Node2D
## Run 27 lane S: the class pick: three possible selves standing on the street with him (SWORD / MAGIC / BOW, data/story/classes.json order),
## in the awakening's world, not a menu in the sky (the strip critic, pass 2). Each is one of his own drawings with its weapon layer, filled with
## ink inside a 1 px rim (assets/npc/pick/, tools/r27/s_pick_art.py), feet on the ground line beside and behind him, his own height. The one
## under the cursor has the eye's opal rim (silver-white, cyan, violet, rose; never gold), the others a lavender rim. Their words stand on the
## cobbles under their feet, all three always shown, steady (the chosen one in its rim colour). Left/right moves, attack / jump / interact takes
## it, 1/2/3 take one at once. On confirm the chosen one holds, then all three dither out (leave()) before the scene closes. No orb, no glow
## shape: lines only. Lives in the room (world space), drawn under the hero.

const ART: String = "res://assets/npc/pick/%s_%s.png"
const OPAL: Array[Color] = [Color("f0f0ff"), Color("8fe8ff"), Color("b89cff"), Color("ffb0d8")]
const DIM: Color = Color("766c98")  ## lavender: the ones not chosen still read against the dusk
const LABEL: Color = Color("b5b4d0")
const INK: Color = Color("0b0912")
const SPACING: float = 64.0  ## between the figures' centres (their words, "1 SWORD", are ~42 px wide)
const MIN_SPACING: float = 52.0
const BEHIND_PX: float = 50.0  ## the nearest figure's centre stands this far behind him (clear of his drawing)
const FAR_PX: float = 150.0  ## past Seren, when the street ends behind him
const REVEAL_F: int = 16  ## all three rise out of the cobbles together over this many ticks (a solid wipe, rows from the feet up)
const LEAVE_F: int = 16  ## and sink back (the critic: a dotted dither-out read as dots: ~3 frames at 12 fps, solid)

var anchor_hero: Node2D = null
var away_from: Node2D = null  ## the figures stand on his side away from this one (Seren)
var ground_y: float = 320.0  ## the street's walk line (feet)
var min_x: float = 30.0  ## the figures stay inside the street
var max_x: float = 770.0
var keys: Array[StringName] = []
var dim_override: Color = Color(0, 0, 0, 0)
# R60O begin
var r60_light: Color = Color(0, 0, 0, 0)  ## Run 60 O: the wow's violet light (a = 0: none): the words and the chosen self's rim are drawn brighter by it, so they read opal-white under it
const R60_WORD: Color = Color("e6e2f6")  ## the not-chosen words under the wow (ivory-lavender: readable on the INK band)
# R60O end
var ignite_fx: bool = false  ## Run 28 O (the awakening): the pick ignites: the chosen self flashes white then opal and keeps a 1 px opal outline (never gold); the other two darken away over OTHERS_FADE_F
const OTHERS_FADE_F: int = 10
var _conf_f: int = -1
var _flat: Texture2D = null  ## the chosen self's silhouette in white (its flash)
var _outline: Texture2D = null  ## a 1 px ring around it (its glow, solid)
var hide_others: bool = false  ## Run 28 O (the awakening): after the pick only the chosen self stays  ## Run 28 O (the awakening, on dark rock): the not-chosen rim this colour instead of DIM (alpha 0 = DIM)
var cursor: int = 0
var confirmed: StringName = &""
var t: int = 0
var leaving: bool = false
var gone: bool = false
var centres: Array[float] = []  ## world x of each figure (tests)
var _leave_f: int = 0
var _ink: Array[Texture2D] = []
var _rim: Array[Texture2D] = []
var _ink_img: Array[Image] = []
var _rim_img: Array[Image] = []
var _font: Font = null


func _ready() -> void:
	keys = ClassPick.order()
	for k: StringName in keys:
		var ip: String = ART % [k, "ink"]
		var rp: String = ART % [k, "rim"]
		var it: Texture2D = load(ip) as Texture2D if ResourceLoader.exists(ip) else null
		var rt: Texture2D = load(rp) as Texture2D if ResourceLoader.exists(rp) else null
		_ink.append(it)
		_rim.append(rt)
		_ink_img.append(it.get_image() if it != null else null)
		_rim_img.append(rt.get_image() if rt != null else null)
	_font = DamageNumber.pixel_font()
	cursor = maxi(keys.find(ClassPick.current()), 0)
	_place()


## Where they stand, fixed once (they do not follow him): behind him, on his side away from Seren, packed
## closer when the street ends behind him (never under MIN_SPACING), else past Seren on the far side.
func _place() -> void:
	centres.clear()
	var hx: float = anchor_hero.global_position.x if anchor_hero != null and is_instance_valid(anchor_hero) else 320.0
	var back: float = -1.0  # away from the one facing him (Seren): his facing is only his last step
	if away_from != null and is_instance_valid(away_from):
		back = -1.0 if away_from.global_position.x >= hx else 1.0
	elif anchor_hero != null and anchor_hero.get(&"facing") != null:
		back = -float(int(anchor_hero.get(&"facing")) if int(anchor_hero.get(&"facing")) != 0 else 1)
	var n: int = keys.size()
	var room: float = (hx - BEHIND_PX - min_x) if back < 0.0 else (max_x - hx - BEHIND_PX)
	var step: float = clampf(room / float(maxi(n - 1, 1)), 0.0, SPACING)
	var near: float = BEHIND_PX
	if step < MIN_SPACING:  # no room behind him: past the one in front of him (Seren) on the far side
		back = -back
		near = FAR_PX
		step = SPACING
	for k: int in n:
		centres.append(roundf(hx + back * (near + step * float(k))))
	centres.sort()  # left to right always reads 1 2 3


func chosen() -> StringName:
	return keys[cursor] if cursor >= 0 and cursor < keys.size() else &"sword"


# R63W begin: C3 (SKILLS > R63 THREE WEAPONS): the selves he has taken (each went into his hand: it is not drawn); the cursor skips them
var r63_taken: Array[StringName] = []


func r63_next_cursor() -> void:
	for d: int in keys.size():
		var i: int = (cursor + d) % keys.size()
		if not r63_taken.has(keys[i]):
			cursor = i
			return


## The self under the mouse (a left click takes it): its centre within half a self's width, its body's height over the ground line.
func r63_clicked() -> StringName:
	var m: Vector2 = get_global_mouse_position()
	for i: int in mini(keys.size(), centres.size()):
		if absf(m.x - centres[i]) <= 22.0 and m.y <= ground_y + 16.0 and m.y >= ground_y - 64.0 and not r63_taken.has(keys[i]):
			return keys[i]
	return &""
# R63W end


## The player's input this tick: the key picked, or &"".
func read_input() -> StringName:
	if confirmed != &"":
		return &""
	for i: int in mini(keys.size(), 3):
		if Input.is_action_just_pressed(StringName("weapon_%d" % (i + 1))):
			cursor = i
			return keys[i]
	# R63W begin: a left click on a self takes that one
	if not r63_taken.is_empty() or R63Weapons.on():
		if Input.is_action_just_pressed(&"attack_a"):
			var ck: StringName = r63_clicked()
			if ck != &"":
				cursor = keys.find(ck)
				return ck
	# R63W end
	if Input.is_action_just_pressed(&"move_left"):
		cursor = (cursor - 1 + keys.size()) % keys.size()
	elif Input.is_action_just_pressed(&"move_right"):
		cursor = (cursor + 1) % keys.size()
	if Input.is_action_just_pressed(&"attack_a") or Input.is_action_just_pressed(&"jump") or Input.is_action_just_pressed(&"interact"):
		return chosen()
	return &""


func confirm(key: StringName) -> void:
	confirmed = key
	cursor = maxi(keys.find(key), 0)
	if ignite_fx and cursor < _ink_img.size() and _ink_img[cursor] != null:
		_conf_f = 0
		var src: Image = _ink_img[cursor]
		var w: int = src.get_width()
		var h: int = src.get_height()
		var flat: Image = Image.create(w + 2, h + 2, false, Image.FORMAT_RGBA8)
		var ring: Image = Image.create(w + 2, h + 2, false, Image.FORMAT_RGBA8)
		for y: int in h:
			for x: int in w:
				if src.get_pixel(x, y).a > 0.5:
					flat.set_pixel(x + 1, y + 1, Color.WHITE)
		for y: int in h + 2:
			for x: int in w + 2:
				if flat.get_pixel(x, y).a > 0.5:
					continue
				for o: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
					var q: Vector2i = Vector2i(x, y) + o
					if q.x >= 0 and q.y >= 0 and q.x < w + 2 and q.y < h + 2 and flat.get_pixel(q.x, q.y).a > 0.5:
						ring.set_pixel(x, y, Color.WHITE)
						break
		_flat = ImageTexture.create_from_image(flat)
		_outline = ImageTexture.create_from_image(ring)


## All three dither out over LEAVE_F ticks (then gone).
func leave() -> void:
	if not leaving:
		leaving = true
		_leave_f = 0


func _physics_process(_delta: float) -> void:
	t += 1
	if _conf_f >= 0:
		_conf_f += 1
	if leaving:
		_leave_f += 1
		if _leave_f >= LEAVE_F:
			gone = true
	queue_redraw()


## Ordered-dither reveal: true when pixel (x, y) shows at fraction f (0..1). Alpha stays 0/255.
static func _shows(x: int, y: int, f: float) -> bool:
	const B: Array = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
	return float(int((B[posmod(y, 4)] as Array)[posmod(x, 4)])) < f * 16.0


func _amount() -> float:
	if gone:
		return 0.0
	if leaving:
		return 1.0 - clampf(float(_leave_f) / float(LEAVE_F), 0.0, 1.0)
	return clampf(float(t) / float(REVEAL_F), 0.0, 1.0)


func _draw() -> void:
	var f: float = _amount()
	if f <= 0.0:
		return
	var n: int = keys.size()
	for i: int in n:
		var ink: Texture2D = _ink[i]
		if ink == null or i >= centres.size():
			continue
		var on: bool = i == cursor
		if hide_others and not on:
			continue
		if r63_taken.has(keys[i]) and confirmed == &"":  # R63W: a taken self is in his hand now
			continue
		var fade: float = 1.0
		if _conf_f >= 0 and not on:  # the other two darken away (solid, whole figures)
			fade = 1.0 - clampf(float(_conf_f) / float(OTHERS_FADE_F), 0.0, 1.0)
			if fade <= 0.0:
				continue
		var col: Color = (OPAL[(t / 10) % OPAL.size()] if confirmed == &"" else OPAL[0]) if on else (dim_override if dim_override.a > 0.0 else DIM)
		var pos: Vector2 = Vector2(centres[i] - float(ink.get_width()) * 0.5, ground_y - float(ink.get_height()) + 2.0).round() - global_position
		var h: int = ink.get_height()
		var shown: int = clampi(roundi(float(h) * f), 0, h)  # rows shown, from the feet up: solid, 1:1 (a region, never scaled)
		if shown <= 0:
			continue
		var src: Rect2 = Rect2(0.0, float(h - shown), float(ink.get_width()), float(shown))
		var dst: Rect2 = Rect2(pos + Vector2(0.0, float(h - shown)), src.size)
		var lit: bool = on and _conf_f >= 0 and _flat != null
		if lit:  # its glow: a 1 px opal ring, cycling (solid; never gold)
			draw_texture(_outline, pos - Vector2.ONE, OPAL[(t / 6) % OPAL.size()])
		draw_texture_rect_region(ink, dst, src, Color(fade, fade, fade, 1.0))
		if _rim[i] != null:
			draw_texture_rect_region(_rim[i], dst, src, Color(col.r * fade, col.g * fade, col.b * fade, 1.0))
		if lit and _conf_f < 10:  # the ignite: white for 5 ticks, then opal cyan for 5
			draw_texture(_flat, pos - Vector2.ONE, OPAL[0] if _conf_f < 5 else OPAL[1])
		if _font != null and f >= 1.0 and not leaving:  # the words: steady, all three, on the cobbles under their feet
			var word: String = "%d %s" % [i + 1, ClassPick.label_of(keys[i])]
			var ws: Vector2 = _font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
			if dim_override.a > 0.0:  # (the awakening, on dark rock) a dark band behind each word, like the subtitles: readable on any ground
				draw_rect(Rect2((Vector2(centres[i] - ws.x * 0.5 - 3.0, ground_y + 3.0) - global_position).round(), Vector2(ws.x + 6.0, 15.0)), INK)
			var lc: Color = col if on else LABEL
			# R60O begin
			if r60_light.a > 0.0:
				lc = (OPAL[0] if confirmed != &"" else col) if on else R60_WORD
				lc = Color(lc.r / maxf(r60_light.r, 0.2), lc.g / maxf(r60_light.g, 0.2), lc.b / maxf(r60_light.b, 0.2), 1.0)  # the light multiplies it back to lc
			# R60O end
			draw_string(_font, (Vector2(centres[i] - ws.x * 0.5, ground_y + 15.0) - global_position).round(), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(lc.r * fade, lc.g * fade, lc.b * fade, 1.0))
	# R61O begin: NEXT 6 (Run 60's second look: "nothing says press 1, 2 or 3"): with STORY > R61 YARD ON one line of UI words over the three
	# selves while the pick waits, on an ink band (readable on any ground), opal-white (never gold); gone once a self is taken
	if R61Scope.yard() and _font != null and f >= 1.0 and not leaving and confirmed == &"" and centres.size() >= n and n > 0:
		var ask: String = R61_ASK if n == 3 else "PRESS 1 TO %d" % n
		if R63Weapons.on():  # R63W: C3: all three are his: the ask counts them
			ask = "TAKE ALL 3  %d / 3" % r63_taken.size()
		var aw: Vector2 = _font.get_string_size(ask, HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
		var mid: float = (centres[0] + centres[n - 1]) * 0.5
		var top: float = ground_y - R61_ASK_UP
		draw_rect(Rect2((Vector2(mid - aw.x * 0.5 - 4.0, top - 12.0) - global_position).round(), Vector2(aw.x + 8.0, 16.0)), INK)
		draw_string(_font, (Vector2(mid - aw.x * 0.5, top) - global_position).round(), ask, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, OPAL[0])
	# R61O end


# R61O begin
const R61_ASK: String = "PRESS 1, 2 OR 3"
const R61_ASK_UP: float = 70.0  ## over the selves' heads (they stand ~56 px tall)
# R61O end


## A figure coming in or going out: one 1x1 rect per shown pixel of the rim and the ink (small textures: ~2k pixels each).
func _draw_dithered(ii: Image, ri: Image, pos: Vector2, col: Color, f: float) -> void:
	if ii == null:
		return
	for y: int in ii.get_height():
		for x: int in ii.get_width():
			if not _shows(x + int(pos.x), y + int(pos.y), f):
				continue
			if ri != null and ri.get_pixel(x, y).a > 0.5:
				draw_rect(Rect2(pos + Vector2(x, y), Vector2.ONE), col)
			elif ii.get_pixel(x, y).a > 0.5:
				draw_rect(Rect2(pos + Vector2(x, y), Vector2.ONE), INK)
