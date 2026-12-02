class_name LevelUpMoment
extends Node
## Run 22 lane B (GG F4: "a level-up moment"): what the player sees and hears when a level is gained. Loadout makes one of these (a child of the autoload)
## and connects Loadout.leveled_up to play().
##   * the BEAM: data/fx_picks.json row 12 (level-up / unlock: pickups/loot-beam) recoloured to the hero's opal eye colours, silver-white, cyan,
##     violet, rose, never gold (assets/ui/fx/level_up.png, tools/r22/b_level_fx.py), standing on his feet BEHIND him, 24 frames at 20 fps (1.2 s);
##   * the BURST: 20 small motes in the same four hues fly out of his chest and rise, and an opal ring opens on the ground round his feet (whole pixels,
##     drawn behind him, thinned by ordered dither);
##   * the CARD: one line, "LEVEL 3: +10 MANA", on a small plate at the top centre for data/levels.json card_ticks (120), whole or not at all; its accent
##     turns through the opal hues like his eye (a level-up card and a tier-up card are the same card: only the moment's hue differs);
##   * the CHIME: the new event level_up (audio/sfx/r22, data/sfx_map.json), one voice;
##   * a hit-stop on him of data/levels.json "stop_ticks" (0 = none, the default: no unasked stall, GG's momentum rule; at most 30).
## F2 SKILLS > R22 LEVEL-UP MOMENT OFF = silent level-ups (the level still counts). Nothing here changes a hero stat.

const SHEET: String = "res://assets/ui/fx/level_up.png"
const SHEET_JSON: String = "res://assets/ui/fx/level_up.json"
const FPS: float = 20.0
const BEAM_AT: Vector2 = Vector2(0.0, -75.0)  ## the 158 px column stands on his feet (feet = origin)
const CHEST: Vector2 = Vector2(0.0, -28.0)
const MAX_STOP_F: int = 30
const CARD_MIN_F: int = 60  ## a card shows at least this long; when another is waiting the one up gives way after it (cards queue, never overlap)

static var log_lines: Array[String] = []  ## tests and the report
static var plays: int = 0
static var last_card: String = ""
static var last_stop_f: int = 0
static var _frames: SpriteFrames

var _card: LevelCard
var _queue: Array[String] = []


## The sheet's frames (one row of 56 x 158), cached.
static func frames() -> SpriteFrames:
	if _frames != null:
		return _frames
	var tex: Texture2D = load(SHEET) as Texture2D
	var js: Variant = JSON.parse_string(FileAccess.get_file_as_string(SHEET_JSON))
	var sf: SpriteFrames = SpriteFrames.new()
	sf.add_animation(&"play")
	sf.set_animation_speed(&"play", FPS)
	sf.set_animation_loop(&"play", false)
	if tex != null and js is Dictionary:
		for f: Variant in ((js as Dictionary).get("frames", []) as Array):
			var r: Dictionary = (f as Dictionary)["frame"] as Dictionary
			var at: AtlasTexture = AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2(float(r["x"]), float(r["y"]), float(r["w"]), float(r["h"]))
			sf.add_frame(&"play", at)
	if sf.has_animation(&"default"):
		sf.remove_animation(&"default")
	_frames = sf
	return sf


func _ready() -> void:
	_card = LevelCard.new()
	_card.name = "LevelCard"
	add_child(_card)


## Run 27 T (GG's DECIDE default, 16 Nov): the moment (beam, burst, chime, card) only for a level that gives something you can see (data/levels.json
## "card_stats": max_hp, max_mana; never damage_pct or a ring-2 stat), and at most one a room (the scene that is current). The stats still apply
## silently (Loadout does that before the signal). shows(level) is the rule; skipped counts the quiet ones (tests).
static var skipped: int = 0
static var room_key: int = 0  ## the room (current scene's instance id) that already had its card; 0 = none yet. Loadout.reset_to_defaults clears it


static func card_stats() -> Array:
	return Levels.data().get("card_stats", ["max_hp", "max_mana"]) as Array


static func shows(level: int, tree: SceneTree) -> bool:
	var stat: String = str(Levels.reward(level).get("stat", ""))
	if not card_stats().has(stat):
		return false
	if bool(Levels.data().get("card_once_per_room", true)):
		return room_of(tree) != room_key
	return true


## The room a card belongs to: the current scene's instance id (1 when there is none: a bare test tree counts as one room).
static func room_of(tree: SceneTree) -> int:
	return tree.current_scene.get_instance_id() if tree != null and tree.current_scene != null else 1


## One level gained: the whole moment. Does nothing with F2 R22 LEVEL-UP MOMENT off, nor for a level that is not shown (shows()).
func play(level: int, card: String) -> void:
	if not Loadout.moment_on():
		return
	if not shows(level, get_tree()):
		skipped += 1
		log_lines.append("level %d: %s (quiet)" % [level, card])
		return
	room_key = room_of(get_tree())
	plays += 1
	last_card = card
	var tree: SceneTree = get_tree()
	var hero: Node2D = tree.get_first_node_in_group(&"hero") as Node2D
	if hero != null and is_instance_valid(hero):
		_beam(hero)
		_burst(hero, level)
		var stop: int = clampi(int(Levels.data().get("stop_ticks", 6)), 0, MAX_STOP_F)
		if stop > 0 and hero.has_method(&"add_hitstop"):
			hero.call(&"add_hitstop", stop)
		last_stop_f = stop
	else:
		last_stop_f = 0
	SoundCues.play_id(tree, &"level_up")
	if _card != null:
		_card.say(card, int(Levels.data().get("card_ticks", 150)))
	log_lines.append("level %d: %s (beam %s, stop %d)" % [level, card, "on" if hero != null else "no hero", last_stop_f])


func _beam(hero: Node2D) -> AnimatedSprite2D:
	var s: AnimatedSprite2D = AnimatedSprite2D.new()
	s.name = "LevelBeam"
	s.sprite_frames = frames()
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.centered = true
	s.z_index = -1
	s.set_meta(&"portrait_skip", true)  # the Grimoire's portrait mirrors every sprite on him: not this one (it hid him)
	hero.add_child(s)  # rides on him; behind him (his sprites draw over it)
	s.position = BEAM_AT
	s.z_as_relative = true
	s.show_behind_parent = true
	s.animation_finished.connect(s.queue_free)
	s.play(&"play")
	return s


## A burst on the hero (the level-up's opal one, or a tier-up's in the weapon's colours via `palette`).
func burst(hero: Node2D, seed_k: int, palette: Array = []) -> Node2D:
	return _burst(hero, seed_k, palette)


## Run 25 A: a big moment ended early (a key after 0.5 s): its own card goes (the next queued card shows); another card is never touched.
func drop_card(text: String) -> void:
	if _card != null and _card.text == text and _card.life_f > 1:
		_card.life_f = 1


## Puts the card away at once (a test starts clean; a scene change may too).
func clear_card() -> void:
	if _card != null:
		_card.clear()


## One line on the card (a tier-up says "FERRUM TIER 3: CRIMSON EDGE"). `hue` [head, arms, ring] (Run 24 A, a weapon moment): the accent in
## that colour instead of the opal turn.
func say_card(text: String, ticks: int = 150, hue: Array = []) -> void:
	if _card != null:
		_card.say(text, ticks, hue)


func _burst(hero: Node2D, level: int, palette: Array = []) -> Node2D:
	var b: Burst = Burst.new()
	b.name = "LevelBurst"
	b.palette = palette
	b.seed_k = level
	hero.add_child(b)
	b.position = CHEST
	b.z_index = -1
	b.z_as_relative = true
	b.show_behind_parent = true
	return b


# ------------------------------------------------------------------ the burst: motes in the four opal hues
class Burst extends Node2D:
	const N: int = 20
	const LIFE_F: int = 40
	const RING_F: int = 22  ## the ground ring's life
	const RING_DOTS: int = 40
	var seed_k: int = 0
	var palette: Array = []  ## 4 x [head, arms, ring]; empty = the eye's OPAL table (a tier-up passes the weapon's own colours)
	var t: int = 0
	var _p: PackedVector2Array = PackedVector2Array()
	var _v: PackedVector2Array = PackedVector2Array()
	var drawn_px: int = 0  ## tests: pixels drawn on the last frame
	static var hues_seen: Dictionary = {}  ## hue index -> motes drawn, over the run (tests)

	func _ready() -> void:
		var g: float = 2.39996
		for i: int in N:
			var a: float = float(i + seed_k * 5) * g
			var sp: float = 2.2 + 1.4 * absf(sin(float(i) * 1.7))
			_p.append(Vector2.ZERO)
			_v.append(Vector2(cos(a) * sp, sin(a) * sp * 0.8 - 0.9))

	func _hue(k: int) -> Array:
		return (palette[k % palette.size()] if not palette.is_empty() else EyeTrail.OPAL[k % 4]) as Array

	func _physics_process(_delta: float) -> void:
		t += 1
		if t > LIFE_F:
			queue_free()
			return
		for i: int in N:
			_p[i] += _v[i]
			_v[i] = _v[i] * 0.9 + Vector2(0.0, -0.05)  # they slow, then rise
		queue_redraw()

	func _draw() -> void:
		drawn_px = 0
		if t <= RING_F:  # an opal ring opens on the ground round his feet: four arcs, one per hue (feet are 28 px below the chest)
			var k: float = float(t) / float(RING_F)
			var r: float = lerpf(5.0, 44.0, 1.0 - (1.0 - k) * (1.0 - k))
			for j: int in RING_DOTS:
				if t > 10 and (j + t) % 2 != 0:  # thins out as it widens
					continue
				var a: float = float(j) / float(RING_DOTS) * TAU
				var at: Vector2 = Vector2(cos(a) * r, 28.0 + sin(a) * r * 0.2).round()
				var hue_r: Array = _hue((j * 4) / RING_DOTS)
				draw_rect(Rect2(at, Vector2.ONE), (hue_r[0] if t < 8 else hue_r[1]) as Color)
				drawn_px += 1
		for i: int in N:
			var q: Vector2 = _p[i].round()
			var hue: Array = _hue(i % 4)
			hues_seen[i % 4] = int(hues_seen.get(i % 4, 0)) + 1
			var thin: int = 0 if t < 26 else (1 if t < 34 else 3)  # ordered thinning at the end: every pixel, every 2nd, every 4th
			if thin > 0 and (int(q.x) + int(q.y) + t) % (thin + 1) != 0:
				continue
			var head: Color = hue[0] as Color
			var arms: Color = hue[1] as Color
			var ring: Color = hue[2] as Color
			var back: Vector2 = (-_v[i]).normalized() * 2.0
			draw_rect(Rect2((q + back * 2.0).round(), Vector2.ONE), ring)
			draw_rect(Rect2((q + back).round(), Vector2.ONE), arms)
			if i % 4 == 0 and t < 24:  # a few are small plus-shaped sparkles
				for o: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
					draw_rect(Rect2(q + o, Vector2.ONE), arms)
				drawn_px += 4
			draw_rect(Rect2(q, Vector2.ONE), head)
			drawn_px += 3


# ------------------------------------------------------------------ the card
class LevelCard extends CanvasLayer:
	const POS_Y: float = 40.0
	const MIN_W: float = 96.0
	var text: String = ""
	var shown_f: int = 0  ## ticks the current card has been up
	var life_f: int = 0
	var _face: Control
	var hue_fixed: Array = []  ## Run 24 A: [head, arms, ring] for the card that is up (a weapon moment); empty = the opal turn
	var _next: Array[Array] = []  ## [text, ticks, hue] waiting behind the card that is up (a level-up and a tier-up in the same 2 s, two levels at once)
	var _t: int = 0

	func _init() -> void:
		layer = 52  # over the HUD (50), under the death lid (55) and the test toast (80)

	func _ready() -> void:
		_face = Control.new()
		_face.size = Vector2(640.0, 360.0)
		_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_face.draw.connect(_draw_face)
		add_child(_face)

	func say(s: String, ticks: int, hue: Array = []) -> void:
		if text == "" and life_f <= 0 and ChainRoomCard.up():
			_next.append([s, ticks, hue])  # Run 24 B: a room's name card is up: the level card comes after it
			return
		if text != "" and life_f > 0:
			if _next.size() < 4:
				_next.append([s, ticks, hue])  # it follows the card that is up, which gives way after CARD_MIN_F ticks in all
			life_f = mini(life_f, maxi(LevelUpMoment.CARD_MIN_F - shown_f, 1))
			return
		_show(s, ticks, hue)

	func _show(s: String, ticks: int, hue: Array = []) -> void:
		text = s
		hue_fixed = hue
		life_f = ticks if _next.is_empty() else mini(ticks, LevelUpMoment.CARD_MIN_F)  # one is waiting behind it: no longer than CARD_MIN_F
		shown_f = 0
		if _face != null:
			_face.queue_redraw()

	func clear() -> void:
		text = ""
		life_f = 0
		shown_f = 0
		_next.clear()
		if _face != null:
			_face.queue_redraw()

	func is_up() -> bool:
		return life_f > 0

	func _physics_process(_delta: float) -> void:
		_t += 1
		if life_f <= 0 and text == "" and not _next.is_empty() and not ChainRoomCard.up():
			var w: Array = _next.pop_front()  # Run 24 B: held behind a room card
			_show(String(w[0]), int(w[1]), w[2] as Array)
		if life_f > 0:
			life_f -= 1
			shown_f += 1
			if life_f == 0:
				text = ""
				if not _next.is_empty():
					var n: Array = _next.pop_front()
					_show(String(n[0]), int(n[1]), n[2] as Array)
			if _face != null and (life_f % 4 == 0 or shown_f < 8 or life_f < 8):
				_face.queue_redraw()

	func _draw_face() -> void:
		if life_f <= 0 or text == "":
			return
		var w: float = maxf(MIN_W, float(UiStyle.width(text)) + 24.0)
		var h: float = 17.0  # the plate is never drawn without its words (the walk fails on a frame with nothing in it): it appears whole and goes whole
		var r: Rect2 = Rect2(floorf((640.0 - w) * 0.5), POS_Y, w, h)
		UiStyle.plate(_face, r)
		var hue: Array = hue_fixed if hue_fixed.size() >= 3 else EyeTrail.OPAL[(_t / 24) % 4] as Array  # the card's accent turns through the opal hues, like his eye
		var arms: Color = hue[1] as Color
		var ring: Color = hue[2] as Color
		_face.draw_rect(Rect2(r.position.x + 3.0, r.position.y, r.size.x - 6.0, 1.0), arms)
		_face.draw_rect(Rect2(r.position.x + 3.0, r.end.y - 1.0, r.size.x - 6.0, 1.0), ring)
		var head: String = text.get_slice(":", 0)
		var tail: String = text.substr(head.length())
		var x: float = r.position.x + floorf((r.size.x - float(UiStyle.width(text))) * 0.5)
		UiStyle.text(_face, Vector2(x, r.position.y + 5.0), head, arms, false)
		UiStyle.text(_face, Vector2(x + float(UiStyle.width(head)), r.position.y + 5.0), tail, UiStyle.CREAM, false)
