class_name R57Standin
extends Node2D
## Run 57 lane W: the grey stand-in for THE IRON PROCESSION's body (docs/goal57/BOSS_DESIGN.md sections 1, 8.4, 9). Flat grey parts at the size block's boxes,
## moved by pose; it implements the ART API the boss talks to, so D's rig player (game/bosses/wasteland/r57/art/r57_rig_player.gd, R57RigPlayer) can replace it
## with no change in the boss. Whole pixels only; mirrored by hand for facing left (no scale: zero-mixel rule 2). It draws no danger: the boss's fx layer does.

const GREY_DARK: Color = Color("3a3646")
const GREY: Color = Color("5c5868")
const GREY_LIGHT: Color = Color("7a7488")
const RED: Color = Color("e0314a")
const GOLD: Color = Color("ffc934")
const AMBER: Color = Color("e0a040")
const FLASH: Color = Color("f4f0e8")

var pose: StringName = &"stand"
var pose_t: int = 0
var facing: int = 1
var turret_angle: float = 0.0  ## world radians (y down); 0 = forward-right; set by the boss
var pod_step: int = 0
var broken: Dictionary = {}  ## part id -> true
var glows: Dictionary = {&"plate": &"off", &"vents": &"off", &"barrel": &"off", &"eye": &"amber"}
var flash_f: Dictionary = {}  ## part id -> ticks of white left
var dim: float = 0.0
var blade_down: bool = false
var blade_f: int = 0  ## 0 raised .. 8 lowered
var drawn: StringName = &"stand"  ## the pose drawn last frame (the reader's source)


func set_pose(p: StringName, t: int) -> void:
	pose = p
	pose_t = t
	queue_redraw()


func set_facing(dir: int) -> void:
	facing = 1 if dir >= 0 else -1
	queue_redraw()


func aim_turret(angle: float) -> void:
	turret_angle = snappedf(angle, TAU / 32.0)  # the 32 baked angles
	queue_redraw()


func tilt_pod(step: int) -> void:
	pod_step = clampi(step, 0, 3)


func break_part(id: StringName) -> void:
	if id == &"":
		broken.clear()
	else:
		broken[id] = true
	queue_redraw()


func hit_flash(part: StringName) -> void:
	flash_f[part] = 2
	queue_redraw()


func set_glow(id: StringName, kind: StringName) -> void:
	glows[id] = kind


func set_dim(k: float) -> void:
	dim = clampf(k, 0.0, 1.0)


func set_blade(down: bool) -> void:
	blade_down = down


func drawn_pose() -> StringName:
	return drawn


## Local px (facing applied): the barrel's tip, the pod's mouths, the vents.
func muzzle(id: StringName) -> Vector2:
	match id:
		&"turret":
			return _turret_pivot() + Vector2.from_angle(turret_angle) * 28.0
		&"pod":
			return Vector2(-54.0 * float(facing), -136.0 + _hull_dy())
		&"vents":
			return Vector2(-8.0 * float(facing), -122.0 + _hull_dy())
	return Vector2.ZERO


func _physics_process(_d: float) -> void:
	blade_f = clampi(blade_f + (1 if blade_down else -1), 0, 8)
	for k: Variant in flash_f.keys():
		flash_f[k] = int(flash_f[k]) - 1
		if int(flash_f[k]) <= 0:
			flash_f.erase(k)
	queue_redraw()


# ------------------------------------------------------------------ the pose's offsets (whole px)
func _hull_dy() -> float:
	match pose:
		&"brace", &"coil":
			return float(mini(pose_t, 4) * (6 if pose == &"brace" else 12) / 4) + (1.0 if (pose_t / 6) % 2 == 1 and pose_t > 8 else 0.0)
		&"squat":
			return 64.0 if pose_t >= 20 else float(mini(pose_t, 20)) * 16.0 / 20.0
		&"squat_rise":
			return 64.0 * (1.0 - float(mini(pose_t, 20)) / 20.0)
		&"kneel":
			return 7.0
		&"ram":
			return 6.0
		&"stomp":
			return 4.0
		&"walk":
			return float((pose_t / 6) % 2) * 2.0
		&"ram_skid":
			return 6.0
		&"kneel_rise":
			return 7.0 * (1.0 - float(mini(pose_t, 20)) / 20.0)
		&"stand", &"aim", &"ram_recover":
			return float((pose_t / 10) % 2)
		&"wreck":
			return 40.0
	return 0.0


func _turret_pivot() -> Vector2:
	return Vector2(44.0 * float(facing), -128.0 + _hull_dy())


func _fx(x: float) -> float:
	return x * float(facing)


func _rect(x0: float, y0: float, w: float, h: float, c: Color, part: StringName = &"hull") -> void:
	var col: Color = FLASH if flash_f.has(part) else c.lerp(GREY_DARK, dim * 0.8)
	var a: float = _fx(x0)
	var b: float = _fx(x0 + w)
	draw_rect(Rect2(Vector2(roundf(minf(a, b)), roundf(y0)), Vector2(roundf(absf(b - a)), roundf(h))), col)


func _glow_col(id: StringName) -> Color:
	match glows.get(id, &"off"):
		&"red":
			return RED
		&"gold":
			return GOLD
		&"amber":
			return AMBER
	return GREY_DARK


func _draw() -> void:
	drawn = pose
	var dy: float = _hull_dy()
	var belly: float = -68.0 + dy
	# legs: far pair first (darker, the Back layer), then the near pair; the near front leg rises in stomp's wind-up; all fold in coil / air / squat
	var lift: float = 0.0
	if pose == &"stomp":
		lift = 0.0 if pose_t >= 14 else minf(float(pose_t) * 3.0, 30.0)
	for leg: Array in [[27.0, GREY_DARK], [-44.0, GREY_DARK], [37.0, GREY], [-54.0, GREY]]:
		var hx: float = float(leg[0])
		var c: Color = leg[1] as Color
		var up: float = lift if (hx > 0.0 and c == GREY) else 0.0
		var hip: float = belly - 9.0
		var span: float = maxf(10.0, -hip - up)
		var thigh_h: float = span * 30.0 / 68.0
		_rect(hx - 7.0, hip, 14.0, thigh_h, c)
		_rect(hx - 6.0, hip + thigh_h, 12.0, span - thigh_h, c)
		_rect(hx - 15.0, hip + span - 9.0, 30.0, 9.0, GREY_LIGHT)
	# hull (bare frame after the shed), the glacis cut at its front top
	if broken.has(&"armour"):
		_rect(-70.0, -114.0 + dy, 140.0, 44.0, GREY_DARK)
		for i: int in 5:
			_rect(-60.0 + float(i) * 28.0, -110.0 + dy, 6.0, 36.0, GREY)
		_rect(-12.0, -100.0 + dy, 24.0, 20.0, AMBER)  # the engine core
	else:
		_rect(-74.0, -118.0 + dy, 124.0, 50.0, GREY)
		_rect(50.0, -100.0 + dy, 24.0, 32.0, GREY)
		_rect(50.0, -110.0 + dy, 12.0, 10.0, GREY)
		_rect(-74.0, -118.0 + dy, 124.0, 5.0, GREY_LIGHT)
	_rect(52.0, -108.0 + dy, 18.0, 4.0, _glow_col(&"eye"))  # the cab slit
	# the dozer blade: raised (-110..-70) or lowered to the floor (-110..-4) over 8 ticks; +8 forward in the charge
	var px: float = 74.0 + (8.0 if pose == &"ram" else 0.0)
	var bh: float = 40.0 + 66.0 * float(blade_f) / 8.0
	var pc: Color = _glow_col(&"plate") if glows.get(&"plate", &"off") != &"off" else GREY_LIGHT
	_rect(px, -110.0 + minf(dy, 6.0), 23.0, bh, pc, &"hull")
	# vents on the roof's middle
	var vc: Color = _glow_col(&"vents")
	_rect(-30.0, -122.0 + dy, 20.0, 4.0, vc)
	_rect(-6.0, -122.0 + dy, 20.0, 4.0, vc)
	_rect(-80.0, -140.0 + dy, 8.0, 22.0, GREY_DARK)  # the stack
	if broken.has(&"armour"):
		return
	if broken.has(&"pod"):
		_rect(-70.0, -126.0 + dy, 28.0, 20.0, GREY_DARK, &"pod")
	else:
		var tilt: float = float(pod_step) * 2.0
		_rect(-70.0, -134.0 + dy - tilt, 32.0, 28.0 + tilt, GREY_LIGHT, &"pod")
	if broken.has(&"turret"):
		_rect(28.0, -132.0 + dy, 32.0, 14.0, GREY_DARK, &"turret")
	else:
		_rect(24.0, -132.0 + dy, 40.0, 14.0, GREY, &"turret")
		var pv: Vector2 = _turret_pivot()
		var tip: Vector2 = pv + Vector2.from_angle(turret_angle) * 28.0
		var head: Color = FLASH if flash_f.has(&"turret") else GREY_LIGHT.lerp(GREY_DARK, dim * 0.8)
		draw_rect(Rect2((pv - Vector2(18.0, 11.0)).round(), Vector2(36.0, 22.0)), head)
		draw_line(pv.round(), tip.round(), _glow_col(&"barrel") if glows.get(&"barrel", &"off") != &"off" else GREY_DARK, 4.0)
