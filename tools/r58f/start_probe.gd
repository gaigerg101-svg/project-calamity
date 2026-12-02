extends Node
## Run 58 F: WHY A PLACE STUTTERS AT ITS START (capture-free; the diagnosis beside tools/r58f/frame_table.py's numbers). For each spot (a JUMP TO
## id, or `scene:<res path>` for a plain scene change) it changes into the place and records its first FRAMES frames, each with: the wall ms,
## Godot's own process / physics ms (Performance.TIME_PROCESS / TIME_PHYSICS_PROCESS), the render pipelines compiled in that frame
## (Performance.PIPELINE_COMPILATIONS_*: a first draw of a new material or blend mode), the texture memory added (an upload), and the objects
## and nodes added (instancing / building). The frame of the cut itself is frame 0. A spot runs twice (cold, then again: what stays cached).
## Run: python tools/r58f/start_probe.py --spots=a,b [--twice=0]

var FRAMES: int = 120  ## --frames=<n>
var SETTLE_F: int = 90  ## ticks between spots (the last place's tail never counts); --settle=<ticks>

var driver: bool = false
var spots: Array[String] = []
var twice: bool = true
var out_path: String = ""
var results: Array = []
var _i: int = -1
var _pass: int = 0
var _f: int = -1
var _settle: int = 0
var _scene_id: int = 0
var _last_us: int = 0
var _prev: Dictionary = {}
var _cur: Dictionary = {}
var hold: bool = false  ## --hold (with --split): keep the first pass's resources through the second pass's cut
var shots: Array[int] = []  ## --shots=<f,f>: a 1x still of the screen at these frames of each spot's first pass (proofs/r58/f/shots/<label>_<spot>_<f>.png)
var shot_label: String = "shot"
var stage: Dictionary = {}  ## --stage=plate@60,quit@60: at that frame of the first pass, stage a look for a still (the hint plate as drawn after three deaths; the pause menu with QUIT pressed once)
var harvesting: bool = false  ## --harvest: at each spot's end, every file resource its scene uses (tools/r58f/warm_lists.py writes the warm list)
var split: bool = false  ## --split: the second pass changes scene by hand and times each part (load, instantiate, enter the tree + _ready)


## The second pass by parts: load (cached by the first pass's scene if it still holds it), instantiate, then the old scene out and the new one in
## (its _enter_tree / _ready run inside add_child), timed apart; the frames after it are recorded as usual (frame 0 = the first draw).
func _split(path: String) -> void:
	var t0: int = Time.get_ticks_usec()
	var ps: PackedScene = load(path) as PackedScene
	var t1: int = Time.get_ticks_usec()
	var n: Node = ps.instantiate()
	var t2: int = Time.get_ticks_usec()
	var old: Node = get_tree().current_scene
	var keep: Array[Resource] = []
	if hold:
		keep = harvest(old)  # --hold: everything the old scene used stays loaded through the cut (a perfect warm-up)
	_cur["held"] = keep.size()
	if old != null:
		get_tree().root.remove_child(old)
		old.free()
	var marks: Array = []
	var rec: Callable = func(x: Node) -> void:
		var nm: String = "%s/%s(%s)" % [String(x.get_parent().name) if x.get_parent() != null else "", String(x.name), x.get_class()]
		marks.append([Time.get_ticks_usec(), "+" + nm])
		x.ready.connect(func() -> void: marks.append([Time.get_ticks_usec(), "ready " + nm]), CONNECT_ONE_SHOT)  # each node's _ready end: the gap before it is its own _ready
	get_tree().node_added.connect(rec)
	var t3: int = Time.get_ticks_usec()
	marks.append([t3, "<add_child>"])
	get_tree().root.add_child(n)
	get_tree().current_scene = n
	var t4: int = Time.get_ticks_usec()
	marks.append([t4, "<ready done>"])
	get_tree().node_added.disconnect(rec)
	var gaps: Array = []  # the time between one node entering the tree and the next: the work done in between (an _enter_tree / _ready building)
	for k: int in range(1, marks.size()):
		gaps.append([int((marks[k] as Array)[0]) - int((marks[k - 1] as Array)[0]), String((marks[k - 1] as Array)[1]), String((marks[k] as Array)[1])])
	gaps.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) > int(b[0]))
	var top: Array = []
	for k: int in mini(14, gaps.size()):
		top.append("%.1f ms after %s, before %s" % [float((gaps[k] as Array)[0]) / 1000.0, (gaps[k] as Array)[1], (gaps[k] as Array)[2]])
	_cur["ready_gaps"] = top
	_cur["ready_nodes"] = marks.size() - 2
	_cur["split_ms"] = {"load": snappedf(float(t1 - t0) / 1000.0, 0.1), "instantiate": snappedf(float(t2 - t1) / 1000.0, 0.1), "free_old": snappedf(float(t3 - t2) / 1000.0, 0.1), "ready": snappedf(float(t4 - t3) / 1000.0, 0.1)}
	print("R58F_SPLIT %s %s nodes %d" % [path, str(_cur["split_ms"]), int(_cur["ready_nodes"])])
	for g: String in top:
		print("R58F_GAP   " + g)


func _ready() -> void:
	if driver:
		_setup()
		return
	var d: Node = Node.new()
	d.set_script(load("res://tools/r58f/start_probe.gd"))
	d.set(&"driver", true)
	d.name = "R58FStartProbe"
	get_tree().root.add_child.call_deferred(d)


func _setup() -> void:
	Loadout.persist = false
	Loadout.save_path = ""
	F2Tunables.persist = false
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_path = a.trim_prefix("--out=")
		elif a.begins_with("--spots="):
			for s: String in a.trim_prefix("--spots=").split(",", false):
				spots.append(s)
		elif a.begins_with("--frames="):
			FRAMES = int(a.trim_prefix("--frames="))
		elif a == "--hold":
			hold = true
		elif a.begins_with("--shots="):
			for v: String in a.trim_prefix("--shots=").split(",", false):
				shots.append(int(v))
		elif a.begins_with("--stage="):
			for v: String in a.trim_prefix("--stage=").split(",", false):
				stage[v.get_slice("@", 0)] = int(v.get_slice("@", 1))
		elif a.begins_with("--shot_label="):
			shot_label = a.trim_prefix("--shot_label=")
		elif a.begins_with("--settle="):
			SETTLE_F = int(a.trim_prefix("--settle="))
		elif a == "--nohallwarm":
			ForestRoute.r58f_hall_warm = false  # the card's Hall warm off (A/B)
		elif a == "--nowarm":
			R58Warm.on = false  # the A side of the warm list's A/B (R58Warm asks nothing)
		elif a == "--harvest":
			harvesting = true
		elif a == "--split":
			split = true
		elif a == "--once":
			twice = false
	if out_path == "":
		out_path = ProjectSettings.globalize_path("res://proofs/r58/f/start_probe.json")
	DirAccess.make_dir_recursive_absolute(out_path.get_base_dir())
	Story.headless_on = true
	Story.bot_walk = true
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	CheatsPage.register_f2()
	F2Tunables.set_value(CheatsPage.GOD, true)
	_settle = SETTLE_F
	_prev = _mon()


func _mon() -> Dictionary:
	var pc: float = 0.0
	for m: int in [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]:
		pc += Performance.get_monitor(m as Performance.Monitor)
	return {"pipes": pc, "tex": Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED), "obj": Performance.get_monitor(Performance.OBJECT_COUNT), "nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT)}


func _go() -> void:
	var id: String = spots[_i]
	_cur = {"spot": id, "pass": _pass, "frames": [], "scene": ""}
	results.append(_cur)
	var sc: Node = get_tree().current_scene
	_scene_id = sc.get_instance_id() if sc != null else 0
	_f = -1
	var prev: Dictionary = results[results.size() - 2] if results.size() >= 2 else {}
	var prev_scene: String = String(prev.get("harvest_scene", prev.get("scene", "")))  # a story jump's place comes after its chapter card (--harvest waits for it)
	if _pass == 1 and split and prev_scene != "":
		_split.call_deferred(prev_scene)  # the second pass: the same scene, timed by part
	elif id.begins_with("scene:"):
		get_tree().change_scene_to_file.call_deferred(id.trim_prefix("scene:"))
	elif not JumpTo.go(get_tree(), id):
		_cur["error"] = "no such jump"
		_settle = 1


func _physics_process(_d: float) -> void:
	if not driver:
		return
	var now_us: int = Time.get_ticks_usec()
	var ms: float = 0.0 if _last_us == 0 else float(now_us - _last_us) / 1000.0
	_last_us = now_us
	var m: Dictionary = _mon()
	var dm: Dictionary = {}
	for k: String in m:
		dm[k] = float(m[k]) - float(_prev.get(k, 0.0))
	_prev = m
	if _settle > 0:
		_settle -= 1
		if _settle == 0:
			if _pass == 0 or not twice:
				_i += 1
				_pass = 0
			if _i >= spots.size():
				_finish()
				return
			_go()
		return
	var sc: Node = get_tree().current_scene
	var sid: int = sc.get_instance_id() if sc != null else 0
	if _f < 0:
		if sid == _scene_id:
			return  # the change is deferred: the frame that runs it is the next delta
		_f = 0
		_cur["scene"] = sc.scene_file_path if sc != null else ""
	(_cur["frames"] as Array).append([snappedf(ms, 0.1), snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, 0.1), snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, 0.1), int(dm["pipes"]), int(float(dm["tex"]) / 1024.0), int(dm["obj"]), int(dm["nodes"])])
	_f += 1
	if _pass == 0:
		_stage_tick(sc)
	if _pass == 0 and shots.has(_f):
		var img: Image = get_viewport().get_texture().get_image()
		var dir: String = out_path.get_base_dir().path_join("shots")
		DirAccess.make_dir_recursive_absolute(dir)
		img.save_png(dir.path_join("%s_%s_%d.png" % [shot_label, String(_cur["spot"]).replace(":", "_").replace("/", "_"), _f]))
	if sc != null and sc.scene_file_path.contains("finale") and _cur.get("finale_f", -1) == -1:
		_cur["finale_f"] = _f  # the card's cut into the Hall: a few frames of its gate, never the fight (captures stop at the Hall's gate)
	if harvesting and _f >= FRAMES and sc != null and (sc.scene_file_path.contains("chapter_card") or sc.scene_file_path == "") and _f < FRAMES + 900:
		return  # a story jump opens on the chapter card: the place itself comes after it
	if harvesting and _f >= FRAMES and not _cur.has("harvest"):
		var paths: Array[String] = []
		for r: Resource in harvest(sc):
			paths.append(r.resource_path)
		_cur["harvest"] = paths
		_cur["harvest_scene"] = sc.scene_file_path if sc != null else ""
	if _f >= FRAMES or (int(_cur.get("finale_f", -1)) >= 0 and _f > int(_cur["finale_f"]) + 20):
		var fr: Array = _cur["frames"]
		var worst: int = 0
		for k: int in fr.size():
			if float((fr[k] as Array)[0]) > float((fr[worst] as Array)[0]):
				worst = k
		print("R58F_START %s pass %d: worst %.0f ms at frame %d %s" % [_cur["spot"], _pass, float((fr[worst] as Array)[0]), worst, str(fr[worst])])
		if twice and _pass == 0:
			_pass = 1
		else:
			_pass = 0
		_settle = SETTLE_F


## Every file resource a tree uses (textures, sprite frames and the sheets under them, materials, shaders, scripts, scenes, fonts), found
## through each node's stored properties; AtlasTextures give their atlas, SpriteFrames every frame's texture. The warm list's source.
static func harvest(root: Node) -> Array[Resource]:
	var seen: Dictionary = {}
	var out: Array[Resource] = []
	if root == null:
		return out
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c: Node in n.get_children(true):
			stack.append(c)
		for pr: Dictionary in n.get_property_list():
			if int(pr.get("type", 0)) != TYPE_OBJECT:
				continue
			var v: Variant = n.get(StringName(String(pr["name"])))
			if v is Resource:
				_take(v as Resource, seen, out, 0)
	return out


static func _take(r: Resource, seen: Dictionary, out: Array[Resource], depth: int) -> void:
	if r == null or depth > 3 or seen.has(r.get_instance_id()):
		return
	seen[r.get_instance_id()] = true
	if r.resource_path != "" and not r.resource_path.contains("::"):
		out.append(r)
	if r is AtlasTexture:
		_take((r as AtlasTexture).atlas, seen, out, depth + 1)
	elif r is SpriteFrames:
		var sf: SpriteFrames = r as SpriteFrames
		for an: StringName in sf.get_animation_names():
			for i: int in sf.get_frame_count(an):
				_take(sf.get_frame_texture(an, i), seen, out, depth + 1)
	elif r is ShaderMaterial:
		_take((r as ShaderMaterial).shader, seen, out, depth + 1)


func _stage_tick(sc: Node) -> void:
	if stage.get("plate", -1) == _f and sc != null:
		var h: Node2D = get_tree().get_first_node_in_group(&"hero") as Node2D
		var at: Vector2 = h.global_position if h != null else Vector2.ZERO
		for i: int in R58Flow.HINT_AT:
			R58Flow.on_death(get_tree(), at)
		R58Flow.on_back(get_tree())  # with the row OFF nothing is counted and nothing shows
	if stage.get("line", -1) == _f and sc != null:
		var hh: Node2D = get_tree().get_first_node_in_group(&"hero") as Node2D
		if hh != null:
			StoryLines.say("home_seren_2", hh)  # a line as the game shows it (its words from data/story/lines.json): the skip cap after it is typed
	if stage.get("lantern", -1) == _f and sc != null and sc.has_method(&"set_checkpoint"):
		var hl: Node2D = get_tree().get_first_node_in_group(&"hero") as Node2D
		var at: Vector2 = hl.global_position if hl != null else Vector2.ZERO
		sc.call(&"set_checkpoint", at, "r58f_probe")  # a lantern lit where he stands (with the row ON it is the chain's checkpoint)
		_cur["lantern_at"] = [at.x, at.y]
		_cur["checkpoint"] = str(Chain.load_checkpoint().get("step", "")) + " " + str(Chain.load_checkpoint().get("lantern_scene", ""))
	if stage.get("cont", -1) == _f:
		_cur["continue"] = Chain.continue_run(get_tree())  # the title's CONTINUE, as after a quit
	if stage.get("where", -1) == _f:
		var hw: Node2D = get_tree().get_first_node_in_group(&"hero") as Node2D
		_cur["after_continue"] = [sc.scene_file_path if sc != null else "", hw.global_position.x if hw != null else 0.0, hw.global_position.y if hw != null else 0.0]
		print("R58F_CONTINUE %s" % str(_cur))
	if stage.has("attack"):  # the first blow (lane B's hitch: a JUMP TO's first hit): attack held 4 ticks from that frame
		if _f == int(stage["attack"]):
			Input.action_press(&"attack_a")
		elif _f == int(stage["attack"]) + 4:
			Input.action_release(&"attack_a")
	if stage.get("menu", -1) == _f and sc != null:
		for pm2: Node in sc.find_children("*", "", true, false):
			if pm2 is PauseMenu:
				(pm2 as PauseMenu).show_menu(true)  # the Esc menu as a player opens it
				break
	if stage.get("quit", -1) == _f and sc != null:
		for pm: Node in sc.find_children("*", "", true, false):
			if pm is PauseMenu:
				(pm as PauseMenu).show_menu(true)
				if R58Scope.flow():
					(pm as PauseMenu)._run(&"quit")  # ON: the first QUIT asks (OFF would close the game: the still shows the menu only)
				break


func _finish() -> void:
	var f: FileAccess = FileAccess.open(out_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"cols": ["ms", "process_ms", "physics_ms", "pipelines", "tex_kb", "objects", "nodes"], "results": results}, " "))
		f.close()
	print("R58F_START_DONE %s" % out_path)
	get_tree().quit(0)
