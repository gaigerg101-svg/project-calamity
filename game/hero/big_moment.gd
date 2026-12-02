class_name BigMoment
extends RefCounted
## Run 25 lane A (GG, 15 Nov: "upgrades or accessories but those all have to be big moments"): one grammar for every pickup in BEGIN, the
## three weapons at their shrines and the six room rewards at their altars (rooms/showcase/chain.gd "rewards").
## The glyph: the item's own drawing (its 16 px icon; the bow: its real upright bow drawing; the grapple: its hook head) with a 1 px rim in
## the item's light colour, so a dark drawing reads on a dark room (the Run 24 critic: the bow read as a black X).
## The grammar (A2, BigMoment.play): the enemies and their shots freeze (<= 0.25 s, shorter on a repeat; he never does), the room's pictures dim
## (lane L's RoomLights.dim, or the same dim here as a fallback: a fall, never a flash), a banded light and a drawn burst open from the item in
## its own ramp, the item flies into his hand and he holds it up in the cast-up drawing (standing only), one card (its name and one line), the
## tier-up sting, the instant 2x smash only behind SMASH ZOOM (OFF). At most 2.0 s; any key after 0.5 s ends it; he is never held.

## One line per reward: what he sees or feels at once (the gear.json "effect" is a sentence; the card holds one short line).
const CARDS: Dictionary[StringName, String] = {
	&"anchor_greaves": "ANCHOR GREAVES: IN THE AIR, DOWN + DASH TO SLAM",
	&"storm_choker": "STORM CHOKER: A PERFECT PARRY THUNDERS",
	&"well_stone_1": "WELL STONE: +20 MANA",
	&"well_stone_2": "WELL STONE II: +20 MANA",
	&"well_stone_3": "WELL STONE III: +20 MANA",
	&"whisper_rapier": "WHISPER RAPIER: NEW FORM, TAB TO WEAR IT",
}
const CARD_F: int = 120
const OVER_HEAD: Vector2 = Vector2(0.0, -62.0)
## Each item's own ramp, dark -> light (art/palette.json colours only; nothing gold: gold means parry). The grapple gets a colour of its own
## at last (the critic: it was white): the hollow sea-green of the Leviathan line.
const RAMPS: Dictionary[StringName, Array] = {
	&"grapple": ["#193340", "#3b666a", "#6a8e83", "#aab394", "#f8f2e0"],
	&"arcanum": ["#2e2273", "#5b47c9", "#8f80f0", "#d0c8ff", "#f8f2e0"],
	&"sagitta": ["#0c3f4c", "#14808a", "#2ed0be", "#9af5dc", "#f8f2e0"],
	&"anchor_greaves": ["#23202b", "#4a4e5c", "#766c98", "#d9cbb0", "#f8f2e0"],
	&"storm_choker": ["#2e2742", "#4666e0", "#8f80f0", "#d0c8ff", "#f8f2e0"],
	&"well_stone": ["#1a1526", "#2e2273", "#4666e0", "#b5b4d0", "#f8f2e0"],
	&"whisper_rapier": ["#2e2742", "#4a4166", "#766c98", "#b5b4d0", "#f8f2e0"],
}
const BOW_SHEET: String = "res://assets/approved/hero_pl/bow/bow_d08.png"  ## cell 0 of row 0: the bow upright, string and all
const BOW_CELL: int = 96  ## a 16 x 2 sheet of 96 px cells (BowLayer)
const HOOK_SHEET: String = "res://assets/approved/fx/relic_hook/relic_hook.png"
const HOOK_UP: int = 12

static var plays: int = 0  ## tests
static var last_card: String = ""
static var log_lines: Array[String] = []
static var _glyphs: Dictionary = {}  ## key -> Texture2D


static func reset_for_test() -> void:
	mana_gain_at = -1
	plays = 0
	last_card = ""
	log_lines.clear()


## The ramp of a weapon or a reward (the three Well Stones share one).
static func ramp(key: StringName) -> Array[Color]:
	var k: StringName = &"well_stone" if String(key).begins_with("well_stone") else key
	var r: Array = RAMPS.get(k, RAMPS[&"whisper_rapier"]) as Array
	var out: Array[Color] = []
	for h: Variant in r:
		out.append(Color(String(h)))
	return out


## The item's drawing with a 1 px rim in its light colour (cropped to its pixels), cached. `rim` 2: a second ring outside it in the
## ramp's middle colour (the Build 2 looks: the item reads bigger and brighter, drawn at native size, never scaled).
static func glyph(key: StringName, rim_px: int = 1) -> Texture2D:
	var ck: String = "%s|%d" % [key, rim_px]
	if _glyphs.has(ck):
		return _glyphs[ck] as Texture2D
	var img: Image = _source(key)
	var tex: Texture2D = null
	if img != null:
		img.convert(Image.FORMAT_RGBA8)
		var used: Rect2i = img.get_used_rect()
		if used.size.x > 0:
			img = img.get_region(used)
		var pad: int = clampi(rim_px, 1, 2)
		var w: int = img.get_width() + 2 * pad
		var h: int = img.get_height() + 2 * pad
		var out: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
		out.fill(Color(0, 0, 0, 0))
		out.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(pad, pad))
		var rim: Color = ramp(key)[3]
		var solid: Dictionary[Vector2i, bool] = {}
		for y: int in h:
			for x: int in w:
				var c: Color = out.get_pixel(x, y)
				if c.a > 0.5:
					solid[Vector2i(x, y)] = true
					c.a = 1.0
					out.set_pixel(x, y, rim if _goldish(c) else c)  # gold means parry only (the hook's pale-gold tip)
				else:
					out.set_pixel(x, y, Color(0, 0, 0, 0))
		for y: int in h:
			for x: int in w:
				if solid.has(Vector2i(x, y)):
					continue
				for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					if solid.has(Vector2i(x, y) + o):
						out.set_pixel(x, y, rim)
						break
		if pad >= 2:  # the outer ring, in the ramp's middle colour, round the first
			var ring1: Dictionary[Vector2i, bool] = {}
			for y: int in h:
				for x: int in w:
					if not solid.has(Vector2i(x, y)) and out.get_pixel(x, y).a > 0.5:
						ring1[Vector2i(x, y)] = true
			var mid: Color = ramp(key)[2]
			for y: int in h:
				for x: int in w:
					var q: Vector2i = Vector2i(x, y)
					if solid.has(q) or ring1.has(q):
						continue
					for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						if ring1.has(q + o):
							out.set_pixel(x, y, mid)
							break
		tex = ImageTexture.create_from_image(out)
	_glyphs[ck] = tex
	return tex


## A warm gold-ish pixel (the parry's colour family).
static func _goldish(c: Color) -> bool:
	return c.a > 0.5 and c.s > 0.35 and c.v > 0.55 and absf(c.h * 360.0 - 45.0) < 20.0


static func _source(key: StringName) -> Image:
	if key == &"sagitta" and ResourceLoader.exists(BOW_SHEET):
		return (load(BOW_SHEET) as Texture2D).get_image().get_region(Rect2i(0, 0, BOW_CELL, BOW_CELL))
	if key == &"grapple" and ResourceLoader.exists(HOOK_SHEET):
		return (load(HOOK_SHEET) as Texture2D).get_image().get_region(Rect2i(HOOK_UP * GrappleRope.CELL, 0, GrappleRope.CELL, GrappleRope.CELL))
	var path: String = String(Inventory.item(key).get("icon", ""))
	if path != "" and ResourceLoader.exists(path):
		return (load(path) as Texture2D).get_image()
	return null


## The card line for a reward. `how` is Chain._apply_reward's: &"grimoire" (its slot was full: it waits in the Grimoire) changes the line.
static func card_for(item: StringName, how: StringName = &"worn") -> String:
	var line: String = HintTable.card(String(item), CARDS.get(item, "") as String)  # Run 34 U: the hint table's short line while R34 SHORT HINTS is ON
	if line == "":
		line = String(Inventory.item(item).get("name", String(item))).to_upper()
	if how == &"grimoire":
		var nm: String = line.get_slice(":", 0)
		line = HintTable.card("in_grimoire", nm + ": IN THE GRIMOIRE, TAB", nm)
	return line


## A room's reward was taken at its altar (Chain.take_reward, `at` = where the item hung). With the row ON the big moment plays from there;
## OFF (Run 24 had no reward moments) the card only. `hero` may be null (a test with no room): the card still shows.
static func reward(hero: Node2D, item: StringName, how: StringName = &"worn", at: Vector2 = Vector2.INF) -> void:
	plays += 1
	last_card = card_for(item, how)
	var big: bool = on() and hero != null and is_instance_valid(hero) and hero.is_inside_tree()
	if big:
		play(hero, item, last_card, at if at.is_finite() else hero.global_position + OVER_HEAD)
	elif Loadout.moment != null:
		Loadout.moment.say_card(last_card, CARD_F)
	log_lines.append("reward %s: %s (%s)" % [item, last_card, "moment" if big else "card"])


# ------------------------------------------------------------------ A2: the grammar
## FX > R25 BIG MOMENTS (OFF = Run 24: the weapons' Run 24 moments, the rewards a card only) and its sub-row SMASH ZOOM (OFF by default: GG
## said "no camera zooms"; ON = the instant 2x smash on him, Beats' kit_smash, the locked camera rule's authored beat).
const ROW: StringName = &"r25a_big_moments"
const ZOOM_ROW: StringName = &"r25a_smash_zoom"
const MAX_F: int = 120  ## the whole moment, at most (2.0 s)
const SKIP_AFTER_F: int = 30  ## any input after 0.5 s ends it
const FREEZE_F: int = 15  ## enemies and shots (never him): 0.25 s the first time
const FREEZE_REPEAT_F: int = 8  ## and shorter on every later moment
const DIM_K: float = 0.55  ## asked of L's RoomLights.dim: the room's pictures to this x their light (a fall, never a rise)
const DIM_F: int = 72
## The fallback dim's own steps (self_modulate on the room's pictures, applied in linear light: 0.78 is about half the luminance). Down in
## 3 steps; back up in 8 steps of 3 ticks (each under +25 % mean luminance: the flash probe's bar), so the return is never a flash.
const FALL_STEPS: Array[float] = [0.92, 0.85, 0.78]
const RISE_STEPS: Array[float] = [0.80, 0.83, 0.86, 0.89, 0.92, 0.95, 0.98, 1.0]
const STEP_F: int = 3
const GLYPH_RISE_F: int = 8
const GLYPH_HOLD_F: int = 40  ## the item hangs where it appeared
const GLYPH_FLY_F: int = 10  ## then flies into his hand
const TAKE_F: int = 30  ## he holds it up in the cast-up drawing this long (standing still only)
const TAKE_CLIP: StringName = &"magic_cast_r"  ## his existing one-arm cast, aimed up (its "_up" drawings): the arm rises (drawing 2), then holds it up (3)
const TAKE_RAISE: int = 2
const TAKE_INDEX: int = 3
const TAKE_HAND: Vector2 = Vector2(3.0, -47.0)  ## the raised hand in that drawing, from his feet (facing right)
## The burst's light (lane L's shaped light pictures, banded): a tight tall glow on the item and a flat pool on the floor under it. Not one
## round disc: on L's lit pictures a 56 px disc read as an orb behind the item (L's lit-room check, 15 Nov).
const GLOW_RX: int = 12
const GLOW_RY: int = 18
const POOL_RX: int = 64
const POOL_RY: int = 6
const LIGHT_E: float = 1.0
const STING: StringName = &"tier_up"

## Run 25 Build 2 (the critic: "a nearly black room and a card, the item hardly visible"): the dim, the item's rim, the rays and an emblem
## behind the item per look. B = the Build 1 pick; D, E, F = the candidates (proofs/r25/a/big6_sheets).
##   dim: L's RoomLights.dim k (0.55 left the room at ~36 % luminance; ~0.78 keeps ~65 %); rim: 1 or 2 px of the item's light colours;
##   rays / ray_r1: how many and how far; emblem: a banded lozenge plate behind the hanging item (a gem's setting: a bright edge, a dark field).
const LOOKS: Dictionary[StringName, Dictionary] = {
	&"B": {"dim": 0.55, "rim": 1, "rays": 8, "ray_r1": 34.0, "emblem": false},
	&"D": {"dim": 0.78, "rim": 2, "rays": 8, "ray_r1": 48.0, "emblem": false},
	&"E": {"dim": 0.78, "rim": 2, "rays": 16, "ray_r1": 52.0, "emblem": true},
	&"F": {"dim": 0.85, "rim": 2, "rays": 16, "ray_r1": 52.0, "emblem": true},
}
static var style: StringName = &"E"  ## Build 2 pick: E (the dim at ~65 % luminance, a 2 px rim, the lozenge plate, 16 rays: proofs/r25/a/big6_sheets; B was the Build 1 pick)  ## A: rings; B: rays; C: the banded halo + rings + rays. Picked B by eye (proofs/r25/a/big1_sheets: A's ring reads as a target circle, C's disc as a ball round the item)
static var moments: int = 0  ## moments played this session (the freeze shortens after the first)
static var last: Dictionary = {}  ## tests: {"key", "freeze_f", "dim", "zoom", "parts", "ended_f", "skipped"}
static var current: Node = null


static func register_f2() -> void:
	if not F2Tunables.has(ROW):
		F2Tunables.add_toggle("FX", ROW, "R25 BIG MOMENTS", "ON (Run 25, GG: 'upgrades or accessories ... have to be big moments'): every pickup in BEGIN (the three weapons at their shrines, each room's reward at its altar) is one moment: the enemies and shots freeze (never you), the room dims, a banded light bursts from the item in its own colour, it flies into your hand, its name and one line on a card, a sting. Under 2 s; any key after 0.5 s ends it. OFF: the Run 24 weapon moments, the rewards a card only", true)
	if not F2Tunables.has(ZOOM_ROW):
		F2Tunables.add_toggle("FX", ZOOM_ROW, "R25 BIG MOMENTS: SMASH ZOOM", "ON: the big moment also cuts to an instant 2x on you for 0.4 s (never a smooth zoom). OFF by default: GG said 'no camera zooms'", false)


static func on() -> bool:
	return F2Tunables.get_b(ROW, true)


static func zoom_on() -> bool:
	return F2Tunables.get_b(ZOOM_ROW, false)


## The moment for `key` (a weapon step or a gear id) on `hero`, the item appearing at `from` (world px). Returns the node (null: no hero).
## A Well Stone's gain on the HUD (the Build 2 critic: make it felt): the physics tick it was taken (-1 none) and how much it added.
## HeroHud._draw_mana calls draw_mana_gain: the bar's new end lights up in steps, holds, and goes.
static var mana_gain_at: int = -1
static var mana_gain_amount: float = 0.0
const MANA_GAIN_F: int = 96


static func draw_mana_gain(c: CanvasItem, off: Vector2, bar_w: int, mana_max: float) -> void:
	if mana_gain_at < 0 or mana_max <= 0.0:
		return
	var u: int = Engine.get_physics_frames() - mana_gain_at
	if u < 0 or u > MANA_GAIN_F:
		return
	var from_x: int = clampi(roundi(float(bar_w) * (mana_max - mana_gain_amount) / mana_max), 0, bar_w)
	var seg: int = bar_w - from_x
	if seg <= 0:
		return
	var r: Array[Color] = ramp(&"well_stone")
	var lit: int = seg if u >= 24 else clampi(seg * (u / 6 + 1) / 4, 1, seg)  # the new length lights up in four steps
	var col: Color = r[4] if (u >= 24 and u < 72 and (u / 8) % 2 == 0) or u < 24 else r[3]
	for x: int in lit:
		if u >= 72 and (x + u / 4) % 2 == 1:
			continue  # thinning out by ordered dither, then gone
		c.draw_rect(Rect2(off.x + float(from_x + x), off.y, 1.0, 4.0), col)


## A moment is on screen now (the shrine hides its "Q GRIMOIRE" prompt meanwhile: GG's screenshot, the plate drew over it).
static func playing() -> bool:
	return current != null and is_instance_valid(current) and not (current as _Play).ended


## The numbers of the look in use (A and C keep B's).
static func look() -> Dictionary:
	return LOOKS.get(style, LOOKS[&"B"]) as Dictionary


static func play(hero: Node2D, key: StringName, card: String, from: Vector2) -> Node:
	if hero == null or not is_instance_valid(hero) or not hero.is_inside_tree():
		return null
	if current != null and is_instance_valid(current):
		(current as _Play).finish(false)
	var p: _Play = _Play.new()
	p.name = "BigMoment"
	p.hero = hero
	p.key = key
	p.card = card
	p.ramp_c = ramp(key)
	p.from = from
	p.freeze_f = FREEZE_F if moments == 0 else FREEZE_REPEAT_F
	moments += 1
	var host: Node = hero.get_parent()
	host.add_child(p)
	p.global_position = from.round()
	current = p
	return p


## The card's accent [head, arms, ring] in the item's colours.
static func hue(key: StringName) -> Array:
	var r: Array[Color] = ramp(key)
	return [r[3], r[2], r[1]]


## L's room dim (RoomLights.dim, lane L: the room's pictures only, never the fighters or the HUD). False when it is not there (the row off, not
## a Trials room, or L's code not merged yet): the fallback dims the same pictures here.
static func room_dim(tree: SceneTree, k: float, f: int) -> bool:
	var s: Script = load("res://game/world/lighting/room_lights.gd") as Script
	if s == null:
		return false
	for m: Dictionary in s.get_script_method_list():
		if String(m.get("name", "")) == "dim":
			return bool(s.call(&"dim", tree, k, f))
	return false


class _Play extends Node2D:
	var hero: Node2D = null
	var key: StringName = &""
	var card: String = ""
	var ramp_c: Array[Color] = []
	var from: Vector2 = Vector2.ZERO
	var freeze_f: int = 0
	var t: int = 0
	var ended: bool = false
	var parts: Array[StringName] = []
	var dim_how: StringName = &"none"
	var _shots: Array[Node] = []
	var _dim: _Dim = null  ## the fallback dim (outlives the moment for its stepped return)
	var _lights: Array[BandedLight] = []
	var _took: bool = false
	var _glyph: Texture2D = null

	func _ready() -> void:
		z_index = -1  # behind him (effects behind the hero)
		_glyph = BigMoment.glyph(key, int(BigMoment.look()["rim"]))
		_freeze()
		var tree: SceneTree = get_tree()
		if BigMoment.room_dim(tree, float(BigMoment.look()["dim"]), BigMoment.DIM_F):
			dim_how = &"rooms"
		else:
			_fallback_dim_start()
		_light_start()
		if Loadout.moment != null:
			Loadout.moment.say_card(card, BigMoment.CARD_F, BigMoment.hue(key))
		SoundCues.play_id(tree, BigMoment.STING)
		if BigMoment.zoom_on() and Beats.play(&"kit_smash"):
			parts.append(&"zoom")
		parts.append_array([&"freeze", &"dim", &"light", &"glyph", &"card", &"sting"])
		if String(key).begins_with("well_stone"):  # the gain is felt: full mana, and the bar's new end lights up (HeroHud draws it)
			var stats: Dictionary = Inventory.item(key).get("stats", {}) as Dictionary
			BigMoment.mana_gain_amount = float(stats.get("max_mana", 20.0))
			BigMoment.mana_gain_at = Engine.get_physics_frames()
			parts.append(&"mana")
		BigMoment.last = {"key": key, "freeze_f": freeze_f, "dim": dim_how, "zoom": parts.has(&"zoom"), "parts": parts, "ended_f": -1, "skipped": false}

	## Enemies (every actor with a hurtbox but him) and their shots stop; he never does.
	func _freeze() -> void:
		var seen: Dictionary[int, bool] = {}
		for n: Node in get_tree().get_nodes_in_group(Hurtbox.GROUP):
			var a: Node = (n as Hurtbox).actor
			if a is Actor and a != hero and not seen.has(a.get_instance_id()):
				seen[a.get_instance_id()] = true
				(a as Actor).add_hitstop(freeze_f)
		for g: StringName in [&"projectiles", &"enemy_shots"]:
			for s: Node in get_tree().get_nodes_in_group(g):
				if s.get(&"team") != null and StringName(str(s.get(&"team"))) == &"hero":
					continue
				if s.is_physics_processing():
					s.set_physics_process(false)
					_shots.append(s)

	func _thaw_shots() -> void:
		for s: Node in _shots:
			if is_instance_valid(s):
				s.set_physics_process(true)
		_shots.clear()

	func _fallback_dim_start() -> void:
		var room: Node = hero.get_parent() if hero.get_parent() != null else get_tree().current_scene  # the room he stands in
		if room == null:
			return
		var d: _Dim = _Dim.new()
		for c: Node in room.get_children():
			var n: String = String(c.name)
			if c is CanvasItem and (n.begins_with("Backdrop_") or n == "PlayArt" or n == "PlainArt"):
				d.art[c] = (c as CanvasItem).self_modulate
		if d.art.is_empty():
			d.free()
			return
		d.name = "BigMomentDim"
		d.hold_f = BigMoment.DIM_F
		room.add_child(d)
		_dim = d
		dim_how = &"fallback"

	func _light_start() -> void:
		var floor_dy: float = (hero.global_position.y - global_position.y) if hero != null else 30.0
		for spec: Array in [["ellipse", BigMoment.GLOW_RX, BigMoment.GLOW_RY, Vector2.ZERO], ["floor", BigMoment.POOL_RX, BigMoment.POOL_RY, Vector2(0.0, roundf(floor_dy))]]:
			var l: BandedLight = BandedLight.new()
			l.pixel_style = false  # a shaped picture: the F2 band rows never rebuild it as a disc
			l.texture = BandedLight.shape_texture(String(spec[0]), int(spec[1]), int(spec[2]), 3)
			l.blend_mode = Light2D.BLEND_MODE_ADD
			l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			l.shadow_enabled = false
			l.color = ramp_c[3]
			l.base_energy = BigMoment.LIGHT_E
			l.energy = BigMoment.LIGHT_E
			l.offset = spec[3] as Vector2
			l.name = "BigMomentGlow" if spec[0] == "ellipse" else "BigMomentPool"
			add_child(l)
			_lights.append(l)

	func _physics_process(_d: float) -> void:
		if ended:
			return
		t += 1
		if t == freeze_f:
			_thaw_shots()
		if t == 2 and parts.has(&"mana"):  # (a tick after: the hero's mana_max has re-read the stone)
			var combat: Object = hero.get(&"combat") as Object
			if combat != null and combat.get(&"mana_max") != null:
				combat.set(&"mana", float(combat.get(&"mana_max")))
		for l: BandedLight in _lights:  # the burst: full, then down in whole steps (the glow on the item goes first: a lingering oval read as a smudge)
			var glow: bool = l.name == &"BigMomentGlow"
			var k: float = (1.0 if t < 8 else (0.6 if t < 14 else (0.3 if t < 20 else 0.0))) if glow else (1.0 if t < 12 else (0.75 if t < 20 else (0.5 if t < 28 else (0.25 if t < 36 else 0.0))))
			l.energy = BigMoment.LIGHT_E * k
			l.visible = k > 0.0
		var hold_end: int = BigMoment.GLYPH_RISE_F + BigMoment.GLYPH_HOLD_F
		if t == hold_end - 4:
			_take_start()  # his arm goes up as the item starts towards him
		elif _took and t == hold_end:
			_show_take(BigMoment.TAKE_INDEX)
		if _took and t >= hold_end + BigMoment.GLYPH_FLY_F + BigMoment.TAKE_F:
			_take_end()
		if t >= BigMoment.SKIP_AFTER_F and _any_key():
			BigMoment.last["skipped"] = true
			finish(true)
			return
		if _took and (absf(_vx()) > 10.0 or not _on_floor()):
			_take_end()
		if t >= BigMoment.MAX_F:
			finish(true)
			return
		queue_redraw()

	func _any_key() -> bool:
		return Input.is_anything_pressed()

	func _vx() -> float:
		var v: Variant = hero.get(&"velocity")
		return (v as Vector2).x if v is Vector2 else 0.0

	func _on_floor() -> bool:
		return hero is CharacterBody2D and (hero as CharacterBody2D).is_on_floor()

	## He takes it: the cast-up drawing for TAKE_F ticks, only standing on the floor with no move running (the game never holds him).
	func _take_start() -> void:
		var vis: Object = hero.get(&"visual") as Object
		if vis == null or not vis.has_method(&"show_drawing") or not _on_floor() or absf(_vx()) > 10.0:
			return
		if vis.has_method(&"has_anim") and not bool(vis.call(&"has_anim", BigMoment.TAKE_CLIP)):
			return
		var combat: Object = hero.get(&"combat") as Object
		var runner: Variant = combat.get(&"runner") if combat != null else null
		if runner is Object and bool((runner as Object).get(&"running")):
			return
		_took = true
		_show_take(BigMoment.TAKE_RAISE)
		parts.append(&"take")

	func _show_take(i: int) -> void:
		var vis: Object = hero.get(&"visual") as Object
		if vis == null or not _took:
			return
		var was: Variant = vis.get(&"aim_dir")
		if was != null:
			vis.set(&"aim_dir", &"up")  # the cast's up drawing (show_drawing picks the aim's variant as it is called)
		vis.call(&"show_drawing", BigMoment.TAKE_CLIP, i)
		if was != null:
			vis.set(&"aim_dir", was)

	func _take_end() -> void:
		if not _took:
			return
		_took = false
		var vis: Object = hero.get(&"visual") as Object
		var combat: Object = hero.get(&"combat") as Object
		var runner: Variant = combat.get(&"runner") if combat != null else null
		if runner is Object and bool((runner as Object).get(&"running")):
			return  # a move took the drawing over: it is the move's now
		if vis != null and vis.has_method(&"release_drawing"):
			vis.call(&"release_drawing")

	func finish(natural: bool) -> void:
		if ended:
			return
		ended = true
		_thaw_shots()
		_take_end()
		if dim_how == &"rooms":
			BigMoment.room_dim(get_tree(), 1.0, 0)
		elif _dim != null and is_instance_valid(_dim):
			_dim.release()  # it comes back up in its own steps
		if not natural or t < BigMoment.MAX_F:
			if Loadout.moment != null:
				Loadout.moment.drop_card(card)
		BigMoment.last["ended_f"] = t
		if BigMoment.current == self:
			BigMoment.current = null
		queue_free()

	# ---------------------------------------------------------------- the picture (behind him, whole pixels, the item's own ramp)
	func _draw() -> void:
		var r: Array[Color] = ramp_c
		if BigMoment.style == &"A" or BigMoment.style == &"C":  # the rings only in the rejected looks (they read as a target circle)
			_rings(r)
		if BigMoment.style != &"A":
			_rays(r)
		if BigMoment.style == &"C":
			_halo(r)
		if bool(BigMoment.look()["emblem"]):
			_emblem(r)
		_draw_glyph(r)

	## A lozenge plate behind the hanging item (a gem's setting, never round): a bright edge in the item's light colour, a dark field so the
	## item is the brightest thing on it, a second inner edge. It rises with the item and goes in two steps as the item flies.
	func _emblem(r: Array[Color]) -> void:
		if _glyph == null:
			return
		var rise: int = BigMoment.GLYPH_RISE_F
		var hold_end: int = rise + BigMoment.GLYPH_HOLD_F
		if t > hold_end + 4:
			return
		var size: Vector2 = _glyph.get_size()
		var shrink: int = 0 if t <= hold_end else 4
		var hw: int = int(size.x * 0.5) + 8 - shrink
		var hh: int = int(size.y * 0.5) + 10 - shrink
		var oy: int = (rise - t) if t < rise else 0
		for y: int in range(-hh, hh + 1):
			for x: int in range(-hw, hw + 1):
				var q: float = absf(float(x)) / float(hw) + absf(float(y)) / float(hh)
				if q > 1.0:
					continue
				var col: Color = r[3] if q > 0.9 else (r[1] if q > 0.72 else (r[2] if q > 0.64 else r[0]))
				draw_rect(Rect2(Vector2(x, y + oy), Vector2.ONE), col)

	## Two solid rings open from the item (never dotted), stepping darker as they widen, gone at once.
	func _rings(r: Array[Color]) -> void:
		for ring: Array in [[0, 26, 4.0, 38.0], [8, 24, 3.0, 24.0]]:
			var u: int = t - int(ring[0])
			var life: int = int(ring[1])
			if u < 0 or u >= life:
				continue
			var k: float = float(u) / float(life)
			var rad: float = lerpf(float(ring[2]), float(ring[3]), 1.0 - (1.0 - k) * (1.0 - k))
			var col: Color = r[4] if k < 0.25 else (r[3] if k < 0.5 else (r[2] if k < 0.75 else r[1]))
			_circle(roundi(rad), col)

	## 8 short rays thrown out from the item.
	func _rays(r: Array[Color]) -> void:
		if t >= 22:
			return
		var lk: Dictionary = BigMoment.look()
		var far: float = float(lk["ray_r1"])
		var n: int = int(lk["rays"])
		var k: float = float(t) / 22.0
		var r0: float = lerpf(6.0, far - 8.0, k)
		var r1: float = lerpf(14.0, far, sqrt(k))
		var col: Color = r[4] if t < 6 else (r[3] if t < 12 else r[2])
		for i: int in n:
			if n > 8 and i % 2 == 1 and t >= 14:
				continue  # the short in-between rays go first
			var a: float = float(i) / float(n) * TAU + PI / 8.0
			var d: Vector2 = Vector2(cos(a), sin(a))
			var s: float = r0 if (n <= 8 or i % 2 == 0) else r0 * 0.7
			var e: float = r1 if (n <= 8 or i % 2 == 0) else r1 * 0.7
			while s <= e:
				draw_rect(Rect2((d * s).round(), Vector2.ONE), col)
				s += 1.0

	## The banded light disc round the item: three flat steps of its ramp (no smooth gradient), shrinking in whole steps.
	func _halo(r: Array[Color]) -> void:
		if t >= 32:
			return
		var shrink: int = t / 8
		for band: Array in [[14, r[1]], [10, r[2]], [6, r[3]]]:
			var rad: int = int(band[0]) - shrink * 2
			if rad <= 1:
				continue
			_disc(rad, band[1] as Color)

	func _circle(rad: int, col: Color) -> void:
		var seen: Dictionary[Vector2i, bool] = {}
		var n: int = maxi(16, rad * 8)
		for i: int in n:
			var a: float = float(i) / float(n) * TAU
			var q: Vector2i = Vector2i(roundi(cos(a) * float(rad)), roundi(sin(a) * float(rad)))
			if seen.has(q):
				continue
			seen[q] = true
			draw_rect(Rect2(Vector2(q), Vector2.ONE), col)

	func _disc(rad: int, col: Color) -> void:
		for y: int in range(-rad, rad + 1):
			var w: int = int(floor(sqrt(float(rad * rad - y * y))))
			draw_rect(Rect2(Vector2(-w, y), Vector2(w * 2 + 1, 1)), col)

	## The item: it rises into place with a glint, hangs, then flies into his hand; a glint in his hand as he takes it.
	func _draw_glyph(r: Array[Color]) -> void:
		if _glyph == null:
			return
		var size: Vector2 = _glyph.get_size()
		var rise: int = BigMoment.GLYPH_RISE_F
		var hold_end: int = rise + BigMoment.GLYPH_HOLD_F
		var fly_end: int = hold_end + BigMoment.GLYPH_FLY_F
		var at: Vector2 = Vector2.ZERO
		if t < rise:
			at.y = float(rise - t)
		elif t > hold_end:
			var k: float = minf(1.0, float(t - hold_end) / float(BigMoment.GLYPH_FLY_F))
			at = _hand_local() * k * k
		if t <= fly_end:
			draw_texture(_glyph, (at - size * 0.5).round())
		var c: Vector2 = at.round()
		if t < 8:
			var g: int = 3 + t
			for o: Vector2 in [Vector2(-g, 0), Vector2(g, 0), Vector2(0, -g), Vector2(0, g)]:
				draw_rect(Rect2(c + o, Vector2.ONE), r[3])
		elif t > fly_end and t < fly_end + 12:  # taken: a short burst of 8 rays from his hand, out and gone
			var h: Vector2 = _hand_local().round()
			var u: int = t - fly_end
			var col: Color = r[4] if u < 4 else (r[3] if u < 8 else r[2])
			for i: int in 8:
				var a: float = float(i) / 8.0 * TAU
				var d: Vector2 = Vector2(cos(a), sin(a))
				for s2: int in range(2 + u, 6 + u + (2 if i % 2 == 0 else 0)):
					draw_rect(Rect2(h + (d * float(s2)).round(), Vector2.ONE), col)

	## His hand, from the item's point (he may have moved): the raised hand while he holds it up, else his front hand.
	func _hand_local() -> Vector2:
		var face: int = int(hero.get(&"facing")) if hero.get(&"facing") != null else 1
		var h: Vector2 = BigMoment.TAKE_HAND if _took else Vector2(9.0, -30.0)
		return hero.global_position + Vector2(h.x * float(face), h.y) - global_position


## The fallback dim on the room's pictures: down in FALL_STEPS, held until released (or hold_f), back up in RISE_STEPS, then the exact old
## colours and gone. A stepped fall and a stepped rise: never a smooth fade, never a flash.
class _Dim extends Node:
	var art: Dictionary = {}  ## CanvasItem -> its self_modulate before
	var hold_f: int = 72
	var t: int = 0
	var _up_at: int = -1
	var _from: float = 1.0  ## the level when the return began (it only goes up from there)

	func release() -> void:
		if _up_at < 0:
			_from = _down_level()
			_up_at = t

	func level() -> float:
		var down: int = BigMoment.FALL_STEPS.size() * BigMoment.STEP_F
		if _up_at < 0 and t >= maxi(hold_f, down):
			_from = _down_level()
			_up_at = t
		if _up_at >= 0:
			var i: int = (t - _up_at) / BigMoment.STEP_F
			if i >= BigMoment.RISE_STEPS.size():
				return 1.0
			return maxf(BigMoment.RISE_STEPS[i], _from)
		return _down_level()

	func _down_level() -> float:
		var j: int = mini(t / BigMoment.STEP_F, BigMoment.FALL_STEPS.size() - 1)
		return BigMoment.FALL_STEPS[j]

	func _physics_process(_d: float) -> void:
		t += 1
		var k: float = level()
		for c: Variant in art.keys():
			if is_instance_valid(c):
				var was: Color = art[c] as Color
				(c as CanvasItem).self_modulate = Color(was.r * k, was.g * k, was.b * k, was.a) if k < 1.0 else was
		if k >= 1.0 and _up_at >= 0:
			queue_free()

	func _exit_tree() -> void:
		for c: Variant in art.keys():
			if is_instance_valid(c):
				(c as CanvasItem).self_modulate = art[c] as Color
