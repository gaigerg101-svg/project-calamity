class_name HomeCamera
extends RefCounted
## Run 34 lane U, item 2 (GG's class playtest 18 Nov, note 20: "the camera feels stuck in the home; let it move"): the camera of the home and the town follows
## him. Run 28's spar critic had capped it at 1 px a tick with a 6 % ease (the street was only 160 px wider than the screen); he runs at 3.5-4 px a tick, so the
## camera crawled behind him across the home, the town and the yard. ON (F2 FEEL > R34 HOME CAMERA FOLLOW): the home's camera closes `follow_home` of the gap each tick
## and the town / yard's PixelCamera follows at `follow`, both at most `max_step_px` a tick (whole pixels, no look-ahead, no zoom); the room's limits still stop it.
## OFF: Run 33 (1 px a tick, 6 %). Numbers: data/config.json "home_camera".

const ROW: StringName = &"r34u_home_camera"


static func register_f2() -> void:
	if F2Tunables.has(ROW):
		return
	F2Tunables.add_toggle("FEEL", ROW, "R34 HOME CAMERA FOLLOW", "ON (Run 34, GG's class playtest: the camera felt stuck in the home): the camera of the home, the town and the yard follows him (up to home_camera.max_step_px a tick, whole pixels, no look-ahead; the room's limits still stop it). OFF: Run 33 (1 px a tick, a 6 % ease)", true)


static func on() -> bool:
	return F2Tunables.get_b(ROW, true)


static func max_step() -> int:
	return CombatConfig.get_i("home_camera", "max_step_px", 6)


## The town / yard PixelCamera's follow fraction per tick.
static func follow() -> float:
	return CombatConfig.get_f("home_camera", "follow", 0.14)


## The home's own camera: how far it moves this tick toward a target `diff` px away (whole pixels, at least 1 px while it is 1 px or more away).
static func step(diff: float) -> float:
	if absf(diff) < 1.0:
		return 0.0
	var s: float = roundf(diff * CombatConfig.get_f("home_camera", "follow_home", 0.2))
	if absf(s) < 1.0:
		s = signf(diff)
	return clampf(s, -float(max_step()), float(max_step()))
