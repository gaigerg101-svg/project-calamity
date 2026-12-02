class_name HomeAmbience
extends Node2D
## Run 28 W (leftover, on O's home space with O's yes): the home's ambient movers. The hearth's fire flickers (three flat-colour flame
## shapes cycling on the hearth's opening, never a glow), dust motes drift in the window's light (1 px, dim, slow, a few), a moth loops
## round the lamp (1-2 px, never a glow). Whole pixels, alpha 0/255, nothing brighter than the painted light (the hero stays brightest).
## A child of the home's StorySpace (space px).

const FLAME: Array[Color] = [Color("5a2e36"), Color("7a3f48"), Color("c26754")]  ## the embers' red-amber (O's home28; gold is parry only)
const MOTE: Color = Color("8a7a6a")
const MOTH: Color = Color("4a4038")

@export var hearth_fire: Rect2 = Rect2(222, 290, 30, 16)  ## the fire's box inside the hearth's opening (space px)
@export var window_light: Rect2 = Rect2(110, 220, 60, 90)  ## where the window's light falls (the motes drift inside it)
@export var lamp: Vector2 = Vector2(412, 246)  ## the lamp's flame (the moth circles it)
@export var motes: int = 7
@export var shaft_png: String = ""  ## the space's play picture: a mote shows only on its cool shaft pixels (the moonlight band)

var _shaft: Image = null

var t: int = 0
var mote_pos: Array[Vector3] = []  ## x, y, phase
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 2828
	z_index = -8
	if shaft_png != "" and ResourceLoader.exists(shaft_png):
		var tex: Texture2D = load(shaft_png) as Texture2D
		if tex != null:
			_shaft = tex.get_image()
	for i: int in motes:
		mote_pos.append(Vector3(window_light.position.x + _rng.randf() * window_light.size.x, window_light.position.y + _rng.randf() * window_light.size.y, _rng.randf() * TAU))


func _physics_process(_d: float) -> void:
	t += 1
	for i: int in mote_pos.size():
		var m: Vector3 = mote_pos[i]
		m.x += 0.05 * sin(float(t) / 50.0 + m.z)
		m.y += 0.04 + 0.03 * sin(float(t) / 37.0 + m.z * 2.0)
		if m.y > window_light.end.y or not window_light.grow(4).has_point(Vector2(m.x, m.y)):
			m = Vector3(window_light.position.x + _rng.randf() * window_light.size.x, window_light.position.y, m.z)
		mote_pos[i] = m
	queue_redraw()


func _draw() -> void:
	# the fire: three tongues, each a stack of flat rows, heights cycling on their own clocks (6-9 ticks a step)
	for k: int in 3:
		var period: int = 6 + k
		var h: int = 5 + ((t / period + k * 2) % 4) * 2
		var x0: float = hearth_fire.position.x + 4.0 + float(k) * (hearth_fire.size.x - 8.0) / 2.0
		for row: int in h:
			var w: float = maxf(1.0, 5.0 - float(row) * 5.0 / float(h))
			var col: Color = FLAME[mini(2, row * 3 / maxi(1, h))]
			draw_rect(Rect2(roundf(x0 - w / 2.0), hearth_fire.end.y - 1.0 - float(row), roundf(w), 1.0), FLAME[2 - mini(2, row * 3 / maxi(1, h))] if row < 2 else col)
	for m: Vector3 in mote_pos:
		if not _in_shaft(int(roundf(m.x)), int(roundf(m.y))):
			continue
		if int((float(t) / 30.0 + m.z * 3.0)) % 4 != 3:  # catching the light, then not: a slow twinkle, never a glow
			draw_rect(Rect2(roundf(m.x), roundf(m.y), 1.0, 1.0), MOTE)
	var a: float = float(t) / 23.0
	var mp: Vector2 = lamp + Vector2(cos(a) * 9.0, sin(a * 1.7) * 5.0 - 6.0)
	var wing: bool = (t / 3) % 2 == 0
	draw_rect(Rect2(roundf(mp.x), roundf(mp.y), 2.0 if wing else 1.0, 1.0), MOTH)


func _in_shaft(x: int, y: int) -> bool:
	if _shaft == null:
		return true
	if x < 0 or y < 0 or x >= _shaft.get_width() or y >= _shaft.get_height():
		return false
	var c: Color = _shaft.get_pixel(x, y)
	return c.a > 0.5 and c.b > c.r + 0.06 and c.b >= c.g and c.b > 0.27
