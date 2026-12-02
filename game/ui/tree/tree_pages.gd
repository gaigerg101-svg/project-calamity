class_name TreePages
extends RefCounted
## Run 06 C2: the pages of the grimoire skill screen. No drawing here: nodes (with their screen rectangles), their state, their cost,
## the effect each one previews, and what a click does. The screen (SkillTreeScreen) only draws this and routes the input, so the
## tests can drive every click without a window.
##
## Pages: one per weapon (ferrum, arcanum, sagitta, umbra), movement, accessories.
##   Weapon page: the 8 tiers as a vertical line (tiers 1-3 one column, tier 4 forks into the two paths, tiers 5-8 run down each path);
##   at the side the right-click moves (the weapon's own special + its alternates, equip one) and the weapon's passive.
## Node dictionary: id, kind (tier | alt | skill | dash | acc | slot), name, plate (the short label on the plate), text (one line),
##   cost (int, 0 = free), rect (Rect2, screen pixels), fx (Array of effect ids, the first that exists previews), tier (the tier the
##   preview is drawn at, 0 = no change), weapon, path (a | b | ""), col, row, link (the id of the node it hangs from, "" = none).
## State (state()): owned (lit; also "worn" for an equipped move), ready (can be taken now), short (cannot pay), locked, other (the path
##   you did not pick: a click switches to it, free).
## Test mode (Loadout.test_mode): everything is ready and free, a click on any tier sets the tier straight to it.

const PATH: String = "res://data/tree_pages.json"
const WEAPON_PAGES: Array[StringName] = [&"ferrum", &"arcanum", &"sagitta", &"umbra"]
const MOVE_PAGE: StringName = &"movement"
const ARMS_PAGE: StringName = &"arms"  ## Run 12 D: the weapon forms, the skill key and its elements
const GEAR_PAGE: StringName = &"accessories"
const MAX_TIER: int = 8
const FORK_TIER: int = 4

# layout (screen pixels, the screen is 640 x 360)
const PLATE: Vector2 = Vector2(104.0, 26.0)
const SPINE_X: float = 126.0
const COL_A_X: float = 70.0
const COL_B_X: float = 182.0
const ROW_Y0: float = 54.0
const ROW_DY: float = 32.0
const FORK_GAP: float = 8.0  ## extra room between tier 3 and the two paths, for the T of the fork
const SIDE_X: float = 240.0  ## Run 09 C3: the tree keeps the left ~55 % (to x 344); the equipment panel has the rest
const SIDE_W: float = 104.0
const SIDE_Y0: float = 66.0
const SIDE_DY: float = 30.0
# Run 10 C3: the skill-node column (specials, then the skills)
const SN_PAGE: Dictionary = {&"ferrum": &"sword", &"arcanum": &"magic", &"sagitta": &"bow", &"movement": &"move"}
const SN_SPECIAL_H: float = 19.0
const SN_SPECIAL_DY: float = 21.0
const SN_MOD_H: float = 17.0
const SN_MOD_DY: float = 19.0
const SN_GAP: float = 18.0  ## room for the "Skills" caption between the specials and the skills

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if parsed is Dictionary:
			_data = parsed as Dictionary
	return _data


static func currency() -> String:
	return String(data().get("currency", "ICHOR"))


static func cost_of_tier(t: int) -> int:
	return int((data().get("tier_cost", {}) as Dictionary).get(str(t), 0))


# ------------------------------------------------------------------ pages
## The pages that show: sword, magic, then bow and daggers when they are not hidden, then movement and accessories.
static func pages() -> Array[StringName]:
	var out: Array[StringName] = []
	for w: StringName in WEAPON_PAGES:
		var ids: Array[StringName] = SkillTree.branch_nodes(w)
		if not ids.is_empty() and SkillTree.shown(ids[0]):
			out.append(w)
		elif HeroCombat.shown_types().has(w):  # Run 09 C3: the bow is in play again (GG, 9 Nov) though its skills.json branch is still marked hidden
			out.append(w)
	out.append(ARMS_PAGE)
	out.append(MOVE_PAGE)
	out.append(GEAR_PAGE)
	return out


static func tab_label(page: StringName) -> String:
	if page == ARMS_PAGE:
		return "SHAPES + G"  # Run 13 E (critic b1: "ARMS" says nothing): the weapons' shapes and the skill key
	return String((data().get("tabs", {}) as Dictionary).get(String(page), String(page).to_upper()))


static func title(page: StringName) -> String:
	if page == GEAR_PAGE:
		return "ACCESSORIES"
	for b: Dictionary in SkillTree.branches():
		if StringName(String(b["id"])) == page:
			return String(b["name"])
	return String(page).to_upper()


## The page whose weapon is in hand (the screen opens on it).
static func page_of_weapon(w: StringName) -> StringName:
	return w if pages().has(w) else pages()[0]


# ------------------------------------------------------------------ tier and path (the game's own state)
static func tier(w: StringName) -> int:
	return WeaponTiers.tier_of(w)


## Tier 4 and up: the path in force ("a" / "b"; "" = none picked). A pick from the screen wins over F2's PATHS row, as in UpgradePaths.
static func chosen_path(w: StringName) -> StringName:
	if UpgradePaths.picks.has(w):
		return UpgradePaths.picks[w]
	match roundi(F2Tunables.get_f(StringName("r5c_path_%s" % w), 1.0)):
		1:
			return &"a"
		2:
			return &"b"
	return &""


static func set_tier(w: StringName, t: int) -> void:
	t = clampi(t, 1, MAX_TIER)
	F2Tunables.set_value(StringName("tier_%s" % w), float(t))  # the game reads the tier from here (WeaponTiers.tier_of)
	Loadout.set_value("tier:%s" % w, t)


static func pick_path(w: StringName, p: StringName) -> void:
	UpgradePaths.pick(w, p)
	Loadout.set_value("path:%s" % w, String(p))


static func path_name(w: StringName, p: StringName) -> String:
	return String((UpgradePaths.row_of(w).get(String(p), {}) as Dictionary).get("name", String(p).to_upper()))


# ------------------------------------------------------------------ nodes
static func _row_y(t: int) -> float:
	return ROW_Y0 + float(t - 1) * ROW_DY + (FORK_GAP if t >= FORK_TIER else 0.0)


static func _plate_rect(cx: float, y: float) -> Rect2:
	return Rect2(cx - PLATE.x * 0.5, y, PLATE.x, PLATE.y)


static func nodes(page: StringName) -> Array[Dictionary]:
	if page == ARMS_PAGE:
		return _arms_nodes()
	if WEAPON_PAGES.has(page):
		return _weapon_nodes(page)
	if page == MOVE_PAGE:
		return _move_nodes()
	return _gear_nodes()


static func node_by_id(page: StringName, id: StringName) -> Dictionary:
	for n: Dictionary in nodes(page):
		if n["id"] == id:
			return n
	return {}


static func _node(id: StringName, kind: StringName, name: String, text: String, rect: Rect2, extra: Dictionary = {}) -> Dictionary:
	var n: Dictionary = {"id": id, "kind": kind, "name": name, "plate": name, "text": text, "cost": 0, "rect": rect, "fx": [], "tier": 0,
		"weapon": &"", "path": &"", "col": 0, "row": 0, "link": &""}
	n.merge(extra, true)
	return n


static func _weapon_nodes(w: StringName) -> Array[Dictionary]:
	return _weapon_nodes_r10(w)


## Run 22 B1: F2 SKILLS > SKILL PAGES NEW is retired (its OFF side, the Run 06 column, is gone). hero_combat.gd still calls this: nothing to register.
static func register_f2() -> void:
	pass


# ------------------------------------------------------------------ Run 10 C3 layout (lead, b2 critic: "flow and feel very easy to use")
## The tiers shrink to one strip of pips at the top (1-3, then the fork: path A above, path B below, 4-8); the skills get the rest of the
## left half in two columns: the right-click specials on the left, each with the skills it unlocks on its own row to the right (a line
## joins them), then the skills that need nothing, then the passive.
const PIP: Vector2 = Vector2(15.0, 13.0)
const PIP_X0: float = 18.0
const PIP_DX: float = 18.0
const PIP_Y_MID: float = 59.0
const PIP_Y_A: float = 51.0
const PIP_Y_B: float = 67.0
const R10_TOP: float = 106.0  ## the first skill row
const R10_DY: float = 25.0
const R10_H: float = 21.0
const R10_LEFT: Rect2 = Rect2(18.0, 0.0, 146.0, 19.0)  ## x and width of the left column (y per row)
const R10_RIGHT: Rect2 = Rect2(186.0, 0.0, 156.0, 19.0)


static func pip_rect(t: int, p: StringName) -> Rect2:
	var y: float = PIP_Y_MID if p == &"" else (PIP_Y_A if p == &"a" else PIP_Y_B)
	return Rect2(PIP_X0 + float(t - 1) * PIP_DX, y, PIP.x, PIP.y)


static func _weapon_nodes_r10(w: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var base_fx: Array = (data().get("base_fx", {}) as Dictionary).get(String(w), []) as Array
	for t: int in range(1, MAX_TIER + 1):
		var tname: String = WeaponTiers.tier_name(w, t)
		var row: Dictionary = WeaponTiers.row(w, t)
		var stats: String = "damage x%.2f, reach x%.2f" % [float(row.get("damage", 1.0)), float(row.get("reach", 1.0))]
		if t < FORK_TIER:
			var fx: Array = [base_fx[mini(t - 1, base_fx.size() - 1)]] if not base_fx.is_empty() else []
			out.append(_node(StringName("tier:%d" % t), &"tier", "Tier %d  %s" % [t, tname], "%s. %s." % [tname, stats], pip_rect(t, &""),
				{"plate": str(t), "cost": cost_of_tier(t), "fx": fx, "tier": t, "weapon": w, "row": t, "link": &"", "pip": true}))
		else:
			for p: StringName in [&"a", &"b"]:
				out.append(_node(StringName("tier:%d:%s" % [t, p]), &"tier", "%s  tier %d" % [path_name(w, p), t], "%s. %s." % [tname, _path_text(w, p, t)] + (" " + stats + "." if t > FORK_TIER else ""),
					pip_rect(t, p), {"plate": str(t), "cost": cost_of_tier(t), "fx": _path_fx(w, p, t, base_fx), "tier": t, "weapon": w, "path": p,
					"col": 1 if p == &"a" else 2, "row": t, "link": &"", "pip": true}))
	var y: float = _skill_rows(out, SN_PAGE.get(w, &""), w, R10_TOP)
	for sid: StringName in SkillTree.branch_nodes(w):
		var sn: Dictionary = SkillTree.node(sid)
		if sn.get("kind", "") == "upgrade":
			out.append(_node(StringName("skill:%s" % sid), &"skill", String(sn["name"]).to_upper(), String(sn["desc"]),
				Rect2(R10_LEFT.position.x, y + 20.0, R10_LEFT.size.x, R10_H), {"weapon": w, "col": 3, "row": 200,
				"icon": "res://assets/skill_icons/r10c/passive_%s.png" % String(sid), "r10_plate": true}))
	return out


## The skill rows of `sn_page` from y0: each special on the left with the skills that need it on the right of its row (stacked when there
## are several), then the skills that need nothing down the right column. Returns the y under the last left-column row.
static func _skill_rows(out: Array[Dictionary], sn_page: StringName, w: StringName, y0: float) -> float:
	var fxs: Dictionary = data().get("snode_fx", {}) as Dictionary
	var all: Array[Dictionary] = SkillNodes.nodes(sn_page)
	var y: float = y0
	var placed: Dictionary = {}
	var left_end: float = y0
	for sn: Dictionary in all:
		if sn["kind"] != &"special":
			continue
		out.append(_snode(sn, Rect2(R10_LEFT.position.x, y, R10_LEFT.size.x, R10_H), w, fxs, &""))
		var ry: float = y
		for m: Dictionary in all:
			if m["kind"] == &"mod" and (m.get("requires", []) as Array).has(String(sn["id"])):
				out.append(_snode(m, Rect2(R10_RIGHT.position.x, ry, R10_RIGHT.size.x, R10_H), w, fxs, StringName("sn:%s" % sn["id"])))
				placed[m["id"]] = true
				ry += R10_DY
		y = maxf(y + R10_DY, ry)
		left_end = y
	for m2: Dictionary in all:
		if m2["kind"] == &"mod" and not placed.has(m2["id"]):
			out.append(_snode(m2, Rect2(R10_RIGHT.position.x, y, R10_RIGHT.size.x, R10_H), w, fxs, &""))
			y += R10_DY
	return left_end


static func _snode(sn: Dictionary, r: Rect2, w: StringName, fxs: Dictionary, parent: StringName) -> Dictionary:
	var fx: Array = (fxs.get(String(sn["id"]), []) as Array).duplicate()
	if fx.is_empty() and w != &"":
		fx = ((data().get("base_fx", {}) as Dictionary).get(String(w), []) as Array).duplicate()  # Run 13 E: a new node with no effect row of its own shows its weapon's
	return _node(StringName("sn:%s" % sn["id"]), &"snode", String(sn["name"]), String(sn["desc"]), r,
		{"sid": sn["id"], "cost": int(sn.get("cost", 0)), "weapon": w, "col": 3 if r.position.x < R10_RIGHT.position.x else 4, "row": 100 + int(r.position.y),
		"link": &"", "parent": parent, "fx": fx, "snode_kind": sn["kind"],
		"icon": _special_glyph(sn) if _special_glyph(sn) != "" else "res://assets/skill_icons/r10c/%s.png" % String(sn["id"]),
		"strip": "res://assets/skill_previews/r10c/%s.png" % (String(sn["id"]) if sn["kind"] == &"special" else String(parent).trim_prefix("sn:"))})


## Lead b3: ONE set of special icons with the HUD: a special's node uses lane D's master glyph (assets/ui/icons/specials/<node id>_12.png)
## when it exists, else this lane's own 12 px icon.
static func _special_glyph(sn: Dictionary) -> String:
	if sn.get("kind", &"") != &"special":
		return ""
	var p: String = "res://assets/ui/icons/specials/%s_12.png" % String(sn["id"])
	return p if ResourceLoader.exists(p) else ""


## MOVE (lead b3: the same row structure as the weapon pages): the relics and the dash modes down the left column, each movement skill on
## the row of the relic or dash mode it belongs to (skill_nodes.json "hangs", joined by a line), the rest in the free right-hand rows.
static func _move_nodes_r10() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var fxs: Dictionary = data().get("snode_fx", {}) as Dictionary
	var left: Array[Dictionary] = []
	var y: float = 52.0
	for sid: StringName in SkillTree.branch_nodes(MOVE_PAGE):
		var sn: Dictionary = SkillTree.node(sid)
		var n: Dictionary = _node(StringName("skill:%s" % sid), &"skill", String(sn["name"]).to_upper(), String(sn["desc"]), Rect2(R10_LEFT.position.x, y, R10_LEFT.size.x, R10_H),
			{"fx": ((data().get("skill_fx", {}) as Dictionary).get(String(sid), []) as Array).duplicate(), "col": 3, "row": out.size() + 1, "link": &"",
			"icon": "res://assets/skill_icons/r10c/relic_%s.png" % String(sid), "r10_plate": true})
		out.append(n)
		left.append(n)
		y += R10_DY
	y += 22.0
	var mods: Array[Dictionary] = []
	for m: Dictionary in SkillNodes.nodes(&"move"):
		mods.append(m)
	var used: Dictionary = {}
	for r: Variant in Loadout.options("dash_modes"):
		var rd: Dictionary = r as Dictionary
		var did: String = str(rd.get("id", ""))
		var n2: Dictionary = _node(StringName("dash:%s" % did), &"dash", str(rd.get("name", "")).to_upper(), str(rd.get("text", "")), Rect2(R10_LEFT.position.x, y, R10_LEFT.size.x, R10_H),
			{"fx": ((data().get("dash_fx", {}) as Dictionary).get(did, []) as Array).duplicate(), "col": 3, "row": 100 + out.size(),
			"icon": "res://assets/skill_icons/r10c/dash_%s.png" % did, "r10_plate": true})
		out.append(n2)
		left.append(n2)
		var hung: int = 0
		for m: Dictionary in mods:
			if String(m.get("hangs", "")) == "dash:%s" % did:
				hung += 1
		y += R10_DY * float(maxi(1, hung))
	# the skills: on their plate's row (stacked), then the free ones in the empty right-hand rows from the top
	var taken: Dictionary = {}
	for ln: Dictionary in left:
		var ry: float = (ln["rect"] as Rect2).position.y
		for m: Dictionary in mods:
			if String(m.get("hangs", "")) == String(ln["id"]):
				out.append(_snode(m, Rect2(R10_RIGHT.position.x, ry, R10_RIGHT.size.x, R10_H), &"", fxs, ln["id"]))
				used[m["id"]] = true
				taken[int(ry)] = true
				ry += R10_DY
	var fy: float = 52.0
	for m2: Dictionary in mods:
		if used.has(m2["id"]):
			continue
		while taken.has(int(fy)):
			fy += R10_DY
		out.append(_snode(m2, Rect2(R10_RIGHT.position.x, fy, R10_RIGHT.size.x, R10_H), &"", fxs, &""))
		taken[int(fy)] = true
	return out


## Lays the skill nodes of `sn_page` (specials first, then mods) down the side column from y0; returns the y under the last one.
static func _snode_column(out: Array[Dictionary], sn_page: StringName, w: StringName, y0: float) -> float:
	var y: float = y0
	var specials: int = 0
	var fxs: Dictionary = data().get("snode_fx", {}) as Dictionary
	for kind: StringName in [&"special", &"mod"]:
		var first: bool = true
		for sn: Dictionary in SkillNodes.nodes(sn_page):
			if sn["kind"] != kind:
				continue
			if kind == &"mod" and first:
				y += (SN_GAP if specials > 0 else 0.0)
			first = false
			var h: float = SN_SPECIAL_H if kind == &"special" else SN_MOD_H
			var req: Array = sn.get("requires", []) as Array
			out.append(_node(StringName("sn:%s" % sn["id"]), &"snode", String(sn["name"]), String(sn["desc"]), Rect2(SIDE_X, y, SIDE_W, h),
				{"sid": sn["id"], "cost": int(sn.get("cost", 0)), "weapon": w, "col": 3, "row": 100 + out.size(), "link": &"",
				"needs": StringName("sn:%s" % req[0]) if not req.is_empty() else &"", "fx": (fxs.get(String(sn["id"]), []) as Array).duplicate(),
				"snode_kind": kind}))
			y += SN_SPECIAL_DY if kind == &"special" else SN_MOD_DY
			if kind == &"special":
				specials += 1
	return y


## Run 12 D: the skill key's rows of every weapon (data/skill_nodes.json kind "skill"), under the forms on the ARMS page.
const ARMS_SKILL_Y: float = 162.0
const ARMS_SKILL_DY: float = 18.0


static func _arms_nodes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var fxs: Dictionary = data().get("snode_fx", {}) as Dictionary
	for c: int in GearPanel.ARMS_WEAPONS.size():
		var w: StringName = GearPanel.ARMS_WEAPONS[c]
		var y: float = ARMS_SKILL_Y
		for sn: Dictionary in SkillNodes.nodes(SN_PAGE[w]):
			if sn["kind"] != &"skill":
				continue
			var r: Rect2 = Rect2(GearPanel.ARMS_X0 + float(c) * GearPanel.ARMS_DX, y, GearPanel.FORM_SIZE.x, GearPanel.FORM_SIZE.y)
			var n: Dictionary = _snode(sn, r, w, fxs, &"")
			n["element"] = StringName(str(sn.get("element", "")))
			n["icon"] = ""
			if n["element"] != &"":
				n["plate"] = String(n["element"]).to_upper()  # pass 2: the column already says which skill; "STORM SKYFA" was cut off
			out.append(n)
			y += ARMS_SKILL_DY
	return out


## Where the "Skills" caption of a page goes (the y above its first mod), -1 when it has none.
static func skills_caption_y(ns: Array[Dictionary]) -> float:
	for n: Dictionary in ns:
		if n["kind"] == &"snode" and n.get("snode_kind", &"") == &"mod":
			return (n["rect"] as Rect2).position.y - 5.0
	return -1.0


static func _path_fx(w: StringName, p: StringName, t: int, base_fx: Array) -> Array:
	var table: Dictionary = ((UpgradePaths.row_of(w).get(String(p), {}) as Dictionary).get("finisher", {}) as Dictionary)
	var best: String = ""
	for k: Variant in table.keys():
		if int(str(k)) <= t and (best == "" or int(str(k)) > int(best)):
			best = str(k)
	var out: Array = []
	if best != "":
		out.append(String(table[best]))
	if not base_fx.is_empty():
		out.append(String(base_fx[base_fx.size() - 1]))
	return out


static func _path_text(w: StringName, p: StringName, t: int) -> String:
	var r: Dictionary = (UpgradePaths.row_of(w).get(String(p), {}) as Dictionary)
	var parts: PackedStringArray = []
	var status: String = String(r.get("status", ""))
	var hits: Variant = _at_tier(r.get("status_hits", {}) as Dictionary, t)
	if status != "" and hits is Array and not (hits as Array).is_empty():
		var hs: PackedStringArray = []
		for h: Variant in (hits as Array):
			hs.append(str(int(h)))
		var nth: PackedStringArray = []  # Run 13 E (critic b1: "hit 3" is jargon)
		for h2: String in hs:
			nth.append(h2 + {"1": "st", "2": "nd", "3": "rd"}.get(h2, "th"))
		parts.append("%s on the %s swing of a combo" % [STATUS_VERB.get(status, status), " and ".join(nth)])
	var jumps: Variant = _at_tier(r.get("chain_jumps", {}) as Dictionary, t)
	if jumps != null:
		parts.append("chains %d jumps" % int(jumps))
	var missiles: Variant = _at_tier(r.get("missile_count", {}) as Dictionary, t)
	if missiles != null:
		parts.append("%d missiles" % int(missiles))
	if String(r.get("projectile", "")) == "homing":
		parts.append("homing shots")
	parts.append("a bigger finisher" if t < MAX_TIER else "Ichor gold finisher and a smite")
	return ", ".join(parts)


## A table keyed by the first tier where a value changes: the value in force at tier t (null before the first key).
static func _at_tier(table: Dictionary, t: int) -> Variant:
	var best: int = -1
	for k: Variant in table.keys():
		var ki: int = int(str(k))
		if ki <= t and ki > best:
			best = ki
	return table[str(best)] if best >= 0 and table.has(str(best)) else null


static func _alt_attack(row: Dictionary) -> AttackData:
	var aid: String = str(row.get("attack", ""))
	if aid == "":
		return null
	var p: String = Loadout.ALT_DIR + aid + ".tres"
	return load(p) as AttackData if ResourceLoader.exists(p) else null


static func _move_nodes() -> Array[Dictionary]:
	return _move_nodes_r10()


## Run 13 E (critic b3: the GEAR tab's old two-slot list beside the panel's three trinket slots): with GRIMOIRE HELP on, this page lists what
## the panel's slots take: every trinket, then the boots, as plates with the icon, the name, the state and the price. A click does what the panel's
## own tile does (GearPanel.activate: wear, take off, buy), so there is one set of slots in the whole book.
const GEAR_TRINKET_DY: float = 25.0
const GEAR_LIST: Rect2 = Rect2(18.0, 0.0, 200.0, 21.0)


static func _gear_nodes_r13() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var y: float = 58.0
	for slot: String in ["acc", "boots"]:
		if slot == "boots":
			y += 20.0  # room for the "Boots" caption
		for r: Dictionary in Inventory.items():
			var id: StringName = StringName(str(r.get("id", "")))
			if str(r.get("slot", "")) != slot or bool(r.get("hidden", false)) or r.has("weapon"):
				continue
			out.append(_node(StringName("gtrinket:%s" % id), &"gitem", str(r.get("name", "")), str(r.get("effect", "")), Rect2(GEAR_LIST.position.x, y, GEAR_LIST.size.x, GEAR_LIST.size.y),
				{"item": id, "cost": int(r.get("ichor_cost", 0)), "col": 0, "row": out.size() + 1, "r10_plate": true, "icon_tex": UiStyle.item_icon(id), "plate": str(r.get("name", "")).to_upper()}))
			y += GEAR_TRINKET_DY
	return out


## Where the "Boots" caption of the GEAR page goes (the y above its first boots plate), -1 when there is none.
static func boots_caption_y(ns: Array[Dictionary]) -> float:
	for n: Dictionary in ns:
		if n.get("kind", &"") == &"gitem" and str(Inventory.item(n.get("item", &"")).get("slot", "")) == "boots":
			return (n["rect"] as Rect2).position.y - 5.0
	return -1.0


static func _gear_nodes() -> Array[Dictionary]:
	return _gear_nodes_r13()


# ------------------------------------------------------------------ state
static func is_worn(n: Dictionary) -> bool:
	match n["kind"]:
		&"gitem":
			return Inventory.wears(n["item"])
		&"snode":
			return SkillNodes.is_equipped(n["sid"])
		&"alt":
			return Loadout.rmb_of(n["weapon"]) == StringName(String(n["id"]).trim_prefix("alt:"))
		&"dash":
			return Loadout.selected_dash() == StringName(String(n["id"]).trim_prefix("dash:"))
		&"acc":
			return Loadout.has_accessory(StringName(String(n["id"]).trim_prefix("acc:")))
	return false


static func state(n: Dictionary, hero: Object = null) -> StringName:
	var test: bool = Loadout.test_mode
	match n["kind"]:
		&"gitem":  # Run 13 E: a gear plate on the GEAR page: yours (worn or not), for sale (can pay / can't), or locked (needs another first)
			var gid: StringName = n["item"]
			if Inventory.owns(gid):
				return &"owned"
			if not Inventory.needs_met(gid):
				return &"locked"
			return &"ready" if Inventory.can_afford(int(n.get("cost", 0))) else &"short"
		&"snode":  # Run 10 C3: owned / equipped = lit (worn = the equipped special), can buy = ready, can't pay = short, prerequisite missing = locked
			match SkillNodes.state(n["sid"]):
				&"owned", &"equipped":
					return &"owned"
				&"can_buy":
					return &"ready"
			return &"short" if SkillNodes.requirements_met(n["sid"]) else &"locked"
		&"tier":
			var w: StringName = n["weapon"]
			var t: int = int(n["tier"])
			var owned_tier: int = tier(w)
			var p: StringName = n["path"]
			var chosen: StringName = chosen_path(w)
			if test:
				return &"owned" if (t <= owned_tier and (p == &"" or chosen == &"" or chosen == p)) else &"ready"
			if p == &"":
				if t <= owned_tier:
					return &"owned"
				return _buyable(n, t == owned_tier + 1)
			# a path node
			if t <= owned_tier:
				return &"owned" if chosen == &"" or chosen == p else &"other"
			if t == owned_tier + 1 and (t == FORK_TIER or chosen == p or chosen == &""):
				return _buyable(n, true)
			return &"locked"
		&"alt":
			var wk: StringName = n["weapon"]
			var alt_id: StringName = StringName(String(n["id"]).trim_prefix("alt:"))
			if not Loadout.is_unlocked(&"rmb_alt", StringName("%s:%s" % [wk, alt_id]), hero):
				return &"locked"
			return &"owned" if is_worn(n) else &"ready"
		&"skill":
			var sid: StringName = StringName(String(n["id"]).trim_prefix("skill:"))
			# a passive (upgrade) only counts while its own switch is on (SkillTree.mod); UNLOCK ALL alone does not turn it on
			var on: bool = SkillTree.is_unlocked(sid) and (SkillTree.node(sid).get("kind", "") != "upgrade" or F2Tunables.get_b(SkillTree.toggle_id(sid), false))
			if on:
				return &"owned"
			if test:
				return &"ready"
			var prev: StringName = SkillTree.node(sid).get("prev", &"")
			return &"ready" if prev == &"" or SkillTree.is_unlocked(prev) else &"locked"
		&"dash":
			var mode: StringName = StringName(String(n["id"]).trim_prefix("dash:"))
			if not Loadout.is_unlocked(&"dash_mode", mode, hero):
				return &"locked"
			return &"owned" if is_worn(n) else &"ready"
		&"acc":
			return &"owned" if is_worn(n) else &"ready"
		&"slot":
			var slot: int = int(String(n["id"]).trim_prefix("slot:"))
			return &"owned" if Loadout.accessories()[slot] != &"" else &"locked"
	return &"locked"


static func _buyable(n: Dictionary, next_in_line: bool) -> StringName:
	if not next_in_line:
		return &"locked"
	return &"ready" if Loadout.can_afford(int(n["cost"])) else &"short"


## What the node says it needs when it cannot be taken (the line under the text).
static func needs_text(n: Dictionary, hero: Object = null) -> String:
	match n["kind"]:
		&"snode":
			return SkillNodes.why_locked(n["sid"])
		&"tier":
			var st: StringName = state(n, hero)
			if st == &"short":
				return "NEEDS %d %s" % [int(n["cost"]), currency()]
			if st == &"locked":
				var w: StringName = n["weapon"]
				var t: int = int(n["tier"])
				if t > tier(w) + 1:
					return "TAKE TIER %d FIRST" % (t - 1)
				return "THE OTHER PATH IS PICKED"
		&"alt":
			if state(n, hero) == &"locked":
				return "NEEDS THE RIGHT-CLICK MOVE (SWITCH IT ON)"
		&"dash":
			if state(n, hero) == &"locked":
				var need: String = str(DASH_NEEDS_TEXT.get(String(n["id"]).trim_prefix("dash:"), ""))
				return "NEEDS %s" % need if need != "" else "LOCKED"
		&"skill":
			if state(n, hero) == &"locked":
				return "NEEDS THE ONE BEFORE IT"
	return ""


const STATUS_VERB: Dictionary = {"bleeding": "Bleeds", "burning": "Burns", "shocked": "Shocks", "cursed": "Curses", "poisoned": "Poisons", "frozen": "Freezes"}
const DASH_NEEDS_TEXT: Dictionary = {"hook": "THE LEVIATHAN LINE", "ram": "THE RAMPART SIGIL"}


static func cost_text(n: Dictionary, hero: Object = null) -> String:
	if n["kind"] == &"snode":
		if SkillNodes.is_owned(n["sid"]):
			return "TAKEN"
		return "FREE (TEST MODE)" if Loadout.test_mode else "%d %s" % [int(n["cost"]), currency()]
	if n["kind"] != &"tier":
		return "FREE"
	var st: StringName = state(n, hero)
	if st == &"owned" or st == &"other":
		return "TAKEN"
	if Loadout.test_mode:
		return "FREE (TEST MODE)"
	return "%d %s" % [int(n["cost"]), currency()]


## The preview's effect id: the first of the node's candidates that has a sheet, else the weapon's own.
static func fx_for(n: Dictionary) -> StringName:
	for c: Variant in (n["fx"] as Array):
		if FxSpawner.has_fx(StringName(String(c))):
			return StringName(String(c))
	return &""


# ------------------------------------------------------------------ what a click does
## Returns what happened: bought, set (test mode), switched (path), equipped, unequipped, toggled, short, locked, none.
static func activate(n: Dictionary, hero: Object = null) -> StringName:
	if n.is_empty():
		return &"none"
	var st: StringName = state(n, hero)
	match n["kind"]:
		&"snode":  # Run 10 C3: one click buys (and equips a special), or equips an owned special
			var r: StringName = SkillNodes.click(n["sid"])
			if r == &"locked":
				return &"short" if SkillNodes.requirements_met(n["sid"]) else &"locked"
			return r
		&"tier":
			var w: StringName = n["weapon"]
			var t: int = int(n["tier"])
			var p: StringName = n["path"]
			if Loadout.test_mode:
				set_tier(w, t)
				if p != &"":
					pick_path(w, p)
				return &"set"
			match st:
				&"ready":
					if not Loadout.spend(int(n["cost"])):
						return &"short"
					set_tier(w, t)
					if p != &"" and t == FORK_TIER:
						pick_path(w, p)
					return &"bought"
				&"other":
					pick_path(w, p)
					return &"switched"
				&"short":
					return &"short"
				&"owned":
					return &"none"
			return &"locked"
		&"alt":
			if st == &"locked":
				return &"locked"
			Loadout.set_value("rmb_alt:%s" % String(n["weapon"]), String(n["id"]).trim_prefix("alt:"))
			return &"equipped"
		&"dash":
			if st == &"locked":
				return &"locked"
			Loadout.set_value("dash_mode", String(n["id"]).trim_prefix("dash:"))
			return &"equipped"
		&"acc":
			var aid: StringName = StringName(String(n["id"]).trim_prefix("acc:"))
			var worn: Array[StringName] = Loadout.accessories()
			if worn.has(aid):
				Loadout.set_value("accessory:%d" % worn.find(aid), "")
				return &"unequipped"
			var slot: int = worn.find(&"")
			Loadout.set_value("accessory:%d" % (slot if slot >= 0 else 0), String(aid))
			return &"equipped"
		&"slot":
			var s: int = int(String(n["id"]).trim_prefix("slot:"))
			if Loadout.accessories()[s] == &"":
				return &"none"
			Loadout.set_value("accessory:%d" % s, "")
			return &"unequipped"
		&"skill":
			var sid: StringName = StringName(String(n["id"]).trim_prefix("skill:"))
			if st == &"locked":
				return &"locked"
			if F2Tunables.get_b(SkillTree.toggle_id(sid), false):
				SkillTree.lock(sid)
			else:
				SkillTree.unlock(sid)
			return &"toggled"
	return &"none"
