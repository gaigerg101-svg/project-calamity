class_name FallSky
extends Node2D
## Run 13 lane A: the placeholder sky of a fall (GG: no detailed backgrounds; weather and light). Flat bands, cloud slabs at 1 px a tick, wind streaks at 6-9 px a
## tick, thin rain at 10 px a tick: all whole pixels, all drawn behind the debris. `paused` freezes it (the ending's freeze: rain stops in the air).
## `wind` 0..1 thins the streaks (it drops near the ground). Colours are the dull end of the palette.

const SKY_TOP: Color = Color("3a3352")
const SKY_MID: Color = Color("4a4166")
const SKY_LOW: Color = Color("5a5078")
const CLOUD: Color = Color("6a6088")
const STREAK: Color = Color("8f8ab0")
const RAIN: Color = Color("766c98")
const LINE: Color = Color("b5b4d0")

var box: Rect2 = Rect2(0.0, 0.0, 640.0, 360.0)
var paused: bool = false
var wind: float = 1.0
var rain: float = 1.0
var tilt: int = 0  ## rain and streaks lean this many px per tick (the Gale)
var speed: float = 0.0  ## 0..1: how fast it feels: more streaks, longer and quicker ones, and the speed lines at the sides of the screen
var ground_mode: bool = false  ## Run 14: standing on the Ledge or the walk: rain falls DOWN and there are no upward wind streaks
var rain_px: int = 12  ## px a tick the rain rises past him in a fall (Run 14, the finale: 4, so the rain falls slower than he does)
var bands_on: bool = true  ## Run 14: the finale draws its own painted backdrop over the flat bands (rooms/finale/finale_backdrop.gd)
var calm: bool = false  ## Run 14, the finale's fall: fewer, shorter, dimmer streaks and lines, so they never compete with her
var weather: Weather = null
var _streaks: Array[Vector3i] = []  ## x, y, speed
var _rain: Array[Vector2i] = []
var _lines: Array[Vector3i] = []  ## x, y, speed: the big speed lines, near the sides of the screen
## Run 18 C Step 0 (GG's 03_sky_opening.png: "white vertical bars at both screen edges"): the big side speed lines are off. While the opening
## pauses for a lesson they froze into long white bars at the screen's edges. The wind streaks and the rain still carry the speed.
var side_lines: bool = false
var _clouds: Array[Vector3i] = []  ## x, y, width
const CLOUD_TOP_BAND: int = 130  ## Run 15: on the ground, clouds stay in the top 130 px of the sky
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## Run 16 lane C (GG: "more wind lines, and their length and number must follow how fast he is really falling"): with `follow_fall` the wind lines
## are driven by `fall_px_f`, his real fall speed in px a tick (the world's scroll plus his own dive or climb inside the frame; the room feeds it).
## Faster = more lines AND longer lines AND quicker ones; a slow drift shows a few short ones. The value is eased, so the count never flickers.
const WIND_POOL: int = 72
const WIND_MIN: int = 8  ## lines at WIND_V0 and slower
const WIND_MAX: int = 60  ## lines at WIND_V1 and faster
const WIND_LEN_MIN: int = 8
const WIND_LEN_MAX: int = 56
const WIND_V0: float = 1.0  ## px a tick: he rides a foothold (only the world's scroll, 1.33) or climbs
const WIND_V1: float = 6.0  ## px a tick: a full dive (the scroll + 280 px a second); the plain sink is about 3.2
const WIND_EASE: float = 0.06  ## px a tick the shown speed may change per tick
var follow_fall: bool = false
var fall_px_f: float = 0.0  ## the room sets it each tick
var wind_v: float = 0.0  ## the eased speed the lines show (tests)
var wind_drawn: int = 0  ## lines drawn on the last frame (tests)
var _wind: Array[Vector3i] = []  ## x, y, seed (0..7: its own extra length and speed)
var _wrng: RandomNumberGenerator = RandomNumberGenerator.new()
var rainfx: FallRain = FallRain.new()  ## Run 16 lane D: the rain in depth layers (game/fall/fall_rain.gd; F2 FALL > RAIN LAYERS). The old rain below is its OFF row


## How many wind lines a fall speed of `v` px a tick shows (before `wind` thins them).
static func wind_count(v: float) -> int:
	return roundi(lerpf(float(WIND_MIN), float(WIND_MAX), clampf((v - WIND_V0) / (WIND_V1 - WIND_V0), 0.0, 1.0)))


## How long (px) a wind line is at a fall speed of `v` px a tick.
static func wind_len(v: float) -> int:
	return roundi(lerpf(float(WIND_LEN_MIN), float(WIND_LEN_MAX), clampf((v - WIND_V0) / (WIND_V1 - WIND_V0), 0.0, 1.0)))


## How far (whole px) a wind line travels up the screen per tick at fall speed `v`: always faster than the world, so it reads as air rushing past.
static func wind_step(v: float, seed_n: int) -> int:
	return 3 + (seed_n % 3) + roundi(clampf(v, 0.0, WIND_V1) * 1.5)


func _ready() -> void:
	_wrng.seed = 78  # its own generator: the older streaks, rain and clouds keep the positions every tape knows
	for i: int in WIND_POOL:
		_wind.append(Vector3i(_wrng.randi_range(0, 639), _wrng.randi_range(0, 359), i % 8))
	z_index = -50
	FallRain.register_f2()
	_rng.seed = 77
	for i: int in 120:
		_streaks.append(Vector3i(_rng.randi_range(0, 639), _rng.randi_range(0, 359), _rng.randi_range(6, 9)))
	for i: int in 18:
		_lines.append(Vector3i(_side_x(i), _rng.randi_range(0, 359), _rng.randi_range(16, 26)))
	for i: int in 170:
		_rain.append(Vector2i(_rng.randi_range(0, 639), _rng.randi_range(0, 359)))
	for i: int in 9:
		_clouds.append(Vector3i(_rng.randi_range(0, 639), _rng.randi_range(0, 359), _rng.randi_range(70, 180)))
	weather = Weather.new()
	weather.name = "Weather"
	weather.sky = self
	weather.use_parent_material = true  # the mood shader still colours the rain and the streaks
	weather.z_index = 20  # above the painted backdrop (z -40), far below the world
	add_child(weather)


## How many of the big side speed lines draw this frame (0 unless `side_lines` is on).
func side_line_count() -> int:
	if not side_lines:
		return 0
	return roundi(float(_lines.size()) * wind * speed * (0.34 if calm else 1.0))


func _side_x(i: int) -> int:
	return _rng.randi_range(0, 90) if i % 2 == 0 else _rng.randi_range(549, 639)


func _physics_process(_delta: float) -> void:
	if paused:
		return
	if FallRain.on() and rain * Beats.weather_level > 0.0 and is_visible_in_tree():  # lane D: the layered rain (frozen with everything else while paused; not stepped where no rain shows: the Hall)
		var hb: CharacterBody2D = get_tree().get_first_node_in_group(&"hero") as CharacterBody2D
		rainfx.step(ground_mode, rain_px, speed, tilt, hb.velocity if hb != null else Vector2.ZERO, self)
	for i: int in _streaks.size():
		var s: Vector3i = _streaks[i]
		s.y -= s.z + roundi(speed * 8.0)
		s.x += tilt
		if s.y < -24:
			s.y = 360 + _rng.randi_range(0, 60)
			s.x = _rng.randi_range(0, 639)
		_streaks[i] = s
	for i: int in _rain.size():
		var r: Vector2i = _rain[i]
		if ground_mode:
			r.y += 9
			r.x += tilt * 2 - 2
			if r.y > 368 or r.x < -8 or r.x > 700:
				r.y = -8
				r.x = _rng.randi_range(0, 700)
		else:
			r.y -= rain_px + roundi(speed * float(rain_px) * 0.5)
			r.x += tilt * 2
			if r.y < -8:
				r.y = 360
				r.x = _rng.randi_range(0, 639)
		_rain[i] = r
	if follow_fall:
		wind_v = move_toward(wind_v, maxf(fall_px_f, 0.0), WIND_EASE)
		wind_drawn = mini(roundi(float(FallSky.wind_count(wind_v)) * wind), _wind.size())
		var top: int = -(WIND_LEN_MAX * 2 + 16)
		for i: int in _wind.size():
			var w: Vector3i = _wind[i]
			w.y -= FallSky.wind_step(wind_v, w.z)
			w.x += tilt
			if w.y < top:
				w.y = 360 + _wrng.randi_range(0, 90)
				w.x = _wrng.randi_range(0, 639)
			_wind[i] = w
	for i: int in _lines.size():
		var l: Vector3i = _lines[i]
		l.y -= l.z
		if l.y < -120:
			l.y = 360 + _rng.randi_range(0, 160)
			l.x = _side_x(_rng.randi_range(0, 17))
		_lines[i] = l
	for i: int in _clouds.size():
		var c: Vector3i = _clouds[i]
		if ground_mode:  # Run 15 B (critic B2: a crimson bar drifted over the ramp at knee height): on the ground the clouds drift sideways, high up
			if Engine.get_physics_frames() % 3 == 0:
				c.x -= 1
			if c.x + c.z < -20:
				c.x = 660
			_clouds[i] = c
			continue
		c.y -= 1 + roundi(speed * 2.0)
		if c.y < -20:
			c.y = 380
			c.x = _rng.randi_range(0, 639)
			c.z = _rng.randi_range(70, 180)
		_clouds[i] = c
	queue_redraw()
	weather.queue_redraw()


func _draw() -> void:
	if not bands_on:
		return
	var o: Vector2 = box.position
	draw_rect(Rect2(o, Vector2(640, 120)), SKY_TOP)
	draw_rect(Rect2(o + Vector2(0, 120), Vector2(640, 120)), SKY_MID)
	draw_rect(Rect2(o + Vector2(0, 240), Vector2(640, 120)), SKY_LOW)
	for c: Vector3i in _clouds:
		var cy: int = posmod(c.y, CLOUD_TOP_BAND) if ground_mode else c.y  # on the ground: only in the sky's upper part, never across the deck
		# Run 16 D (the polish sweep: "flat hard-edged cloud bands become softer stepped shapes"): five rows that step in toward the top and
		# the bottom (a long lozenge, never a ruler-cut bar), a second hump off-centre, and a 1 px checker under its belly.
		var w: int = c.z
		draw_rect(Rect2(o + Vector2(c.x + 22, cy - 3), Vector2(w - 62, 2)), CLOUD)
		draw_rect(Rect2(o + Vector2(c.x + 10, cy - 1), Vector2(w - 28, 2)), CLOUD)
		draw_rect(Rect2(o + Vector2(c.x, cy + 1), Vector2(w, 4)), CLOUD)
		draw_rect(Rect2(o + Vector2(c.x - 6, cy + 2), Vector2(6, 2)), CLOUD)
		draw_rect(Rect2(o + Vector2(c.x + w, cy + 2), Vector2(5, 2)), CLOUD)
		draw_rect(Rect2(o + Vector2(c.x + 8, cy + 5), Vector2(w - 22, 2)), CLOUD)
		draw_rect(Rect2(o + Vector2(c.x + 20, cy + 7), Vector2(w - 54, 2)), CLOUD)
		draw_rect(Rect2(o + Vector2(c.x + 34 + (w % 23), cy - 5), Vector2(14 + w % 15, 2)), CLOUD)
		for bx: int in range(c.x + w / 3, c.x + (w * 2) / 3, 2):
			draw_rect(Rect2(o + Vector2(bx, cy + 9), Vector2(1, 1)), CLOUD)


## Streaks, speed lines and rain, drawn on `ci` (the Weather child, so they sit in front of the painted backdrop).
func draw_weather(ci: CanvasItem) -> void:
	var o: Vector2 = box.position
	if ground_mode and FallRain.on():  # lane D
		rainfx.draw(ci, o, rain * Beats.weather_level, true)
		return
	if ground_mode:
		var n: int = roundi(float(_rain.size()) * rain * Beats.weather_level)
		for i: int in n:
			var g: Vector2i = _rain[i]
			ci.draw_rect(Rect2(o + Vector2(g.x, g.y), Vector2(1, 6)), RAIN)
			ci.draw_rect(Rect2(o + Vector2(g.x - 1 + tilt, g.y + 6), Vector2(1, 5)), RAIN)
		return
	var streaks: int = roundi(float(_streaks.size()) * wind * lerpf(0.3, 1.0, speed) * (0.35 if calm else 1.0))
	var long: int = roundi(speed * 26.0) if not calm else 0
	for i: int in streaks:
		var s: Vector3i = _streaks[i]
		ci.draw_rect(Rect2(o + Vector2(s.x, s.y), Vector2(1, (14 + s.z + long) if not calm else 9)), RAIN if calm else STREAK)
	var lines: int = side_line_count()
	if follow_fall:  # Run 16 C: the wind lines follow his real fall speed (count and length), and replace the fixed side lines
		lines = 0
		var base_len: int = FallSky.wind_len(wind_v)
		for i: int in wind_drawn:
			var w: Vector3i = _wind[i]
			ci.draw_rect(Rect2(o + Vector2(w.x, w.y), Vector2(1, base_len + (w.z * base_len) / 14)), STREAK if w.z % 4 != 0 else LINE)
	for i: int in lines:
		var l: Vector3i = _lines[i]
		if calm:
			ci.draw_rect(Rect2(o + Vector2(l.x, l.y), Vector2(1, 30 + l.z)), STREAK)
		else:
			ci.draw_rect(Rect2(o + Vector2(l.x, l.y), Vector2(2, 60 + l.z * 3)), LINE)
	if FallRain.on():  # lane D
		rainfx.draw(ci, o, rain * Beats.weather_level, false)
		return
	var drops: int = roundi(float(_rain.size()) * rain * Beats.weather_level)  # Run 13 C: the rain dies away after the last blow
	for i: int in drops:
		var r: Vector2i = _rain[i]
		ci.draw_rect(Rect2(o + Vector2(r.x, r.y), Vector2(1, (7 + roundi(speed * 8.0)) if rain_px >= 10 else 5)), RAIN)


## Run 17 C (Step 0, the brief: "the rain draws in front of the background plates and layers"): moves the rain, the streaks and the wind lines
## out of the sky's canvas layer (behind the whole world) into the room's own canvas at `z`, on a host that sits on the camera's top-left
## every tick. In the finale z -10 is in front of every arena plate behind the fighters (far -13, mid_far -12, mid_near -11) and behind the
## room's dressing (-9), the deck (-6), Desire (-1) and him. Returns the host (tests).
func lift_weather(room: Node2D, camera: PixelCamera, z: int) -> WeatherHost:
	var host: WeatherHost = WeatherHost.new()
	host.name = "RainHost"
	host.cam = camera
	host.sky = self
	host.z_index = z
	room.add_child(host)
	weather.use_parent_material = false
	weather.z_index = 0
	weather.reparent(host, false)
	host.place()
	return host


class WeatherHost:
	extends Node2D
	var cam: PixelCamera = null
	var sky: FallSky = null

	func _ready() -> void:
		process_physics_priority = 110  # after the camera (100), like the arena's plates: the rain sits where this tick's view is

	func _physics_process(_delta: float) -> void:
		place()

	func place() -> void:
		visible = sky == null or not is_instance_valid(sky) or sky.is_visible_in_tree()  # the rain shows exactly where the sky does
		if cam != null and is_instance_valid(cam):
			position = Vector2(cam.base_pos()) - Vector2(320.0, 180.0)


class Weather:
	extends Node2D
	var sky: FallSky = null

	func _draw() -> void:
		if sky != null:
			sky.draw_weather(self)
