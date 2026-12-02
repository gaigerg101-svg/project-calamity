class_name DashLook
extends RefCounted
## Run 06 lane B (B0), GG 8 Nov: "The dash should not only be purple, it needs more of an effect." The new dash look, driven by DashTrail (begin, tick,
## skid). Visual only: it never touches movement. F2 FX tab: DASH LOOK NEW (default ON; OFF = the Run 03 variants of the DASH tab) and DASH LOOK FORCE
## (0 follows the Loadout, 1 dash, 2 blink, 3 hook, 4 ram, 5 ember) so each mode's look can be seen without its unlock.
##
## Every dash:
##   start   a 2-tick stretch (dithered copies of the hero's OWN drawing dragged out behind him, weapon colour), the wind streak (dash_wind) and, on the
##           ground, a dust kick (dash_kick, calamity dust-puff)
##   during  an after-image of the hero's own current drawing every 2 ticks (every body sprite: legs layer + upper layer), 3 alive at once, solid weapon-colour
##           silhouettes that thin by ordered dither (alpha stays 0 or 1), plus speed lines in the weapon's colour
##   end     skid dust on the ground (dash_kick the other way)
## Modes (Loadout.dash_mode()):
##   blink   dash_blink_out (pixelfx arcane/blink-out) where he vanishes + a dithered ghost left there; dash_blink_in where he arrives. No lines, no dust.
##   hook    a chain from his hand to the latch (relic_hook_latch) that shortens as he is yanked in; the latch point is `hook_target` (lane C sets it) or
##           96 px ahead and 24 up
##   ram     a shoulder flash at the front (dash_burst) and, where he hits a wall, dash_ram_crack (pixelfx ground-slam turned onto the wall)
##   ember   Ember Greaves (accessory) or force 5: dash_ember_ring (pixelfx fire-ring, small) at the boots every 3 ticks, after-images in the ember colour
## No halo (locked). Every sheet is a native pixelfx sheet at scale 1, mirrored by flip_h only.

const IMAGE_EVERY_F: int = 2
const IMAGE_LIFE_F: int = 6  ## 3 alive at once
const STRETCH_LIFE_F: int = 3
const STRETCH_TICKS: int = 2
const LINES_EVERY_F: int = 3
const EMBER_EVERY_F: int = 3
const GHOST_LIFE_F: int = 10  ## the blink ghost left where he vanished
const HOOK_AHEAD: Vector2 = Vector2(96.0, -24.0)
const HAND: Vector2 = Vector2(0.0, -26.0)  ## the chain's start, above his feet
const CHAIN_LIFE_F: int = 14
const WALL_REACH: float = 10.0  ## from his centre to the wall face while ramming
const EMBER_SHADES: Array[Color] = [Color("e8823a"), Color("bf5700"), Color("8a4410")]  ## art/palette.json umbra ramp, light to dark
const FORCE_NAMES: Array[String] = ["FOLLOW LOADOUT", "DASH", "BLINK", "HOOK", "RAM", "EMBER"]

static var spawned: Dictionary[StringName, int] = {}  ## sheet id -> how many DashLook spawned (tests read it)
static var sounds: Dictionary[StringName, int] = {}  ## sound id -> how many DashLook asked for (tests read it)
static var begins: int = 0  ## dashes seen (the capture cycle counts them)

var hook_target: Vector2 = Vector2.INF  ## global; lane C's hook sets it before the dash (INF = the default 56 px ahead)

var _trail: DashTrail
var _hero: Hero
var _dash_f: int = 0
var _was_dashing: bool = false
var _mode: StringName = &"dash"
var _ember: bool = false
var _hook_at: Vector2 = Vector2.ZERO
var _chain: ChainFx = null
var _cracked: bool = false


func _init(trail: DashTrail, hero: Hero) -> void:
	_trail = trail
	_hero = hero


const OPAL_ROW: StringName = &"r30f_opal_dash"
const OPAL: Array[Color] = [Color("e8eef2"), Color("7fd6e0"), Color("9a7ae0"), Color("e08aa8")]  ## the eye's opal cycle: silver-white, cyan, violet, rose
const OPAL_LIFE_F: int = 6
static var opal_spawned: int = 0  ## tests


## Run 30 F (GG note 10): the dash's own trail: solid copies of his drawing, one opal colour each (no dither, no purple layers).
static func opal_on() -> bool:
	return F2Tunables.get_b(OPAL_ROW, true)


static func register_f2() -> void:
	F2Tunables.add_toggle("FX", OPAL_ROW, "R30 OPAL DASH", "ON (Run 30 F, GG note 10: 'more colours than purple, not the layered pixel trail; it belongs to an unlock'): a dash leaves solid copies of his own drawing every 2 ticks, each one flat colour of the eye's opal cycle in turn (silver-white, cyan, violet, rose), no dither, gone in 6 ticks; the steel wind streak stays. It comes with the dash (Kit: late in the Forest). OFF: Run 29's streak alone", true)
	F2Tunables.add_number("FX", &"r6b_dash_force", "DASH LOOK FORCE", "0 follows the loadout's dash mode; 1 dash, 2 blink, 3 hook, 4 ram, 5 ember: shows that look on every dash (for comparing; no unlock, no movement change)", 0.0, 5.0, 1.0, 0.0)
	F2Tunables.add_toggle("FX", &"r11_greaves_fire_dash", "GREAVES FIRE DASH", "ON = the old look: the Ember Greaves drop fire rings and orange after-images on every dash (Run 11: OFF, GG's screenshot 1)", false)


## Run 09 (retire R4): the Run 03 variants are gone; this look is always on.
static func on() -> bool:
	return true


static func forced() -> int:
	return clampi(roundi(F2Tunables.get_f(&"r6b_dash_force", 0.0)), 0, 5)


static func _loadout() -> Node:
	var ml: MainLoop = Engine.get_main_loop()
	return (ml as SceneTree).root.get_node_or_null(^"Loadout") if ml is SceneTree else null


## The dash mode the look shows right now (dash, blink, hook, ram).
static func mode_now() -> StringName:
	match forced():
		1, 5:
			return &"dash"
		2:
			return &"blink"
		3:
			return &"hook"
		4:
			return &"ram"
	var l: Node = _loadout()
	if l != null and l.has_method(&"dash_mode"):
		return StringName(str(l.call(&"dash_mode")))
	return &"dash"


## Whether the Ember boots add their trail (force 5 always; the accessory only with F2 FX > GREAVES FIRE DASH ON).
## Run 11 (GG's screenshot 1, 10 Nov: "piles of flames, an orange dither cloud ... behind him"): the greaves no longer set the dash on fire.
static func ember_now() -> bool:
	if forced() == 5:
		return true
	if not F2Tunables.get_b(&"r11_greaves_fire_dash", false):
		return false
	var l: Node = _loadout()
	return l != null and l.has_method(&"has_accessory") and bool(l.call(&"has_accessory", &"ember_greaves"))


func mode() -> StringName:
	return _mode


func chain() -> ChainFx:
	return _chain


## The first tick of a dash (the position is still where he started).
func begin() -> void:
	_dash_f = 0
	_cracked = false
	begins += 1
	_mode = mode_now()
	_ember = ember_now() and _mode != &"blink"
	if Bridge.cmdline().has("dash_cycle"):  # captures: `-- --dash_cycle` shows dash, blink, hook, ram, ember on the 1st..5th dash, then again
		var k: int = (begins - 1) % 5
		_mode = [&"dash", &"blink", &"hook", &"ram", &"dash"][k]
		_ember = k == 4
	_sound(&"dash_start")
	var on_floor: bool = _hero.is_on_floor()
	var feet: Vector2 = _hero.global_position
	match _mode:
		&"blink":
			_sound(&"dash_blink_out")
			if WarpLook.on():
				pass  # Run 10 B3: the warp draws its own vanish (WarpLook, from DashModes): no blink-out sheet, no violet ghost
			else:
				_fx(&"dash_blink_out", feet)
				_trail.spawn_body_ghosts(Vector2.ZERO, _shades(), GHOST_LIFE_F)
		&"hook":
			_hook_at = hook_target if hook_target.is_finite() else feet + Vector2(HOOK_AHEAD.x * float(_hero.dash_dir), HOOK_AHEAD.y)
			_fx(&"dash_hook_latch", _hook_at)
			_sound(&"dash_hook_latch")
			_make_chain()
			_fx(&"dash_wind", feet + Vector2(0.0, -24.0))
		&"ram":
			_fx(&"dash_burst", feet + Vector2(12.0 * float(_hero.dash_dir), -30.0))
			_fx(&"dash_wind", feet + Vector2(0.0, -24.0))
			if on_floor:
				_fx(&"dash_kick", feet)
		_:
			_fx(R29Fx.pick(&"dash_wind", &"r29f_dash_wind"), feet + Vector2(0.0, -24.0))  # Run 29 F (R29 PIXELFX): the streak in steel
			if on_floor:
				_fx(R29Fx.pick(&"dash_kick", &"r29f_dash_dust"), feet)  # Run 29 F: dust in the ground's own darks, not the white cotton puff


## Once per hero tick, after the drawing for this tick is chosen (DashTrail.tick calls it).
func tick(dashing: bool) -> void:
	if not DashLook.on():
		_was_dashing = false
		return
	if _chain != null and is_instance_valid(_chain):
		_chain.tick()
		if _chain.done():
			_chain.queue_free()
			_chain = null
	if dashing:
		_during()
	elif _was_dashing:
		_end()
	_was_dashing = dashing


func _during() -> void:
	var dir: int = _hero.dash_dir
	if _mode == &"dash" and R29Fx.on():
		# Run 29 F (R29 PIXELFX): no dithered after-images and no speed lines (the brief: "the purple dither trail"); a second wind streak
		# 5 ticks in, as the Run 03 variant 1 did
		if _dash_f == 5:
			_fx(&"r29f_dash_wind", _hero.global_position + Vector2(0.0, -24.0))
		if opal_on() and _dash_f % IMAGE_EVERY_F == 0 and _dash_f > 0:
			var c: Color = OPAL[(_dash_f / IMAGE_EVERY_F - 1) % OPAL.size()]
			var inks: Array[Color] = [c, c, c.darkened(0.3)]
			var made: int = _trail.spawn_body_ghosts(Vector2.ZERO, inks, OPAL_LIFE_F, true)
			opal_spawned += mini(made, 1)
	elif _mode != &"blink":
		if _dash_f < STRETCH_TICKS:
			# the 2-tick stretch: his own drawing smeared out behind him, bright, thinning at once
			var bright: Array[Color] = _shades()
			bright[2] = bright[1]
			bright[1] = bright[0]
			var base: float = 3.0 + 3.0 * float(_dash_f)
			_trail.spawn_body_ghosts(Vector2(-float(dir) * base, 0.0), bright, STRETCH_LIFE_F)
			_trail.spawn_body_ghosts(Vector2(-float(dir) * (base + 5.0), 0.0), bright, STRETCH_LIFE_F)
		elif _dash_f % IMAGE_EVERY_F == 0:
			_trail.spawn_body_ghosts(Vector2.ZERO, _shades(), IMAGE_LIFE_F if Aura.of(_hero) == null or not Aura.on() else maxi(2, IMAGE_LIFE_F / 2))
		if _dash_f % LINES_EVERY_F == 0:
			var sh: Array[Color] = _shades()
			var len_px: int = roundi(float(GameSettings.fx_int(&"fx_dash_streak_len")) * F2Tunables.get_f(&"r3_dash_v2_len", 2.2))
			_trail.streak_burst(roundi(F2Tunables.get_f(&"r3_dash_v2_lines", 3.0)) + 2, len_px, maxi(GameSettings.fx_int(&"fx_dash_streak_f"), 6), sh[0], sh[2])
	if _ember and _dash_f % EMBER_EVERY_F == 0:
		_fx(&"dash_ember_ring", _hero.global_position)
		if _dash_f == 0:
			_sound(&"dash_ember")
	if _mode == &"hook" and _chain != null and is_instance_valid(_chain):
		if (_hook_at.x - _hero.global_position.x) * float(dir) <= 4.0:  # he reached (or passed) the latch: the chain lets go and thins away
			_chain.age = maxi(_chain.age, _chain.fade_from)
		else:
			_chain.set_ends(_hero.global_position + HAND, _hook_at)
	_try_crack()
	_dash_f += 1


## Ram: the first time he is pressed against a wall in front of him (during the dash, or on the tick the wall ended it) the wall cracks.
func _try_crack() -> void:
	var dir: int = _hero.dash_dir
	if _mode == &"ram" and not _cracked and _hero.is_on_wall() and signf(_hero.get_wall_normal().x) == -float(dir):
		_cracked = true
		_fx(&"dash_ram_crack", _hero.global_position + Vector2(float(dir) * WALL_REACH, -26.0), dir)
		_sound(&"dash_ram_crack")


func _end() -> void:
	_try_crack()
	if _mode == &"blink":
		if not WarpLook.on():
			_fx(&"dash_blink_in", _hero.global_position)  # Run 10 B3: the warp has no arrival sheet (GG: the beams at both ends)
		_sound(&"dash_blink_in")
	if _mode == &"hook" and _chain != null and is_instance_valid(_chain):
		_chain.age = maxi(_chain.age, _chain.fade_from)  # the chain thins away
	_dash_f = 0


## The dash ended on the ground and he stopped: skid dust shoved forward (the kick the other way).
func skid() -> void:
	if _mode == &"blink":
		return
	_fx(R29Fx.pick(&"dash_kick", &"r29f_dash_dust"), _hero.global_position, -_hero.dash_dir)
	_sound(&"dash_skid")


func clear() -> void:
	if _chain != null and is_instance_valid(_chain):
		_chain.queue_free()
	_chain = null


func _shades() -> Array[Color]:
	if _ember:
		return EMBER_SHADES.duplicate()
	var burning: Array[Color] = Aura.trail_shades(_hero)  # Run 12 D (critic b3: the red bars read as a glitch): the aura's colours while it burns
	if not burning.is_empty():
		return burning
	return _trail.shades_now()


func _make_chain() -> void:
	var layer: Node = _trail.effects_layer()
	if layer == null:
		return
	if _chain != null and is_instance_valid(_chain):
		_chain.queue_free()
	_chain = ChainFx.new()
	_chain.life = CHAIN_LIFE_F
	_chain.fade_from = CHAIN_LIFE_F - 5
	var sh: Array[Color] = _shades()
	_chain.light = sh[0]
	_chain.dark = sh[2]
	layer.add_child(_chain)
	_chain.set_ends(_hero.global_position + HAND, _hook_at)


## A sound of the dash by id (data/attack_sounds.json: whoosh on the first tick, the skid, blink out / in, the hook's latch, the wall crack, the ember crackle).
func _sound(id: StringName) -> void:
	sounds[id] = int(sounds.get(id, 0)) + 1
	SoundCues.play_id(_hero.get_tree(), id)


## One native pixelfx sheet into the Effects layer, mirrored by the dash direction (or `facing`). Returns the sprite (null when the id is unknown).
func _fx(id: StringName, at: Vector2, facing: int = 0) -> AnimatedSprite2D:
	spawned[id] = int(spawned.get(id, 0)) + 1
	return FxSpawner.spawn_in(_hero.get_tree(), id, at, facing if facing != 0 else _hero.dash_dir)
