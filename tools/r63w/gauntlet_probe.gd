extends Node
## Run 63 W (W4): the Wasteland's three gauntlets probed in game (no god mode: the walls must hold): JUMP TO > W1, then for each arena he is set
## just past its trigger; the walls close; each wave's foes are put down by the probe after --kill_after ticks each (a stand-in for a person's
## fight: the arena's ORDER and its walls are what is read here, not the fight); the arena must open. It also reads "can he always get out":
## --stall=1 leaves one foe of the last wave alive and walks him away from it: the arena must open by itself (STALL_F / CAP_F). He is healed every
## tick (no death). Prints `R63W PROBE <id> close@<s> open@<s> why=<why> waves=<n> kills=<k>` and `R63W PROBE DONE <n open> / <n>`.
##   python tools/godot_slot.py --timeout 400 -- --path . --audio-driver Dummy res://tools/r63w/gauntlet_probe.tscn -- --f2.r63_wasteland=on [--kill_after=90] [--stall=1]

var driver: Driver = null


func _ready() -> void:
	F2Tunables.persist = false
	R63Scope.register_f2()
	var ka: int = 90
	var stall: bool = false
	var shots_dir: String = ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--f2.") and a.contains("="):
			var kv: PackedStringArray = a.trim_prefix("--f2.").split("=")
			F2Tunables.set_value(StringName(kv[0]), kv[1] in ["on", "true", "1"])
		elif a.begins_with("--kill_after="):
			ka = int(a.trim_prefix("--kill_after="))
		elif a == "--stall=1":
			stall = true
		elif a.begins_with("--shots="):
			shots_dir = a.trim_prefix("--shots=")
	F2Tunables.set_value(CheatsPage.GOD, false)
	driver = Driver.new()
	driver.name = "R63WGauntletProbe"
	driver.kill_after = ka
	driver.stall = stall
	driver.shots = shots_dir
	get_tree().root.add_child.call_deferred(driver)


class Driver extends Node:
	var kill_after: int = 90
	var stall: bool = false
	var shots: String = ""
	var f: int = 0
	var k: int = -1
	var g: R63Gauntlet = null
	var t0: int = 0
	var closed_f: int = -1
	var seen: Dictionary = {}  ## enemy instance id -> tick first seen
	var opened: int = 0

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		JumpTo.go(get_tree(), "wasteland_w1")

	func _physics_process(_d: float) -> void:
		f += 1
		var cs: Node = get_tree().current_scene
		var hero: Hero = get_tree().get_first_node_in_group(&"hero") as Hero
		if cs == null or hero == null or f < 90:
			return
		hero.hp = hero.max_hp
		if g == null:
			g = cs.get_node_or_null(^"R63Gauntlet") as R63Gauntlet
			if g == null:
				print("R63W PROBE no gauntlet node (row off?)")
				get_tree().quit(1)
				return
			_next()
			return
		var G: Dictionary = g.gauntlets[k]
		if f == t0 + 60:  # the stream has the chunk by now: into the span, past its trigger
			hero.global_position = Vector2(float(G["trigger_x"]) + 24.0, float(G.get("floor_y", 320.0)) - 2.0)
			hero.velocity = Vector2.ZERO
		if closed_f < 0:
			if int(G["wave"]) >= 0:
				closed_f = f
				print("R63W PROBE %s close@%.1f" % [String(G["id"]), float(f - t0) / 60.0])
			return
		if shots != "" and f == closed_f + 75:  # a still: the walls up, the first wave landed (windowed runs only)
			RenderingServer.force_draw(false)
			var img: Image = get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			img.linear_to_srgb()
			DirAccess.make_dir_recursive_absolute(shots)
			img.save_png(shots.path_join("gauntlet_%s.png" % String(G["id"])))
		if bool(G["done"]):
			opened += 1
			print("R63W PROBE %s open@%.1f s after close, %s, waves=%d kills=%d" % [String(G["id"]), float(f - closed_f) / 60.0, g.log.back(), int(G["wave"]), int(G["kills"])])
			_next()
			return
		var waves: int = (G.get("waves", []) as Array).size()
		var alive: Array = G["alive"] as Array
		for ai: int in alive.size():
			var e: Variant = alive[ai]
			if not is_instance_valid(e):
				continue
			var id: int = (e as Node).get_instance_id()
			if not seen.has(id):
				seen[id] = f
			if stall and int(G["wave"]) == waves and ai == 0:  # the last wave's first foe is never put down: the arena must open by itself
				hero.global_position.x = float(G["x_in"]) + 30.0
				continue
			if f - int(seen[id]) >= kill_after and not (e as IchorEnemy).dead:
				(e as IchorEnemy).die()

	func _next() -> void:
		k += 1
		seen.clear()
		closed_f = -1
		if stall and opened >= 1:  # the way-out read needs one arena (its cap is 120 s)
			print("R63W PROBE STALL DONE %d log=%s" % [opened, str(g.log)])
			get_tree().quit(0)
			return
		if k >= g.gauntlets.size():
			print("R63W PROBE DONE %d / %d log=%s" % [opened, g.gauntlets.size(), str(g.log)])
			get_tree().quit(0 if opened == g.gauntlets.size() else 1)
			return
		var G: Dictionary = g.gauntlets[k]
		var hero: Hero = get_tree().get_first_node_in_group(&"hero") as Hero
		hero.global_position = Vector2(float(G["x_in"]) - 110.0, float(G.get("floor_y", 320.0)) - 40.0)  # before the span first (its chunk streams in)
		hero.velocity = Vector2.ZERO
		t0 = f
