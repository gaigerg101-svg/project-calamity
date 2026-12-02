class_name WeaponMoment
extends Node
## Run 24 lane A (item 1, GG's Chapter 1 plan: "the weapons arrive as moments"): when a shrine in the chain grants the grapple, magic or the
## bow (Progression.grant -> Events.step_granted), he takes it in a short moment: under 2 s, the game never stops (no hit-stop, no input
## lock, no pause), the item's name on ONE card, each in that weapon's own colour (the grapple's steel, Arcanum's violet, Sagitta's teal),
## nothing gold. Built from the level-up / tier-up kit: the level-up column (data/fx_picks.json row 12, recoloured offline to the weapon's
## ramp: tools/r24/a_moment_fx.py), the level-up burst in the weapon's palette, the level card with the weapon's accent, and the weapon's
## own icon drawing (assets/ui/icons; the grapple: its hook head). Everything rides on him, behind him, never over his body.
## A new weapon goes into his hand (the magic or the bow; the grapple is a key, E), and the card says which key.
## F2 FX > R24 WEAPON MOMENTS (registered in setup with the tier-up rows). OFF: a plain card (the name, the opal accent), no look.
## Picked by eye among A / B / C next to the hero (proofs/r24/a/fx_pick/moment_<key>.png; data/fx_picks.json row r24a_weapon_moment).

const ROW: StringName = &"r24a_weapon_moments"
const KEYS: Array[StringName] = [&"grapple", &"arcanum", &"sagitta"]
const CARDS: Dictionary[StringName, String] = {&"grapple": "LEVIATHAN LINE: GRAPPLE, E", &"arcanum": "ARCANUM: MAGIC, KEY 2", &"sagitta": "SAGITTA: THE BOW, KEY 3"}
## Each weapon's ramp, dark -> light (art/palette.json): the grapple rope's steel, the r21c magic and bow rows.
const RAMPS: Dictionary[StringName, Array] = {
	&"grapple": ["#4a4166", "#766c98", "#b5b4d0", "#dcdcec", "#ffffff"],
	&"arcanum": ["#2e2273", "#5b47c9", "#8f80f0", "#d0c8ff", "#ffffff"],
	&"sagitta": ["#0c3f4c", "#14808a", "#2ed0be", "#9af5dc", "#ffffff"],
}
const COLUMN: String = "res://assets/hero_fx/r24/moment_%s.png"
const ICONS: Dictionary[StringName, String] = {&"arcanum": "res://assets/ui/icons/arcanum.png", &"sagitta": "res://assets/ui/icons/sagitta.png"}
const HOOK_SHEET: String = "res://assets/approved/fx/relic_hook/relic_hook.png"
const HOOK_UP: int = 12  ## the hook head's cell pointing up (index 0 = right, clockwise)
const CARD_F: int = 120
const COLUMN_AT: Vector2 = Vector2(0.0, -75.0)  ## the 158 px column stands on his feet (feet = origin), like the level-up's
const CHEST: Vector2 = Vector2(0.0, -28.0)
const OVER_HEAD: Vector2 = Vector2(0.0, -62.0)
const MAX_F: int = 120  ## the whole moment, at most (2 s)
const DEDUPE_F: int = 60  ## the same key granted twice inside a second plays once

## The look: A = the column + the burst; B = motes gather over his head into the weapon's drawing, which drops into his hand, then the
## burst; C = the column + the drawing over his head dropping into his hand. Set by the pick (and by the pick sheet's capture).
static var style: StringName = &"C"
static var plays: int = 0  ## tests
static var plays_by_key: Dictionary = {}  ## key -> plays (tests: once per grant)
static var last_card: String = ""
static var last_parts: Array[StringName] = []  ## tests: what the last play drew (column, burst, gather, icon)
static var log_lines: Array[String] = []
static var _columns: Dictionary = {}  ## key -> SpriteFrames
static var _icons: Dictionary = {}  ## key -> Texture2D

var hero: Node2D = null
var _last_f: Dictionary = {}  ## key -> Engine physics frame of its last play


static func register_f2() -> void:
	BigMoment.register_f2()  # Run 25 A: F2 FX > R25 BIG MOMENTS (+ SMASH ZOOM), in setup with this row
	HitFxCap.register_f2()  # Run 25 A: F2 FX > R25 HIT FX CAP, in setup
	if F2Tunables.has(ROW):
		return
	F2Tunables.add_toggle("FX", ROW, "R24 WEAPON MOMENTS", "ON (Run 24, GG's Chapter 1 plan): when a shrine gives you the grapple, magic or the bow, you take it in a short moment in that weapon's own colour (a column of light behind you, its drawing over your head dropping into your hand, one card with its name and key; under 2 s, play never stops). OFF: a plain card with the name", true)


static func on() -> bool:
	return F2Tunables.get_b(ROW, true)


static func attach(h: Node2D) -> WeaponMoment:
	var n: WeaponMoment = WeaponMoment.new()
	n.name = "WeaponMoment"
	n.hero = h
	h.add_child(n)
	return n


static func reset_for_test() -> void:
	plays = 0
	plays_by_key.clear()
	last_card = ""
	last_parts.clear()
	log_lines.clear()


## [head, arms, ring] for the card's accent and four rows for the burst, from the weapon's ramp (lightest = head).
static func hue(key: StringName) -> Array:
	var r: Array = RAMPS.get(key, RAMPS[&"grapple"]) as Array
	return [Color(String(r[3])), Color(String(r[2])), Color(String(r[1]))]


static func palette(key: StringName) -> Array:
	var r: Array = RAMPS.get(key, RAMPS[&"grapple"]) as Array
	var c: Array[Color] = []
	for h: Variant in r:
		c.append(Color(String(h)))
	return [[c[4], c[3], c[2]], [c[3], c[2], c[1]], [c[4], c[2], c[1]], [c[3], c[3], c[2]]]


func _ready() -> void:
	if not Events.step_granted.is_connected(_on_granted):
		Events.step_granted.connect(_on_granted)
	for k: StringName in KEYS:
		Events.grant_card_claimed[k] = true  # the moment draws the card: no "X UNLOCKED" toast on top


func _exit_tree() -> void:
	if Events.step_granted.is_connected(_on_granted):
		Events.step_granted.disconnect(_on_granted)
	for k: StringName in KEYS:
		Events.grant_card_claimed.erase(k)


func _on_granted(key: StringName) -> void:
	if KEYS.has(key):
		play(key)


## The whole moment for `key`. Returns false when it did not play (not a weapon key, no hero, the same grant again inside a second).
func play(key: StringName) -> bool:
	if not KEYS.has(key) or hero == null or not is_instance_valid(hero) or not hero.is_inside_tree():
		return false
	var now: int = Engine.get_physics_frames()
	if _last_f.has(key) and now - int(_last_f[key]) < DEDUPE_F:
		return false
	_last_f[key] = now
	plays += 1
	plays_by_key[key] = int(plays_by_key.get(key, 0)) + 1
	last_card = HintTable.card("weapon_" + String(key), CARDS[key])  # Run 34 U: R34 SHORT HINTS ON = "GRAPPLE E" (the name and the key), OFF = Run 33's line
	last_parts.clear()
	if BigMoment.on():  # Run 25 A: the one grammar (OFF = the Run 24 moment below)
		BigMoment.play(hero, key, last_card, hero.global_position + OVER_HEAD)
		last_parts.append(&"big")
		_take(key)
		log_lines.append("%s: %s (big moment)" % [key, last_card])
		return true
	var look: bool = on()
	if Loadout.moment != null:
		Loadout.moment.say_card(last_card, CARD_F, hue(key) if look else [])
	if look:
		match style:
			&"A":
				_column(key)
				_burst(key, 0)
			&"B":
				_gather(key)
				_icon(key, 18)
				_burst(key, 64)
			_:
				_column(key)
				_icon(key, 0)
	_take(key)
	log_lines.append("%s: %s (%s, look %s)" % [key, last_card, ",".join(last_parts), str(look)])
	return true


## The magic or the bow goes into his hand (the grapple is a key of its own). Never mid-swing: the swing finishes with the weapon it began.
func _take(key: StringName) -> void:
	if key == &"grapple":
		return
	var combat: Node = hero.get(&"combat") as Node
	if combat == null or not combat.has_method(&"select_weapon"):
		return
	var runner: Variant = combat.get(&"runner")
	if runner is Object and bool((runner as Object).get(&"running")):
		return
	combat.call(&"select_weapon", key)


static func column_frames(key: StringName) -> SpriteFrames:
	if _columns.has(key):
		return _columns[key] as SpriteFrames
	var sf: SpriteFrames = SpriteFrames.new()
	sf.add_animation(&"play")
	sf.set_animation_speed(&"play", LevelUpMoment.FPS)
	sf.set_animation_loop(&"play", false)
	var path: String = COLUMN % String(key)
	var tex: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	var js: Variant = JSON.parse_string(FileAccess.get_file_as_string(path.get_basename() + ".json")) if tex != null else null
	if tex != null and js is Dictionary:
		for f: Variant in ((js as Dictionary).get("frames", []) as Array):
			var r: Dictionary = (f as Dictionary)["frame"] as Dictionary
			var at: AtlasTexture = AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2(float(r["x"]), float(r["y"]), float(r["w"]), float(r["h"]))
			sf.add_frame(&"play", at)
	if sf.has_animation(&"default"):
		sf.remove_animation(&"default")
	_columns[key] = sf
	return sf


## The weapon's own drawing (16 x 16 icon; the grapple: its hook head pointing up). Any warm gold-ish pixel (the hook's pale-gold tip, one
## peach pixel on the grimoire) is turned to the weapon's own pale tint: gold means parry only.
static func icon_texture(key: StringName) -> Texture2D:
	if _icons.has(key):
		return _icons[key] as Texture2D
	var img: Image = null
	if ICONS.has(key) and ResourceLoader.exists(ICONS[key]):
		img = (load(ICONS[key]) as Texture2D).get_image()
	elif key == &"grapple" and ResourceLoader.exists(HOOK_SHEET):
		var sheet: Texture2D = load(HOOK_SHEET) as Texture2D
		img = sheet.get_image().get_region(Rect2i(HOOK_UP * GrappleRope.CELL, 0, GrappleRope.CELL, GrappleRope.CELL))
	var tex: Texture2D = null
	if img != null:
		img.convert(Image.FORMAT_RGBA8)
		var pale: Color = Color(String((RAMPS.get(key, RAMPS[&"grapple"]) as Array)[3]))
		for y: int in img.get_height():
			for x: int in img.get_width():
				var c: Color = img.get_pixel(x, y)
				if c.a > 0.5 and c.r > 0.55 and c.g > 0.35 and c.b < c.g * 0.75 and c.r - c.b > 0.3 and absf(c.h * 360.0 - 42.0) < 22.0:
					img.set_pixel(x, y, pale)
		tex = ImageTexture.create_from_image(img)
	_icons[key] = tex
	return tex


func _column(key: StringName) -> void:
	var s: AnimatedSprite2D = AnimatedSprite2D.new()
	s.name = "WeaponColumn"
	s.sprite_frames = column_frames(key)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.centered = true
	s.z_index = -1
	s.set_meta(&"portrait_skip", true)
	hero.add_child(s)
	s.position = COLUMN_AT
	s.show_behind_parent = true
	s.animation_finished.connect(s.queue_free)
	s.play(&"play")
	last_parts.append(&"column")


func _burst(key: StringName, delay_f: int) -> void:
	last_parts.append(&"burst")
	if delay_f <= 0:
		if Loadout.moment != null:
			Loadout.moment.burst(hero, 7, palette(key))
		return
	var tm: SceneTreeTimer = get_tree().create_timer(float(delay_f) / 60.0, false, true)
	tm.timeout.connect(func() -> void:
		if Loadout.moment != null and is_instance_valid(hero) and hero.is_inside_tree():
			Loadout.moment.burst(hero, 7, palette(key)))


func _gather(key: StringName) -> void:
	var g: Gather = Gather.new()
	g.name = "WeaponGather"
	g.ramp = palette(key)
	hero.add_child(g)
	g.position = OVER_HEAD
	g.z_index = -1
	g.show_behind_parent = true
	last_parts.append(&"gather")


func _icon(key: StringName, wait_f: int) -> void:
	var tex: Texture2D = icon_texture(key)
	if tex == null:
		return
	var i: HeldIcon = HeldIcon.new()
	i.name = "WeaponIcon"
	i.texture = tex
	i.wait_f = wait_f
	i.ramp = palette(key)
	hero.add_child(i)
	i.position = OVER_HEAD
	last_parts.append(&"icon")


# ------------------------------------------------------------------ the motes gather over his head (B)
class Gather extends Node2D:
	const N: int = 16
	const LIFE_F: int = 20
	var ramp: Array = []
	var t: int = 0
	var _from: PackedVector2Array = PackedVector2Array()

	func _ready() -> void:
		for i: int in N:
			var a: float = float(i) / float(N) * TAU + 0.3
			var r: float = 46.0 + 10.0 * absf(sin(float(i) * 2.1))
			_from.append(Vector2(cos(a) * r, sin(a) * r * 0.7 + 20.0))

	func _physics_process(_delta: float) -> void:
		t += 1
		if t > LIFE_F:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var k: float = float(t) / float(LIFE_F)
		var e: float = k * k  # they start slow and rush in
		for i: int in N:
			var row: Array = ramp[i % ramp.size()] as Array
			var q: Vector2 = _from[i].lerp(Vector2.ZERO, e).round()
			var back: Vector2 = (_from[i] - q).normalized() * 2.0
			draw_rect(Rect2((q + back).round(), Vector2.ONE), row[1] as Color)
			draw_rect(Rect2(q, Vector2.ONE), row[0] as Color)


# ------------------------------------------------------------------ the weapon's drawing over his head, then into his hand (B, C)
class HeldIcon extends Node2D:
	const SHOW_F: int = 44  ## held over his head
	const DROP_F: int = 8  ## then drops to his hand
	const HAND: Vector2 = Vector2(9.0, 34.0)  ## from over his head to the front hand (facing right), in whole pixels
	var texture: Texture2D
	var ramp: Array = []
	var wait_f: int = 0
	var t: int = 0
	var drawn: bool = false  ## tests

	func _physics_process(_delta: float) -> void:
		t += 1
		if t > wait_f + SHOW_F + DROP_F + 6:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		drawn = false
		var u: int = t - wait_f
		if u < 0 or texture == null:
			return
		var face: int = 1
		var h: Node = get_parent()
		if h != null and h.get(&"facing") != null:
			face = int(h.get(&"facing"))
		var size: Vector2 = texture.get_size()
		var at: Vector2 = -size * 0.5
		if u < 6:
			at.y += float(6 - u)  # it rises the last few pixels into place
		elif u > SHOW_F:
			var k: float = minf(1.0, float(u - SHOW_F) / float(DROP_F))
			at += Vector2(HAND.x * float(face), HAND.y) * k
		at = at.round()
		if u <= SHOW_F + DROP_F:
			draw_texture(texture, at)
			drawn = true
		var row: Array = ramp[0] as Array if not ramp.is_empty() else [Color.WHITE, Color.WHITE, Color.WHITE]
		var c: Vector2 = (at + size * 0.5).round()
		if u < 8:  # a small four-point glint as it appears
			var r: int = 3 + u
			for o: Vector2 in [Vector2(-r, 0), Vector2(r, 0), Vector2(0, -r), Vector2(0, r)]:
				draw_rect(Rect2(c + o, Vector2.ONE), row[1] as Color)
		elif u > SHOW_F + DROP_F:  # taken: a glint in his hand
			var r2: int = 2 + (u - SHOW_F - DROP_F)
			for o: Vector2 in [Vector2(-r2, 0), Vector2(r2, 0), Vector2(0, -r2), Vector2(0, r2)]:
				draw_rect(Rect2(c + o, Vector2.ONE), row[0] as Color)
			draw_rect(Rect2(c, Vector2.ONE), row[0] as Color)
