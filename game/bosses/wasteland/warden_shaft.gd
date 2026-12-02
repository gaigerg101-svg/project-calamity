class_name WardenShaft
extends Node2D
## Run 42 lane E: the Warden's Eye's searchlight shaft (docs/goal42/ITER_E.md). A flat-tone wedge drawn in code on whole pixels (vertices rounded, no scale, no rotation, no dither,
## no transparency): from the lens (beam_from) to where the ray meets stone (beam_to). Pale until the lock; crimson from the warning (the brightest thing on screen), a hot core at the fire.
## It joins group `light_sources` (lane L lights what it touches from the properties below: light_color, light_energy, light_radius_px, beam_from, beam_to, beam_half_px, locked).

const PALE: Array[Color] = [Color("aab8c8"), Color("e0e8f0")]  ## outer, core: a cold white lamp
const WARN: Array[Color] = [Color("b0203a"), Color("e0314a")]
const FIRE: Array[Color] = [Color("e0314a"), Color("ff5a5a")]
const CALM: Array[Color] = [Color("b87818"), Color("e0a040")]  ## the spare: a calm amber beacon

var light_color: Color = Color("e0e8f0")
var light_energy: float = 0.6
var light_radius_px: int = 40
var beam_from: Vector2 = Vector2.ZERO
var beam_to: Vector2 = Vector2.ZERO
var beam_half_px: int = 10
var near_half: float = 3.0
var locked: bool = false  ## true from the lock until the guns have fired
var warn: bool = false  ## crimson warning (lit 20 ticks)
var fire: bool = false  ## the guns are firing: the hot core
var calm: bool = false  ## the spared Eye's beacon


func _ready() -> void:
	add_to_group(&"light_sources")
	top_level = true
	global_position = Vector2.ZERO
	z_as_relative = false
	z_index = -4
	visible = false


func set_beam(from: Vector2, to: Vector2, half_px: int) -> void:
	beam_from = from
	beam_to = to
	beam_half_px = half_px
	queue_redraw()


func tones() -> Array[Color]:
	if calm:
		return CALM
	if fire:
		return FIRE
	if warn or locked:
		return WARN
	return PALE


func _process(_d: float) -> void:
	var t: Array[Color] = tones()
	light_color = t[1]
	light_energy = 0.9 if (warn or locked or fire) else 0.6
	if visible:
		queue_redraw()


func poly(half_far: float, half_near: float) -> PackedVector2Array:
	var d: Vector2 = beam_to - beam_from
	var n: Vector2 = d.normalized().orthogonal()
	return PackedVector2Array([(beam_from + n * half_near).round(), (beam_to + n * half_far).round(), (beam_to - n * half_far).round(), (beam_from - n * half_near).round()])


func _draw() -> void:
	if not visible or (beam_to - beam_from).length() < 8.0:
		return
	var t: Array[Color] = tones()
	draw_colored_polygon(poly(float(beam_half_px), near_half), t[0])
	draw_colored_polygon(poly(float(beam_half_px) * 0.45, maxf(1.0, near_half * 0.45)), t[1])
