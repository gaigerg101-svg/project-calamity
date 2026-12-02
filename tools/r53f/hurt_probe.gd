extends Node
## Run 53 lane F: F-06 measured in game. Loads the Cairn Trail (a SnowRoom, enemies off), hurts the hero once (1 damage) and logs the view's shake
## offset per tick for 20 ticks, with WORLD > R53 FLOW as passed (--flow=on|off). Prints "R53F HURT flow=<on|off> offsets=[...] amp=<max px> ticks=<n>".
##   python tools/godot_slot.py --timeout 120 -- --headless --fixed-fps 60 --path . res://tools/r53f/hurt_probe.tscn -- --flow=on


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	var flow: bool = OS.get_cmdline_user_args().has("--flow=on")
	F2Tunables.register_r53()
	F2Tunables.set_value(F2Tunables.R53_FLOW, flow)
	SnowRoom.spawn_on = false
	var room: SnowRoom = (load("res://rooms/snow/trail.tscn") as PackedScene).instantiate() as SnowRoom
	get_tree().root.add_child.call_deferred(room)
	for i: int in 40:
		await get_tree().physics_frame
	var h: Hero = room.hero
	h.take_hit(1, h.global_position + Vector2(30.0, 0.0))
	var offs: Array[int] = []
	var amp: int = 0
	var n: int = 0
	for i: int in 20:
		await get_tree().physics_frame
		var o: Vector2i = room.cam.shake_now
		var a: int = maxi(absi(o.x), absi(o.y))
		offs.append(a)
		amp = maxi(amp, a)
		if a > 0:
			n += 1
	print("R53F HURT flow=%s offsets=%s amp=%d ticks=%d hurt_shakes=%d" % ["on" if flow else "off", str(offs), amp, n, room.cam.r53_hurt_shakes])
	get_tree().quit(0)
