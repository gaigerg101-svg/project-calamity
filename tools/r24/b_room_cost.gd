extends Node
## Run 24 lane B: where a room's join time goes (windowed): per room, cold then warm: instantiate, _ready, the first two frames.
## Also each enemy type's EnemyArt build and each room picture's load, cold. Prints COST lines.

var driver: bool = false


func _ready() -> void:
	if not driver:
		var d: Node = Node.new()
		d.set_script(load("res://tools/r24/b_room_cost.gd"))
		d.set(&"driver", true)
		get_tree().root.add_child.call_deferred(d)
		return
	Loadout.persist = false
	Loadout.save_path = ""
	F2Tunables.persist = false
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await get_tree().process_frame
	await get_tree().process_frame
	Trials.active = true
	Trials.chain = true
	var t0: int = Time.get_ticks_usec()
	var ps: PackedScene = load(Trials.ROOM_SCENE) as PackedScene
	print("COST load room scene %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	var only_art: bool = OS.get_cmdline_user_args().has("--art")
	if only_art:
		for r: Variant in Trials.rooms():
			var id: String = String((r as Dictionary).get("id", ""))
			for layer: String in ["far", "mid", "play"]:
				var p: String = "res://art/arenas/trials/%s/%s.png" % [id, layer]
				t0 = Time.get_ticks_usec()
				if ResourceLoader.exists(p):
					load(p)
				print("COST art %s/%s %.1f ms" % [id, layer, (Time.get_ticks_usec() - t0) / 1000.0])
		for id: StringName in TrialsRoom.ENEMY_SCENES.keys():
			t0 = Time.get_ticks_usec()
			load(TrialsRoom.ENEMY_SCENES[id])
			var t1: int = Time.get_ticks_usec()
			EnemyArt.get_for(id, Color.WHITE)
			print("COST enemy %s scene %.1f ms, art %.1f ms" % [id, (t1 - t0) / 1000.0, (Time.get_ticks_usec() - t1) / 1000.0])
	if OS.get_cmdline_user_args().has("--hero"):
		var hs: PackedScene = load("res://game/actors/hero.tscn") as PackedScene
		for k: int in 3:
			t0 = Time.get_ticks_usec()
			var hn: Node = hs.instantiate()
			var ta: int = Time.get_ticks_usec()
			var host: Node2D = Node2D.new()
			get_tree().root.add_child(host)
			host.add_child(hn)
			var tb: int = Time.get_ticks_usec()
			print("COST hero %d: instantiate %.1f, ready %.1f ms" % [k, (ta - t0) / 1000.0, (tb - ta) / 1000.0])
			for c: Node in hn.get_children():
				pass
			host.queue_free()
			await get_tree().process_frame
		var pm: int = Time.get_ticks_usec()
		var menu: PlaytestMenu = PlaytestMenu.new()
		get_tree().root.add_child(menu)
		print("COST playtest menu %.1f ms" % ((Time.get_ticks_usec() - pm) / 1000.0))
		menu.queue_free()
	if OS.get_cmdline_user_args().has("--finale"):
		var host2: Node = Node.new()
		get_tree().root.add_child(host2)
		var pre: Preloader = Preloader.attach(host2)
		while not pre.done:
			await get_tree().process_frame
		Trials.active = false
		Trials.chain = false
		for k: int in 2:
			FinaleRoom.start_checkpoint = 1
			FinaleRoom.skip_beats = false
			var fs: PackedScene = load("res://rooms/finale/finale.tscn") as PackedScene
			t0 = Time.get_ticks_usec()
			var fn: Node = fs.instantiate()
			var ta: int = Time.get_ticks_usec()
			get_tree().root.add_child(fn)
			var tb: int = Time.get_ticks_usec()
			await get_tree().process_frame
			var tc: int = Time.get_ticks_usec()
			await get_tree().process_frame
			var td: int = Time.get_ticks_usec()
			print("COST finale %d: instantiate %.1f, ready %.1f, frame1 %.1f, frame2 %.1f ms" % [k, (ta - t0) / 1000.0, (tb - ta) / 1000.0, (tc - tb) / 1000.0, (td - tc) / 1000.0])
			fn.queue_free()
			await get_tree().process_frame
		get_tree().quit()
		return
	for pass_i: int in 2:
		for i: int in Trials.rooms().size():
			Trials.room_index = i
			t0 = Time.get_ticks_usec()
			var n: Node = ps.instantiate()
			var t1: int = Time.get_ticks_usec()
			get_tree().root.add_child(n)
			var t2: int = Time.get_ticks_usec()
			await get_tree().process_frame
			var t3: int = Time.get_ticks_usec()
			await get_tree().process_frame
			var t4: int = Time.get_ticks_usec()
			print("COST pass %d room %s: instantiate %.1f, ready %.1f, frame1 %.1f, frame2 %.1f ms" % [pass_i, Chain.room_id(i), (t1 - t0) / 1000.0, (t2 - t1) / 1000.0, (t3 - t2) / 1000.0, (t4 - t3) / 1000.0])
			n.queue_free()
			await get_tree().process_frame
	get_tree().quit()
