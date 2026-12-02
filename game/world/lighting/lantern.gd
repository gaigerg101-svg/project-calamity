class_name Lantern
extends Node2D
## A standing lantern for the dark rooms: a stone plinth drawn in code, a pixelfx candle flame (world_candle, fire/candle at 10 fps)
## and a banded light with a STEPPED flicker (a flat step every few frames, never a smooth wobble). Its origin is the floor. It is a
## `wet_lamps` member (the wet floor draws its streak) and a `lanterns` member (the pitch-black room aims the characters' rim at the
## nearest one). The numbers are F2 rows in the LIGHT tab (register_f2): radius, power, flicker.

const TAB: String = "LIGHT"
const GOLD: Color = Color("ffb860")
const STONE: Color = Color("4a4e5c")
const STONE_HI: Color = Color("766c98")
const STONE_LO: Color = Color("23202b")
const PLINTH_H: int = 12

@export var radius_override: int = 0
@export var color: Color = GOLD

var light: BandedLight = null
var flame: AnimatedSprite2D = null
var _t: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _step: int = 0


static func register_f2() -> void:
	F2Tunables.add_number(TAB, &"light_lantern_radius", "LANTERN RADIUS", "radius of a lantern's light (pixels)", 30.0, 200.0, 10.0, 40.0)
	F2Tunables.add_number(TAB, &"light_lantern_bands", "LANTERN BANDS", "flat steps in a lantern's light (fewer = a smaller, simpler pool)", 2.0, 5.0, 1.0, 2.0)
	F2Tunables.add_number(TAB, &"light_lantern_power", "LANTERN POWER", "strength of a lantern's light", 0.0, 1.5, 0.05, 0.95)
	F2Tunables.add_number(TAB, &"light_lantern_flicker", "LANTERN FLICKER", "how far a lantern's light steps down in a flicker (0 = steady)", 0.0, 0.4, 0.02, 0.12)


func _ready() -> void:
	register_f2()
	add_to_group(&"lanterns")
	add_to_group(&"wet_lamps")
	_rng.seed = int(absf(global_position.x)) + 3
	flame = AnimatedSprite2D.new()
	flame.name = "Flame"
	var anim: StringName = FxSpawner.configure(flame, &"world_candle", 1, 0.0)
	flame.position = Vector2(0.0, float(-PLINTH_H))
	add_child(flame)
	if anim != &"":
		flame.play(anim)
	light = BandedLight.make(_radius(), int(F2Tunables.get_f(&"light_lantern_bands", 2.0)), color, F2Tunables.get_f(&"light_lantern_power", 0.95))
	light.name = "Light"
	light.position = Vector2(0.0, -30.0)
	add_child(light)
	queue_redraw()


func _radius() -> int:
	return radius_override if radius_override > 0 else int(F2Tunables.get_f(&"light_lantern_radius", 40.0))


func _physics_process(_delta: float) -> void:
	_t += 1
	var r: int = _radius()
	var b: int = int(F2Tunables.get_f(&"light_lantern_bands", 2.0))
	if r != light.radius_px or b != light.bands:
		light.rebuild(r, b)
	if _t % 5 == 0:
		_step = _rng.randi() % 4  # 0 = full, 1..3 = a flat step down
	light.base_energy = F2Tunables.get_f(&"light_lantern_power", 0.95)
	light.energy = light.base_energy * (1.0 - F2Tunables.get_f(&"light_lantern_flicker", 0.12) * float(_step) / 3.0)


func _draw() -> void:
	# a plinth 20 wide: a lit top edge, a shaded foot, a dark base line
	draw_rect(Rect2(-10, -PLINTH_H, 20, PLINTH_H), STONE)
	draw_rect(Rect2(-10, -PLINTH_H, 20, 1), STONE_HI)
	draw_rect(Rect2(-10, -3, 20, 3), STONE_LO)
	draw_rect(Rect2(-8, -PLINTH_H + 3, 1, 5), STONE_LO)
	draw_rect(Rect2(6, -PLINTH_H + 4, 1, 4), STONE_LO)
