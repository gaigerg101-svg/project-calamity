extends Node
## Run 25 lane L (the lead, Build 2: "the Yard's first frame took 1522 ms"): a capture-free, cold frame-time probe of the first lit-room entries.
## A fresh process, then (--title=1) the title's Preloader running for --title_f frames as at the title, then the chain's rooms one after
## another (--rooms=0,1,...), each held --hold frames. Prints every room's worst frame, its first 5 frames and RoomLights.ready_us. Numbers only.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r25/l_hitch.tscn -- --rooms=0,1 [--title=1] [--title_f=600] [--lights=0]

const ROOM: String = "res://rooms/trials/trials_room.tscn"

var _last: int = 0
var frames: Array[float] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	var rooms: Array[int] = [0, 1]
	var title: bool = false
	var title_f: int = 600
	var hold: int = 90
	var lights: bool = true
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--rooms="):
			rooms.clear()
			for t: String in a.substr(8).split(",", false):
				rooms.append(int(t))
		elif a == "--title=1":
			title = true
		elif a.begins_with("--title_f="):
			title_f = int(a.substr(10))
		elif a.begins_with("--hold="):
			hold = int(a.substr(7))
		elif a == "--lights=0":
			lights = false
	RoomLights.register_f2()
	F2Tunables.set_value(RoomLights.ROW, lights)
	Trials.active = true
	Trials.chain = true
	Chain.chain_path = "user://tests/l_hitch_chain.cfg"
	Chain.scene_handler = func(_p: String) -> void: pass
	Trials.scene_handler = func(_p: String) -> void: pass
	await get_tree().process_frame
	if OS.get_cmdline_user_args().has("--nowarm=1"):
		RoomLights.warmed = true  # the "before": the title does not make the rooms' light pictures
	if title:
		var pl: Preloader = Preloader.new()
		pl.name = "Preloader"
		add_child(pl)
		var t0: int = Time.get_ticks_msec()
		for i: int in title_f:
			await get_tree().process_frame
		print("L HITCH title %d frames %d ms (preloader done=%s)" % [title_f, Time.get_ticks_msec() - t0, str(pl.get(&"done"))])
	if OS.get_cmdline_user_args().has("--hero=1"):  # the hero alone, cold: how much of a room's first entry is him
		for k: int in 2:
			var th: int = Time.get_ticks_usec()
			var hs: PackedScene = load("res://game/actors/hero.tscn") as PackedScene
			var tl: int = Time.get_ticks_usec()
			var h: Node = hs.instantiate()
			var ti: int = Time.get_ticks_usec()
			add_child(h)
			print("L HITCH hero #%d load=%.0f instantiate=%.0f ready=%.0f ms" % [k, float(tl - th) / 1000.0, float(ti - tl) / 1000.0, float(Time.get_ticks_usec() - ti) / 1000.0])
			await get_tree().process_frame
			remove_child(h)
			h.queue_free()
			await get_tree().process_frame
	var prev: Node = null
	for r: int in rooms:
		if prev != null:
			get_tree().root.remove_child(prev)
			prev.queue_free()
		Trials.room_index = r
		frames.clear()
		_last = Time.get_ticks_usec()
		var t_inst: int = Time.get_ticks_usec()
		var ps: PackedScene = load(ROOM) as PackedScene
		var t_load: int = Time.get_ticks_usec()
		var room: Node2D = ps.instantiate() as Node2D
		var t_new: int = Time.get_ticks_usec()
		room.name = "World"
		room.set(&"wave", 99)
		get_tree().root.add_child(room)
		print("L HITCH split load=%.0f instantiate=%.0f add_child(_ready)=%.0f ms" % [float(t_load - t_inst) / 1000.0, float(t_new - t_load) / 1000.0, float(Time.get_ticks_usec() - t_new) / 1000.0])
		get_tree().current_scene = room
		var inst_ms: float = float(Time.get_ticks_usec() - t_inst) / 1000.0
		_last = Time.get_ticks_usec()
		for i: int in hold:
			await get_tree().process_frame
			var now: int = Time.get_ticks_usec()
			frames.append(float(now - _last) / 1000.0)
			_last = now
		var worst: float = 0.0
		var wi: int = 0
		for i: int in frames.size():
			if frames[i] > worst:
				worst = frames[i]
				wi = i
		var first: Array[String] = []
		for i: int in mini(5, frames.size()):
			first.append("%.0f" % frames[i])
		print("L HITCH room=%d id=%s instantiate+ready=%.0f ms room_lights_ready=%.1f ms worst=%.0f ms at frame %d first=%s" % [r, String(Trials.room(r).get("id", "")), inst_ms, float(RoomLights.ready_us) / 1000.0, worst, wi, ",".join(first)])
		prev = room
	get_tree().quit()
