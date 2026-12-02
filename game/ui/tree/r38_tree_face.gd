class_name R38TreeFace
extends TreeFaceBase
## Run 38 lane U, item 1: the face of the new skill tree (model R38Tree; mock docs/goal38/ui/tree_mock*.png, approved by main 20 Nov; rules docs/goal38/UI_RULES.md).
## A bound book on a leather cover: a left rail of five page tabs (SWORD STAFF BOW MOVE OTHER; Q / E turn them), a carved frame round a slate page with a ring of runes drawn on it
## (a solid faint line), carved grooves for the lines (an ink channel and a lit edge that lights up to the last owned node), a NODE FRAME SHAPE per page (sword = chamfered plate,
## staff = ring, bow = lozenge, move = winged plate, other = shield), states by shape and light (owned = a filled lit plate and a tick, can buy = an open plate with four lit notches,
## locked = the SAME icon dimmed and desaturated, never a shared silhouette), the selected node a light source (an ordered-dither glow and four corner brackets), and a fixed
## panel on the right that shows the power (the lab clip, or its picture), the name, one line (<= 12 words), the stat before / after, what it needs and opens, the keys, the cost.
## Everything is native size and whole pixels: no scaling, alpha 0 or 255, the only fade is an ordered dither, text is the pixel font at its native 16. Gold is the currency only
## (the Ichor mark and the price); crimson stays danger. A subclass of Run 35's face so the screen's calls (show_now, hide_now, refresh, handle, words, test_rect) are the same.

const PG: Rect2 = Rect2(66, 30, 358, 313)
const PANEL: Rect2 = Rect2(432, 30, 201, 313)
const TAB_X: float = 11.0
const TAB_Y: float = 30.0
const TAB_W: float = 45.0
const TAB_H: float = 48.0
const TAB_DY: float = 50.0
const S: int = 36  ## a node frame is S x S
const HALF: float = 18.0
const CLIP_PX: int = 80
const WEAPON_COLS: Array[float] = [96.0, 166.0, 236.0, 306.0, 376.0]
const ACCENT: Dictionary[StringName, Color] = {
	&"sword": Color("b5b4d0"), &"staff": Color("8f80f0"), &"bow": Color("2ed0be"), &"move": Color("f8f2e0"), &"other": Color("ff7a66"), &"gear": Color("c8885a"),
}
const LEATHER_A: Color = Color("3b221f")
const LEATHER_B: Color = Color("2b1816")
const TAN: Color = Color("9c6a42")
const WRAP_PX: int = 183

static var _frames: Dictionary = {}
static var _icons: Dictionary = {}
static var _clips: Dictionary = {}
static var _bg: Dictionary = {}

var ckey: StringName = &""
var page: StringName = &"ferrum"
var _clip_t0: int = 0
var _hover_tab: int = -1


# ------------------------------------------------------------------ open / close
func attach(s: SkillTreeScreen) -> void:
	super.attach(s)
	name = "R38TreeFace"
	process_mode = Node.PROCESS_MODE_ALWAYS  # the book pauses the tree: the clip and the glow still run


func show_now() -> void:
	var w: StringName = R35Tree.page_of(Loadout.weapon)
	page = w if R38Tree.PAGES.has(w) else &"ferrum"
	ckey = R38Tree.first_wanted(page)
	# R60F begin
	if R60Scope.upgrades() and Kit.story() and not Loadout.test_mode and R60Upgrades.first_affordable_key() != &"":  # Run 60 F (U6): in the story Tab opens on the first node he can buy
		ckey = R60Upgrades.first_affordable_key()
		page = R38Tree.page_of(ckey)
	# R60F end
	# R61F begin
	if R61Scope.menu() and R60Scope.upgrades() and Kit.story() and not Loadout.test_mode and R60Upgrades.first_affordable_key() == &"":  # Run 61 F (N16 / N18): nothing to buy yet: the MOVE page's first node, whose line says what it costs and what he has (the weapon page's tiers are closed in the story)
		page = &"move"
		ckey = R38Tree.first_wanted(page)
	# R61F end
	_strip = Loadout.test_mode  # latched for this opening: ALLOW ALL UPGRADES switched OFF ends test mode, and the strip must stay to switch it back
	visible = true
	_restart_clip()
	refresh()


func hide_now() -> void:
	visible = false


func refresh() -> void:
	queue_redraw()


## Run 45 W (GG 22 Nov: "remove the old skill tree and switch to that new one ... including the test mode"): test mode lives INSIDE this book, on a strip under it: UNLOCK ALL (every skill is his),
## ALLOW ALL UPGRADES and LIMITED ICHOR (the two test switches). The old TEST tab that opened the Run 9 Grimoire pages is gone. Each button is {id, rect, label, on}.
var _strip: bool = false  ## the book was opened in test mode (the strip stays while it is open)
const TEST_Y: float = 346.0
const TEST_H: float = 12.0


func test_buttons() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if screen == null or not (Loadout.test_mode or _strip):
		return out
	var items: Array = [[&"unlock_all", "UNLOCK ALL", false], [&"limited", "LIMITED ICHOR", screen.toggle_on(&"limited")], [&"allow_all", "ALLOW ALL UPGRADES", screen.toggle_on(&"allow_all")]]
	var right: float = 632.0
	for it: Array in items:
		var w: float = float(UiStyle.width(String(it[1]))) + (19.0 if it[0] != &"unlock_all" else 10.0)
		out.append({"id": it[0], "rect": Rect2(right - w, TEST_Y, w, TEST_H), "label": it[1], "on": it[2]})
		right -= w + 5.0
	return out


func test_button_at(p: Vector2) -> StringName:
	for b: Dictionary in test_buttons():
		if (b["rect"] as Rect2).has_point(p):
			return b["id"] as StringName
	return &""


## A press on a test button (the mouse, tests): UNLOCK ALL owns every skill, a switch flips and the pages redraw with the new prices.
func press_test(id: StringName) -> void:
	if screen == null or not (Loadout.test_mode or _strip):
		return
	if id == &"unlock_all":
		screen.unlock_all()
	elif id == &"allow_all" or id == &"limited":
		screen.flip_toggle(id)
	screen._cache.clear()
	refresh()


func _draw_test_strip() -> void:
	for b: Dictionary in test_buttons():
		var r: Rect2 = b["rect"] as Rect2
		draw_rect(r, UiStyle.INK)
		draw_rect(r.grow(-1.0), UiStyle.DUSK)
		draw_rect(r, UiStyle.DIM, false)
		var tx: float = r.position.x + 5.0
		if b["id"] != &"unlock_all":
			draw_rect(Rect2(r.position.x + 4.0, r.position.y + 3.0, 6, 6), UiStyle.INK)
			draw_rect(Rect2(r.position.x + 5.0, r.position.y + 4.0, 4, 4), UiStyle.CREAM if bool(b["on"]) else UiStyle.NIGHT)
			tx = r.position.x + 13.0
		UiStyle.text(self, Vector2(tx, r.position.y + 1.0), String(b["label"]), UiStyle.CREAM if bool(b["on"]) or b["id"] == &"unlock_all" else UiStyle.DIM)
	if Loadout.test_mode:
		test_tab = true  # the strip was drawn (tests)


func _restart_clip() -> void:
	_clip_t0 = Time.get_ticks_msec()


func _process(_delta: float) -> void:
	if visible and screen != null:
		queue_redraw()  # the clip's next frame and the glow


# ------------------------------------------------------------------ geometry (page coordinates are the screen's)
func accent_of(pg: StringName) -> Color:
	return ACCENT[R38Tree.KIND[pg]]


## The centre of node `key` on the screen.
func node_screen(key: StringName) -> Vector2:
	var pg: StringName = R38Tree.page_of(key)
	var id: StringName = R38Tree.id_of(key)
	if R38Tree.is_weapon(pg):
		match id:
			&"t1": return Vector2(WEAPON_COLS[0], 186.0)
			&"t2": return Vector2(WEAPON_COLS[1], 186.0)
			&"t3": return Vector2(WEAPON_COLS[2], 186.0)
			&"a4": return Vector2(WEAPON_COLS[3], 104.0)
			&"a8": return Vector2(WEAPON_COLS[4], 104.0)
			&"b4": return Vector2(WEAPON_COLS[3], 268.0)
		return Vector2(WEAPON_COLS[4], 268.0)
	if pg == &"move":
		var f: int = R38Tree.FOUND.find(id)
		if f >= 0:
			return Vector2(96.0 + 50.0 * float(f), 100.0)
		var n: Dictionary = R38Nodes.node(id)
		return Vector2(96.0 + 50.0 * float(int(n.get("col", 0))), 200.0)
	if pg == &"gear":  # Run 39 U: the found gear in two bands across the page: coat and boots (5), charms (2)
		var vis: Array[StringName] = R38Tree.gear_ids()  # Run 48 W: the items shown (no wings under AIR > R48 NO WINGS: the lantern sits alone, centred)
		var g: int = vis.find(id) if vis.has(id) else R38Tree.GEAR.find(id)
		var mid: float = PG.position.x + PG.size.x * 0.5
		var n2: int = maxi(1, vis.size() - 5)
		return Vector2(mid + 70.0 * float(g - 2), 118.0) if g < 5 else Vector2(mid + 70.0 * (float(g - 5) - float(n2 - 1) * 0.5), 226.0)
	var o: Dictionary = R38Nodes.node(id)  # OTHER: two bands across the whole page (defence above, helps below), 110 px between nodes
	return Vector2(100.0 + 110.0 * float(int(o.get("col", 0))), 120.0 + 130.0 * float(int(o.get("row", 0))))


func node_rect(key: StringName) -> Rect2:
	var c: Vector2 = node_screen(key)
	return Rect2(c - Vector2(HALF + 3.0, HALF + 3.0), Vector2(HALF + 3.0, HALF + 3.0) * 2.0)


func node_at(p: Vector2) -> StringName:
	for k: StringName in R38Tree.keys(page):
		if node_rect(k).has_point(p):
			return k
	return &""


func tab_rect(i: int) -> Rect2:
	return Rect2(TAB_X, TAB_Y + TAB_DY * float(i), TAB_W, TAB_H)


func tab_at(p: Vector2) -> int:
	for i: int in R38Tree.PAGES.size():
		if tab_rect(i).has_point(p):
			return i
	return -1


# ------------------------------------------------------------------ words (what the screen says; the budget test reads it)
func words() -> Array[String]:
	var out: Array[String] = []
	for k: StringName in R38Tree.keys(page):
		out.append(String(R38Tree.node(k)["name"]))
	if ckey != &"":
		out.append(String(R38Tree.node(ckey)["line"]))
	return out


func panel_line_words() -> int:
	return R36Tree.count_words(String(R38Tree.node(ckey)["line"])) if ckey != &"" else 0


# ------------------------------------------------------------------ cached textures
static func _mask(kind: StringName) -> PackedByteArray:
	var m: PackedByteArray = PackedByteArray()
	m.resize(S * S)
	var poly: PackedVector2Array = PackedVector2Array()
	match kind:
		&"sword":
			poly = PackedVector2Array([Vector2(6, 0), Vector2(30, 0), Vector2(36, 6), Vector2(36, 30), Vector2(30, 36), Vector2(6, 36), Vector2(0, 30), Vector2(0, 6)])
		&"bow":
			poly = PackedVector2Array([Vector2(17, 0), Vector2(19, 0), Vector2(36, 9), Vector2(36, 27), Vector2(19, 36), Vector2(17, 36), Vector2(0, 27), Vector2(0, 9)])
		&"other":
			poly = PackedVector2Array([Vector2(1, 0), Vector2(35, 0), Vector2(36, 3), Vector2(36, 19), Vector2(18, 36), Vector2(0, 19), Vector2(0, 3)])
		&"gear":  # a hexagon, pointed left and right (a plate of worn gear)
			poly = PackedVector2Array([Vector2(9, 0), Vector2(27, 0), Vector2(36, 18), Vector2(27, 36), Vector2(9, 36), Vector2(0, 18)])
	var wl: PackedVector2Array = PackedVector2Array([Vector2(0, 9), Vector2(5, 6), Vector2(5, 20), Vector2(0, 17)])
	var wr: PackedVector2Array = PackedVector2Array([Vector2(36, 9), Vector2(31, 6), Vector2(31, 20), Vector2(36, 17)])
	for y: int in S:
		for x: int in S:
			var p: Vector2 = Vector2(float(x) + 0.5, float(y) + 0.5)
			var inside: bool = false
			match kind:
				&"staff":
					inside = p.distance_to(Vector2(18, 18)) <= 18.0
				&"move":
					var cx: float = clampf(p.x, 12.0, 24.0)
					var cy: float = clampf(p.y, 12.0, 24.0)
					inside = (p.x >= 3.0 and p.x <= 33.0 and p.y >= 3.0 and p.y <= 33.0 and p.distance_to(Vector2(cx, cy)) <= 9.5) or Geometry2D.is_point_in_polygon(p, wl) or Geometry2D.is_point_in_polygon(p, wr)
				_:
					inside = Geometry2D.is_point_in_polygon(p, poly)
			m[y * S + x] = 1 if inside else 0
	return m


static func _erode(m: PackedByteArray) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	out.resize(S * S)
	for y: int in S:
		for x: int in S:
			var keep: bool = m[y * S + x] == 1
			if keep:
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nx: int = x + d.x
					var ny: int = y + d.y
					if nx < 0 or ny < 0 or nx >= S or ny >= S or m[ny * S + nx] == 0:
						keep = false
						break
			out[y * S + x] = 1 if keep else 0
	return out


static func _tint(c: Color, k: float) -> Color:
	return c.lerp(Color.WHITE, k)


## A node frame for a page kind and a state, made once: ink outline, lit rim, a mid ring, the body, the notches or the tick. (S + 2) square, drawn 1 px up and left.
static func frame_tex(kind: StringName, state: StringName, accent: Color) -> Texture2D:
	var key: String = "%s|%s|%s" % [kind, state, accent.to_html(false)]
	if _frames.has(key):
		return _frames[key] as Texture2D
	var m: PackedByteArray = _mask(kind)
	var inner: PackedByteArray = _erode(m)
	var inner2: PackedByteArray = _erode(inner)
	var n: int = S + 2
	var img: Image = Image.create(n, n, false, Image.FORMAT_RGBA8)
	var rim: Color = accent if state == &"owned" else (UiStyle.CREAM if (state == &"buyable" or state == &"short") else UiStyle.CLOTH)
	var mid: Color = _tint(accent, 0.15) if state == &"owned" else UiStyle.DUSK
	var body: Color = Color(accent.r * 0.30 + 0.055, accent.g * 0.30 + 0.055, accent.b * 0.30 + 0.055) if state == &"owned" else (UiStyle.NIGHT if (state == &"buyable" or state == &"short") else UiStyle.INK)
	for y: int in n:
		for x: int in n:
			var mx: int = x - 1
			var my: int = y - 1
			var near: bool = false
			for dy: int in range(-1, 2):
				for dx: int in range(-1, 2):
					var qx: int = mx + dx
					var qy: int = my + dy
					if qx >= 0 and qy >= 0 and qx < S and qy < S and m[qy * S + qx] == 1:
						near = true
			if near:
				img.set_pixel(x, y, UiStyle.INK)
	for y2: int in S:
		for x2: int in S:
			var i: int = y2 * S + x2
			if m[i] == 0:
				continue
			var c: Color = rim
			if inner[i] == 1:
				c = mid
			if inner2[i] == 1:
				c = body
			img.set_pixel(x2 + 1, y2 + 1, c)
	if state == &"owned":
		for k: int in range(4, 12):  # a lit bevel along the top left
			img.set_pixel(1 + k, 3, _tint(accent, 0.55))
		for yy: int in range(S - 10, S):
			for xx: int in range(S - 10, S):
				img.set_pixel(1 + xx, 1 + yy, UiStyle.INK)
		for yy2: int in range(S - 9, S - 1):
			for xx2: int in range(S - 9, S - 1):
				img.set_pixel(1 + xx2, 1 + yy2, accent)
		for p: Vector2i in [Vector2i(S - 8, S - 6), Vector2i(S - 7, S - 5), Vector2i(S - 6, S - 4), Vector2i(S - 5, S - 5), Vector2i(S - 4, S - 6), Vector2i(S - 3, S - 7)]:
			img.set_pixel(1 + p.x, 1 + p.y, UiStyle.INK)
	if state == &"buyable" or state == &"short":  # four lit notches: it reads by light, not by colour
		var lit: Color = accent if state == &"buyable" else UiStyle.WARN
		for p2: Vector2i in [Vector2i(17, 1), Vector2i(18, 1), Vector2i(17, 2), Vector2i(18, 2), Vector2i(17, S - 1), Vector2i(18, S - 1), Vector2i(17, S - 2), Vector2i(18, S - 2),
				Vector2i(1, 17), Vector2i(1, 18), Vector2i(2, 17), Vector2i(2, 18), Vector2i(S, 17), Vector2i(S, 18), Vector2i(S - 1, 17), Vector2i(S - 1, 18)]:
			if img.get_pixel(p2.x, p2.y).a > 0.0:
				img.set_pixel(p2.x, p2.y, lit)
	var t: ImageTexture = ImageTexture.create_from_image(img)
	_frames[key] = t
	return t


## An icon, as drawn (mode "") or derived from ITSELF: "locked" (saturation x0.25, value x0.55) or "dim" (x0.8, x0.62). Never a shared silhouette.
static func icon_tex(path: String, mode: String = "") -> Texture2D:
	var key: String = path + "#" + mode
	if _icons.has(key):
		return _icons[key] as Texture2D
	var out: Texture2D = null
	if ResourceLoader.exists(path):
		var t: Texture2D = load(path) as Texture2D
		if mode == "" or t == null:
			out = t
		else:
			out = ImageTexture.create_from_image(derived_image(t.get_image(), mode))
	_icons[key] = out
	return out


static func derived_image(src: Image, mode: String) -> Image:
	var img: Image = src.duplicate() as Image
	img.convert(Image.FORMAT_RGBA8)
	var sat: float = 0.25 if mode == "locked" else 0.8
	var val: float = 0.55 if mode == "locked" else 0.62
	var add: Color = Color(12.0 / 255.0, 10.0 / 255.0, 24.0 / 255.0) if mode == "locked" else Color(0, 0, 0)
	for y: int in img.get_height():
		for x: int in img.get_width():
			var c: Color = img.get_pixel(x, y)
			if c.a < 0.5:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var l: float = 0.3 * c.r + 0.59 * c.g + 0.11 * c.b
			img.set_pixel(x, y, Color(minf(1.0, (l + (c.r - l) * sat) * val + add.r), minf(1.0, (l + (c.g - l) * sat) * val + add.g), minf(1.0, (l + (c.b - l) * sat) * val + add.b), 1.0))
	return img


## The page: slate with ink grain, a ring of runes (solid, one value step above the slate), a vignette (ordered dither to ink). One image for every page.
static func page_tex() -> Texture2D:
	if _bg.has("page"):
		return _bg["page"] as Texture2D
	var w: int = int(PG.size.x)
	var h: int = int(PG.size.y)
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var rnd: RandomNumberGenerator = RandomNumberGenerator.new()
	rnd.seed = 7
	for y: int in h:
		for x: int in w:
			img.set_pixel(x, y, UiStyle.DUSK if rnd.randf() < 0.04 else UiStyle.NIGHT)
	var ring_c: Color = Color(0.135, 0.12, 0.19)  # one value step above the slate
	var cx: float = float(w) * 0.5
	var cy: float = float(h) * 0.5 + 6.0
	for rr: Vector2 in [Vector2(158, 126), Vector2(112, 90), Vector2(70, 56)]:
		var steps: int = int(TAU * maxf(rr.x, rr.y) * 2.0)
		for i: int in steps:
			var a: float = TAU * float(i) / float(steps)
			var x2: int = int(round(cx + rr.x * cos(a)))
			var y2: int = int(round(cy + rr.y * sin(a)))
			if x2 > 3 and y2 > 3 and x2 < w - 4 and y2 < h - 4:
				img.set_pixel(x2, y2, ring_c)
	var bay: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
	for y3: int in h:
		for x3: int in w:
			var e: float = maxf(absf(float(x3) - cx) / (float(w) * 0.5), absf(float(y3) - float(h) * 0.5) / (float(h) * 0.5))
			if e > 0.78 and float(bay[(y3 & 3) * 4 + (x3 & 3)]) / 16.0 < (e - 0.78) * 3.6:
				img.set_pixel(x3, y3, UiStyle.INK)
	var t: ImageTexture = ImageTexture.create_from_image(img)
	_bg["page"] = t
	return t


## The cover: leather with a grain of darker flecks.
static func cover_tex() -> Texture2D:
	if _bg.has("cover"):
		return _bg["cover"] as Texture2D
	var img: Image = Image.create(640, 360, false, Image.FORMAT_RGBA8)
	var rnd: RandomNumberGenerator = RandomNumberGenerator.new()
	rnd.seed = 3
	for y: int in 360:
		for x: int in 640:
			img.set_pixel(x, y, LEATHER_B if rnd.randf() < 0.12 else LEATHER_A)
	var t: ImageTexture = ImageTexture.create_from_image(img)
	_bg["cover"] = t
	return t


## The panel's wall: night with a few slate flecks (no pattern that reads as a line).
static func panel_tex() -> Texture2D:
	if _bg.has("panel"):
		return _bg["panel"] as Texture2D
	var img: Image = Image.create(int(PANEL.size.x), int(PANEL.size.y), false, Image.FORMAT_RGBA8)
	var rnd: RandomNumberGenerator = RandomNumberGenerator.new()
	rnd.seed = 11
	for y: int in img.get_height():
		for x: int in img.get_width():
			img.set_pixel(x, y, UiStyle.DUSK if rnd.randf() < 0.05 else UiStyle.NIGHT)
	var t: ImageTexture = ImageTexture.create_from_image(img)
	_bg["panel"] = t
	return t


## The lab window: a dusk wall fading down to a stone floor with plank seams.
static func lab_tex(w: int, h: int) -> Texture2D:
	var key: String = "lab%d" % w
	if _bg.has(key):
		return _bg[key] as Texture2D
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var floor_y: int = h - 14
	for y: int in h:
		var k: float = float(y) / float(h)
		var c: Color = UiStyle.NIGHT.lerp(Color("2a2240"), k)
		for x: int in w:
			img.set_pixel(x, y, c)
	for y2: int in range(floor_y, h):
		for x2: int in w:
			img.set_pixel(x2, y2, Color("201a32"))
	for x3: int in w:
		img.set_pixel(x3, floor_y, UiStyle.CLOTH)
	for sx: int in range(8, w, 22):
		for j: int in 14:
			var px: int = sx - j / 3
			if px >= 0 and px < w:
				img.set_pixel(px, floor_y + j, UiStyle.DUSK)
	var t: ImageTexture = ImageTexture.create_from_image(img)
	_bg[key] = t
	return t


## The selected node's light: an ordered-dither glow of its accent over what is under it.
static func glow_tex(accent: Color) -> Texture2D:
	var key: String = "glow" + accent.to_html(false)
	if _bg.has(key):
		return _bg[key] as Texture2D
	var r: int = 34
	var img: Image = Image.create(r * 2, r * 2, false, Image.FORMAT_RGBA8)
	var bay: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
	var col: Color = accent.lerp(UiStyle.NIGHT, 0.55)
	for y: int in r * 2:
		for x: int in r * 2:
			var d: float = Vector2(float(x - r), float(y - r) * 1.1).length()
			if d < float(r) and (1.0 - d / float(r)) * 16.0 * 0.55 > float(bay[(y & 3) * 4 + (x & 3)]):
				img.set_pixel(x, y, col)
	var t: ImageTexture = ImageTexture.create_from_image(img)
	_bg[key] = t
	return t


static func clip_tex(path: String) -> Texture2D:
	if not _clips.has(path):
		_clips[path] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _clips[path] as Texture2D


## The book's frame (Run 36's panel frame, kept here when its face was retired in Run 45): ink / dusk / dim / dusk borders, studs at the corners.
static func frame_on(ci: CanvasItem, r: Rect2, studs: bool = true) -> void:
	ci.draw_rect(r, UiStyle.INK, false)
	ci.draw_rect(r.grow(-1.0), UiStyle.DUSK, false)
	ci.draw_rect(r.grow(-2.0), UiStyle.DIM, false)
	ci.draw_rect(r.grow(-3.0), UiStyle.DUSK, false)
	if not studs:
		return
	for p: Vector2 in [r.position + Vector2(1, 1), Vector2(r.end.x - 6.0, r.position.y + 1.0), Vector2(r.position.x + 1.0, r.end.y - 6.0), r.end - Vector2(6, 6)]:
		ci.draw_rect(Rect2(p, Vector2(5, 5)), UiStyle.DIM)
		ci.draw_rect(Rect2(p, Vector2(5, 5)), UiStyle.INK, false)


# ------------------------------------------------------------------ drawing
func _draw() -> void:
	if screen == null or not visible:
		return
	draw_texture(cover_tex(), Vector2.ZERO)
	_draw_title()
	_draw_tabs()
	_draw_page()
	_draw_panel()
	_draw_test_strip()


func _draw_title() -> void:
	draw_rect(Rect2(232, 3, 176, 19), UiStyle.INK)
	draw_rect(Rect2(233, 4, 174, 17), UiStyle.CLOTH)
	draw_rect(Rect2(235, 6, 170, 13), UiStyle.NIGHT)
	UiStyle.text_mid(self, Vector2(320, 6), "SKILLS", UiStyle.CREAM)
	for x: float in [224.0, 411.0]:  # a small lozenge each side
		for j: int in 11:
			var half: int = j if j <= 5 else 10 - j
			draw_rect(Rect2(x + 4.0 - float(half), 7.0 + float(j), float(half) * 2.0 + 1.0, 1.0), TAN)
	if Kit.has(&"ichor") or Loadout.test_mode:  # the purse: the Ichor mark and what he holds
		var s: String = str(Inventory.ichor())
		var sx: float = 632.0 - float(UiStyle.width(s)) - 14.0
		_ichor_mark(Vector2(sx - 2.0, 7.0))
		UiStyle.text(self, Vector2(sx + 8.0, 5.0), s, UiStyle.GOLD_HI)
		# R61F begin
		if R61Scope.menu():  # Run 61 F polish: how many he can buy now, by the purse
			var nb: int = buyable_now()
			var bs: String = ("%d TO BUY" % nb) if nb > 0 else "NOTHING TO BUY"
			UiStyle.text(self, Vector2(sx - 8.0 - float(UiStyle.width(bs)), 5.0), bs, OPAL_CYCLE[1] if nb > 0 else UiStyle.DIM)
		# R61F end


func _ichor_mark(at: Vector2, dim: bool = false) -> void:
	var a: Color = UiStyle.GOLD_LOW if dim else UiStyle.GOLD_MID
	var b: Color = UiStyle.GOLD_LOW if dim else UiStyle.GOLD
	draw_rect(Rect2(at.x, at.y + 2.0, 5, 7), a)
	draw_rect(Rect2(at.x + 1.0, at.y, 3, 3), b)


func _draw_tabs() -> void:
	for i: int in R38Tree.PAGES.size():
		var pg: StringName = R38Tree.PAGES[i]
		var r: Rect2 = tab_rect(i)
		var on: bool = pg == page
		var acc: Color = accent_of(pg)
		draw_rect(r, UiStyle.INK)
		draw_rect(r.grow(-1.0), acc if on else UiStyle.CLOTH)
		draw_rect(r.grow(-3.0), UiStyle.DUSK if on else UiStyle.NIGHT)
		var ic: Texture2D = icon_tex(_tab_icon_path(pg), ("locked" if (R61Scope.menu() and R61TabWhy.weapon_not_his(pg)) else ("" if on else "dim")))  # R61F (N15): a weapon not his: its tab icon grey too
		if ic != null:
			draw_texture(ic, r.position + Vector2(6, 5))
		# R54 begin
		UiStyle.text_mid(self, r.position + Vector2(r.size.x * 0.5, R54Ui.tab_label_y()), String(R38Tree.LABEL[pg]), UiStyle.CREAM if on else UiStyle.DIM)  # Run 54 Q (UI_AUDIT U3): 40 = Run 38 (on the frame), 37 with R54 UI
		# R54 end
		# R61F begin
		if R61Scope.menu() and R61TabWhy.weapon_not_his(pg):  # Run 61 F (N15): a weapon not his: its side tab under ink and a small lock
			UiStyle.dither_rect(self, r.grow(-2.0), UiStyle.INK, 8)
			_lock(r.position + Vector2(r.size.x - 11.0, 3.0), UiStyle.SOFT)
		# R61F end
		if on:  # the pointer toward the page
			for j: int in 11:
				draw_rect(Rect2(r.end.x, r.position.y + 22.0 + float(j), 6.0 - float(absi(j - 5)), 1.0), acc)
	UiStyle.text_mid(self, Vector2(TAB_X + TAB_W * 0.5, TAB_Y + TAB_DY * float(R38Tree.PAGES.size() - 1) + TAB_H + 3.0), "Q   E", UiStyle.DIM)


func _tab_icon_path(pg: StringName) -> String:
	var stem: String = String(R38Tree.TAB_ICON[pg])
	return (R38Nodes.ICON_DIR if pg == &"other" else R36Tree.ICON_DIR) + stem + ".png"


## The carved frame round a rectangle (ink, slate, cloth, ink, a lit top-left edge, leather corner brackets).
func _carve(r: Rect2) -> void:
	draw_rect(r.grow(1.0), UiStyle.INK, false)
	draw_rect(r.grow(4.0), UiStyle.CLOTH, false)
	draw_rect(r.grow(3.0), UiStyle.DUSK, false)
	draw_rect(r.grow(5.0), UiStyle.INK, false)
	draw_rect(Rect2(r.position.x - 4.0, r.position.y - 4.0, r.size.x + 8.0, 1.0), UiStyle.DIM)
	draw_rect(Rect2(r.position.x - 4.0, r.position.y - 4.0, 1.0, r.size.y + 8.0), UiStyle.DIM)
	for c: Vector2 in [r.position - Vector2(5, 5), Vector2(r.end.x + 4.0, r.position.y - 5.0), Vector2(r.position.x - 5.0, r.end.y + 4.0), r.end + Vector2(4, 4)]:
		var sx: float = 1.0 if c.x < r.get_center().x else -1.0
		var sy: float = 1.0 if c.y < r.get_center().y else -1.0
		for k: int in 9:
			for j: int in 3:
				draw_rect(Rect2(c.x + sx * float(k) - (1.0 if sx < 0.0 else 0.0), c.y + sy * float(j) - (1.0 if sy < 0.0 else 0.0), 1, 1), TAN)
				draw_rect(Rect2(c.x + sx * float(j) - (1.0 if sx < 0.0 else 0.0), c.y + sy * float(k) - (1.0 if sy < 0.0 else 0.0), 1, 1), TAN)
		draw_rect(Rect2(c.x + sx * 3.0 - (1.0 if sx < 0.0 else 0.0), c.y + sy * 3.0 - (1.0 if sy < 0.0 else 0.0), 1, 1), UiStyle.GOLD_LOW)
		draw_rect(Rect2(c.x + sx * 4.0 - (1.0 if sx < 0.0 else 0.0), c.y + sy * 4.0 - (1.0 if sy < 0.0 else 0.0), 1, 1), UiStyle.GOLD_MID)


func _draw_page() -> void:
	draw_texture(page_tex(), PG.position)
	_carve(PG)
	var acc: Color = accent_of(page)
	var cap: String = String(R38Tree.LABEL[page])
	UiStyle.text(self, PG.position + Vector2(10, 8), cap, acc)
	var hint: String = {&"ferrum": "choose one path at the fork", &"arcanum": "choose one path at the fork", &"sagitta": "choose one path at the fork",
		&"move": ("powers above, upgrades below" if R61Scope.menu() else "found above, bought below"), &"other": "defence and small helps", &"gear": "enter or click to wear or take off"}[page]
	UiStyle.text(self, PG.position + Vector2(12.0 + float(UiStyle.width(cap)) + 6.0, 8), hint.to_upper(), UiStyle.DIM)
	var ks: Array[StringName] = R38Tree.keys(page)
	for k: StringName in ks:  # the grooves first (under the nodes)
		var pv: StringName = R38Tree.node(k)["prev"] as StringName
		if pv != &"" and ks.has(pv):
			_groove_between(pv, k, acc)
	if page == &"other":
		UiStyle.text(self, Vector2(PG.position.x + 12.0, 76.0), "DEFENCE", UiStyle.DIM)
		UiStyle.text(self, Vector2(PG.position.x + 12.0, 206.0), "HELPS", UiStyle.DIM)
	if page == &"gear":
		UiStyle.text(self, Vector2(PG.position.x + 12.0, 66.0), "COAT AND BOOTS", UiStyle.DIM)
		UiStyle.text(self, Vector2(PG.position.x + 12.0, 178.0), "CHARMS", UiStyle.DIM)
		_legend(acc)
	if page == &"move":
		UiStyle.text(self, Vector2(PG.position.x + 12.0, 67.0), "FOUND", UiStyle.DIM)
		UiStyle.text(self, Vector2(PG.end.x - 52.0, 164.0), "BOUGHT", UiStyle.DIM)
		if not R62Frame.tab_lines_on():  # R62F (D5): the three lines take the legend's place
			_legend(acc)
	# R62F begin
	if R62Frame.tab_lines_on() and page != &"gear" and page != &"other":  # Run 62 F (D5): MOVE and the weapon pages say what the book is in three lines (OTHER's helps row stands at y 250: its labels would meet them)
		for i: int in R62Frame.TAB_LINES.size():
			UiStyle.text(self, Vector2(PG.position.x + 12.0, R62Frame.TAB_LINES_Y + float(i) * 11.0), R62Frame.TAB_LINES[i], UiStyle.SOFT if i == 0 else UiStyle.DIM)
	# R62F end
	if ckey != &"" and ks.has(ckey):  # the selected node is a light source
		draw_texture(glow_tex(acc), (node_screen(ckey) - Vector2(34, 34)).round())
	for k2: StringName in ks:
		_node38(k2, acc)
	# R61F begin
	if R61Scope.menu():  # Run 61 F (N16 / N15): the one line that says why the node under the cursor cannot be taken, and where / when it opens
		_pulse_buyable(ks)  # polish: what he can buy NOW pulses the kit's opal rim
		if R61TabWhy.weapon_not_his(page):
			_darken_page()  # a weapon not his: the whole page under ink, clearly darker than his own
		_draw_why()
	# R61F end


# R61F begin
const OPAL_CYCLE: Array[Color] = [Color("e8ecf4"), Color("8ef0f0"), Color("b48cff"), Color("ff9ec4")]  ## the eye's opal: silver, cyan, violet, rose (never gold)


## Run 61 F polish: every node he can buy now wears a 1 px opal ring that steps through the eye's colours and breathes out by a pixel
## (flat steps, no alpha); the purse's count of them stands by the purse.
func _pulse_buyable(ks: Array[StringName]) -> void:
	var ms: int = Time.get_ticks_msec()
	var col: Color = OPAL_CYCLE[(ms / 180) % OPAL_CYCLE.size()]
	var out: float = 1.0 if (ms / 360) % 2 == 0 else 2.0
	for k: StringName in ks:
		if R38Tree.state(k) != &"buyable" or grey(k):
			continue
		var c: Vector2 = node_screen(k).round()
		draw_rect(Rect2(c - Vector2(HALF + out, HALF + out), Vector2(S + out * 2.0, S + out * 2.0)), col, false, 1.0)


static func buyable_now() -> int:
	var n: int = 0
	for k: StringName in R38Tree.all_keys():
		if R38Tree.state(k) == &"buyable" and not (R61Scope.menu() and R61TabWhy.weapon_not_his(R38Tree.page_of(k))):
			n += 1
	return n


var _why_at_ms: int = -100000  ## Run 61 F: when a press did nothing (the line is lit for WHY_LIT_MS after it)
const WHY_LIT_MS: int = 2000
const WHY_Y: float = 320.0


## Run 61 F (N15): in BEGIN's story a weapon page he has not got is drawn grey (every plate locked, no price, OTHER_CLASS on the line).
func grey(k: StringName) -> bool:
	return R61Scope.menu() and R61TabWhy.weapon_not_his(R38Tree.page_of(k))


func why_text() -> String:
	return R61TabWhy.why(ckey) if R61Scope.menu() else ""


## A small padlock (7 x 8, whole pixels): the shackle and the body, `col` on an ink outline. `at` = its top left.
func _lock(at: Vector2, col: Color) -> void:
	draw_rect(Rect2(at + Vector2(1, 0), Vector2(5, 5)), UiStyle.INK)
	draw_rect(Rect2(at + Vector2(2, 1), Vector2(3, 3)), col)
	draw_rect(Rect2(at + Vector2(3, 2), Vector2(1, 2)), UiStyle.INK)
	draw_rect(Rect2(at + Vector2(0, 3), Vector2(7, 6)), UiStyle.INK)
	draw_rect(Rect2(at + Vector2(1, 4), Vector2(5, 4)), col)
	draw_rect(Rect2(at + Vector2(3, 5), Vector2(1, 2)), UiStyle.INK)


## N15: the panel of a weapon not his: the weapon's name, NOT YOURS, a lock, and the reason on one line (wrapped in the panel).
func _draw_grey_panel(n: Dictionary) -> void:
	var x0: float = PANEL.position.x
	var y0: float = PANEL.position.y
	UiStyle.text(self, Vector2(x0 + 9, y0 + 6), String(R38Tree.LABEL[R38Tree.page_of(ckey)]), UiStyle.SOFT)
	UiStyle.text(self, Vector2(x0 + 9, y0 + 16), "NOT YOURS", UiStyle.DIM)
	var c: Vector2 = Vector2(x0 + PANEL.size.x * 0.5, y0 + 80.0)
	var ic: Texture2D = icon_tex(String(n["icon_path"]), "locked")
	if ic != null:
		draw_texture(ic, (c - Vector2(16, 16)).round())
	_lock((c + Vector2(10, 8)).round(), UiStyle.DIM)
	var ty: float = y0 + 120.0
	for row: String in _wrap(R61TabWhy.OTHER_CLASS, WRAP_PX):
		UiStyle.text(self, Vector2(x0 + 9.0, ty), row, UiStyle.SOFT)
		ty += 10.0


## N15: a page of a weapon not his, darkened over its nodes (an ordered dither of ink, no alpha) so it reads darker than his own page.
func _darken_page() -> void:
	UiStyle.dither_rect(self, PG.grow(-6.0), UiStyle.INK, 8)


func _draw_why() -> void:
	var s: String = why_text()
	if s == "":
		return
	var lit: bool = Time.get_ticks_msec() - _why_at_ms < WHY_LIT_MS
	var w: float = float(UiStyle.width(s)) + 14.0
	var cx: float = PG.position.x + PG.size.x * 0.5
	var r: Rect2 = Rect2(Vector2(floorf(cx - w * 0.5), WHY_Y), Vector2(w, 13.0))
	draw_rect(r, UiStyle.INK)
	draw_rect(r.grow(-1.0), UiStyle.DUSK if lit else UiStyle.NIGHT)
	draw_rect(r.grow(-1.0), UiStyle.CREAM if lit else UiStyle.CLOTH, false)
	UiStyle.text_mid(self, Vector2(cx, WHY_Y + 2.0), s, UiStyle.CREAM if lit else UiStyle.SOFT)
# R61F end


func _legend(acc: Color) -> void:
	var items: Array = [[&"owned", "OWNED"], [&"buyable", "CAN BUY"], [&"locked", "LOCKED"]]
	if page == &"gear":  # found, never bought: no BUY state here (Run 39 lead)
		items = [[&"owned", "IN BAG"], [&"owned", "WORN"], [&"locked", "NOT FOUND"]]  # Run 48 W: worn = the lit bar under the plate
	for j: int in items.size():
		var c: Vector2 = Vector2(112.0 + 104.0 * float(j), 296.0)
		if page == &"gear" and j == 1:
			_worn_bar(c)
		draw_texture(frame_tex(R38Tree.KIND[page], items[j][0] as StringName, acc), (c - Vector2(HALF + 1.0, HALF + 1.0)).round())
		var mode: String = "locked" if items[j][0] == &"locked" else ""
		var ic: Texture2D = icon_tex(R36Tree.ICON_DIR + "dash.png", mode)
		if ic != null:
			draw_texture(ic, (c - Vector2(16, 16)).round())
		UiStyle.text(self, c + Vector2(24, -4), String(items[j][1]), UiStyle.SOFT)


## Run 48 W: the WORN mark of a GEAR page item, a 2 px lit bar under its plate (whole pixels, no alpha).
func _worn_bar(c: Vector2) -> void:
	var r: Rect2 = Rect2((c + Vector2(-HALF + 3.0, HALF + 2.0)).round(), Vector2(S - 6, 4))
	draw_rect(r, UiStyle.INK)
	draw_rect(r.grow(-1.0), UiStyle.GOOD)


## A carved groove between a node and the one before it: horizontal, a drop, or the fork's three segments.
func _groove_between(pv: StringName, k: StringName, acc: Color) -> void:
	var a: Vector2 = node_screen(pv)
	var b: Vector2 = node_screen(k)
	var lit: bool = R38Tree.state(pv) == &"owned" and R38Tree.state(k) == &"owned"
	var edge: Color = acc if lit else (UiStyle.SOFT if (R38Tree.state(pv) == &"owned" and (R38Tree.state(k) == &"buyable" or R38Tree.state(k) == &"short")) else UiStyle.DUSK)
	var core: Color = _tint(acc, 0.1) if lit else UiStyle.CLOTH
	if absf(a.y - b.y) < 1.0:
		_groove(Vector2(a.x + HALF, a.y), Vector2(b.x - HALF, b.y), edge, core)
	elif absf(a.x - b.x) < 1.0:
		_groove(Vector2(a.x, a.y + HALF), Vector2(b.x, b.y - HALF), edge, core)
	else:  # the fork: out of the trunk, along a stem, into the branch
		var fx: float = WEAPON_COLS[2] + 36.0
		_groove(Vector2(a.x + HALF, a.y), Vector2(fx, a.y), edge, core)
		_groove(Vector2(fx, minf(a.y, b.y)), Vector2(fx, maxf(a.y, b.y)), edge, core)
		_groove(Vector2(fx, b.y), Vector2(b.x - HALF, b.y), edge, core)


## 3 px carved groove: an ink channel with a slate bed, a core line and a 1 px lit edge above it (left of it, on a vertical).
func _groove(p0: Vector2, p1: Vector2, edge: Color, core: Color) -> void:
	var x0: float = minf(p0.x, p1.x)
	var x1: float = maxf(p0.x, p1.x)
	var y0: float = minf(p0.y, p1.y)
	var y1: float = maxf(p0.y, p1.y)
	if y1 - y0 < 1.0:
		draw_rect(Rect2(x0, y0 - 2.0, x1 - x0 + 1.0, 5), UiStyle.INK)
		draw_rect(Rect2(x0, y0 - 1.0, x1 - x0 + 1.0, 3), UiStyle.DUSK)
		draw_rect(Rect2(x0, y0, x1 - x0 + 1.0, 1), core)
		draw_rect(Rect2(x0, y0 - 1.0, x1 - x0 + 1.0, 1), edge)
	else:
		draw_rect(Rect2(x0 - 2.0, y0, 5, y1 - y0 + 1.0), UiStyle.INK)
		draw_rect(Rect2(x0 - 1.0, y0, 3, y1 - y0 + 1.0), UiStyle.DUSK)
		draw_rect(Rect2(x0, y0, 1, y1 - y0 + 1.0), core)
		draw_rect(Rect2(x0 - 1.0, y0, 1, y1 - y0 + 1.0), edge)


func _node38(k: StringName, acc: Color) -> void:
	var n: Dictionary = R38Tree.node(k)
	var st: StringName = R38Tree.state(k)
	var c: Vector2 = node_screen(k)
	var shown: StringName = &"locked" if st == &"closed" else st
	# R61F begin
	if grey(k):  # Run 61 F (N15): a weapon he has not got: every plate grey, even its first
		shown = &"locked"
	# R61F end
	draw_texture(frame_tex(R38Tree.KIND[R38Tree.page_of(k)], shown, acc), (c - Vector2(HALF + 1.0, HALF + 1.0)).round())
	var ic: Texture2D = icon_tex(String(n["icon_path"]), "locked" if shown == &"locked" else "")
	if ic != null:
		draw_texture(ic, (c - Vector2(16, 16)).round())
	var lines: Array[String] = _label_lines(n)
	var on_him: bool = R38Tree.page_of(k) == &"gear" and R38Tree.worn(k)  # Run 48 W: what he wears is marked (a lit bar, its name in green)
	if on_him:
		_worn_bar(c)
	for li: int in lines.size():
		UiStyle.text_mid(self, (c + Vector2(0, 24 + 9 * li)).round(), lines[li], UiStyle.GOOD if on_him else (UiStyle.CREAM if shown != &"locked" else UiStyle.DIM))
	var cost: int = R38Tree.cost(k)
	if (shown == &"buyable" or shown == &"short") and cost > 0:
		var s: String = str(cost)
		var x: float = c.x - floorf(float(UiStyle.width(s) + 7) * 0.5)
		var ly: float = c.y + 24.0 + 9.0 * float(lines.size()) + 1.0
		_ichor_mark(Vector2(x, ly + 2.0))
		UiStyle.text(self, Vector2(x + 7.0, ly), s, UiStyle.GOLD_HI if shown == &"buyable" else UiStyle.WARN)
	if k == ckey:  # four corner brackets
		var r: Rect2 = Rect2(c - Vector2(HALF + 4.0, HALF + 4.0), Vector2(HALF + 4.0, HALF + 4.0) * 2.0)
		for corner: Vector2 in [r.position, Vector2(r.end.x - 1.0, r.position.y), Vector2(r.position.x, r.end.y - 1.0), r.end - Vector2(1, 1)]:
			var dx: float = 1.0 if corner.x <= r.position.x else -1.0
			var dy: float = 1.0 if corner.y <= r.position.y else -1.0
			draw_rect(Rect2(corner.x if dx > 0.0 else corner.x - 5.0, corner.y, 6, 1), UiStyle.CREAM)
			draw_rect(Rect2(corner.x, corner.y if dy > 0.0 else corner.y - 5.0, 1, 6), UiStyle.CREAM)


# ------------------------------------------------------------------ the panel (fixed)
func clip_frame_of(info: Dictionary) -> int:
	var fps: float = maxf(1.0, float(info.get("fps", 12)))
	return int(float(Time.get_ticks_msec() - _clip_t0) * fps / 1000.0) % maxi(1, int(info.get("frames", 1)))


func _clip_info_of(key: StringName) -> Dictionary:
	var n: Dictionary = R38Tree.node(key)
	if n["kind"] == &"bought":
		return R38Nodes.clip_info(R38Tree.id_of(key))
	return R36Tree.clip_info(R38Tree.r36_key(key))


func _draw_panel() -> void:
	var x0: float = PANEL.position.x
	var y0: float = PANEL.position.y
	var x1: float = PANEL.end.x
	var y1: float = PANEL.end.y
	draw_texture(panel_tex(), PANEL.position)
	_carve(PANEL)
	if ckey == &"":
		return
	var n: Dictionary = R38Tree.node(ckey)
	var st: StringName = R38Tree.state(ckey)
	var acc: Color = accent_of(R38Tree.page_of(ckey))
	# R61F begin
	if grey(ckey):  # Run 61 F (N15, the lead's look): a weapon not his: the panel holds only its name, a lock and the one reason (no tier, use or price rows)
		_draw_grey_panel(n)
		return
	# R61F end
	UiStyle.text(self, Vector2(x0 + 9, y0 + 6), String(n["name"]), UiStyle.GOLD_HI)
	var fam: String = "%s - %s" % [String(R38Tree.LABEL[R38Tree.page_of(ckey)]), {&"weapon": "NODE", &"found": "FOUND GEAR" if R38Tree.page_of(ckey) == &"gear" else "FOUND POWER", &"bought": "UPGRADE"}[n["kind"]]]
	UiStyle.text(self, Vector2(x0 + 9, y0 + 16), fam, UiStyle.DIM)
	# the clip window: the lab, with him using the power (a recorded native strip), else the node's picture
	var cw: Rect2 = Rect2(x0 + 8.0, y0 + 29.0, PANEL.size.x - 16.0, 100.0)
	draw_rect(cw.grow(1.0), UiStyle.INK)
	draw_texture(lab_tex(int(cw.size.x), int(cw.size.y)), cw.position)
	var info: Dictionary = _clip_info_of(ckey)
	var cpath: String = R38Nodes.clip_path(R38Tree.id_of(ckey)) if n["kind"] == &"bought" else (R36Tree.CLIP_DIR + String(n["icon"]) + ".png")
	var ct: Texture2D = clip_tex(cpath)
	if ct != null and not info.is_empty():
		var f: int = clip_frame_of(info)
		var clip_w: int = mini(int(info.get("w", CLIP_PX)), int(cw.size.x))  # Run 39 U: a clip is its own native window (80 square, or up to the whole 185 x 100 window for a stage / HUD clip), never scaled
		var clip_h: int = mini(int(info.get("h", CLIP_PX)), int(cw.size.y))
		draw_texture_rect_region(ct, Rect2((cw.position + Vector2(floorf((cw.size.x - float(clip_w)) * 0.5), cw.size.y - float(clip_h) - 1.0)), Vector2(clip_w, clip_h)), Rect2(float(f * clip_w), 0.0, float(clip_w), float(clip_h)))
	else:
		var ic: Texture2D = icon_tex(String(n["icon_path"]))
		if ic != null:
			var bob: int = (Time.get_ticks_msec() / 260) % 4
			var y_off: float = [0.0, -1.0, -2.0, -1.0][bob]
			draw_texture(ic, (cw.position + Vector2(floorf((cw.size.x - 32.0) * 0.5), 46.0 + y_off)).round())
	if (info.is_empty() or int(info.get("w", CLIP_PX)) <= CLIP_PX) and not R61Scope.menu():  # R61F (NEXT 18): no REPLAY word. A stage / HUD clip fills the window: its own pixels (the HUD's weapon slot) stay clear of the word
		UiStyle.text(self, cw.position + Vector2(4, 3), "REPLAY", UiStyle.DIM)
	# one line (<= 12 words)
	var ty: float = cw.end.y + 7.0
	for row: String in _wrap(String(n["line"]), WRAP_PX):
		UiStyle.text(self, Vector2(x0 + 9.0, ty), row, UiStyle.CREAM)
		ty += 9.0
	ty += 4.0
	draw_rect(Rect2(x0 + 9.0, ty, PANEL.size.x - 18.0, 1), UiStyle.CLOTH)
	ty += 4.0
	var bars: Array = n["bars"] as Array
	if n["kind"] == &"found":
		UiStyle.text(self, Vector2(x0 + 9.0, ty), "FOUND", UiStyle.SOFT)
		var gtxt: String = ("WORN" if R38Tree.worn(ckey) else "IN BAG") if (st == &"owned" and R38Tree.page_of(ckey) == &"gear") else ("OWNED" if st == &"owned" else "NOT YET")  # Run 48 W
		UiStyle.text_right(self, Vector2(x1 - 9.0, ty), gtxt, UiStyle.GOOD if st == &"owned" else UiStyle.DIM)
	else:
		var after: String = String(n["after"])
		# R61F begin
		var r61_hide: bool = R61Scope.menu() and (String(n["before"]).contains("TICK") or after.contains("TICK") or String(n["before"]) == after)  # Run 61 F (NEXT 18): no tick counts, no "TIER 1 -> TIER 1": the NOW / AFTER bars say it
		if not r61_hide:
			UiStyle.text(self, Vector2(x0 + 9.0, ty), String(n["stat"]), UiStyle.SOFT)
			UiStyle.text_right(self, Vector2(x1 - 9.0, ty), "%s  ->  %s" % [String(n["before"]), after], UiStyle.GOOD)
		# R61F end
	ty += 11.0
	var need: String = R38Tree.needs_text(ckey)
	UiStyle.text(self, Vector2(x0 + 9.0, ty), "NEEDS", UiStyle.DIM)
	UiStyle.text_right(self, Vector2(x1 - 9.0, ty), (need if need != "" else ("-" if R61Scope.menu() else "NOTHING")), UiStyle.SOFT)  # R61F (NEXT 18): "-", not NOTHING
	ty += 10.0
	var opens: String = R38Tree.opens_text(ckey)
	UiStyle.text(self, Vector2(x0 + 9.0, ty), "OPENS", UiStyle.DIM)
	UiStyle.text_right(self, Vector2(x1 - 9.0, ty), (opens if opens != "" else ("-" if R61Scope.menu() else "NOTHING")), UiStyle.SOFT)  # R61F (NEXT 18)
	ty += 13.0
	if n["kind"] != &"found":  # now / after as two bars
		for j: int in 2:
			UiStyle.text(self, Vector2(x0 + 9.0, ty - 1.0), "NOW" if j == 0 else "AFTER", UiStyle.DIM)
			var bx: float = x0 + 44.0
			var bw: float = x1 - 9.0 - bx
			var frac: float = clampf(float(bars[j]), 0.0, 1.0)
			draw_rect(Rect2(bx - 1.0, ty, bw + 2.0, 7), UiStyle.INK)
			draw_rect(Rect2(bx, ty + 1.0, bw, 5), UiStyle.DUSK)
			draw_rect(Rect2(bx, ty + 1.0, floorf((bw - 1.0) * frac), 5), UiStyle.DIM if j == 0 else acc)
			draw_rect(Rect2(bx, ty + 1.0, floorf((bw - 1.0) * frac), 1), _tint(UiStyle.DIM if j == 0 else acc, 0.35))
			ty += 11.0
		ty += 3.0
	UiStyle.text(self, Vector2(x0 + 9.0, ty), "USE", UiStyle.DIM)
	var kx: float = x0 + 34.0
	for kk: Variant in (n["use"] as Array):
		var ks: String = String(kk)
		var wk: float = float(UiStyle.width(ks)) + 6.0
		draw_rect(Rect2(kx, ty - 2.0, wk + 1.0, 12), UiStyle.INK)
		draw_rect(Rect2(kx + 1.0, ty - 1.0, wk - 1.0, 10), UiStyle.CLOTH)
		draw_rect(Rect2(kx + 1.0, ty - 1.0, wk - 1.0, 8), UiStyle.DUSK)
		UiStyle.text(self, Vector2(kx + 4.0, ty - 1.0), ks, UiStyle.CREAM, false)
		kx += wk + 4.0
	if String(n["use_txt"]) != "":
		UiStyle.text(self, Vector2(kx + 2.0, ty), String(n["use_txt"]), UiStyle.SOFT)
	# the foot: the price and the plate
	var foot: Rect2 = Rect2(x0 + 8.0, y1 - 40.0, PANEL.size.x - 16.0, 32.0)
	draw_rect(foot, UiStyle.INK)
	draw_rect(foot.grow(-1.0), UiStyle.DUSK)
	draw_rect(foot.grow(-2.0), UiStyle.NIGHT)
	var cost: int = R38Tree.cost(ckey)
	var can: bool = st == &"buyable" or st == &"short"
	if can and cost > 0:
		_ichor_mark(Vector2(x0 + 16.0, y1 - 34.0))
		UiStyle.text(self, Vector2(x0 + 25.0, y1 - 35.0), str(cost), UiStyle.GOLD_HI if st == &"buyable" else UiStyle.WARN)
		if Kit.has(&"ichor") or Loadout.test_mode:
			if R61Scope.menu():  # R61F polish: the price and the purse on one line (PRICE  HAVE n)
				UiStyle.text(self, Vector2(x0 + 25.0 + float(UiStyle.width(str(cost))) + 8.0, y1 - 35.0), "HAVE %d" % Inventory.ichor(), UiStyle.SOFT if st == &"buyable" else UiStyle.WARN)
			else:
				UiStyle.text(self, Vector2(x0 + 25.0, y1 - 24.0), "HAVE %d" % Inventory.ichor(), UiStyle.DIM)
	else:
		UiStyle.text(self, Vector2(x0 + 17.0, y1 - 30.0), "-" if grey(ckey) else (("" if R61Scope.menu() else "OWNED") if st == &"owned" else ("FREE" if (can and cost == 0) else "-")), UiStyle.SOFT)  # R61F (N15): never OWNED on a weapon not his
	var plate: Rect2 = Rect2(x1 - 80.0, y1 - 35.0, 67.0, 22.0)
	draw_rect(plate, UiStyle.INK)
	draw_rect(plate.grow(-1.0), UiStyle.CREAM if st == &"buyable" else UiStyle.CLOTH)
	draw_rect(plate.grow(-2.0), UiStyle.DUSK if st == &"buyable" else UiStyle.NIGHT)
	var label: String = {&"owned": "OWNED", &"buyable": "ENTER BUY", &"short": "NEED ICHOR", &"locked": "LOCKED", &"closed": "PATH TAKEN"}[st]
	if n["kind"] == &"found":
		label = "FOUND" if st == &"owned" else "NOT YET"
	# R61F begin
	if grey(ckey):  # Run 61 F (N15): not his weapon: never OWNED
		label = "NOT YOURS"
	# R61F end
	var wear_label: String = gear_plate_label()  # Run 48 W: the plate says what Enter does
	var wearable: bool = wear_label != ""
	if wearable:
		label = wear_label
		draw_rect(plate.grow(-1.0), UiStyle.CREAM)
		draw_rect(plate.grow(-2.0), UiStyle.DUSK)
	UiStyle.text_mid(self, plate.position + Vector2(plate.size.x * 0.5, 7.0), label, UiStyle.CREAM if (st == &"buyable" or wearable) else UiStyle.DIM)


## Run 48 W: what the panel's plate says Enter / a click / the pad's A does to the selected GEAR page item: "WEAR", "TAKE OFF", or "" (not a found gear item he has).
func gear_plate_label() -> String:
	if ckey == &"" or R38Tree.page_of(ckey) != &"gear" or R38Tree.state(ckey) != &"owned":
		return ""
	return "TAKE OFF" if R38Tree.worn(ckey) else "WEAR"


## The name under a node: the short name of a found power, split in two when it is wider than the room between nodes.
func _label_lines(n: Dictionary) -> Array[String]:
	var nm: String = String(R38Tree.SHORT.get(n["id"], n["name"])) if n["kind"] == &"found" else String(n["name"])
	nm = R62Frame.w(nm)  # R62F (D5): the table's word before the split (HOOK -> GRAPPLE, 2 JUMP -> DOUBLE JUMP)
	var r62_split: bool = R62Scope.concise() and n["kind"] == &"found"  # R62F: a two-word found power on two lines (SECOND / DASH beside GLIDE)
	if (UiStyle.width(nm) <= 66 and not r62_split) or not nm.contains(" "):
		return [nm]
	var cut: int = nm.rfind(" ")
	return [nm.substr(0, cut), nm.substr(cut + 1)]


func _wrap(s: String, width_px: int) -> Array[String]:
	var out: Array[String] = []
	var cur: String = ""
	for w: String in s.split(" ", false):
		var t: String = (cur + " " + w).strip_edges()
		if UiStyle.width(t) > width_px and cur != "":
			out.append(cur)
			cur = w
		else:
			cur = t
	if cur != "":
		out.append(cur)
	return out


# ------------------------------------------------------------------ input
func _set_cursor(k: StringName) -> void:
	if k == ckey or k == &"":
		return
	ckey = k
	_restart_clip()
	refresh()


func set_page(pg: StringName) -> void:
	if not R38Tree.PAGES.has(pg):
		return
	page = pg
	if R35Tree.WEAPONS.has(pg):
		# R61F begin
		if take_page_weapon(screen.hero.combat if (screen != null and screen.hero != null) else null, pg):
			weapon = pg
		# R61F end
	ckey = R38Tree.first_wanted(pg)
	_restart_clip()
	refresh()


# R61F begin
## Run 61 F (a defect fix; B's N11 lead): turning to a weapon's page puts that weapon in his hand, and only when his combat TOOK it does
## Loadout name it. A page he only LOOKS at (a weapon the story has not given him: select_weapon refused) never becomes Loadout's weapon
## (the next room's hero would be built with it, be refused, and fall back to the sword with no mana attacks). No combat (a test, the lab
## without a hero): Loadout follows the page as before. True when the weapon is his now.
static func take_page_weapon(combat: HeroCombat, pg: StringName) -> bool:
	if combat != null and not combat.select_weapon(pg):
		return false
	Loadout.set_value("weapon", pg)
	return true
# R61F end


## Q / E (the pad's bumpers): the page before / after.
func switch_weapon(step: int) -> void:
	set_page(R38Tree.PAGES[posmod(R38Tree.PAGES.find(page) + step, R38Tree.PAGES.size())])


func move_cursor(dir: Vector2) -> void:
	var here: Vector2 = node_screen(ckey)
	var best: StringName = ckey
	var best_score: float = INF
	for k: StringName in R38Tree.keys(page):
		if k == ckey:
			continue
		var d: Vector2 = node_screen(k) - here
		if d.length() < 1.0 or d.normalized().dot(dir) < 0.45:
			continue
		var score: float = d.length() - d.normalized().dot(dir) * 20.0
		if score < best_score:
			best_score = score
			best = k
	_set_cursor(best)


## Takes the node under the cursor. Returns what R38Tree.activate answered.
func buy() -> StringName:
	if screen == null or ckey == &"":
		return &"none"
	var purse0: int = Inventory.ichor()
	last_result = R38Tree.activate(ckey)
	screen.last_result = last_result
	screen._spent(purse0)  # the log and the Ichor beam (SkillTreeScreen's own bookkeeping)
	match last_result:
		&"bought", &"set":
			if R38Tree.is_bought_node(ckey):
				SoundCues.play_id(screen.get_tree(), &"buy_unlock")
			else:
				SoundCues.play_id(screen.get_tree(), SoundCues.tier_up_event(int(R35Tree.TIER_OF[R38Tree.id_of(ckey)])))
			_restart_clip()
		&"short", &"locked":
			SoundCues.play_id(screen.get_tree(), &"cant_afford")
			_why_at_ms = Time.get_ticks_msec()  # R61F: the line under the page lights (it says why)
		&"none":
			if grey(ckey) or R38Tree.state(ckey) != &"owned":
				_why_at_ms = Time.get_ticks_msec()  # R61F: a found power not found yet, a weapon not his
		&"equipped", &"unequipped":  # Run 48 W: a GEAR page item went on / came off
			SoundCues.play_id(screen.get_tree(), &"equip")
	screen._cache.clear()
	refresh()
	return last_result


func handle(event: InputEvent) -> bool:
	var k: InputEventKey = event as InputEventKey
	if k != null and k.pressed and not k.echo:
		match k.physical_keycode:
			KEY_TAB, KEY_ESCAPE:
				screen.close()
			KEY_LEFT, KEY_A:
				move_cursor(Vector2.LEFT)
			KEY_RIGHT, KEY_D:
				move_cursor(Vector2.RIGHT)
			KEY_UP, KEY_W:
				move_cursor(Vector2.UP)
			KEY_DOWN, KEY_S:
				move_cursor(Vector2.DOWN)
			KEY_Q, KEY_PAGEUP:
				switch_weapon(-1)
			KEY_E, KEY_PAGEDOWN:
				switch_weapon(1)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				buy()
		return true
	var mm: InputEventMouseMotion = event as InputEventMouseMotion
	if mm != null:
		var id: StringName = node_at(mm.position)
		if id != &"":
			_set_cursor(id)
		return true
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb != null:
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var ti: int = tab_at(mb.position)
			if ti >= 0:
				set_page(R38Tree.PAGES[ti])
				return true
			var hit: StringName = node_at(mb.position)
			if hit != &"":
				_set_cursor(hit)
				buy()
			elif test_button_at(mb.position) != &"":
				press_test(test_button_at(mb.position))
		return true
	var jm: InputEventJoypadMotion = event as InputEventJoypadMotion
	if jm != null:
		if jm.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:  # a flick of the left stick moves the cursor once, like the d-pad
			var dir: Vector2 = Vector2(signf(jm.axis_value), 0.0) if jm.axis == JOY_AXIS_LEFT_X else Vector2(0.0, signf(jm.axis_value))
			if absf(jm.axis_value) < STICK_OFF:
				_stick_armed = true
			elif absf(jm.axis_value) > STICK_ON and _stick_armed:
				_stick_armed = false
				move_cursor(dir)
		return true
	var jb: InputEventJoypadButton = event as InputEventJoypadButton
	if jb != null and jb.pressed:
		match jb.button_index:
			JOY_BUTTON_A:
				buy()
			JOY_BUTTON_B, JOY_BUTTON_START, JOY_BUTTON_BACK:
				screen.close()
			JOY_BUTTON_DPAD_UP:
				move_cursor(Vector2.UP)
			JOY_BUTTON_DPAD_DOWN:
				move_cursor(Vector2.DOWN)
			JOY_BUTTON_DPAD_LEFT:
				move_cursor(Vector2.LEFT)
			JOY_BUTTON_DPAD_RIGHT:
				move_cursor(Vector2.RIGHT)
			JOY_BUTTON_LEFT_SHOULDER:
				switch_weapon(-1)
			JOY_BUTTON_RIGHT_SHOULDER:
				switch_weapon(1)
		return true
	return false
