class_name SimpleTab
extends Control
## Run 34 lane U, item 3 (GG's class playtest 18 Nov, note 17: "the Tab skill tree is confusing"; the professor: "too many words"): the Tab, made simple. ONE screen of what
## he HAS: for each power its icon, its name, its key cap(s) and at most `tab.max_words` (6) words, locked powers not shown; under them the one or two upgrades he can take
## with his Ichor (the next weapon tier, the weapon's special), the first one under the cursor. No pages, no guide cards, no tooltips, no gear panel.
## SkillTreeScreen keeps the game's side of opening (pause, input lock, `closed`, the tier-up moment on close) and hands drawing and keys to this face while
## F2 FEEL > R34 SIMPLE TAB is ON (and it is not test mode: test mode keeps the full screen); OFF = Run 33's Grimoire exactly. The data of the old screen
## (skill_nodes, tree_pages, grimoire_help) is untouched; the words are data/ui/hints.json "tab". The icons: assets/ui/icons (weapons, wings) and the 7 new
## hand-drawn ones in assets/ui/icons/tab (tools/r34/u_tab_icons.py).
## Headless runs (the unit tests) keep the old screen unless a test sets `headless_on`, like Story.headless_on.

const ROW: StringName = &"r34u_simple_tab"
const PANEL_W: float = 448.0
const ROW_H: float = 22.0
const PAD: float = 14.0
const ICON_X: float = 12.0
const NAME_X: float = 34.0
const CAP_X: float = 156.0
const TEXT_X: float = 254.0
const MAX_UPGRADES: int = 3

static var headless_on: bool = false  ## tests: the simple Tab even without a display

var screen: SkillTreeScreen = null
var cursor: int = 0  ## the upgrade under the cursor (an index into upgrades())
var last_result: StringName = &""  ## what the last buy did (tests)
var _ups: Array[Dictionary] = []


static func register_f2() -> void:
	if F2Tunables.has(ROW):
		return
	F2Tunables.add_toggle("FEEL", ROW, "R34 SIMPLE TAB", "ON (Run 34, GG's class playtest: the Tab skill tree is confusing): Tab shows one screen of what he has (icon, name, key, at most tab.max_words words per power; locked powers hidden) and the one or two upgrades his Ichor can buy (the next weapon tier, the weapon's special): Up / Down choose, Enter buys, Tab closes. No pages, guide cards or tooltips. Test mode keeps the full Grimoire. OFF: Run 33's Grimoire", true)


static func on() -> bool:
	return F2Tunables.get_b(ROW, true)


## The simple Tab replaces the Grimoire now: the row is ON, it is not test mode, and there is a display (or a test opted in).
static func active() -> bool:
	return on() and not Loadout.test_mode and (DisplayServer.get_name() != "headless" or headless_on)


static func max_words() -> int:
	return CombatConfig.get_i("hints", "tab_max_words", 6)


## The key shown for an action: the keys card's own (LMB / RMB for the attacks, SHIFT for the dash, the pad's name on a pad).
static func glyph(action: StringName) -> String:
	return HeroHud.binding(action, action in [&"attack_a", &"attack_b"], KEY_SHIFT if action == &"dash" else 0)


# ------------------------------------------------------------------ the rows
## What he has, in order: the weapon (or the bare hands), its special, then every power he owns. Each: {id, name, keys, text, icon}. Locked powers are not in the list.
static func powers(hero: Object = null) -> Array[Dictionary]:
	var tab: Dictionary = HintTable.section("tab")
	var out: Array[Dictionary] = []
	var weapon: StringName = Loadout.weapon
	if Kit.has(&"weapon"):
		var wd: Dictionary = (tab.get("weapons", {}) as Dictionary).get(String(weapon), {}) as Dictionary
		if not wd.is_empty():
			out.append({"id": "attack", "name": String(wd["name"]), "keys": [&"attack_a"], "text": String(wd["text"]), "icon": String(wd["icon"])})
		var sp: Dictionary = SkillTree.special_def(weapon)
		if not sp.is_empty() and SkillTree.is_unlocked(sp["id"]):
			var cost: int = roundi(25.0)
			var h: Hero = hero as Hero
			if h != null and h.combat != null:
				cost = roundi(h.combat.special_cost())
			out.append({"id": "special", "name": HeroHud.rmb_name(weapon, String(sp["name"])).to_upper(), "keys": [&"attack_b"],
				"text": String((tab.get("special", {}) as Dictionary).get("text", "")).replace("{cost}", str(cost)), "icon": _special_icon(String(sp["id"]), String(wd.get("icon", "")))})
	else:
		var u: Dictionary = tab.get("unarmed", {}) as Dictionary
		out.append({"id": "attack", "name": String(u.get("name", "ATTACK")), "keys": [&"attack_a"], "text": String(u.get("text", "")), "icon": String(u.get("icon", ""))})
	for p: Variant in (tab.get("powers", []) as Array):
		var pd: Dictionary = p as Dictionary
		var kit_key: String = String(pd.get("kit", ""))
		if kit_key != "" and not Kit.has(StringName(kit_key)):
			continue
		var need: String = String(pd.get("needs_item", ""))
		if need != "" and not Inventory.owns(StringName(need)):
			continue
		var ks: Array[StringName] = []
		for a: Variant in (pd.get("keys", []) as Array):
			ks.append(StringName(String(a)))
		out.append({"id": String(pd["id"]), "name": String(pd["name"]), "keys": ks, "text": String(pd.get("text", "")), "icon": String(pd.get("icon", ""))})
	return out


static func _special_icon(sid: String, fallback: String) -> String:
	var p: String = "res://assets/ui/icons/specials/%s_16.png" % sid
	return p if ResourceLoader.exists(p) else fallback


## What his Ichor can take now (the next tier of the weapon in hand; its special while it is for sale): {id, node, name, cost, can_pay, icon}, at most MAX_UPGRADES.
static func upgrades(hero: Object) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not Kit.has(&"weapon") or not Kit.has(&"ichor"):
		return out
	var w: StringName = Loadout.weapon
	var page: StringName = TreePages.page_of_weapon(w)
	for n: Dictionary in TreePages.nodes(page):
		var st: StringName = TreePages.state(n, hero)
		if st != &"ready" and st != &"short":
			continue
		var kind: StringName = n["kind"]
		if kind == &"snode" and String(n.get("snode_kind", "")) != "special":
			continue
		if kind != &"tier" and kind != &"snode":
			continue
		var cost: int = int(n.get("cost", 0))
		var icon: String = String(n.get("icon", ""))
		if icon == "":  # a tier: the weapon's own icon
			icon = String(((HintTable.section("tab").get("weapons", {}) as Dictionary).get(String(w), {}) as Dictionary).get("icon", ""))
		var utext: String = String(((HintTable.section("tab").get("upgrade_text", {}) as Dictionary)).get("tier" if kind == &"tier" else "special", ""))
		out.append({"id": n["id"], "node": n, "name": String(n["name"]).to_upper(), "cost": cost, "can_pay": st == &"ready", "icon": icon, "text": utext})
		if out.size() >= MAX_UPGRADES:
			break
	return out


# ------------------------------------------------------------------ the face
func attach(s: SkillTreeScreen) -> void:
	screen = s
	name = "SimpleTab"
	size = Vector2(640.0, 360.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = false


func show_now() -> void:
	# R59F begin
	r59_page = false
	# R59F end
	cursor = 0
	_ups = upgrades(screen.hero)
	visible = true
	queue_redraw()


func hide_now() -> void:
	visible = false


func refresh() -> void:
	_ups = upgrades(screen.hero if screen != null else null)
	cursor = clampi(cursor, 0, maxi(_ups.size() - 1, 0))
	queue_redraw()


func panel_rect() -> Rect2:
	var n: int = powers(screen.hero if screen != null else null).size()
	var h: float = 30.0 + float(n) * ROW_H + 8.0
	if not _ups.is_empty():
		h += 18.0 + float(_ups.size()) * ROW_H + 4.0
	h += 22.0
	return Rect2(floorf((640.0 - PANEL_W) * 0.5), floorf((360.0 - h) * 0.5), PANEL_W, h)


## The rect of upgrade row i (clicks; the stills).
func upgrade_rect(i: int) -> Rect2:
	var p: Rect2 = panel_rect()
	var y: float = p.position.y + 30.0 + float(powers(screen.hero if screen != null else null).size()) * ROW_H + 8.0 + 18.0 + float(i) * ROW_H
	return Rect2(p.position.x + 6.0, y - 2.0, p.size.x - 12.0, ROW_H - 2.0)


func _draw() -> void:
	if screen == null or not visible:
		return
	# R59F begin
	if r59_page and R61TabWhy.path_shown():  # Run 59 F (N17): the PATH page
		_r59_draw_path()
		return
	# R59F end
	var tab: Dictionary = HintTable.section("tab")
	var p: Rect2 = panel_rect()
	UiStyle.panel_dark(self, p)
	UiStyle.text(self, p.position + Vector2(PAD, 9.0), String(tab.get("title", "GRIMOIRE")), UiStyle.CREAM)
	var rx: float = p.end.x - PAD
	if Kit.has(&"ichor"):  # the purse appears with the first Ichor, like the HUD's counter
		var ic: Texture2D = UiStyle.kit("ichor_icon")
		var purse: String = str(Inventory.ichor())
		rx -= float(UiStyle.width(purse))
		UiStyle.text(self, Vector2(rx, p.position.y + 9.0), purse, UiStyle.CREAM)
		if ic != null:
			rx -= float(ic.get_width() + 2)
			draw_texture(ic, Vector2(rx, p.position.y + 8.0))
	if Kit.has(&"level") and Loadout.levels_on():
		var lv: String = "LV %d" % Loadout.level()
		UiStyle.text(self, Vector2(rx - float(UiStyle.width(lv)) - 12.0, p.position.y + 9.0), lv, UiStyle.SOFT)
	var y: float = p.position.y + 30.0
	for row: Dictionary in powers(screen.hero):
		_draw_power(row, Vector2(p.position.x, y))
		y += ROW_H
	y += 8.0
	if not _ups.is_empty():
		UiStyle.text(self, Vector2(p.position.x + PAD, y + 3.0), String(tab.get("upgrade", "UPGRADE")), UiStyle.DIM)
		y += 18.0
		for i: int in _ups.size():
			_draw_upgrade(i, Vector2(p.position.x, y + float(i) * ROW_H))
	# R59F begin
	if R61TabWhy.path_shown():  # Run 59 F (N17): the PATH page's key beside CLOSE
		UiStyle.key_line(self, Vector2(p.position.x + PAD, p.end.y - 18.0), [[glyph(&"skills"), String(tab.get("close", "CLOSE"))], [PathPanel.KEY_NAME, "PATH"]])
		return
	# R59F end
	UiStyle.key_line(self, Vector2(p.position.x + PAD, p.end.y - 18.0), [[glyph(&"skills"), String(tab.get("close", "CLOSE"))]])


func _icon(path: String) -> Texture2D:
	return UiStyle.tex(path) if path != "" else null


func _draw_power(row: Dictionary, at: Vector2) -> void:
	var t: Texture2D = _icon(String(row["icon"]))
	if t != null:
		draw_texture(t, at + Vector2(ICON_X, 2.0 + floorf(float(16 - t.get_height()) * 0.5)))
	UiStyle.text(self, at + Vector2(NAME_X, 6.0), String(row["name"]), UiStyle.CREAM)
	var x: float = at.x + CAP_X
	for a: Variant in (row["keys"] as Array):
		x += _cap(Vector2(x, at.y + 3.0), glyph(a as StringName)) + 3.0
	UiStyle.text(self, Vector2(at.x + TEXT_X, at.y + 6.0), String(row["text"]), UiStyle.SOFT)


func _draw_upgrade(i: int, at: Vector2) -> void:
	var u: Dictionary = _ups[i]
	var sel: bool = i == cursor
	if sel:
		UiStyle.select_ring(self, Rect2(at + Vector2(6.0, -2.0), Vector2(PANEL_W - 12.0, ROW_H - 2.0)), UiStyle.CREAM)
	var t: Texture2D = _icon(String(u["icon"]))
	if t != null:
		draw_texture(t, at + Vector2(ICON_X, 2.0 + floorf(float(16 - t.get_height()) * 0.5)))
	UiStyle.text(self, at + Vector2(NAME_X, 6.0), String(u["name"]), UiStyle.CREAM if bool(u["can_pay"]) else UiStyle.DIM)
	UiStyle.price(self, at + Vector2(CAP_X, 6.0), int(u["cost"]), bool(u["can_pay"]))
	UiStyle.text(self, at + Vector2(TEXT_X, 6.0), String(u.get("text", "")), UiStyle.SOFT if bool(u["can_pay"]) else UiStyle.DIM)  # what it does, in <= 6 words
	if sel and bool(u["can_pay"]):  # the key that buys it, at the row's right end
		var g: String = glyph(&"jump") if InputPrompts.pad() else "ENTER"
		var buy: String = String(HintTable.section("tab").get("buy", "BUY"))
		var bx: float = at.x + PANEL_W - PAD - float(maxi(UiStyle.width(g) + 8, 15)) - float(UiStyle.width(buy)) - 8.0
		var cw: float = _cap(Vector2(bx, at.y + 3.0), g)
		UiStyle.text(self, Vector2(bx + cw + 4.0, at.y + 6.0), buy, UiStyle.SOFT)


## A cream key cap with its glyph; returns its width.
func _cap(at: Vector2, g: String) -> float:
	var w: float = float(maxi(UiStyle.width(g) + 8, 15))
	draw_rect(Rect2(at, Vector2(w, 14.0)), UiStyle.CREAM)
	draw_rect(Rect2(at + Vector2(0.0, 13.0), Vector2(w, 1.0)), UiStyle.SOFT)
	UiStyle.text(self, at + Vector2(4.0, 3.0), g, UiStyle.INK, false)
	return w


# ------------------------------------------------------------------ input
func move_cursor(step: int) -> void:
	if _ups.is_empty():
		return
	cursor = posmod(cursor + step, _ups.size())
	queue_redraw()


## Buys the upgrade under the cursor. Returns what TreePages.activate answered (&"bought", &"short", ...), &"none" when there is nothing to buy.
func buy() -> StringName:
	if _ups.is_empty() or screen == null:
		return &"none"
	var u: Dictionary = _ups[clampi(cursor, 0, _ups.size() - 1)]
	var n: Dictionary = u["node"] as Dictionary
	var purse0: int = Inventory.ichor()
	last_result = TreePages.activate(n, screen.hero)
	screen._spent(purse0)  # the Ichor beam behind him and the log (SkillTreeScreen's own bookkeeping)
	match last_result:
		&"bought":
			SoundCues.play_id(screen.get_tree(), SoundCues.tier_up_event(int(n.get("tier", 2))) if n["kind"] == &"tier" else &"buy_unlock")
		&"short", &"locked":
			SoundCues.play_id(screen.get_tree(), &"cant_afford")
	screen._cache.clear()
	refresh()
	return last_result


## Keys, the mouse and the pad while the simple Tab is open. True when the event was used.
func handle(event: InputEvent) -> bool:
	# R59F begin
	if R61TabWhy.path_shown() and event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).physical_keycode == PathPanel.KEY:  # Run 59 F (N17): P turns to the PATH page and back
		r59_page = not r59_page
		queue_redraw()
		return true
	if r59_page and R61TabWhy.path_shown():
		var kk: InputEventKey = event as InputEventKey
		var jj: InputEventJoypadButton = event as InputEventJoypadButton
		if (kk != null and kk.pressed and not kk.echo and (kk.physical_keycode == KEY_TAB or kk.physical_keycode == KEY_ESCAPE)) or (jj != null and jj.pressed and jj.button_index in [JOY_BUTTON_B, JOY_BUTTON_START, JOY_BUTTON_BACK]):
			screen.close()
		return true  # the page has nothing to buy
	# R59F end
	var k: InputEventKey = event as InputEventKey
	if k != null and k.pressed and not k.echo:
		match k.physical_keycode:
			KEY_TAB, KEY_ESCAPE:
				screen.close()
			KEY_UP, KEY_W, KEY_LEFT, KEY_A:
				move_cursor(-1)
			KEY_DOWN, KEY_S, KEY_RIGHT, KEY_D:
				move_cursor(1)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				buy()
		return true
	var mm: InputEventMouseMotion = event as InputEventMouseMotion
	if mm != null:
		for i: int in _ups.size():
			if upgrade_rect(i).has_point(mm.position) and cursor != i:
				cursor = i
				queue_redraw()
		return true
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb != null and mb.pressed:
		if mb.button_index == MOUSE_BUTTON_LEFT:
			for i: int in _ups.size():
				if upgrade_rect(i).has_point(mb.position):
					cursor = i
					buy()
		return true
	var jb: InputEventJoypadButton = event as InputEventJoypadButton
	if jb != null and jb.pressed:
		match jb.button_index:
			JOY_BUTTON_A:
				buy()
			JOY_BUTTON_B, JOY_BUTTON_START, JOY_BUTTON_BACK:
				screen.close()
			JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_LEFT:
				move_cursor(-1)
			JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_RIGHT:
				move_cursor(1)
		return true
	return false


# R59F begin
## Run 59 F (N17): the PATH page (PathPanel draws it; P turns to it and back).
var r59_page: bool = false


func _r59_draw_path() -> void:
	PathPanel.draw_panel(self)
# R59F end
