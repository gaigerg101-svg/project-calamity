class_name GrimoireTips
extends Control
## Run 14 lane C (GG, 11 Nov: the Grimoire "looks good"; add help without going overboard: "one general explainer of how the skill tree and upgrades work,
## visual and easy; one short explainer per upgrade ... on a hover of about 1 second, or a small i icon"; his trackpad makes right-click hard).
##   * the small "i" at the top (SkillTreeScreen.explainer_rect): a LEFT click opens four picture panels; a click turns the page, the last click or Esc closes.
##   * a tooltip per upgrade: rest the pointer on it for HOVER_F frames, or left-click the small "i" on its corner. One line of what it does, its number,
##     and when it is useful. It goes away when the pointer leaves, on a click or on Esc.
## Everything here is left-click or hover. (Run 22 B1: the F2 SKILLS > GRIMOIRE TIPS row and its OFF side are retired, GG 13 Nov.)

const HOVER_F: int = 55  ## about 1 second of rest at 60 fps
const CARD: Rect2 = Rect2(110, 62, 420, 236)
const PIC: Rect2 = Rect2(130, 96, 380, 110)
const TIP_W: float = 164.0
const TREE_RIGHT: float = 350.0  ## the upgrades end here; the gear panel starts
const I_SIZE: Vector2 = Vector2(9.0, 9.0)
const PANELS: Array[Array] = [
	["1. ICHOR", "ENEMIES DROP ICHOR: SPEND IT HERE (THE PURSE, TOP RIGHT). ICHOR YOU EARN ALSO FILLS YOUR LEVEL: EACH ONE GIVES A LITTLE HEALTH, MANA OR DAMAGE. L SHOWS THEM."],
	["2. THE TREE", "EACH WEAPON HAS A TREE. BUY AN UPGRADE AND THE ONES HANGING FROM IT OPEN. GOLD EDGE: YOURS. A PRICE: FOR SALE. PADLOCK: BUY THE ONE BEFORE IT."],
	["3. GEAR", "THE RIGHT SIDE IS WHAT HE WEARS. CLICK AN ITEM TO WEAR IT OR BUY IT. A GOLD FRAME MEANS HE IS WEARING IT."],
	["4. WEAPON TIERS", "A WEAPON GROWS STRONGER IN TIERS AND CHANGES COLOUR AS IT CLIMBS. POINT AT A TIER TO SEE ITS DAMAGE AND COLOUR BEFORE YOU BUY IT."],
]

var screen: SkillTreeScreen


## The three lines of an upgrade's tooltip: what it does, its number ("" when it has none), when it is useful ("" when unknown).
static func lines(n: Dictionary) -> Array[String]:
	if n.is_empty():
		return ["", "", ""]
	var what: String = GrimoireHelp.what(n, String(n.get("text", n.get("name", ""))))
	var cut: int = what.find(". ")
	if cut > 0:
		what = what.substr(0, cut + 1)  # one line: its first sentence
	var num: String = ""
	if n.get("kind", &"") == &"snode":
		var nl: Array[String] = SkillNumbers.lines(n["sid"])
		if not nl.is_empty():
			num = "  ".join(nl)
	elif n.get("kind", &"") == &"tier" and TierPreview.on() and StringName(str(n.get("weapon", ""))) != &"":  # Run 22 B: a tier pip says its numbers now > at the tier
		var tl: PackedStringArray = []
		for tline: Array in TierPreview.lines(StringName(str(n["weapon"])), int(n["tier"])):
			tl.append(String(tline[0]))
		num = "  ".join(tl)
	elif n.get("kind", &"") == &"gitem":
		var parts: PackedStringArray = []
		for sl: Array in GearPanel.stat_lines(n["item"]):
			parts.append(String(sl[0]))
		num = "  ".join(parts)
	if num == "" and n.has("cost") and int(n["cost"]) > 0:
		num = "COSTS %d ICHOR" % int(n["cost"])
	return [what, num, GrimoireHelp.why(n)]


## Where the tooltip of the node at `r` goes: beside it, on the screen, never over the node itself.
static func tip_rect(r: Rect2, h: float) -> Rect2:
	var y: float = clampf(r.position.y - 4.0, 6.0, 354.0 - h)
	if r.position.x >= TREE_RIGHT:  # a gear item: the tooltip goes left of it, over the tree, never over the gear
		return Rect2(maxf(r.position.x - TIP_W - 6.0, 6.0), y, TIP_W, h) if r.position.x - TIP_W - 6.0 >= 6.0 else Rect2(r.end.x + 6.0, y, TIP_W, h)
	if r.end.x + 6.0 + TIP_W <= TREE_RIGHT:  # an upgrade with room on its right inside the tree
		return Rect2(r.end.x + 6.0, y, TIP_W, h)
	if r.position.x - 6.0 - TIP_W >= 6.0:  # room on its left
		return Rect2(r.position.x - 6.0 - TIP_W, y, TIP_W, h)
	var x: float = clampf(r.position.x, 6.0, TREE_RIGHT - TIP_W)  # neither: under it (or over it), still inside the tree
	var below: float = r.end.y + 5.0
	return Rect2(x, below if below + h < 340.0 else r.position.y - h - 5.0, TIP_W, h)


## The nearest place to the node where the tooltip covers nothing: no upgrade, no heading row, no gear, no header or footer. Falls back to tip_rect.
func free_rect(r: Rect2, h: float) -> Rect2:
	var taken: Array[Rect2] = [Rect2(TREE_RIGHT, 0.0, 640.0 - TREE_RIGHT, 360.0), Rect2(0.0, 0.0, 640.0, 86.0), Rect2(0.0, 338.0, 640.0, 22.0)]  # the gear, the header and the tier row, the footer
	for n: Dictionary in screen.nodes():
		if n.has("rect"):
			taken.append((n["rect"] as Rect2).grow(2.0))
	var best: Rect2 = Rect2()
	var best_d: float = INF
	var y: float = 38.0
	while y + h <= 338.0:
		var x: float = 12.0
		while x + TIP_W <= TREE_RIGHT:
			var c: Rect2 = Rect2(x, y, TIP_W, h)
			var ok: bool = true
			for t: Rect2 in taken:
				if t.intersects(c):
					ok = false
					break
			if ok:
				var d: float = c.get_center().distance_squared_to(r.get_center())
				if d < best_d:
					best_d = d
					best = c
			x += 6.0
		y += 4.0
	return best if best_d < INF else GrimoireTips.tip_rect(r, h)


func _draw() -> void:
	if screen == null or not screen.is_open:
		return
	_draw_i(screen.explainer_rect(), screen.hover_explainer or screen.explainer_step >= 0)
	var cur: Dictionary = screen.current_node()
	if screen.explainer_step < 0 and screen.guide_step < 0 and not cur.is_empty() and screen.tip_able(cur) and cur.get("kind", &"") != &"tier":  # a tier pip is too small for the i: hover
		_draw_i(screen.tip_i_rect(cur), screen.tip_id == cur["id"])
	_level_tag()
	if screen.levels_open:
		_levels()
	elif screen.explainer_step >= 0:
		_explainer()
	elif screen.tip_id != &"":
		_tooltip(screen.node_of(screen.tip_id))


## Run 22 B (lead): the "LV n" tag in the header (a click, or L, opens the table of what each level gave). Hidden with F2 R22 LEVELS off.
func _level_tag() -> void:
	if not Loadout.levels_on():
		return
	var r: Rect2 = screen.levels_rect()
	var hue: Array = EyeTrail.opal_at(Engine.get_physics_frames())
	var hot: bool = screen.levels_open
	draw_rect(r, UiStyle.INK)
	draw_rect(r.grow(-1.0), UiStyle.CREAM if hot else UiStyle.CLOTH)
	UiStyle.text(self, Vector2(r.position.x + 3.0, r.position.y + 3.0), "LV %d" % Loadout.level(), UiStyle.INK if hot else (hue[1] as Color), false)


## The rows of the level table: {level, text (the reward words), xp (the Ichor earned in total to reach it), state: done | now | next | later}.
static func level_rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var lv: int = Loadout.level()
	var ring2: bool = Loadout.ring2_on()
	for n: int in range(1, Levels.max_level() + 1):
		var text: String = "START" if n == 1 else Levels.card(n, ring2).get_slice(": ", 1)
		out.append({"level": n, "text": text, "xp": Levels.xp_at(n), "state": &"now" if n == lv else (&"done" if n < lv else (&"next" if n == lv + 1 else &"later"))})
	return out


const LEVEL_CARD: Rect2 = Rect2(110, 62, 420, 220)


func _levels() -> void:
	for y: int in range(0, 360, 2):  # the page behind steps back: a checker of ink
		for x: int in range(y / 2 % 2, 640, 2):
			if not LEVEL_CARD.has_point(Vector2(x, y)):
				draw_rect(Rect2(x, y, 1, 1), UiStyle.INK)
	GearPanel.nine(self, GearPanel.kit("panel_dark_9s"), LEVEL_CARD, 8)
	var o: Vector2 = LEVEL_CARD.position
	UiStyle.text(self, o + Vector2(20.0, 14.0), "LEVELS", UiStyle.GOLD)
	var lv: int = Loadout.level()
	var head: String = "LEVEL %d   %d ICHOR EARNED" % [lv, Loadout.xp]
	UiStyle.text_right(self, Vector2(LEVEL_CARD.end.x - 20.0, o.y + 14.0), head, UiStyle.CREAM, false)
	var bar: Rect2 = Rect2(o.x + 20.0, o.y + 30.0, LEVEL_CARD.size.x - 40.0, 5.0)  # the bar towards the next level, in the eye's opal hue
	draw_rect(bar.grow(1.0), UiStyle.INK)
	draw_rect(bar, UiStyle.DUSK)
	var hue: Array = EyeTrail.opal_at(Engine.get_physics_frames())
	draw_rect(Rect2(bar.position, Vector2(floorf(bar.size.x * Loadout.level_progress()), bar.size.y)), hue[1] as Color)
	if lv < Levels.max_level():
		UiStyle.text(self, bar.position + Vector2(0.0, 9.0), "%d MORE ICHOR TO LEVEL %d" % [Levels.xp_at(lv + 1) - Loadout.xp, lv + 1], UiStyle.SOFT, false)
	else:
		UiStyle.text(self, bar.position + Vector2(0.0, 9.0), "THE TOP LEVEL", UiStyle.SOFT, false)
	var rows: Array[Dictionary] = level_rows()
	for i: int in rows.size():
		var r: Dictionary = rows[i]
		var col: int = i / 5
		var x: float = o.x + 20.0 + float(col) * 200.0
		var y: float = o.y + 66.0 + float(i % 5) * 22.0
		var st: StringName = r["state"] as StringName
		var c: Color = UiStyle.CREAM if st == &"done" else (UiStyle.GOLD if st == &"now" else (UiStyle.SOFT if st == &"next" else UiStyle.DIM))
		if st == &"now":
			draw_rect(Rect2(x - 4.0, y - 3.0, 188.0, 15.0), UiStyle.CLOTH)
		UiStyle.text(self, Vector2(x, y), "LV %d" % int(r["level"]), c, false)
		UiStyle.text(self, Vector2(x + 34.0, y), String(r["text"]), c, false)
		UiStyle.text_right(self, Vector2(x + 180.0, y), str(int(r["xp"])), UiStyle.DIM, false)
		if st == &"done" or st == &"now":  # a tick: yours
			draw_rect(Rect2(x - 3.0, y + 4.0, 1.0, 1.0), c)
			draw_rect(Rect2(x - 2.0, y + 5.0, 1.0, 1.0), c)
			draw_rect(Rect2(x - 1.0, y + 4.0, 1.0, 1.0), c)
			draw_rect(Rect2(x, y + 3.0, 1.0, 1.0), c)
	var fy: float = LEVEL_CARD.end.y - 38.0
	for part: String in UiStyle.wrap("EACH LEVEL GIVES ONE SMALL BONUS. THE NUMBER AT THE END OF A ROW IS THE ICHOR YOU EARN IN ALL TO REACH IT.", LEVEL_CARD.size.x - 40.0):
		UiStyle.text(self, Vector2(o.x + 20.0, fy), part, UiStyle.DIM, false)
		fy += float(UiStyle.LINE)
	UiStyle.text_right(self, Vector2(LEVEL_CARD.end.x - 20.0, LEVEL_CARD.end.y - 16.0), "ANY KEY: CLOSE", UiStyle.DIM, false)


func _draw_i(r: Rect2, hot: bool) -> void:
	draw_rect(r, UiStyle.INK)
	draw_rect(r.grow(-1.0), UiStyle.GOLD if hot else UiStyle.CLOTH)
	var cx: float = r.position.x + floorf(r.size.x * 0.5)
	var col: Color = UiStyle.INK if hot else UiStyle.CREAM
	draw_rect(Rect2(cx, r.position.y + 2.0, 1.0, 1.0), col)
	draw_rect(Rect2(cx, r.position.y + 4.0, 1.0, r.size.y - 6.0), col)


func _tooltip(n: Dictionary) -> void:
	if n.is_empty():
		return
	var ls: Array[String] = GrimoireTips.lines(n)
	# Critic b1: "the tooltip repeats the panel below". The info box already says what it does: the tooltip says only the number and when it is good.
	var rows: Array[Array] = [[String(n.get("name", n.get("plate", ""))).to_upper(), UiStyle.GOLD]]
	if ls[1] == "" and ls[2] == "":
		for part: String in UiStyle.wrap(ls[0].to_upper(), TIP_W - 16.0):
			rows.append([part, UiStyle.CREAM])
	if ls[1] != "":
		for part2: String in UiStyle.wrap(ls[1].to_upper(), TIP_W - 16.0):
			rows.append([part2, UiStyle.GOLD_HI])
	if ls[2] != "":
		var first: bool = true
		for part3: String in UiStyle.wrap("GOOD WHEN: " + ls[2].to_upper(), TIP_W - 16.0):
			rows.append([part3, UiStyle.SOFT, first])
			first = false
	var h: float = 14.0 + float(rows.size() * UiStyle.LINE) + 4.0
	var r: Rect2 = free_rect(n["rect"] as Rect2, h)
	draw_rect(r.grow(1.0), UiStyle.INK)
	GearPanel.nine(self, GearPanel.kit("panel_dark_9s"), r, 8)
	var y: float = r.position.y + 8.0
	for row: Array in rows:
		UiStyle.text(self, Vector2(r.position.x + 8.0, y), String(row[0]), row[1] as Color, false)
		y += float(UiStyle.LINE) + (2.0 if row[1] == UiStyle.GOLD else 0.0)


func _explainer() -> void:
	for y: int in range(0, 360, 2):  # the page behind steps back: a checker of ink
		for x: int in range(y / 2 % 2, 640, 2):
			if not CARD.has_point(Vector2(x, y)):
				draw_rect(Rect2(x, y, 1, 1), UiStyle.INK)
	GearPanel.nine(self, GearPanel.kit("panel_dark_9s"), CARD, 8)
	var step: int = screen.explainer_step
	var row: Array = PANELS[step]
	UiStyle.text(self, CARD.position + Vector2(20.0, 14.0), String(row[0]), UiStyle.GOLD)
	for i: int in PANELS.size():  # the page dots
		draw_rect(Rect2(CARD.end.x - 20.0 - float((PANELS.size() - 1 - i) * 9), CARD.position.y + 16.0, 5.0, 5.0), UiStyle.GOLD if i == step else UiStyle.CLOTH)
	draw_rect(PIC, UiStyle.INK)
	draw_rect(PIC.grow(-1.0), UiStyle.NIGHT)
	match step:
		0:
			_pic_ichor()
		1:
			_pic_tree()
		2:
			_pic_gear()
		_:
			_pic_tiers()
	var y2: float = PIC.end.y + 12.0
	for part: String in UiStyle.wrap(String(row[1]), CARD.size.x - 40.0):
		UiStyle.text(self, Vector2(CARD.position.x + 20.0, y2), part, UiStyle.CREAM, false)
		y2 += float(UiStyle.LINE) + 1.0
	UiStyle.text(self, Vector2(CARD.position.x + 20.0, CARD.end.y - 18.0), "CLICK: NEXT" if step < PANELS.size() - 1 else "CLICK: CLOSE", UiStyle.SOFT, false)
	UiStyle.text_right(self, Vector2(CARD.end.x - 20.0, CARD.end.y - 18.0), "ESC: CLOSE", UiStyle.DIM, false)


func _arrow(at: Vector2, col: Color = UiStyle.SOFT) -> void:
	draw_rect(Rect2(at.x, at.y, 14.0, 2.0), col)
	for k: int in 4:
		draw_rect(Rect2(at.x + 13.0 - float(k), at.y - float(k), 2.0, 2.0 + float(k) * 2.0), col)


func _drop(at: Vector2) -> void:
	var t: Texture2D = GearPanel.kit("ichor_icon")
	if t != null:
		draw_texture(t, at)
	else:
		draw_rect(Rect2(at, Vector2(6.0, 8.0)), UiStyle.GOLD)


## Panel 1: a foe, the drops it leaves, the purse they land in.
func _pic_ichor() -> void:
	var o: Vector2 = PIC.position
	var foe: Rect2 = Rect2(o.x + 40.0, o.y + 34.0, 34.0, 44.0)
	draw_rect(foe, UiStyle.CLOTH)  # a hooded shape
	draw_rect(Rect2(foe.position.x + 6.0, foe.position.y - 10.0, 22.0, 12.0), UiStyle.CLOTH)
	draw_rect(Rect2(foe.position.x + 11.0, foe.position.y - 4.0, 4.0, 3.0), UiStyle.WARN)
	draw_rect(Rect2(foe.position.x + 19.0, foe.position.y - 4.0, 4.0, 3.0), UiStyle.WARN)
	draw_rect(Rect2(o.x + 24.0, o.y + 78.0, 66.0, 3.0), UiStyle.DUSK)
	UiStyle.text(self, Vector2(o.x + 34.0, o.y + 88.0), "A FOE FALLS", UiStyle.DIM, false)
	_arrow(Vector2(o.x + 100.0, o.y + 54.0))
	for k: int in 5:
		_drop(Vector2(o.x + 136.0 + float(k) * 13.0, o.y + 58.0 - float([0, 9, 15, 9, 0][k])))
	UiStyle.text(self, Vector2(o.x + 140.0, o.y + 88.0), "ICHOR DROPS", UiStyle.DIM, false)
	_arrow(Vector2(o.x + 218.0, o.y + 54.0))
	var purse: Rect2 = Rect2(o.x + 254.0, o.y + 40.0, 92.0, 28.0)
	GearPanel.nine(self, GearPanel.kit("button_normal_9s"), purse, 4)
	_drop(Vector2(purse.position.x + 10.0, purse.position.y + 9.0))
	UiStyle.text(self, Vector2(purse.position.x + 24.0, purse.position.y + 10.0), "14 ICHOR", UiStyle.GOLD_HI, false)
	UiStyle.text(self, Vector2(o.x + 266.0, o.y + 88.0), "YOUR PURSE", UiStyle.DIM, false)


func _plate(r: Rect2, part: String, label: String, col: Color, gold_edge: bool) -> void:
	GearPanel.nine(self, GearPanel.kit(part), r, 4)
	if gold_edge:
		draw_rect(Rect2(r.position.x + 1.0, r.position.y + 1.0, r.size.x - 2.0, 1.0), UiStyle.GOLD)
		draw_rect(Rect2(r.position.x + 1.0, r.end.y - 2.0, r.size.x - 2.0, 1.0), UiStyle.GOLD)
		draw_rect(Rect2(r.position.x + 1.0, r.position.y + 1.0, 1.0, r.size.y - 2.0), UiStyle.GOLD)
		draw_rect(Rect2(r.end.x - 2.0, r.position.y + 1.0, 1.0, r.size.y - 2.0), UiStyle.GOLD)
	UiStyle.text(self, Vector2(r.position.x + 7.0, r.position.y + floorf((r.size.y - 7.0) * 0.5)), label, col, false)


## Panel 2: three plates in a chain: yours, for sale, locked.
func _pic_tree() -> void:
	var o: Vector2 = PIC.position
	var a: Rect2 = Rect2(o.x + 18.0, o.y + 40.0, 96.0, 20.0)
	var b: Rect2 = Rect2(o.x + 142.0, o.y + 40.0, 96.0, 20.0)
	var c: Rect2 = Rect2(o.x + 266.0, o.y + 40.0, 96.0, 20.0)
	draw_rect(Rect2(a.end.x, a.position.y + 9.0, b.position.x - a.end.x, 2.0), UiStyle.GOLD)
	draw_rect(Rect2(b.end.x, b.position.y + 9.0, c.position.x - b.end.x, 2.0), UiStyle.CLOTH)
	_plate(a, "button_disabled_9s", "KEEN EDGE", UiStyle.CREAM, true)
	_plate(b, "button_normal_9s", "CLEAVE", UiStyle.CREAM, false)
	draw_rect(Rect2(b.end.x - 22.0, b.position.y + 3.0, 19.0, 14.0), UiStyle.INK)
	UiStyle.price(self, Vector2(b.end.x - 20.0, b.position.y + 6.0), 3, true)
	_plate(c, "button_disabled_9s", "WAVE", UiStyle.DIM, false)
	UiStyle.padlock(self, Vector2(c.end.x - 12.0, c.position.y + 6.0))
	UiStyle.text(self, Vector2(a.position.x + 30.0, a.end.y + 10.0), "YOURS", UiStyle.GOLD, false)
	UiStyle.text(self, Vector2(b.position.x + 20.0, b.end.y + 10.0), "FOR SALE", UiStyle.GOLD_HI, false)
	UiStyle.text(self, Vector2(c.position.x + 26.0, c.end.y + 10.0), "LOCKED", UiStyle.DIM, false)
	UiStyle.text(self, Vector2(o.x + 18.0, o.y + 14.0), "BUY FROM LEFT TO RIGHT", UiStyle.SOFT, false)
	_arrow(Vector2(o.x + 150.0, o.y + 18.0))


## Panel 3: the page in small: the tree on the left, him and his gear on the right.
func _pic_gear() -> void:
	var o: Vector2 = PIC.position
	var page: Rect2 = Rect2(o.x + 60.0, o.y + 10.0, 260.0, 90.0)
	draw_rect(page, UiStyle.LEATHER_DARK)
	draw_rect(page.grow(-2.0), UiStyle.LEATHER)
	for k: int in 4:  # the tree, left
		draw_rect(Rect2(page.position.x + 10.0, page.position.y + 12.0 + float(k) * 17.0, 56.0, 11.0), UiStyle.DUSK)
		draw_rect(Rect2(page.position.x + 76.0, page.position.y + 12.0 + float(k) * 17.0, 56.0, 11.0), UiStyle.DUSK if k < 2 else UiStyle.NIGHT)
	var right: Rect2 = Rect2(page.position.x + 150.0, page.position.y + 6.0, 104.0, 78.0)
	draw_rect(right.grow(2.0), UiStyle.GOLD)
	draw_rect(right, UiStyle.NIGHT)
	var body: Rect2 = Rect2(right.position.x + 40.0, right.position.y + 8.0, 22.0, 40.0)
	draw_rect(body, UiStyle.CLOTH)  # him
	draw_rect(Rect2(body.position.x + 5.0, body.position.y - 5.0, 12.0, 8.0), UiStyle.SOFT)
	for k2: int in 3:  # the slots round him
		draw_rect(Rect2(right.position.x + 8.0, right.position.y + 6.0 + float(k2) * 15.0, 12.0, 12.0), UiStyle.GOLD if k2 == 0 else UiStyle.DUSK)
		draw_rect(Rect2(right.end.x - 20.0, right.position.y + 6.0 + float(k2) * 15.0, 12.0, 12.0), UiStyle.DUSK)
	for k3: int in 6:  # everything he owns or can buy, underneath
		draw_rect(Rect2(right.position.x + 8.0 + float(k3) * 15.0, right.end.y - 20.0, 12.0, 12.0), UiStyle.GOLD if k3 == 1 else (UiStyle.DUSK if k3 < 4 else UiStyle.CLOTH))
	UiStyle.text(self, Vector2(o.x + 8.0, o.y + 44.0), "UPGRADES", UiStyle.SOFT, false)
	_arrow(Vector2(o.x + 40.0, o.y + 58.0))
	UiStyle.text(self, Vector2(PIC.end.x - 52.0, o.y + 44.0), "GEAR", UiStyle.GOLD, false)


## Panel 4: the eight tiers of the sword, each in its own colour.
func _pic_tiers() -> void:
	var o: Vector2 = PIC.position
	for tier: int in range(1, 9):
		var cols: Array[Color] = WeaponTiers.palette(&"ferrum", tier)
		var hi: Color = cols[0] if not cols.is_empty() else UiStyle.SOFT  # the drawing's classes: hi, a, b, d, ...
		var mid: Color = cols[mini(2, cols.size() - 1)] if not cols.is_empty() else UiStyle.DIM
		var x: float = o.x + 22.0 + float(tier - 1) * 43.0
		for k: int in 34:  # a blade, hilt down
			draw_rect(Rect2(x + 12.0, o.y + 16.0 + float(k), 8.0, 1.0), mid)
			draw_rect(Rect2(x + 12.0, o.y + 16.0 + float(k), 4.0, 1.0), hi)
		draw_rect(Rect2(x + 14.0, o.y + 12.0, 4.0, 4.0), hi)
		draw_rect(Rect2(x + 9.0, o.y + 50.0, 14.0, 3.0), UiStyle.LEATHER_TAN)
		draw_rect(Rect2(x + 14.0, o.y + 53.0, 4.0, 9.0), UiStyle.LEATHER)
		UiStyle.text(self, Vector2(x + 13.0, o.y + 70.0), str(tier), UiStyle.CREAM, false)
	UiStyle.text(self, Vector2(o.x + 22.0, o.y + 90.0), "TIER 1", UiStyle.DIM, false)
	_arrow(Vector2(o.x + 170.0, o.y + 93.0))
	UiStyle.text_right(self, Vector2(PIC.end.x - 22.0, o.y + 90.0), "TIER 8", UiStyle.DIM, false)
