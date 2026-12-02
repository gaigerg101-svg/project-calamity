class_name CastCue
extends Node2D
## Run 12 C4 (GG: "the mage: a visual cue when the attack starts slowing down (colour change, hand signs), so you can tell"): a small sign
## a few px out from the casting hand while the mage casts. HeroCombat.cast_slow_frac() (0 = plenty of mana, 1 = the next held cast runs
## slow) picks its shape and colour, in steps you can read before it happens:
##   READY   (< 0.4)  a bright 4-point star in the top of the Arcanum ramp, breathing 1 px;
##   STRAIN  (< 0.8)  the sign closes to a ring and turns orange (pass 1: a darker violet vanished against the cast's own orb);
##   SPUTTER (< 1.0)  four orange dots that blink every 3 ticks, an ember falling off;
##   SLOWED  (1.0)    grey ash: the cast runs at the empty speed now.
## Whole pixels, opaque palette colours (art/palette.json "arcanum", "umbra" and "steel"), to the side of the shot's line, never over his body or face. From STRAIN on,
## the bolts and the orb at the hand take the stage's colour too (an exact palette swap), so the shots carry the warning.
## F2 MANA > CAST SLOW CUE OFF = none. Lane D's HUD reads the same HeroCombat.cast_slow_frac().

const OUT_PX: float = 7.0  ## px out from the hand along the aim
const SIDE_PX: float = 18.0  ## and this far to the side of the shot's line (the upper side), clear of the orb and the bolt at any aim (lead: real fire hid it)
const WARN: Array[Color] = [Color("8a4410"), Color("bf5700"), Color("e8823a"), Color("ffc890")]
const SHOW_F: int = 14  ## ticks it stays after the last cast

var combat: HeroCombat = null
var frac: float = 0.0
var stage: int = 0  ## 0 ready, 1 strain, 2 sputter, 3 slowed (tests)
var _show_left: int = 0
var _t: int = 0
var _ramp: Array[Color] = []
var _ash: Array[Color] = []


static func register_f2() -> void:
	pass  # Run 22: its F2 rows retired (RETIRE_LIST R22-L*)


static func stage_of(f: float) -> int:
	if f >= 0.999:
		return 3
	if f >= 0.8:
		return 2
	if f >= 0.4:
		return 1
	return 0


func _ready() -> void:
	z_index = 1
	_ramp = PaperDoll.ramp("arcanum")
	_ash = PaperDoll.ramp("steel")
	if _ramp.size() < 4:
		_ramp = [Color("2e2273"), Color("5b47c9"), Color("8f80f0"), Color("d0c8ff")]
	if _ash.size() < 2:
		_ash = [Color("3a3a4a"), Color("6a6a7a")]
	material = LightRoom.emissive_material()


func _physics_process(_delta: float) -> void:
	_t += 1
	if combat == null or not is_instance_valid(combat) or combat.hero == null:
		visible = false
		return
	var casting: bool = combat.weapon == &"arcanum" and combat.runner.running and combat.runner.data != null and combat.runner.data.type == &"arcanum"
	if casting:
		_show_left = SHOW_F
	elif _show_left > 0:
		_show_left -= 1
	var on: bool = _show_left > 0
	visible = on
	if not on:
		return
	frac = combat.cast_slow_frac()
	stage = stage_of(frac)
	var hand: Vector2 = combat.aim_socket(Aim.socket_of(&"arcanum"))
	var d: Vector2 = Aim.dir_from(combat.hero, hand)
	var side: Vector2 = Vector2(d.y, -d.x) if -d.x <= 0.0 else Vector2(-d.y, d.x)  # the perpendicular on the upper side
	if absf(d.x) < 0.35:  # aiming nearly straight up or down: out in front of him
		side = Vector2(float(combat.hero.facing), 0.0)
	global_position = (hand + d * OUT_PX + side * SIDE_PX).round()
	if stage >= 1:
		_tint_muzzle()
	queue_redraw()


func _px(x: int, y: int, c: Color) -> void:
	draw_rect(Rect2(x, y, 1, 1), c)


static var _mats: Dictionary = {}


## The palette swap of the magic's sheets for a warning stage (orange, then ash); null at stage 0.
func _mat(st: int) -> ShaderMaterial:
	if st <= 0:
		return null
	var key: int = 3 if st >= 3 else 1
	if _mats.has(key):
		return _mats[key] as ShaderMaterial
	var from: Array[Color] = WeaponTiers.fx_source(&"arcanum")
	var to: Array[Color] = []
	to.assign(WARN if key == 1 else [Color("4a4166"), Color("766c98"), Color("b5b4d0"), Color("f8f2e0")])
	if from.size() < 4:
		return null
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = WeaponTiers.SWAP_SHADER
	for i: int in 4:
		m.set_shader_parameter(StringName("from_%d" % i), from[i])
		m.set_shader_parameter(StringName("to_%d" % i), to[i])
	_mats[key] = m
	return m


## A bolt leaving while mana is low takes the stage's colour (the meta hands it back to WeaponTiers when the pool reuses it).
func tint_shot(p: Projectile, d: AttackData) -> void:
	if d.type != &"arcanum" or p._sprite == null:
		return
	var m: ShaderMaterial = _mat(stage_of(combat.cast_slow_frac()))
	if m != null:
		p._sprite.material = m
		p._sprite.set_meta(WeaponTiers.FX_META, true)


## The hand's own orb and rings take it too.
func _tint_muzzle() -> void:
	var m: ShaderMaterial = _mat(stage)
	if m == null:
		return
	for c: Node in FxSpawner.fx_root(get_tree()).get_children():
		if c is AnimatedSprite2D and String(c.name).begins_with("arcanum_"):
			(c as AnimatedSprite2D).material = m


func _ring(r: int, c: Color) -> void:
	for dy: int in range(-r, r + 1):
		for dx: int in range(-r, r + 1):
			var d: float = sqrt(float(dx * dx + dy * dy))
			if absf(d - float(r)) < 0.6:
				_px(dx, dy, c)


func _draw() -> void:
	match stage:
		0:  # READY: a 4-point star in the magic's violet, breathing
			var r: int = 3 + (1 if (_t / 6) % 2 == 0 else 0)
			for i: int in range(-r, r + 1):
				_px(i, 0, _ramp[2])
				_px(0, i, _ramp[2])
			for d: Vector2i in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				_px(d.x, d.y, _ramp[3])
		1:  # STRAIN: the sign closes to a ring and turns orange
			_ring(4, WARN[2])
			_ring(2, WARN[1])
			_px(0, 0, WARN[3])
		2:  # SPUTTER: the ring breaks into blinking orange dots, an ember falling off
			if (_t / 3) % 2 == 0:
				for d: Vector2i in [Vector2i(-3, 0), Vector2i(3, 0), Vector2i(0, -3), Vector2i(0, 3)]:
					draw_rect(Rect2(d.x, d.y, 2, 2), WARN[2])
			var fall: int = _t % 10
			_px(0, 2 + fall, WARN[1] if fall > 4 else WARN[2])
		_:  # SLOWED: grey ash, a broken ring
			for d: Vector2i in [Vector2i(-3, -2), Vector2i(3, -2), Vector2i(3, 2), Vector2i(-3, 2), Vector2i(0, -4)]:
				draw_rect(Rect2(d.x, d.y, 2, 1), _ash[1])
			_px(0, 2 + (_t / 4) % 4, _ash[mini(1, _ash.size() - 1)])
