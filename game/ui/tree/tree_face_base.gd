class_name TreeFaceBase
extends Control
## Run 35 lane U, item 1: the face of the new Tab (model: R35Tree; mock: docs/goal35/ui/skill_tree_mock_a.png, fresh-eyes answers: docs/goal35/ui/FRESH_EYES.md).
## One tree for the weapon in hand drawn on a plain screen: the weapons he can take across the top (the one in hand lifted and framed), the Ichor purse in the corner,
## the trunk and the fork in the middle (owned = a bright plate, buyable = a dark plate in a ring with its price, locked = a dark plate), the hover card on the right
## (its name and a before / after pair of the real effect), the movement powers he has as one row of icons at the bottom. Words on the whole screen: the key letters, the
## purse, the price digits of what he can take now, the hover's item name, and TEST in test mode: at most `r35u.tree_max_words` (12); `words()` lists what is drawn.
## Native size, whole pixels, no scaling: discs are drawn by a pixel rule into cached images; the only "fade" is an ordered dither. Gold stays parry-only (prices are cream / brass),
## crimson stays danger.
## SkillTreeScreen opens and closes the book (pause, input lock, `closed`) and hands drawing and every key to this face while R38Tree.active() (Run 45 W: this is the shared base of the book's face; R38TreeFace overrides the drawing and the keys).

const W: float = 640.0
const H: float = 360.0
const AT: Dictionary[StringName, Vector2] = {
	&"t1": Vector2(86, 176), &"t2": Vector2(166, 176), &"t3": Vector2(246, 176),
	&"a4": Vector2(330, 112), &"a8": Vector2(432, 112), &"b4": Vector2(330, 240), &"b8": Vector2(432, 240),
}
const CARD: Rect2 = Rect2(470, 100, 156, 160)
const PV: Vector2 = Vector2(64, 64)  ## one picture of the pair
const MOVE_Y: float = 326.0
const STRIP_X: float = 258.0
const STRIP_DX: float = 40.0

const STICK_ON: float = 0.6  ## a flick past this moves the cursor once; it must come back under STICK_OFF before the next
const STICK_OFF: float = 0.3

static var _discs: Dictionary = {}
var _stick_armed: bool = true

var screen: SkillTreeScreen = null
var weapon: StringName = &"ferrum"
var cursor: StringName = &"t2"
var last_result: StringName = &""
var drawn_words: Array[String] = []  ## what the last draw wrote (the word-budget test reads it)
var test_tab: bool = false  ## the TEST chip was drawn (test mode)
var _fresh_now: Dictionary = {}  ## the powers earned since the last open: their icons are marked once


func attach(s: SkillTreeScreen) -> void:
	screen = s
	name = "TreeFaceBase"
	size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = false


# ------------------------------------------------------------------ open / close
func show_now() -> void:
	weapon = R35Tree.page_of(Loadout.weapon)
	cursor = _first_wanted()
	_fresh_now = R35Tree.fresh.duplicate()
	R35Tree.fresh.clear()
	visible = true
	queue_redraw()


func hide_now() -> void:
	visible = false


func refresh() -> void:
	queue_redraw()


## The first node worth looking at: the one he can take now, else the last one he owns.
func _first_wanted() -> StringName:
	var last_owned: StringName = &"t1"
	for n: Dictionary in R35Tree.nodes(weapon):
		var st: StringName = R35Tree.state(weapon, n["id"])
		if st == &"buyable" or st == &"short":
			return n["id"]
		if st == &"owned":
			last_owned = n["id"]
	return last_owned


func node_pos(id: StringName) -> Vector2:
	return AT[id]


func node_radius(id: StringName) -> int:
	if id == &"t1":
		return 18
	return 19 if id == &"a8" or id == &"b8" else 15


func node_rect(id: StringName) -> Rect2:
	var r: float = float(node_radius(id) + 4)
	return Rect2(AT[id] - Vector2(r, r), Vector2(r, r) * 2.0)


func node_at(p: Vector2) -> StringName:
	for id: StringName in R35Tree.IDS:
		if node_rect(id).has_point(p):
			return id
	return &""


## Weapon slot i of the strip (the ones he can take in hand).
func strip_rect(i: int) -> Rect2:
	return Rect2(STRIP_X + float(i) * STRIP_DX - 2.0, 12.0, 32.0, 32.0)


func test_rect() -> Rect2:
	return Rect2(14, 18, 36, 15)


# ------------------------------------------------------------------ drawing
func words() -> Array[String]:
	return drawn_words


func _t(at: Vector2, s: String, col: Color) -> void:
	drawn_words.append(s)
	UiStyle.text(self, at, s, col)


## A disc by the pixel rule (a pixel is in when its centre is within r of the corner (r+1, r+1)); `ring` px of `line` inside the edge. Cached.
static func disc_tex(r: int, fill: Color, line: Color, ring: int) -> Texture2D:
	var key: String = "%d:%s:%s:%d" % [r, fill.to_html(false), line.to_html(false), ring]
	if _discs.has(key):
		return _discs[key] as Texture2D
	var n: int = 2 * r + 2
	var img: Image = Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y: int in n:
		for x: int in n:
			var d: float = Vector2(float(x) + 0.5 - float(r + 1), float(y) + 0.5 - float(r + 1)).length()
			if d <= float(r):
				img.set_pixel(x, y, line if (ring > 0 and d > float(r - ring)) else fill)
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_discs[key] = tex
	return tex


func _disc(c: Vector2, r: int, fill: Color, line: Color, ring: int) -> void:
	draw_texture(disc_tex(r, fill, line, ring), c - Vector2(float(r + 1), float(r + 1)))


func _draw() -> void:
	if screen == null or not visible:
		return
	drawn_words.clear()
	test_tab = false
	draw_rect(Rect2(0, 0, W, H), UiStyle.NIGHT)
	draw_rect(Rect2(3, 3, W - 6, H - 6), UiStyle.CLOTH, false)
	draw_rect(Rect2(5, 5, W - 10, H - 10), UiStyle.DUSK, false)
	_draw_top()
	_draw_tree()
	_draw_card()
	_draw_moves()


func _draw_top() -> void:
	var ws: Array[StringName] = R35Tree.weapons()
	var x0: float = STRIP_X - float(ws.size() - 3) * STRIP_DX * 0.5  # centred whatever the count
	for i: int in ws.size():
		var w: StringName = ws[i]
		var on: bool = w == weapon
		var x: float = x0 + float(i) * STRIP_DX
		var ic: Texture2D = _weapon_icon(w)
		if on:
			draw_rect(Rect2(x - 2.0, 12.0, 32.0, 32.0), UiStyle.DIM)
			draw_rect(Rect2(x, 14.0, 28.0, 28.0), UiStyle.CLOTH)
			draw_rect(Rect2(x, 14.0, 28.0, 28.0), UiStyle.CREAM, false)
			draw_rect(Rect2(x + 1.0, 15.0, 26.0, 26.0), UiStyle.CREAM, false)
			if ic != null:
				draw_texture(ic, Vector2(x + 6.0, 20.0))
		else:
			draw_rect(Rect2(x, 17.0, 28.0, 28.0), UiStyle.NIGHT)
			draw_rect(Rect2(x, 17.0, 28.0, 28.0), UiStyle.CLOTH, false)
			if ic != null:
				draw_texture(ic, Vector2(x + 6.0, 23.0), Color(0.34, 0.32, 0.46))
	if ws.size() > 1:  # Q / E (the pad's bumpers), each with a small arrow: "the one beside it"
		var lg: String = "LB" if InputPrompts.pad() else "Q"
		var rg: String = "RB" if InputPrompts.pad() else "E"
		var lw: float = maxf(float(UiStyle.width(lg) + 8), 15.0)
		var lx: float = x0 - 22.0 - lw
		_chip(Vector2(lx, 20.0), lg, lw)
		_arrow(Vector2(lx - 9.0, 23.0), true)
		var rx: float = x0 + float(ws.size()) * STRIP_DX - 8.0 + 8.0
		_chip(Vector2(rx, 20.0), rg, maxf(float(UiStyle.width(rg) + 8), 15.0))
		_arrow(Vector2(rx + maxf(float(UiStyle.width(rg) + 8), 15.0) + 3.0, 23.0), false)
	if Kit.has(&"ichor") or Loadout.test_mode:  # the purse: the shard and one number
		var ich: Texture2D = HeroHud.brass_tex(UiStyle.kit("ichor_icon"))
		var s: String = str(Inventory.ichor())
		var sx: float = 600.0 - float(UiStyle.width(s))
		if ich != null:
			draw_texture(ich, Vector2(sx - 11.0, 22.0))
		_t(Vector2(sx, 21.0), s, UiStyle.CREAM)


func _chip(at: Vector2, g: String, w: float) -> void:
	draw_rect(Rect2(at, Vector2(w, 15.0)), UiStyle.DUSK)
	draw_rect(Rect2(at, Vector2(w, 15.0)), UiStyle.DIM, false)
	_t(at + Vector2(4.0, 3.0), g, UiStyle.CREAM)


func _arrow(at: Vector2, left: bool) -> void:
	var rows: Array[String] = ["#...", "##..", "###.", "####", "###.", "##..", "#..."]
	if left:
		rows = ["...#", "..##", ".###", "####", ".###", "..##", "...#"]
	for j: int in rows.size():
		for i: int in 4:
			if rows[j][i] == "#":
				draw_rect(Rect2(at + Vector2(float(i), float(j)), Vector2(1, 1)), UiStyle.SOFT)


func _weapon_icon(w: StringName) -> Texture2D:
	return R35Hud.weapon_icon(w)


func _draw_tree() -> void:
	# the lines first (under the nodes): lit between two owned nodes, steel into a node he can take, dark beyond
	for id: StringName in R35Tree.IDS:
		var prev: StringName = R35Tree.PREV.get(id, &"") as StringName
		if prev == &"":
			continue
		var a: StringName = R35Tree.state(weapon, prev)
		var b: StringName = R35Tree.state(weapon, id)
		var col: Color = UiStyle.CLOTH
		if a == &"owned" and b == &"owned":
			col = UiStyle.CREAM
		elif a == &"owned" and (b == &"buyable" or b == &"short"):
			col = UiStyle.SOFT
		_link(AT[prev], AT[id], node_radius(prev), node_radius(id), col)
	for id: StringName in R35Tree.IDS:
		_draw_node(id)


## An orthogonal link, 2 px thick: along the row, then up or down at the middle, then along the row (the fork).
func _link(p0: Vector2, p1: Vector2, r0: int, r1: int, col: Color) -> void:
	var x0: float = p0.x + float(r0) + 3.0
	var x1: float = p1.x - float(r1) - 3.0
	if absf(p0.y - p1.y) < 1.0:
		draw_rect(Rect2(x0, p0.y - 1.0, x1 - x0, 2.0), col)
		return
	var mx: float = floorf((x0 + x1) * 0.5)
	draw_rect(Rect2(x0, p0.y - 1.0, mx - x0 + 1.0, 2.0), col)
	draw_rect(Rect2(mx, minf(p0.y, p1.y) - 1.0, 2.0, absf(p1.y - p0.y) + 2.0), col)
	draw_rect(Rect2(mx, p1.y - 1.0, x1 - mx, 2.0), col)


func _draw_node(id: StringName) -> void:
	var n: Dictionary = R35Tree.node(weapon, id)
	var st: StringName = R35Tree.state(weapon, id)
	var c: Vector2 = AT[id]
	var r: int = node_radius(id)
	var tint: Color = Color(1, 1, 1)
	match st:
		&"owned":
			_disc(c, r + 3, Color(0, 0, 0, 0), UiStyle.DIM, 1)
			_disc(c, r, UiStyle.SOFT, UiStyle.CREAM, 2)  # lit: a bright plate
		&"buyable", &"short":
			_disc(c, r + 3, Color(0, 0, 0, 0), UiStyle.SOFT if st == &"buyable" else UiStyle.DIM, 1)
			_disc(c, r, UiStyle.DUSK, UiStyle.CREAM if st == &"buyable" else UiStyle.DIM, 2)
			tint = Color(0.8, 0.8, 0.84) if st == &"buyable" else Color(0.5, 0.48, 0.6)
		_:
			_disc(c, r, UiStyle.INK, UiStyle.CLOTH, 1)
			tint = Color(0.26, 0.25, 0.34)
	var ic: Texture2D = UiStyle.tex(String(n["icon"])) if String(n["icon"]) != "" else _weapon_icon(weapon)
	if ic != null:
		draw_texture(ic, c - Vector2(floorf(float(ic.get_width()) * 0.5), floorf(float(ic.get_height()) * 0.5)), tint)
	if id == cursor:  # the focus: a thin ring round the node (keys and pad; the mouse sits on it anyway)
		_disc(c, r + 6, Color(0, 0, 0, 0), UiStyle.CREAM, 1)
	if st == &"buyable" or st == &"short":  # what it costs: the shard and one digit under it
		var cost: int = R35Tree.cost(weapon, id)
		var s: String = str(cost)
		var sh: Texture2D = HeroHud.brass_tex(UiStyle.kit("ichor_icon"))
		var tw: int = UiStyle.width(s)
		var total: int = 7 + 2 + tw
		var x0: float = c.x - floorf(float(total) * 0.5)
		var y0: float = c.y + float(r) + 8.0
		if sh != null:
			draw_texture(sh, Vector2(x0, y0))
		_t(Vector2(x0 + 9.0, y0 - 1.0), s, UiStyle.CREAM if st == &"buyable" else UiStyle.DIM)


func _draw_card() -> void:
	if cursor == &"":
		return
	var n: Dictionary = R35Tree.node(weapon, cursor)
	draw_rect(CARD, UiStyle.NIGHT)
	draw_rect(CARD, UiStyle.DIM, false)
	draw_rect(Rect2(CARD.position + Vector2(1, 1), CARD.size - Vector2(2, 2)), UiStyle.DUSK, false)
	_t(CARD.position + Vector2(8, 7), String(n["name"]), UiStyle.CREAM)
	var y: float = CARD.position.y + 26.0
	var before_t: int = R35Tree.before_tier(weapon, cursor)
	var after_t: int = int(R35Tree.TIER_OF[cursor])
	for i: int in 2:
		var r: Rect2 = pv_rect(i)
		draw_rect(r.grow(1.0), UiStyle.CLOTH, false)
		draw_texture(picture(weapon, before_t if i == 0 else after_t, "" if i == 0 else String(n["icon"]) if String(n["path"]) != "" else ""), r.position)
	var ax: float = CARD.position.x + 8.0 + PV.x + 1.0  # the arrow between the pair: a shape, not a word
	var ay: float = y + PV.y * 0.5 - 4.0
	var rows: Array[String] = ["...#...", "....#..", ".....#.", "#######", ".....#.", "....#..", "...#..."]
	for j: int in rows.size():
		for i2: int in 7:
			if rows[j][i2] == "#":
				draw_rect(Rect2(ax - 1.0 + float(i2), ay + 1.0 + float(j), 1, 1), UiStyle.CREAM)


func pv_rect(i: int) -> Rect2:
	return Rect2(CARD.position + Vector2(8.0 + float(i) * (PV.x + 8.0), 26.0), PV)


func _draw_moves() -> void:
	var rows: Array[Dictionary] = []
	for p: Dictionary in SimpleTab.powers(screen.hero):
		if String(p["id"]) in ["attack", "special"]:
			continue
		rows.append(p)
	if rows.is_empty():
		return
	draw_rect(Rect2(150, MOVE_Y - 14.0, 340, 1), UiStyle.CLOTH)
	var total: float = float(rows.size()) * 16.0 + float(rows.size() - 1) * 14.0
	var x: float = 320.0 - total * 0.5
	for p: Dictionary in rows:
		var ipath: String = R35Tree.power_icon(String(p["id"]), String(p["icon"]))
		var ic: Texture2D = UiStyle.tex(ipath) if ipath != "" else null
		var fresh: bool = _fresh_now.has(StringName(String(p["id"])))
		if ic != null:
			draw_texture(ic, Vector2(x, MOVE_Y - (2.0 if fresh else 0.0)))
		if fresh:  # earned since the last look: lifted 2 px with a bar under it (a shape, not a word)
			draw_rect(Rect2(x, MOVE_Y + 17.0, 16.0, 1.0), UiStyle.CREAM)
		x += 30.0


# ------------------------------------------------------------------ the before / after pair
## One picture of weapon `w` at tier `t` (64 x 64, drawn by a pixel rule from the tier's own numbers and colours, cached): the weapon's mark (a swing, a bolt, an arrow) that is
## bigger and thicker with the reach and damage, in the colours the tier wears, with a rim of light from tier 4 and sparks from tier 6; a damage bar under it; on a fork's
## node the path's own picture in the corner. Never a sentence. The real effect sheets were tried (stills in proofs/r35/u/tree_a/strip_*): aimed arcs framed badly and read as dots.
static var _pics: Dictionary = {}


static func picture(w: StringName, t: int, path_icon: String = "") -> Texture2D:
	var key: String = "%s:%d:%s" % [w, t, path_icon]
	if _pics.has(key):
		return _pics[key] as Texture2D
	var info: Dictionary = TierPreview.info(w, t)
	var cols: Array = TierPreview.usable_colours(w, t)  # the tier's colours without gold and brown: gold means parry only (tier 8 wears Ichor gold)
	if cols.size() < 2:
		cols = (UiStyle.HP_RAMP if w == &"ferrum" else (UiStyle.SKY_RAMP if w == &"sagitta" else UiStyle.MANA_RAMP)).duplicate()
	var dark: Color = UiStyle.DUSK
	var mid: Color = UiStyle.SOFT
	var hi: Color = UiStyle.CREAM
	if cols.size() >= 3:
		dark = cols[0] as Color
		mid = cols[cols.size() / 2] as Color
		hi = cols[cols.size() - 1] as Color
	elif cols.size() == 2:
		mid = cols[0] as Color
		hi = cols[1] as Color
	var dmg: float = float(info["dmg"])
	var reach: float = float(info["reach"])
	var img: Image = Image.create(int(PV.x), int(PV.y), false, Image.FORMAT_RGBA8)
	img.fill(UiStyle.INK)
	match w:
		&"arcanum":  # a bolt: a core, a ring, light round it from tier 4, sparks from tier 6
			var cx: float = 30.0
			var cy: float = 24.0
			var r: float = 3.5 + (dmg - 1.0) * 5.0
			for y: int in 64:
				for x: int in 64:
					var d: float = Vector2(float(x) + 0.5 - cx, float(y) + 0.5 - cy).length()
					if d <= r:
						img.set_pixel(x, y, hi if d <= r * 0.45 else mid)
					elif d <= r + 1.0:
						img.set_pixel(x, y, dark)
					elif bool(info["glow"]) and d <= r + 4.0 and (x + y) % 2 == 0:
						img.set_pixel(x, y, dark)
			if bool(info["sparks"]):
				for o: Vector2 in [Vector2(-9, -7), Vector2(10, -5), Vector2(8, 9), Vector2(-8, 8)]:
					img.set_pixel(int(cx + o.x), int(cy + o.y), hi)
		&"sagitta":  # an arrow: a shaft thicker with damage, a head, fletching, light from tier 4
			var th: int = 1 + roundi((dmg - 1.0) * 2.0)
			var y0: int = 24 - th / 2
			if bool(info["glow"]):
				for x: int in range(8, 56):
					for gy: int in range(y0 - 3, y0 + th + 3):
						if (x + gy) % 2 == 0 and (gy < y0 or gy >= y0 + th):
							img.set_pixel(x, gy, dark)
			for x: int in range(10, 50):
				for k: int in th:
					img.set_pixel(x, y0 + k, mid if k < th - 1 or th == 1 else hi)
			for k: int in 6:  # the head
				for j: int in range(-k, k + 1):
					img.set_pixel(50 + (5 - k), 24 + j, hi)
			for k: int in 3:  # the fletching
				img.set_pixel(10 + k, y0 - 2 - k, mid)
				img.set_pixel(10 + k, y0 + th + 1 + k, mid)
			if bool(info["sparks"]):
				for o: Vector2 in [Vector2(20, -9), Vector2(34, 9), Vector2(44, -8)]:
					img.set_pixel(int(o.x), int(24 + o.y), hi)
		_:  # the sword's swing: a crescent whose reach and thickness grow with the tier
			var r2: float = 20.0 * reach
			var th2: float = 2.0 + (dmg - 1.0) * 8.0
			var cx2: float = 24.0
			var cy2: float = 30.0
			for y: int in 64:
				for x: int in 64:
					var d1: float = Vector2(float(x) + 0.5 - cx2, float(y) + 0.5 - cy2).length()
					var d2: float = Vector2(float(x) + 0.5 - (cx2 - th2), float(y) + 0.5 - (cy2 - th2 * 0.6)).length()
					if d1 <= r2 and d2 > r2 and x >= int(cx2):
						img.set_pixel(x, y, hi if d1 > r2 - 1.5 else (mid if d1 > r2 - th2 * 0.6 else dark))
			if bool(info["sparks"]):
				for o: Vector2 in [Vector2(26, -22), Vector2(31, -12), Vector2(18, -26)]:
					img.set_pixel(int(cx2 + o.x), int(cy2 + o.y), hi)
	# the damage bar: its fill is the damage factor over 2.0 (the top tier)
	for x: int in range(8, 56):
		img.set_pixel(x, 50, UiStyle.CLOTH)
		img.set_pixel(x, 51, UiStyle.CLOTH)
		img.set_pixel(x, 52, UiStyle.CLOTH)
	var fill: int = clampi(roundi(48.0 * dmg / 2.0), 1, 48)
	for x: int in fill:
		for y: int in range(50, 53):
			img.set_pixel(8 + x, y, mid if y < 52 else dark)
	if path_icon != "":  # the fork's own picture in the corner
		var it: Texture2D = UiStyle.tex(path_icon)
		if it != null:
			var src: Image = it.get_image()
			for yy: int in src.get_height():
				for xx: int in src.get_width():
					if src.get_pixel(xx, yy).a > 0.0:
						img.set_pixel(3 + xx, 3 + yy, src.get_pixel(xx, yy))
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_pics[key] = tex
	return tex


# ------------------------------------------------------------------ input
func move_cursor(dir: Vector2) -> void:
	var here: Vector2 = AT[cursor]
	var best: StringName = cursor
	var best_score: float = INF
	for id: StringName in R35Tree.IDS:
		if id == cursor:
			continue
		var d: Vector2 = AT[id] - here
		if d.length() < 1.0 or d.normalized().dot(dir) < 0.45:
			continue
		var score: float = d.length() - d.normalized().dot(dir) * 20.0
		if score < best_score:
			best_score = score
			best = id
	if best != cursor:
		cursor = best
		refresh()


func switch_weapon(step: int) -> void:
	var ws: Array[StringName] = R35Tree.weapons()
	if ws.size() < 2:
		return
	var at: int = maxi(0, ws.find(weapon))
	var to: StringName = ws[posmod(at + step, ws.size())]
	if screen != null and screen.hero != null and screen.hero.combat != null:
		screen.hero.combat.select_weapon(to)  # the tree is the weapon in hand: switching here switches the hand
	Loadout.set_value("weapon", to)
	weapon = to
	cursor = _first_wanted()
	refresh()


## Takes the node under the cursor. Returns what R35Tree.activate answered.
func buy() -> StringName:
	if screen == null or cursor == &"":
		return &"none"
	var purse0: int = Inventory.ichor()
	last_result = R35Tree.activate(weapon, cursor)
	screen.last_result = last_result
	screen._spent(purse0)  # the log and the Ichor beam (SkillTreeScreen's own bookkeeping)
	match last_result:
		&"bought", &"set":
			SoundCues.play_id(screen.get_tree(), SoundCues.tier_up_event(int(R35Tree.TIER_OF[cursor])))
		&"short", &"locked":
			SoundCues.play_id(screen.get_tree(), &"cant_afford")
	screen._cache.clear()
	refresh()
	return last_result


## Keys, the mouse and the pad while the tree is open. True when the event was used.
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
		if id != &"" and id != cursor:
			cursor = id
			refresh()
		return true
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb != null and mb.pressed:
		if mb.button_index == MOUSE_BUTTON_LEFT:
			var hit: StringName = node_at(mb.position)
			if hit != &"":
				cursor = hit
				buy()
			else:
				var ws: Array[StringName] = R35Tree.weapons()
				for i: int in ws.size():
					if ws[i] != weapon and _strip_hit(i, mb.position, ws.size()):
						switch_weapon(i - ws.find(weapon))
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			switch_weapon(-1)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			switch_weapon(1)
		return true
	var jm: InputEventJoypadMotion = event as InputEventJoypadMotion
	if jm != null:  # Run 35 U item 8: a stick flick moves the cursor once, like the d-pad (the left or the right stick)
		if jm.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y]:
			var dir: Vector2 = Vector2.ZERO
			if jm.axis == JOY_AXIS_LEFT_X or jm.axis == JOY_AXIS_RIGHT_X:
				dir = Vector2(signf(jm.axis_value), 0.0)
			else:
				dir = Vector2(0.0, signf(jm.axis_value))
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


func _strip_hit(i: int, p: Vector2, count: int) -> bool:
	var x0: float = STRIP_X - float(count - 3) * STRIP_DX * 0.5
	return Rect2(x0 + float(i) * STRIP_DX - 2.0, 12.0, 32.0, 36.0).has_point(p)
