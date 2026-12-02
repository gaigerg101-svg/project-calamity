extends Node
## Run 62 B (FEEL > R62 HOOK SLING, R62Scope.sling()): THE RING SLING PROBE. A person hooks a ring, rides the pull in, and presses Jump `delay`
## ticks after arriving (0-10: Grapple's sling grace is 10). Approaches: the ring 80-240 px across x 40-140 px up, thrown from the ground and from
## the top of a jump (tick 8). Per trial: did the jump sling (Grapple.slings_launched), and was the sling thrown UP (|vx| < 0.35 of the speed)?
## A sling should carry him ACROSS the way the rope pulled him; "up" is the last tick's 1-3 px remainder (the walk's w3: vx 68, vy -820).
##   python tools/r62b/sling_probe.py --sling=on|off [--delays=0-10]
## Prints "R62B SLING <approach> ..." per approach and "R62B SLINGS {...}".

const FLOOR_Y: float = MoveKit.FLOOR_Y

var sling: String = "off"
var d_lo: int = 0
var d_hi: int = 10
var pads_dropped: int = 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--sling="):
			sling = a.substr(8)
		elif a.begins_with("--delays="):
			var ds: PackedStringArray = a.substr(9).split("-")
			d_lo = int(ds[0])
			d_hi = int(ds[1]) if ds.size() > 1 else d_lo
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	for act: StringName in InputMap.get_actions():
		for e: InputEvent in InputMap.action_get_events(act):
			if e is InputEventJoypadMotion or e is InputEventJoypadButton:
				InputMap.action_erase_event(act, e)
				pads_dropped += 1
	HeroHud.enabled = false
	Engine.max_fps = 0
	await get_tree().process_frame
	R61Scope.register_f2()
	R62Scope.register_f2()
	F2Tunables.set_value(R62Scope.ROW_SLING, sling == "on")
	print("R62B SLING START sling_row=%s feel=%s air_mult=%.2f delays=%d-%d pads_dropped=%d" % [str(R62Scope.sling()), str(R61Scope.feel()), R61BFeel.air_accel_mult(), d_lo, d_hi, pads_dropped])
	var total: int = 0
	var slung: int = 0
	var up: int = 0
	var plain: int = 0
	var no_hold: int = 0
	for from_air: bool in [false, true]:
		for dy: float in [40.0, 90.0, 140.0]:
			for dx: float in [80.0, 120.0, 160.0, 200.0, 240.0]:
				var row: PackedStringArray = PackedStringArray()
				for delay: int in range(d_lo, d_hi + 1):
					var r: Dictionary = await _trial(dx, dy, from_air, delay)
					total += 1
					match String(r["kind"]):
						"sling_up":
							slung += 1
							up += 1
							row.append("%d:UP(%d,%d)" % [delay, int(r["vx"]), int(r["vy"])])
						"sling":
							slung += 1
							row.append("%d:on(%d,%d)" % [delay, int(r["vx"]), int(r["vy"])])
						"plain":
							plain += 1
							row.append("%d:plain" % delay)
						_:
							no_hold += 1
							row.append("%d:nohold" % delay)
				print("R62B SLING %s dx=%d dy=%d %s" % ["air" if from_air else "ground", int(dx), int(dy), " ".join(row)])
	print("R62B SLINGS %s" % JSON.stringify({"sling_row": R62Scope.sling(), "trials": total, "slings": slung, "slings_up": up, "plain_jumps": plain, "no_hold": no_hold}))
	get_tree().quit(0)


## One trial: a fresh arena, the ring at (dx, -dy) from his chest, throw (from the ground, or at the top of a jump), ride in, Jump `delay` ticks
## after the hold starts; the velocity on the tick after the press.
func _trial(dx: float, dy: float, from_air: bool, delay: int) -> Dictionary:
	var hero: Hero = MoveKit.arena(get_tree(), Vector2(0.0, FLOOR_Y), "crisp")
	hero.relics.set_from(["line"])
	var at: Vector2 = Vector2(dx, FLOOR_Y - 30.0 - dy)
	var ring: GrappleRing = GrappleRing.new()
	ring.global_position = at
	hero.get_parent().add_child(ring)
	for _k: int in 4:
		await get_tree().physics_frame
	if from_air:
		Input.action_press(&"jump")
		for _k: int in 8:
			await get_tree().physics_frame
		Input.action_release(&"jump")
	hero.grapple.aim_point = at
	Input.action_press(&"grapple")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release(&"grapple")
	var held: bool = false
	for _i: int in 120:
		await get_tree().physics_frame
		if hero.grapple.phase == Grapple.PHASE_HOLD:
			held = true
			break
	var out: Dictionary = {"kind": "nohold", "vx": 0.0, "vy": 0.0}
	if held:
		for _i: int in delay:
			await get_tree().physics_frame
		var s0: int = hero.grapple.slings_launched
		Input.action_press(&"jump")
		await get_tree().physics_frame
		await get_tree().physics_frame
		Input.action_release(&"jump")
		var v: Vector2 = hero.velocity
		out["vx"] = v.x
		out["vy"] = v.y
		if hero.grapple.slings_launched > s0:
			out["kind"] = "sling_up" if absf(v.x) < 0.35 * v.length() else "sling"
		else:
			out["kind"] = "plain"
	hero.grapple.aim_point = null
	Input.action_release(&"grapple")
	Input.action_release(&"jump")
	MoveKit.drop(hero)
	await get_tree().process_frame
	return out
