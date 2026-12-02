class_name GearPanel
extends RefCounted
## Run 09 C3: the equipment half of the one-screen Grimoire (Tab). SkillTreeScreen keeps the skill pages on the left (~55 %); this
## file owns the right (~45 %): the live paper-doll portrait at 2x, the slots round him, the owned grid, the weapon upgrade button,
## and the info box that also explains the skill node under the cursor. Its cells are NODES in the screen's cursor list
## (kinds gslot / gitem / gupgrade / gturn), so arrows, the pad, hover and click move across both halves with no second cursor.
## Data only through Inventory (data/gear.json). Art: assets/ui/kit (tools/ui/build_ui_kit.py), icons assets/ui/icons.
## Native size everywhere except the portrait (2x, integer, the brief's one exemption: `# pixel-ok: menu portrait`).

const KINDS: Array[StringName] = [&"gslot", &"gitem", &"gupgrade", &"gturn", &"gform_base"]
const KIT: String = "res://assets/ui/kit/"
const PANEL: Rect2 = Rect2(348, 36, 286, 296)  ## Run 12 D: 12 px shorter, the test switches sit clear below its frame
const FRAME: Rect2 = Rect2(414, 46, 112, 102)  ## the portrait frame (panel_dark). Run 13 E: 26 px right, so the left slots have names beside them; 18 px shorter for full-size gear tiles. Run 16 D: 2 px shorter again, the BOOTS row sits under it
const SLOT: Vector2 = Vector2(22, 22)
const SLOT_COL_L: float = 389.0
const SLOT_COL_R: float = 530.0
const SLOT_Y0: float = 48.0
const SLOT_DY: float = 26.0
const GRID: Vector2 = Vector2(360, 172)  ## Run 10: two groups side by side, OWNED then FOR SALE, each with a header at GRID.y - 11. Run 16 D: three rows of touching tiles (the four boots made two rows run off the panel)
const GRID_COLS: int = 11
const GRID_DX: float = 22.0
const GRID_ROWS: int = 3
const GROUP_GAP: float = 8.0  ## between the OWNED and the FOR SALE group
const INFO: Rect2 = Rect2(356, 238, 270, 88)
const UPGRADE: Rect2 = Rect2(530, 147, 96, 16)  ## Run 13 E: 13 px higher, clear of the gear rows
const TURN: Rect2 = Rect2(530, 124, 46, 14)
const WEAPON_LINE_Y: float = 145.0  ## the weapon's name and tier, over the upgrade button (baseline)
## An empty slot shows a ghost of what goes there (25 % of the icon's pixels, ordered dither), so GG sees where things go.
const GHOST: Dictionary = {&"weapon_main": &"ferrum", &"weapon_alt": &"arcanum", &"armor": &"academy_robes", &"boots": &"ember_greaves",
	&"acc1": &"seraph_wings", &"acc2": &"seraph_wings", &"acc3": &"seraph_wings"}
## slot -> [column (0 left, 1 right), row, label]
const SLOTS: Dictionary = {
	&"weapon_main": [0, 0, "Weapon"], &"weapon_alt": [0, 1, "Alt weapon"], &"armor": [0, 2, "Armour"], &"boots": [0, 3, "Boots"],
	&"acc1": [1, 0, "Trinket 1"], &"acc2": [1, 1, "Trinket 2"], &"acc3": [1, 2, "Trinket 3"],
}
## Run 13 E: the short names beside the left column of slots.
const SLOT_SHORT: Dictionary = {&"weapon_main": "MAIN", &"weapon_alt": "ALT", &"armor": "BODY", &"boots": "BOOTS"}
## Run 13 E (GG: "the icons under the portrait are confusing"): the items sorted by what they are, each group named, full-size tiles, no
## price digits on the art (critic b1: a for-sale tile is checkered with a dot: yellow = you can afford it, red = not yet). [label, kind, row]
const ROW_Y0: float = 150.0  ## Run 16 D: four rows (was three from 167): BOOTS has its own, straight under the boots slot
const ROW_DY: float = 22.0
const CELL: Vector2 = Vector2(22, 22)
const CELL_DX: float = 22.0
const ROW_X0: float = 358.0
const GROUP_PAD: float = 7.0
const GROUPS: Array[Array] = [
	["BOOTS", &"boots", 0],  # Run 16 D: its own row (Run 15's three boots ran off the panel's right edge beside TRINKETS). It stays left of the UPGRADE button (x 530)
	["WEAPONS", &"weapon", 1], ["STONES", &"stone", 1],
	["ARMOUR", &"armour", 2], ["CLOAKS", &"cloak", 2],
	["TRINKETS", &"trinket", 3],
]
static var page_weapon: StringName = &""  ## Run 13 E: the weapon of the Grimoire page on show: the upgrade button works on it until a gear item is picked
## Stat names as GG reads them, and whether bigger is better.
const STAT_TEXT: Dictionary = {
	"run_speed_mult": ["run speed", true], "accel_mult": ["acceleration", true], "flight_time": ["flight time", true, "s"],
	"damage_mult": ["damage", true], "damage_taken_mult": ["damage taken", false], "draw_speed_mult": ["draw speed", true],
	"max_hp": ["max health", true, ""], "air_jumps": ["air jump", true, ""],
	"max_mana": ["max mana", true, ""], "mana_regen": ["mana a second", true, ""], "speed": ["speed", true], "reach": ["reach", true], "damage": ["damage", true],
}

static var _tex: Dictionary = {}


static func tex(file: String) -> Texture2D:
	if not _tex.has(file):
		_tex[file] = load(file) as Texture2D if ResourceLoader.exists(file) else null
	return _tex[file] as Texture2D


static func kit(part: String) -> Texture2D:
	return tex(KIT + part + ".png")


## Run 10 lane D: the one-style icon (assets/ui/icons/r10/<id>.png, tools/ui/build_item_icons.py) wins over the gear row's own icon.
static func icon_of(id: StringName) -> Texture2D:
	return UiStyle.item_icon(id)


static func slot_rect(slot: StringName) -> Rect2:
	var d: Array = SLOTS[slot] as Array
	var x: float = SLOT_COL_L if int(d[0]) == 0 else SLOT_COL_R
	return Rect2(Vector2(x, SLOT_Y0 + float(d[1]) * SLOT_DY), SLOT)


## Every item in the grid: owned first (data order), then the ones for sale.
static func grid_items() -> Array[StringName]:
	return owned_items() + sale_items()


static func owned_items() -> Array[StringName]:
	var own: Array[StringName] = []
	for r: Dictionary in Inventory.items():
		var id: StringName = StringName(str(r.get("id", "")))
		if Inventory.owns(id) and not bool(r.get("hidden", false)) and in_grid(r):  # Run 11 D: a hidden row (gear.json "hidden") is data only
			own.append(id)
	return own


static func sale_items() -> Array[StringName]:
	var sale: Array[StringName] = []
	for r: Dictionary in Inventory.items():
		var id: StringName = StringName(str(r.get("id", "")))
		if not Inventory.owns(id) and not bool(r.get("hidden", false)) and in_grid(r):  # Run 11 D: GG's answer 1 hid the Grave Lantern and the two bow items
			sale.append(id)
	return sale


## Run 12 D: the forms live on the ARMS page, not in the grid.
static func in_grid(r: Dictionary) -> bool:
	return not r.has("weapon")


## Run 12 D: the ARMS page: one column per weapon: the base form, then the forms of data/gear.json.
const ARMS_X0: float = 18.0
const ARMS_DX: float = 108.0
const ARMS_Y0: float = 57.0
const ARMS_DY: float = 18.0
const FORM_SIZE: Vector2 = Vector2(104.0, 15.0)
const ARMS_WEAPONS: Array[StringName] = [&"ferrum", &"arcanum", &"sagitta"]


static func form_nodes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c: int in ARMS_WEAPONS.size():
		var weapon: StringName = ARMS_WEAPONS[c]
		var x: float = ARMS_X0 + float(c) * ARMS_DX
		var base: Dictionary = Inventory.item(weapon)
		out.append({"id": StringName("gform_base:%s" % weapon), "kind": &"gform_base", "weapon": weapon, "rect": Rect2(Vector2(x, ARMS_Y0), FORM_SIZE), "link": &"",
			"name": str(base.get("name", "")), "text": "%s as it always was." % str(base.get("name", "")), "plate": "PLAIN"})
		var i: int = 1
		for r: Dictionary in Inventory.items():
			if StringName(str(r.get("weapon", ""))) != weapon or bool(r.get("hidden", false)):
				continue
			out.append({"id": StringName("gitem:%s" % r["id"]), "kind": &"gitem", "item": StringName(str(r["id"])), "weapon": weapon, "rect": Rect2(Vector2(x, ARMS_Y0 + float(i) * ARMS_DY), FORM_SIZE), "link": &"",
				"name": str(r.get("name", "")), "text": str(r.get("effect", "")), "plate": str(r.get("name", "")).to_upper(), "form": true})
			i += 1
	return out


## Run 13 E: the group an item belongs to (an index into GROUPS), -1 for none.
static func group_of(id: StringName) -> int:
	var slot: String = str(Inventory.item(id).get("slot", ""))
	var kind: StringName = &""
	match slot:
		"weapon_main", "weapon_alt":
			kind = &"weapon"
		"armor":
			kind = &"cloak" if String(id).ends_with("_cloak") else &"armour"
		"consumable":
			kind = &"stone"
		"acc":
			kind = &"trinket"
		"boots":
			kind = &"boots"
	for g: int in GROUPS.size():
		if GROUPS[g][1] == kind:
			return g
	return -1


## Run 13 E: where group g's name starts (x); its tiles start UiStyle.width(name) + 3 later. Groups sharing a row follow each other.
static func group_x(g: int) -> float:
	var x: float = ROW_X0
	for k: int in g:
		if int(GROUPS[k][2]) == int(GROUPS[g][2]):
			x += float(UiStyle.width(str(GROUPS[k][0]))) + 3.0 + float(group_items(k).size()) * CELL_DX + GROUP_PAD
	return x


## Run 13 E: the items of one group, owned first.
static func group_items(g: int) -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in grid_items():
		if group_of(id) == g:
			out.append(id)
	return out


static func group_cell(g: int, j: int) -> Rect2:
	var x0: float = group_x(g) + float(UiStyle.width(str(GROUPS[g][0]))) + 3.0
	return Rect2(Vector2(x0 + float(j) * CELL_DX, ROW_Y0 + float(GROUPS[g][2]) * ROW_DY), CELL)


## Cell `i` of grid_items(): the owned group first (row by row inside its columns), then the for-sale group. Run 13 E: in its named row.
static func grid_rect(i: int) -> Rect2:
	var id: StringName = grid_items()[i]
	var g: int = group_of(id)
	return group_cell(g, group_items(g).find(id))


## The slot an item is worn in (&"" when it is not worn).
static func worn_slot(id: StringName) -> StringName:
	for s: StringName in SLOTS:
		if Inventory.equipped_in(s) == id:
			return s
	return &""


## "Boots", "Accessory 2": the slot's name as the info box says it.
static func slot_label(s: StringName) -> String:
	return str((SLOTS[s] as Array)[2]) if SLOTS.has(s) else ""


## The grey silhouette of what fits an empty slot (assets/ui/icons/r10/sil_<kind>.png).
static func silhouette(s: StringName) -> Texture2D:
	var kind: String = String(s)  # acc1 ring, acc2 amulet, acc3 charm (critic b3: three different shapes)
	return UiStyle.tex("res://assets/ui/icons/r10/sil_%s.png" % kind)


## The cursor nodes of this half. The screen appends them after the page's tree nodes.
static func nodes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s: StringName in SLOTS:
		out.append({"id": StringName("gslot:%s" % s), "kind": &"gslot", "slot": s, "rect": slot_rect(s), "link": &"", "name": str((SLOTS[s] as Array)[2]), "text": "", "plate": ""})
	var items: Array[StringName] = grid_items()
	for i: int in items.size():
		var r: Dictionary = Inventory.item(items[i])
		out.append({"id": StringName("gitem:%s" % items[i]), "kind": &"gitem", "item": items[i], "rect": grid_rect(i), "link": &"",
			"name": str(r.get("name", "")), "text": str(r.get("effect", "")), "plate": ""})
	out.append({"id": &"gupgrade", "kind": &"gupgrade", "rect": UPGRADE, "link": &"", "name": "Upgrade", "text": "", "plate": ""})
	out.append({"id": &"gturn", "kind": &"gturn", "rect": TURN, "link": &"", "name": "Turn", "text": "", "plate": ""})
	return out


static func is_gear(n: Dictionary) -> bool:
	return not n.is_empty() and KINDS.has(n.get("kind", &""))


## The weapon the upgrade button works on: the weapon under the cursor, else the main weapon.
static func weapon_for(n: Dictionary) -> StringName:
	var id: StringName = &""
	if n.get("kind", &"") == &"gitem":
		id = n["item"]
	elif n.get("kind", &"") == &"gslot":
		id = Inventory.equipped_in(n["slot"])
	if id != &"" and Inventory.item(id).has("tiers"):
		return id
	if n.is_empty() and page_weapon != &"" and Inventory.item(page_weapon).has("tiers"):
		return page_weapon  # Run 13 E (critic b1: the MAGIC page said "Ferrum T1"): the page's own weapon
	return Inventory.equipped_in(&"weapon_main")


## What a click / ENTER on a gear node does. Returns the result word the screen shows (and the tests read).
static func activate(n: Dictionary, screen: SkillTreeScreen) -> StringName:
	var tree: SceneTree = screen.get_tree()
	match n["kind"]:
		&"gslot":
			var s: StringName = n["slot"]
			if Inventory.slot_locked(s):
				if Inventory.unlock_slot(s):
					SoundCues.play_id(tree, &"buy_unlock")
					return &"unlocked"
				SoundCues.play_id(tree, &"cant_afford")
				return &"short"
			if Inventory.equipped_in(s) != &"":
				Inventory.unequip(s)
				SoundCues.play_id(tree, &"equip")
				return &"unequipped"
			return &"empty"
		&"gitem":
			var id: StringName = n["item"]
			if str(Inventory.item(id).get("slot", "")) == "consumable" and Inventory.owns(id):
				return &"max"  # a Well Stone is kept for good
			if not Inventory.needs_met(id):
				SoundCues.play_id(tree, &"cant_afford")
				return &"locked"
			if not Inventory.owns(id):
				if not Inventory.buy(id):
					SoundCues.play_id(tree, &"cant_afford")
					return &"short"
				SoundCues.play_id(tree, &"buy_unlock")
				Inventory.equip(id)
				return &"bought"
			if Inventory.wears(id) and not Inventory.item(id).has("tiers"):
				Inventory.unwear(id)  # Run 12 D: any slot (a form's slot is not on the panel)
				SoundCues.play_id(tree, &"equip")
				return &"unequipped"
			if Inventory.equip(id):
				SoundCues.play_id(tree, &"equip")
				return &"equipped"
			return &"locked"
		&"gform_base":
			var fid: StringName = Inventory.form_of(n["weapon"])
			if fid != &"":
				Inventory.unwear(fid)
				SoundCues.play_id(tree, &"equip")
				return &"equipped"
			return &"none"
		&"gupgrade":
			var w: StringName = weapon_for(screen.last_gear_node)
			if w == &"" or Inventory.upgrade_cost(w) < 0:
				return &"max"
			if Inventory.upgrade(w):
				SoundCues.play_id(tree, SoundCues.tier_up_event(Inventory.tier_of(w)))  # bigger with the new tier
				return &"upgraded"
			SoundCues.play_id(tree, &"cant_afford")
			return &"short"
		&"gturn":
			screen.portrait_turned = not screen.portrait_turned
			SoundCues.play_id(tree, &"menu_confirm")
			return &"turned"
	return &"none"


## Stat lines of item `id` against what the same slot wears now: [[text, colour]] (green better, red worse).
static func stat_lines(id: StringName) -> Array[Array]:
	var out: Array[Array] = []
	var r: Dictionary = Inventory.item(id)
	var st: Dictionary = r.get("stats", {}) as Dictionary
	var slot: StringName = StringName(str(r.get("slot", "")))
	var worn: StringName = Inventory.equipped_in(slot) if slot != &"acc" else &""
	var worn_st: Dictionary = Inventory.item(worn).get("stats", {}) as Dictionary if worn != &"" and worn != id else {}
	var keys: Array = st.keys()
	for k: Variant in worn_st.keys():
		if not keys.has(k):
			keys.append(k)
	for k: Variant in keys:
		var sname: String = String(k)
		var info: Array = STAT_TEXT.get(sname, [sname.replace("_", " "), true]) as Array
		var mult: bool = sname.ends_with("_mult") or sname in ["speed", "reach", "damage"]  # Run 12 D: a form's numbers are multipliers
		var base: float = 1.0 if mult else 0.0
		var a: float = float(st.get(sname, base))
		var b: float = float(worn_st.get(sname, base))
		var d: float = a - b if not Inventory.wears(id) else a - base
		if absf(d) < 0.0001:
			continue
		var good: bool = (d > 0.0) == bool(info[1])
		var unit: String = str(info[2]) if info.size() > 2 else ""
		var txt: String = ("%+d%% %s" % [roundi(d * 100.0), info[0]])
		if not mult:  # Run 10: only seconds get an "s" ("+2 max health", not "+2.0 s max hp")
			txt = ("%+.1f s %s" % [d, info[0]]) if unit == "s" else ("%+d %s" % [roundi(d), info[0]])
		out.append([txt, TreeLook.GOOD if good else TreeLook.WARN])
	return out


# ------------------------------------------------------------------ drawing (called from the screen's face)
## Blits a 9-slice kit texture over `r` WITHOUT scaling: corners once, edges and the centre tiled in source-sized pieces.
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


static func draw(ci: CanvasItem, screen: SkillTreeScreen, _body: Font, _bs: int) -> void:
	var body: Font = UiStyle.body()  # Run 10: the one style's font at its native size, whatever the left half passes
	var bs: int = UiStyle.BODY_SIZE
	nine(ci, kit("panel_9s"), PANEL, 8)
	nine(ci, kit("panel_dark_9s"), FRAME, 8)
	_backdrop(ci, FRAME.grow(-5.0))
	var cur: StringName = screen.cur
	var gnodes: Array[Dictionary] = screen.gear_nodes()
	for n: Dictionary in gnodes:
		var r: Rect2 = n["rect"]
		var hot: bool = n["id"] == cur
		match n["kind"]:
			&"gslot":  # Run 10: a worn item sits in a gold frame; an empty slot shows a grey silhouette of what fits; acc 3 a padlock
				var s: StringName = n["slot"]
				var locked: bool = Inventory.slot_locked(s)
				var id: StringName = Inventory.equipped_in(s)
				var part: String = "slot_locked" if locked else ("slot_selected" if id != &"" else "slot_normal")
				ci.draw_texture(kit(part), r.position)
				if locked:
					UiStyle.padlock(ci, r.position + Vector2(8, 7))
				elif id != &"" and icon_of(id) != null:
					ci.draw_texture(icon_of(id), r.position + Vector2(3, 3))
				elif silhouette(s) != null:  # Run 13 E (critic b1: "nearly invisible"): the ghost drawn three times brighter
					ci.draw_texture(silhouette(s), r.position + Vector2(3, 3), Color(3.0, 3.0, 3.2))
				if hot:
					UiStyle.select_ring(ci, r.grow(1.0), UiStyle.CREAM)
				if int((SLOTS[s] as Array)[0]) == 0:  # Run 13 E: the left column's names, right-aligned against the slot
					var short: String = str(SLOT_SHORT.get(s, ""))
					UiStyle.text(ci, Vector2(r.position.x - 3.0 - float(UiStyle.width(short)), r.position.y + 8.0), short, TreeLook.SOFT, false)
				if int((SLOTS[s] as Array)[0]) == 1:  # right column: its name beside it
					var lab: String = "TRINKET %d" % (int((SLOTS[s] as Array)[1]) + 1)
					if locked:  # Run 13 E (critic b1: the price beside it was unexplained): say it is a slot to buy
						var c4: int = Inventory.slot_cost(s)
						UiStyle.text(ci, Vector2(r.end.x + 5.0, r.position.y + 2.0), lab, TreeLook.SOFT, false)
						UiStyle.text(ci, Vector2(r.end.x + 5.0, r.position.y + 12.0), "UNLOCK: %d" % c4, UiStyle.GOLD_HI if Inventory.can_afford(c4) else UiStyle.WARN, false)
						continue
					ci.draw_string(body, Vector2(r.end.x + 5.0, r.position.y + 15.0), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, bs, TreeLook.SOFT)
			&"gitem":  # Run 10: equipped = gold frame + the corner badge; for sale = its price in the corner; the cursor = a cream ring
				var item_id: StringName = n["item"]
				var owned: bool = Inventory.owns(item_id)
				var worn: bool = Inventory.wears(item_id)
				ci.draw_texture(kit("slot_selected" if worn else "slot_normal"), r.position)
				var ic: Texture2D = icon_of(item_id)
				if ic != null:
					ci.draw_texture(ic, r.position + Vector2(3, 3))
				if worn:  # Run 13 E: the tiles touch now, so the badge sits inside its own tile
					UiStyle.badge_equipped(ci, Vector2(r.end.x - 1.0, r.position.y + 1.0))
				_tile_marks(ci, r, item_id, owned)
				if hot:
					UiStyle.select_ring(ci, r.grow(1.0), UiStyle.CREAM)
			&"gupgrade":
				var w: StringName = weapon_for(screen.last_gear_node)
				var cost: int = Inventory.upgrade_cost(w) if w != &"" else -1
				var can: bool = cost >= 0 and Inventory.can_afford(cost)
				var part2: String = ("button_gold_hover_9s" if hot else "button_gold_normal_9s") if can else "button_disabled_9s"
				nine(ci, kit(part2), r, 4)
				var label: String = "MAX TIER" if cost < 0 else "UPGRADE  %d" % cost
				ci.draw_string(body, Vector2(r.position.x + 6.0, r.position.y + 11.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, bs,
					TreeLook.INK if can else (TreeLook.WARN if cost >= 0 else TreeLook.DIM))
				if cost >= 0:
					ci.draw_texture(kit("ichor_icon"), Vector2(r.end.x - 12.0, r.position.y + 3.0))
			&"gturn":
				nine(ci, kit("button_hover_9s" if hot else "button_normal_9s"), r, 4)
				ci.draw_string(body, Vector2(r.position.x + 8.0, r.position.y + 11.0), "TURN", HORIZONTAL_ALIGNMENT_LEFT, -1, bs,
					TreeLook.INK if hot else TreeLook.CREAM)
	# the weapon block over the upgrade button
	var wn: StringName = weapon_for(screen.last_gear_node)
	if wn != &"":
		var wname: String = str(Inventory.item(wn).get("name", "")).to_upper()
		ci.draw_string(body, Vector2(UPGRADE.position.x, WEAPON_LINE_Y), wname, HORIZONTAL_ALIGNMENT_LEFT, 96, bs, TreeLook.GOLD)
		var tx: float = UPGRADE.position.x + TreeLook.text_width(body, wname, bs) + 5.0  # Run 13 E: after the name, never over it ("ARCANUMT1")
		var tier_text: String = "TIER %d" % Inventory.tier_of(wn)
		ci.draw_string(body, Vector2(tx, WEAPON_LINE_Y), tier_text, HORIZONTAL_ALIGNMENT_LEFT, maxf(1.0, UPGRADE.end.x - tx), bs, TreeLook.SOFT)
	for g: int in GROUPS.size():  # Run 13 E: each group's name beside its row
		UiStyle.text(ci, Vector2(group_x(g), ROW_Y0 + float(GROUPS[g][2]) * ROW_DY + 8.0), str(GROUPS[g][0]), TreeLook.CANDLE, false)


## Run 13 E (critic b1): a tile's marks, none of them on the art. For sale: one pixel in four of the art goes ink (an ordered dither: it reads
## "not yours yet") and a 3x3 dot in the top-right corner, yellow when you can afford it, red when not. A Well Stone shows its number I, II, III
## as pips down the left edge (the three stones share one drawing).
static func _tile_marks(ci: CanvasItem, r: Rect2, id: StringName, owned: bool) -> void:
	if not owned:
		for y: int in range(3, 19):
			for x: int in range(3, 19):
				if (x + y * 2) % 4 == 0:
					ci.draw_rect(Rect2(r.position.x + float(x), r.position.y + float(y), 1.0, 1.0), UiStyle.INK)
		var cost: int = int(Inventory.item(id).get("ichor_cost", 0))
		var dot: Rect2 = Rect2(r.end.x - 6.0, r.position.y + 2.0, 4.0, 4.0)
		ci.draw_rect(dot, UiStyle.INK)
		ci.draw_rect(dot.grow(-1.0) if dot.size.x > 3.0 else dot, UiStyle.GOLD_HI if Inventory.can_afford(cost) else UiStyle.WARN)
	var sid: String = String(id)
	if sid.begins_with("well_stone_"):
		var n: int = int(sid.trim_prefix("well_stone_"))
		for i: int in n:
			ci.draw_rect(Rect2(r.position.x + 1.0, r.position.y + 4.0 + float(i) * 4.0, 2.0, 2.0), UiStyle.CREAM)


## Behind the portrait: dusk (#2e2742) so his dark coat reads, with a 2-step ordered-dither vignette into night at the edges.
static func _backdrop(ci: CanvasItem, r: Rect2) -> void:
	var dusk: Color = Color("4a4166")  # Run 10 (critic b2): one value step lighter (cloth_mid), so his dark coat reads
	var night: Color = Color("2e2742")
	ci.draw_rect(r, dusk)
	var w: int = int(r.size.x)
	var h: int = int(r.size.y)
	for y: int in h:
		for x: int in w:
			var edge: int = mini(mini(x, w - 1 - x), mini(y, h - 1 - y))
			if edge >= 6:
				continue
			var lvl: int = 3 if edge < 2 else (2 if edge < 4 else 1)  # 3/4, 1/2, 1/4 of the pixels go night
			var bay: int = [0, 2, 3, 1][(y % 2) * 2 + (x % 2)]
			if bay < lvl:
				ci.draw_rect(Rect2(r.position.x + float(x), r.position.y + float(y), 1.0, 1.0), night)


## The info box: the node under the cursor, tree or gear.
static func draw_info(ci: CanvasItem, screen: SkillTreeScreen, n: Dictionary, _body: Font, _bs: int) -> void:
	var body: Font = UiStyle.body()
	var bs: int = UiStyle.BODY_SIZE
	nine(ci, kit("panel_dark_9s"), INFO, 8)
	if n.is_empty():
		return
	var x: float = INFO.position.x + 9.0
	var width: float = INFO.size.x - 14.0
	var why: String = GrimoireHelp.why(n)
	if not is_gear(n) or not GrimoireHelp.demo(n).is_empty():  # the effect preview sits on the right of the box
		width = SkillTreeScreen.PREVIEW.position.x - x - 6.0
	var y: float = INFO.position.y + 21.0
	var ttl: String = String(n.get("name", ""))
	var lines: Array[Array] = []  # [text, colour]
	var chips: Array = []  # Run 22 B: [weapon, tier] when the box shows a tier's colour chips
	if n["kind"] == &"gslot":
		var s: StringName = n["slot"]
		var id: StringName = Inventory.equipped_in(s)
		if Inventory.slot_locked(s):
			var c: int = Inventory.slot_cost(s)
			lines.append(["Locked. Unlock for %d Ichor" % c, TreeLook.CANDLE if Inventory.can_afford(c) else TreeLook.WARN])
		elif id == &"":
			var fits_owned: bool = false
			for oid: StringName in owned_items():
				var sl: String = str(Inventory.item(oid).get("slot", ""))
				if sl == String(s) or (sl == "acc" and String(s).begins_with("acc")):
					fits_owned = true
			lines.append(["Empty. Pick one from %s below (the grey shape shows what fits)." % ("OWNED" if fits_owned else "FOR SALE"), TreeLook.SOFT])
		else:
			ttl = "%s: %s" % [ttl, str(Inventory.item(id).get("name", ""))]
			lines.append([str(Inventory.item(id).get("effect", "")), TreeLook.CREAM])
			lines.append(["Click to take it off" if not Inventory.item(id).has("tiers") else "Your weapon", TreeLook.DIM])
	elif n["kind"] == &"gitem":
		var id2: StringName = n["item"]
		var eff: String = String(n["text"])
		lines.append([eff, TreeLook.SOFT])
		for sl: Array in stat_lines(id2):  # Run 10: a stat line the description already says is not said twice
			var num: String = String(sl[0]).get_slice(" ", 0).trim_prefix("+").trim_prefix("-")
			if eff.find(num) < 0:
				lines.append(sl)
		if not Inventory.owns(id2):
			var c2: int = int(Inventory.item(id2).get("ichor_cost", 0))
			lines.append(["FOR SALE: %d Ichor. Click to buy and wear it" % c2 if Inventory.can_afford(c2) else "FOR SALE: %d Ichor. You have %d" % [c2, Inventory.ichor()],
				TreeLook.CANDLE if Inventory.can_afford(c2) else TreeLook.WARN])
		elif Inventory.wears(id2):
			lines.append(["Equipped in %s" % slot_label(worn_slot(id2)) + ("" if Inventory.item(id2).has("tiers") else ". Click to take it off"), TreeLook.GOLD])
		else:
			lines.append(["Click or Enter to equip", TreeLook.GOLD])
	elif n["kind"] == &"gupgrade":
		var w: StringName = weapon_for(screen.last_gear_node)
		var cost: int = Inventory.upgrade_cost(w) if w != &"" else -1
		ttl = "Upgrade %s" % str(Inventory.item(w).get("name", ""))
		if cost < 0:
			lines.append(["At tier 8: the top", TreeLook.SOFT])
		else:
			var nxt: Dictionary = Inventory.tier_row(w, Inventory.tier_of(w) + 1)
			lines.append(["To tier %d, %s: %d Ichor" % [Inventory.tier_of(w) + 1, str(nxt.get("name", "")), cost], TreeLook.CANDLE if Inventory.can_afford(cost) else TreeLook.WARN])
			if TierPreview.on():  # Run 22 B (GG G8 / B1): the numbers now > at the tier, and its colours, before you buy
				lines.append_array(TierPreview.lines(w, Inventory.tier_of(w) + 1))
				chips = [w, Inventory.tier_of(w) + 1]
			else:
				lines.append(["Damage x%.2f" % float(nxt.get("damage_mult", 1.0)), TreeLook.GOOD])
	elif n["kind"] == &"gturn":
		lines.append(["Turns him round in the portrait", TreeLook.SOFT])
	else:  # a skill tree node: the old info panel's words
		var st: StringName = TreePages.state(n, screen.hero)
		lines.append([GrimoireHelp.what(n, String(n.get("text", ""))), TreeLook.CREAM])
		if n.get("kind", &"") == &"tier" and TierPreview.on() and StringName(str(n.get("weapon", ""))) != &"":  # Run 22 B: a tier shows its numbers and colours before you buy
			var said: String = String(lines[lines.size() - 1][0])
			var cut: int = said.find(" damage x")
			if cut > 0:
				lines[lines.size() - 1][0] = said.substr(0, cut)  # the numbers below say it (now > at the tier)
			if String(lines[lines.size() - 1][0]).rstrip(".") == WeaponTiers.tier_name(StringName(str(n["weapon"])), int(n["tier"])):
				lines.pop_back()  # the title already says "TIER 2 TEMPERED"
			why = ""  # the numbers and the price need the room (the tooltip still says why)
			lines.append_array(TierPreview.lines(StringName(str(n["weapon"])), int(n["tier"])))
			chips = [StringName(str(n["weapon"])), int(n["tier"])]
		if n.get("kind", &"") == &"snode":  # Run 11 D: the numbers (damage, mana cost, range) under the words
			var nums: Array[String] = SkillNumbers.lines(n["sid"])
			if not nums.is_empty():
				lines.append([nums[0], TreeLook.GOOD])  # Run 13 E: one line of numbers: the why line needs the room
		lines.append([screen.status_text(n, st), screen.status_colour(n, st)])
	if why != "":  # Run 13 E: the one plain line of why, straight after what it does
		lines.insert(mini(1, lines.size()), ["WHY: " + why, TreeLook.CANDLE])
	# Run 10 (critic): the name in the clear body font, gold, over a thin rule (the blackletter was hard to read)
	ttl = ttl.to_upper()
	if not chips.is_empty():  # the colour chips sit on the box's last row, under the lines
		TierPreview.draw_chips(ci, Vector2(x, INFO.end.y - 17.0), StringName(str(chips[0])), int(chips[1]))
	UiStyle.text(ci, Vector2(x, y - 10.0), ttl, UiStyle.GOLD)
	ci.draw_rect(Rect2(x, y, minf(width, float(UiStyle.width(ttl)) + 6.0), 1.0), UiStyle.GOLD_LOW)
	for l: Array in lines:
		for part: String in UiStyle.wrap(String(l[0]).to_upper(), width):  # caps in the body font, like every label (critic b3)
			y += float(UiStyle.LINE)
			if y > INFO.end.y - (22.0 if not chips.is_empty() else 6.0):
				return
			UiStyle.text(ci, Vector2(x, y - float(UiStyle.BODY_ASCENT)), part, l[1] as Color, false)


## The live paper-doll portrait: a mirror of the hero's own drawings (body, dyes, socket layers) at 2x, in the frame.
## It copies every visible sprite under the hero each frame, so an equip shows on the same frame the paper doll changes.
class Portrait extends Node2D:
	var hero: Hero
	var turned: bool = false
	var _pool: Array[Sprite2D] = []
	var last_sig: String = ""  ## textures shown, joined (the equip log reads it)
	var last_count: int = 0  ## drawings mirrored on the last refresh
	var last_bounds: Rect2 = Rect2()

	func refresh() -> void:
		if hero == null or not is_instance_valid(hero):
			return
		var found: Array[Array] = []  # [z, order, node]
		_collect(hero, found, 0)
		found.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]) or (int(a[0]) == int(b[0]) and int(a[1]) < int(b[1])))
		var bounds: Rect2 = Rect2()
		var sig: PackedStringArray = []
		for i: int in found.size():
			var src: Node2D = found[i][2] as Node2D
			var m: Sprite2D = _sprite(i)
			var t: Texture2D = null
			if src is AnimatedSprite2D:
				var a: AnimatedSprite2D = src as AnimatedSprite2D
				if a.sprite_frames != null and a.sprite_frames.has_animation(a.animation):
					t = a.sprite_frames.get_frame_texture(a.animation, a.frame)
				m.hframes = 1
				m.vframes = 1
				m.frame = 0
				m.region_enabled = false
				m.offset = a.offset
				m.centered = a.centered
				m.flip_h = a.flip_h
				m.material = null  # raw drawing colours: the room's light material has no light on the menu layer
			else:
				var s: Sprite2D = src as Sprite2D
				t = s.texture
				m.offset = s.offset
				m.centered = s.centered
				m.flip_h = s.flip_h
				m.hframes = s.hframes
				m.vframes = s.vframes
				m.frame = s.frame
				m.region_enabled = s.region_enabled
				m.region_rect = s.region_rect
				m.material = null
			m.texture = t
			m.modulate = Color.WHITE
			m.self_modulate = Color.WHITE
			m.use_parent_material = false
			m.position = (src.global_position - hero.global_position).round()
			m.visible = t != null
			m.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			if t != null:
				var at: AtlasTexture = t as AtlasTexture
				sig.append("%d/%d" % [t.get_instance_id(), at.atlas.get_instance_id() if at != null and at.atlas != null else 0])
				var sz: Vector2 = t.get_size() / Vector2(maxi(1, m.hframes), maxi(1, m.vframes)) if not m.region_enabled else m.region_rect.size
				var tl: Vector2 = m.position + m.offset - (sz * 0.5 if m.centered else Vector2.ZERO)
				if src is AnimatedSprite2D:  # centre on the body, so a wing or a lantern does not push him off the middle
					bounds = Rect2(tl, sz) if bounds.size == Vector2.ZERO else bounds.merge(Rect2(tl, sz))
		for j: int in range(found.size(), _pool.size()):
			_pool[j].visible = false
		last_sig = "|".join(sig)
		last_count = sig.size()
		last_bounds = bounds
		# put the drawings' middle in the frame's middle, feet low: whole screen pixels at 2x
		var par: Control = get_parent() as Control
		var fc: Vector2 = par.size * 0.5 if par != null else GearPanel.FRAME.get_center()  # the clip control's own middle (local)
		var mid: Vector2 = bounds.get_center()
		var sx: float = -2.0 if turned else 2.0
		scale = Vector2(sx, 2.0)  # pixel-ok: menu portrait (integer 2x, flip by sign; the brief's one exemption)
		position = (fc - Vector2(mid.x * sx, mid.y * 2.0)).round()

	func _sprite(i: int) -> Sprite2D:
		while _pool.size() <= i:
			var s: Sprite2D = Sprite2D.new()
			s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			add_child(s)
			_pool.append(s)
		return _pool[i]

	func _collect(n: Node, out: Array[Array], z: int) -> void:
		for c: Node in n.get_children():
			if c is CanvasLayer or c is Control:
				continue
			var ci: CanvasItem = c as CanvasItem
			if ci != null and not ci.visible:
				continue
			if c.has_meta(&"portrait_skip"):  # Run 22 B: an effect on him (the level-up beam) is not part of the paper doll: it must never hide him in the portrait
				continue
			var zz: int = z
			if ci != null:
				zz = (z + ci.z_index) if ci.z_as_relative else ci.z_index
			if (c is Sprite2D or c is AnimatedSprite2D) and (c as Node2D).top_level == false and _near(c as Node2D):
				out.append([zz, out.size(), c])
			_collect(c, out, zz)

	func _near(n: Node2D) -> bool:
		return n.global_position.distance_to(hero.global_position) < 160.0  # a layer's origin is its top-left corner (wings: 86 px away)
