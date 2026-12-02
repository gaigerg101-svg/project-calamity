class_name FrontDrift
extends Node2D
## Run 45 W (the lead's compositing row: "a front layer / rim light where a place reads flat"; his walk shows the trail's plateau as a big flat blue cliff body under a thin walk line): a FRONT layer, the one
## thing in the picture nearer than the hero: dark snow drifts with a lit rim, frozen reeds and a few rocks along the bottom of the screen, sliding 1.3 x faster than the camera (real parallax). Drawn in screen space
## in a CanvasLayer (layer 20: over the world, under the HUD at 50), whole pixels, no alpha, nothing taller than MAX_H px: it never reaches the walk line (the camera keeps the hero's floor at 100+ px from the
## bottom of the screen) and it hides nothing a fight needs. data/config.json "r45w" "front_drift" (true since the lead's look, 17:00) and "front_drift_rooms" (["trail"]: the long dusk walk; the ridge's night wall is near-black, the Falls and the mountain are climbs whose bottom edge is cliff or sky) or `FrontDrift.force` (tests, the probe) decide.

const SEC: String = "r45w"
const PARALLAX: float = 1.3
const MAX_H: int = 30
const BODY: Color = Color("#0d1024")
const SHADE: Color = Color("#1a2142")
const RIM: Color = Color("#5e6a90")
const RIM_HI: Color = Color("#8f8aa0")

static var force: int = -1  ## -1 = the config, 0 = off, 1 = on (tests, the probe)

var cam: PixelCamera = null
var _cx: float = 0.0


static func on() -> bool:
	if force >= 0:
		return force == 1
	return CombatConfig.get_b(SEC, "front_drift", false)


## The rooms that get the layer: data/config.json r45w "front_drift_rooms" (the lead 17:00: ON for the TRAIL only; the ridge's night wall is near-black and the thin rim reads as a line).
static func rooms() -> Array:
	return CombatConfig.section(SEC).get("front_drift_rooms", ["trail"]) as Array


static func attach(room: SnowRoom) -> FrontDrift:
	if not on():
		return null
	var id: String = String(room.rd.get("id", ""))
	if not rooms().has(id):
		return null
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "FrontLayer"
	layer.layer = 20
	var n: FrontDrift = FrontDrift.new()
	n.name = "FrontDrift"
	n.cam = room.cam
	layer.add_child(n)
	room.add_child(layer)
	return n


## Value noise 0..1 of lattice cell `i` (a deterministic hash: the same drift every run).
static func _cell(i: int) -> float:
	return float(hash(i * 2654435761 + 40503) & 1023) / 1023.0


static func _noise(x: float, cell: float) -> float:
	var f: float = x / cell
	var i: int = int(floorf(f))
	var t: float = f - float(i)
	t = t * t * (3.0 - 2.0 * t)
	return lerpf(_cell(i), _cell(i + 1), t)


## The drift's height in px at world x (whole pixels, 5..MAX_H).
static func height_at(wx: float) -> int:
	var h: float = 7.0 + 12.0 * _noise(wx + 311.0, 90.0) + 6.0 * _noise(wx * 1.7 + 97.0, 31.0)
	return clampi(int(roundf(h)), 5, MAX_H)


## A frozen reed's height at world x (0 = none): one every ~70 px, 7-15 px.
static func reed_at(wx: float) -> int:
	var cell: int = int(floorf(wx / 70.0))
	var spot: int = cell * 70 + int(_cell(cell + 7) * 60.0)
	if int(wx) != spot:
		return 0
	return 7 + int(_cell(cell + 19) * 8.0)


func _process(_d: float) -> void:
	if cam == null or not is_instance_valid(cam):
		return
	var c: float = roundf(cam.get_screen_center_position().x * PARALLAX)
	if c != _cx:
		_cx = c
	queue_redraw()


func _draw() -> void:
	var x: int = 0
	var base: float = _cx - 320.0 * PARALLAX + 320.0  # the world x under screen column 0 (the layer slides 1.3 x as fast as the camera)
	var floor_y: float = 360.0
	while x < 640:
		var wx: float = base + float(x)
		var h: int = height_at(wx)
		var run: int = 1
		while x + run < 640 and height_at(base + float(x + run)) == h and run < 48:
			run += 1
		var top: float = floor_y - float(h)
		draw_rect(Rect2(float(x), top, float(run), float(h)), BODY)
		draw_rect(Rect2(float(x), top + 2.0, float(run), 3.0), SHADE)  # a band under the rim: the drift turns, it is not a flat cut
		draw_rect(Rect2(float(x), top, float(run), 2.0), RIM)  # the snow on the drift's back catches the dusk: a 2 px rim, its top row lit on the taller mounds
		if h >= 14:
			draw_rect(Rect2(float(x), top, float(run), 1.0), RIM_HI)
		for k: int in run:
			var rh: int = reed_at(base + float(x + k))
			if rh > 0:
				draw_rect(Rect2(float(x + k), top - float(rh), 1.0, float(rh)), BODY)
				draw_rect(Rect2(float(x + k) - 1.0, top - float(rh), 3.0, 1.0), BODY)  # the dry head
		x += run
