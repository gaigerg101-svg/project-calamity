class_name R63Yard
extends RefCounted
## Run 63 W (WORLD > R63 YARD; GG 1 Dec ~22:00: "remove 2 unessisary tutorial rooms that take too long" + "add a few more background for tutorial
## and one of the jumping sections just looks off ... they all need to look differnt"). docs/goal63/W1_YARD_TABLE.md is the contract.
## ON: the yard's table (after Run 60 / 61's) loses TOUCH and HOLD JUMP; JUMP's third lamp is the held jump (a pale terrace in two steps that
## stands on the floor: the first step is a plain held jump, the second is the lamp, the gate is at the top); DROP's three layers are re-laid to
## start at the terrace's height (130 / 200 / 270); the art reads art/arenas/yard63/place63.json: three backdrops (one per three rooms) and a kit
## set per room. OFF = today's eleven rooms, node for node.

const PLACE63: String = "res://art/arenas/yard63/place63.json"
const CUT: Array[String] = ["touch", "hold_jump"]
## The JUMP room's terrace (room-local): T1 the first step (a held jump from the floor), T2 the top step (the lamp), the gate at T2's height.
const T1: Array = [400, 225, 240, 95]
const T2: Array = [520, 130, 120, 95]
const T2_TOP: float = 130.0
const DROP_LAYERS: Array = [{"y": 130, "door": 520}, {"y": 200, "door": 80}, {"y": 270, "door": 520}]

static var on_override: int = -1  ## tests and tools: 0 / 1 pins the answer; -1 reads the row
static var place_path: String = PLACE63  ## tests point it elsewhere


static func on() -> bool:
	if on_override >= 0:
		return on_override == 1
	return R63Scope.yard()


## The nine-room table: a copy of `src` (never edited in place).
static func shape(src: Dictionary) -> Dictionary:
	var out: Dictionary = src.duplicate(true)
	var kept: Array = []
	for r: Variant in out.get("rooms", []) as Array:
		var rd: Dictionary = r as Dictionary
		var id: String = String(rd.get("id", ""))
		if CUT.has(id):
			continue
		match id:
			"jump":
				_jump(rd)
			"drop":
				_drop(rd)
			"weapon":
				_weapon(rd, three_weapons())
		kept.append(rd)
	for k: int in kept.size():
		(kept[k] as Dictionary)["lesson"] = k + 1
	out["rooms"] = kept
	out["r63_yard"] = true
	return out


static func _jump(rd: Dictionary) -> void:
	var things: Array = []
	for t: Variant in rd.get("things", []) as Array:
		if String((t as Dictionary).get("kind", "")) != "log":
			things.append(t)
	things.append({"kind": "ledge", "id": "HJ", "top": T2_TOP, "x0": float(T2[0]), "x1": 640.0 - 24.0})
	rd["things"] = things
	var solids: Array = (rd.get("solids", []) as Array).duplicate()
	solids.append(T1.duplicate())
	solids.append(T2.duplicate())
	rd["solids"] = solids
	var steps: Array = []
	for s: Variant in rd.get("steps", []) as Array:
		if String((s as Array)[1]) != "log":
			steps.append(s)
	steps.append(["HJ", "rise"])
	rd["steps"] = steps
	rd["gate"] = {"bottom": T2_TOP, "lamps": 3, "wall_below": true}
	var pls: Array = (rd.get("plates", []) as Array).duplicate(true)
	pls.append({"cap": "hold_jump", "action": "jump", "picto": "high_jump", "at": [456, 225]})
	rd["plates"] = pls


static func _drop(rd: Dictionary) -> void:
	rd["layers"] = DROP_LAYERS.duplicate(true)
	rd["entry"] = [200, 130]
	# the readers (round 1): three DROP signs overlapped each other and his head and "floated": ONE sign, on the top layer, clear of his entry
	rd["plate"] = {"cap": "drop", "action": "move_down", "picto": "drop", "at": [380, 130]}
	rd.erase("plates")
	var things: Array = []
	for t: Variant in rd.get("things", []) as Array:
		if String((t as Dictionary).get("kind", "")) != "redbag":
			things.append(t)
	rd["things"] = things


## C4 (GG: "game needs to show how to right click with weapon and have a moment fo rthat"): THE WEAPON room is the right-click moment. Each
## iron here breaks ONLY to a special (a plain blow gives the dull spark), carries a big RMB cap over it while it is the lit one, and his bar is
## full on entry and again after each iron (R58Lessons.r63_full_bar). With SKILLS > R63 THREE WEAPONS ON: one iron per weapon in key order
## (1 sword, 2 magic, 3 bow), each answering only its own weapon's special; the cap shows the key to switch to it. OFF: today's room (the target,
## the iron's two bands), with the cap and the full bar. Tab's lamp (Run 61) stays last.
const IRONS: Array = [["ferrum", "1", 196], ["arcanum", "2", 320], ["sagitta", "3", 444]]


static var three_override: int = -1  ## tests: 0 / 1 pins the three-weapon layout


## The three-weapon layout needs lane K's row AND lane K's code (R63Weapons: all three owned at the spar's end); either missing = one iron.
static func three_weapons() -> bool:
	if three_override >= 0:
		return three_override == 1
	if not R63Scope.three_weapons():
		return false
	for c: Dictionary in ProjectSettings.get_global_class_list():
		if String(c.get("class", "")) == "R63Weapons":
			return true
	return false


static func _weapon(rd: Dictionary, three: bool) -> void:
	rd["r63_rmb"] = true
	if not three:
		return
	var tab: Array = []
	for s: Variant in rd.get("steps", []) as Array:
		if String((s as Array)[1]) == "tab":
			tab.append(s)
	var things: Array = []
	var steps: Array = []
	for w: Variant in IRONS:
		var wa: Array = w as Array
		things.append({"kind": "iron", "id": "iron_" + String(wa[0]), "at": [int(wa[2]), 320], "bands": 1, "weapon": String(wa[0]), "key": String(wa[1])})
		steps.append(["iron_" + String(wa[0]), "special"])
	steps.append_array(tab)
	rd["things"] = things
	rd["steps"] = steps
	var g: Dictionary = (rd.get("gate", {}) as Dictionary).duplicate()
	g["lamps"] = steps.size()
	rd["gate"] = g
	var pls: Array = []
	for pl: Variant in rd.get("plates", []) as Array:
		var cap: String = String((pl as Dictionary).get("cap", ""))
		if cap == "attack":
			continue  # no plain-blow lamp in this room any more
		if cap == "r58_special":
			(pl as Dictionary)["at"] = [96, 320]
		pls.append(pl)
	rd["plates"] = pls


## The big RMB cap over a lit iron: a framed box in the weapon's own colour (never gold) with the switch key (three weapons) and RMB, a chevron
## down to the iron, bobbing 1 px every 30 ticks; drawn only while its iron is the room's lit step.
class RmbCap:
	extends Node2D

	const COLORS: Dictionary = {&"ferrum": Color("ff7a66"), &"arcanum": Color("8f80f0"), &"sagitta": Color("2ed0be"), &"": Color("d9cbb0")}
	const INK: Color = Color("0b0912")
	const IVORY: Color = Color("f8f2e0")
	var lessons: Object = null  ## R58Lessons
	var room_i: int = -1
	var pid: String = ""
	var weapon: StringName = &""
	var key: String = ""
	var f: int = 0
	var _font: Font = null
	var _shown: bool = false

	func _ready() -> void:
		z_index = 30
		_font = DamageNumber.pixel_font()

	func lit() -> bool:
		if lessons == null:
			return false
		var cs: Array = lessons.call(&"cur_step", room_i) as Array
		return not cs.is_empty() and String(cs[0]) == pid

	func _physics_process(_d: float) -> void:
		f += 1
		var s: bool = lit()
		if s != _shown or f % 30 == 0:
			_shown = s
			visible = s
			queue_redraw()

	func _colour() -> Color:
		var w: StringName = weapon
		if w == &"" and lessons != null:
			var h: Hero = lessons.get(&"hero") as Hero
			if h != null and h.combat != null:
				w = h.combat.weapon  # one weapon: the cap wears the colour of the weapon in his hand
		return COLORS.get(w, COLORS[&""]) as Color

	## A mouse drawn 16 x 24 (whole px) with its RIGHT button filled in the weapon's colour, then (the switch key and) RMB, in a frame 2 px thick.
	func _draw() -> void:
		if not _shown:
			return
		var c: Color = _colour()
		var bob: float = 0.0 if (f / 30) % 2 == 0 else -1.0
		var words: String = ("%s  then  RMB" % key) if key != "" else "RMB"
		var tw: float = _font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, OpeningKeyPrompt.FONT_SIZE).x if _font != null else 30.0
		var w: float = 10.0 + 16.0 + 8.0 + roundf(tw) + 10.0
		var h: float = 34.0
		var x0: float = -roundf(w * 0.5)
		var y0: float = -h + bob
		draw_rect(Rect2(x0 - 3.0, y0 - 3.0, w + 6.0, h + 6.0), INK)
		draw_rect(Rect2(x0 - 2.0, y0 - 2.0, w + 4.0, h + 4.0), c)
		draw_rect(Rect2(x0, y0, w, h), INK)
		var mx: float = x0 + 10.0
		var my: float = y0 + 5.0
		draw_rect(Rect2(mx + 1.0, my, 14.0, 24.0), IVORY)  # the mouse's body
		draw_rect(Rect2(mx, my + 1.0, 16.0, 22.0), IVORY)
		draw_rect(Rect2(mx + 2.0, my + 1.0, 12.0, 22.0), INK)
		draw_rect(Rect2(mx + 2.0, my + 1.0, 5.0, 9.0), Color("3a3350"))  # the left button, dark
		draw_rect(Rect2(mx + 9.0, my + 1.0, 5.0, 9.0), c)  # the RIGHT button, lit
		draw_rect(Rect2(mx + 8.0, my + 1.0, 1.0, 9.0), IVORY)
		draw_rect(Rect2(mx + 2.0, my + 10.0, 12.0, 1.0), IVORY)
		if _font != null:
			draw_string(_font, Vector2(mx + 24.0, y0 + 22.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, OpeningKeyPrompt.FONT_SIZE, IVORY)
		for k: int in 5:  # the chevron down to the iron
			draw_rect(Rect2(-4.0 + float(k), y0 + h + 4.0 + float(k), 9.0 - 2.0 * float(k), 1.0), c)


# ------------------------------------------------------------------ the art's side (R58TutorialArt asks these while the row is ON)

static func read_place() -> Dictionary:
	if not FileAccess.file_exists(place_path):
		return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(place_path))
	return v as Dictionary if v is Dictionary else {}


## The set a room id belongs to (B1 / B2 / B3) and its kit, from place63.json "rooms".
static func room_cfg(place: Dictionary, id: String) -> Dictionary:
	return (place.get("rooms", {}) as Dictionary).get(id, {}) as Dictionary


static func kit_cfg(place: Dictionary, kit: String) -> Dictionary:
	return (place.get("kits", {}) as Dictionary).get(kit, {}) as Dictionary


## The yard's bands, one set per group of rooms, each clipped to its rooms' x range (the seam stands behind a gate's arch and pier).
class Bands:
	extends Node2D

	var sprites: Array[Sprite2D] = []
	var rates: Array[float] = []
	var x0s: Array[float] = []  ## the set's first world x
	var x1s: Array[float] = []  ## the set's end world x
	var widths: Array[float] = []
	var offs: Array[float] = []  ## -1 = the band crosses its set's rooms (fitted parallax); >= 0 = one room's own still view: this many px into the picture
	var flips: Array[bool] = []
	const ROOM_K: float = 0.35  ## a room's own view slides at this fraction of the camera while the camera slides between rooms (behind the pier)

	## One room's own view of a picture (the readers, round 1: inside a band the rooms read as one room): `x_off` px into it, flipped or not.
	func add_room(t: Texture2D, d: Dictionary, rx0: float) -> void:
		if t == null:
			return
		add(t, d, rx0, rx0 + 640.0)
		offs[offs.size() - 1] = float(d.get("x_off", 0))
		flips[flips.size() - 1] = bool(d.get("flip", false))
		sprites[sprites.size() - 1].flip_h = bool(d.get("flip", false))

	func add(t: Texture2D, d: Dictionary, sx0: float, sx1: float) -> void:
		if t == null:
			return
		var sp: Sprite2D = Sprite2D.new()
		sp.name = "R63Band_%s_%d" % [String(d.get("name", "band")), int(sx0)]
		sp.centered = false
		sp.texture = t
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.region_enabled = true
		sp.z_index = int(d.get("z", -40))
		sp.position.y = float(int(d.get("y", 0)))
		add_child(sp)
		var rooms: float = maxf(1.0, roundf((sx1 - sx0) / 640.0))
		sprites.append(sp)
		rates.append(maxf(0.0, float(t.get_width()) - 640.0) / (640.0 * maxf(1.0, rooms - 1.0)))
		x0s.append(sx0)
		x1s.append(sx1)
		widths.append(float(t.get_width()))
		offs.append(-1.0)
		flips.append(false)

	func _process(_d: float) -> void:
		place_all()

	func left_edge() -> float:
		if not is_inside_tree():
			return 0.0
		var ct: Transform2D = get_viewport().get_canvas_transform()
		var p: Node2D = get_parent() as Node2D
		var gx: float = p.global_position.x if p != null else 0.0
		return roundf((ct.affine_inverse() * Vector2.ZERO).x - gx)

	## Each band: its picture's left edge on screen = -(left - x0) * rate (whole px); only the part of the screen inside [x0, x1) shows it.
	func place_all() -> void:
		var left: float = left_edge()
		for i: int in sprites.size():
			var sp: Sprite2D = sprites[i]
			var pic_x: float = -roundf(maxf(0.0, left - x0s[i]) * rates[i])  # the parallax: the picture slides (w - 640) px over its rooms
			if left < x0s[i]:
				pic_x = x0s[i] - left  # the set starts inside the view: its picture starts at its first x
			if offs[i] >= 0.0:  # a room's own still view
				pic_x = roundf((x0s[i] - left) * ROOM_K) - offs[i]
			var vis_l: float = maxf(0.0, x0s[i] - left)
			var vis_r: float = minf(640.0, x1s[i] - left)
			if vis_r <= vis_l:
				sp.visible = false
				continue
			sp.visible = true
			var src_l: float = vis_l - pic_x
			var w: float = minf(vis_r - vis_l, widths[i] - src_l)
			if w <= 0.0:
				sp.visible = false
				continue
			if flips[i]:  # flip_h draws the region mirrored: the mirrored picture's [src_l, src_l + w) is the picture's [W - src_l - w, W - src_l)
				sp.region_rect = Rect2(widths[i] - src_l - w, 0.0, w, float(sp.texture.get_height()))
			else:
				sp.region_rect = Rect2(src_l, 0.0, w, float(sp.texture.get_height()))
			sp.position.x = left + vis_l
