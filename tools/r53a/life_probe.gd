extends Node
## Run 53 lane A: the per-tick capture of R53 WORLD ANIM (the snow puffs where he runs and lands, the lantern that swings when struck), the same
## scripted input ON and OFF (tools/r53a/life_probe.py runs it twice, windowed, --fixed-fps 60). JUMP TO --beat (default snow_s4, the Waystation:
## its lantern s4_fire stands on the snow 600 px ahead); then: stand 30 ticks, run right, one jump on the way, stop at the lantern, two attacks.
## Every tick from --from to --to: the frame (<out>/NNNN.png) and the hero's screen spot (<out>/ticks.json). The launcher scene is freed by the
## JUMP TO: a keeper on the root does the work. Captures only: no row is set here (the --f2. args set them).

var keeper: bool = false
var out_dir: String = ""
var beat: String = "snow_s4"
var t_from: int = 30
var t_to: int = 330
var _t: int = -1
var _rows: Array[Dictionary] = []
var _lantern_x: float = INF
var _phase: int = 0
var _phase_t: int = 0
var _lsp: Vector2 = Vector2(-1, -1)
var _ldx: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = -100  # inputs down before the hero's tick
	if not keeper:
		var k: Node = Node.new()
		k.set_script(load("res://tools/r53a/life_probe.gd"))
		k.set(&"keeper", true)
		k.name = "LifeProbe"
		get_tree().root.add_child.call_deferred(k)
		return
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--beat="):
			beat = a.trim_prefix("--beat=")
		elif a.begins_with("--from="):
			t_from = int(a.trim_prefix("--from="))
		elif a.begins_with("--to="):
			t_to = int(a.trim_prefix("--to="))
	F2Tunables.persist = false
	Loadout.persist = false
	SkillNodes.persist = false
	Beats.persist = false
	SnowPass.register_f2()
	LockTrunk.register_f2()
	CheatsPage.register_f2()
	F2Tunables.set_value(CheatsPage.GOD, true)
	DirAccess.make_dir_recursive_absolute(out_dir)
	JumpTo.go(get_tree(), beat)


func _room() -> Node2D:
	var cs: Node = get_tree().current_scene
	return cs as Node2D if cs != null and "hero" in cs else null


func _press(a: StringName, on: bool) -> void:
	if on and not Input.is_action_pressed(a):
		Input.action_press(a)
	elif not on and Input.is_action_pressed(a):
		Input.action_release(a)


func _physics_process(_d: float) -> void:
	if not keeper:
		return
	var r: Node2D = _room()
	if r == null or r.get("hero") == null:
		return
	_t += 1
	var h: Hero = r.get("hero") as Hero
	if _lantern_x == INF:
		for n: Node in get_tree().get_nodes_in_group(&"snow_lantern"):
			var l: Node2D = n as Node2D
			if l.global_position.x > h.global_position.x + 120.0 and absf(l.global_position.y - h.global_position.y) < 80.0:
				_lantern_x = minf(_lantern_x, l.global_position.x)
	_phase_t += 1
	if _t == 20 and OS.get_cmdline_user_args().has("--pole"):  # the flag proof: start 90 px before the first wind pole ahead, on its ground
		var best: Node2D = null
		for c: Node in r.find_children("*", "SnowPole", true, false):
			var pl: Node2D = c as Node2D
			if pl.global_position.x > h.global_position.x and (best == null or pl.global_position.x < best.global_position.x):
				best = pl
		if best != null:
			h.global_position = best.global_position + Vector2(-90.0, -1.0)
			h.velocity = Vector2.ZERO
			_lantern_x = INF
	if _t == 20 and OS.get_cmdline_user_args().has("--ring"):  # the support proof: land 80 px before the first hook ring ahead, under it, and run through
		var best: Node2D = null
		for c: Node in get_tree().get_nodes_in_group(&"grapple_ring"):
			var rg: Node2D = c as Node2D
			if r.is_ancestor_of(rg) and rg.global_position.x > h.global_position.x and (best == null or rg.global_position.x < best.global_position.x):
				best = rg
		if best != null:
			if true:  # as a grapple pull ends: beside the ring (his middle within reach of it), then he drops past it
				h.global_position = best.global_position + Vector2(-26.0, 30.0)
				h.velocity = Vector2.ZERO
				h.facing = 1
				var cam2: Node = r.get("cam") as Node if "cam" in r else null
				if cam2 != null and cam2.has_method(&"reset"):
					cam2.call(&"reset")
				_phase = 1
				_phase_t = 60  # past the scripted jump: a straight run under the ring
	if _t == 20 and OS.get_cmdline_user_args().has("--perch"):  # the snag proof: stand beside the first dead snag ahead and strike its top
		for c: Node in get_tree().get_nodes_in_group(&"perches"):
			var pc: Node2D = c as Node2D
			if r.is_ancestor_of(pc) and pc.global_position.x > h.global_position.x:
				h.global_position = Vector2(pc.global_position.x - 30.0, float(pc.get("to_y")) - 1.0)
				h.velocity = Vector2.ZERO
				h.facing = 1
				var cam: Node = r.get("cam") as Node if "cam" in r else null
				if cam != null and cam.has_method(&"reset"):
					cam.call(&"reset")  # the camera jumps with him (a probe's teleport, never the game's)
				_phase = 2
				_phase_t = 0
				break
	match _phase:
		0:  # stand
			if _t >= 30:
				_phase = 1
				_phase_t = 0
		1:  # run right, one jump
			_press(&"move_right", true)
			_press(&"jump", _phase_t >= 50 and _phase_t < 58)
			if _lantern_x != INF and h.global_position.x >= _lantern_x - 22.0 and h.is_on_floor():
				_press(&"move_right", false)
				_press(&"jump", false)
				_phase = 2
				_phase_t = 0
			elif _phase_t > 260:
				_press(&"move_right", false)
				_phase = 2
				_phase_t = 0
		2:  # two attacks at the lantern
			_press(&"attack_a", (_phase_t >= 4 and _phase_t < 10) or (_phase_t >= 70 and _phase_t < 76))
	if _t >= t_from and _t <= t_to:
		var img: Image = get_viewport().get_texture().get_image()
		if img != null:
			img.convert(Image.FORMAT_RGB8)
			img.save_png(out_dir.path_join("%04d.png" % _t))
		_lsp = Vector2(-1, -1)
		_ldx = 0
		for n: Node in get_tree().get_nodes_in_group(&"snow_lantern"):
			var l: Node2D = n as Node2D
			if absf(l.global_position.x - _lantern_x) < 1.0:
				_lsp = l.get_global_transform_with_canvas().origin.round()
				_ldx = int(l.get_meta(&"r53_swing_dx", 0))
		var sp: Vector2 = h.get_global_transform_with_canvas().origin
		var life: Node = r.get_node_or_null(^"R53Life")
		_rows.append({"t": _t, "x": roundi(sp.x), "y": roundi(sp.y), "hx": roundi(h.global_position.x), "state": String(h.state),
			"grains": (life.get("grains") as Array).size() if life != null else 0, "swings": int(life.get("swings")) if life != null else 0, "lifts": int(life.get("lifts")) if life != null else 0, "poles": int(life.get("poles_seen")) if life != null else 0,
			"puffs": int(life.get("puffs")) if life != null else 0, "lantern_x": _lantern_x, "steps": life.get("steps_seen") if life != null else {}, "shakes": int(life.get("shakes")) if life != null else 0, "shivers": int(life.get("shivers")) if life != null else 0, "ring_dy": _ring_dy(r, h), "perch_dbg": _perch_dbg(r, h), "where": R53Scope.where(), "wa": R53Scope.world_anim(), "life": life != null, "scene": String(r.scene_file_path), "lb": F2Tunables.r53_row(F2Tunables.R53_LOOK_BEGIN), "lx": _lsp.x, "ly": _lsp.y, "dx": _ldx})
	if _t > t_to:
		var f: FileAccess = FileAccess.open(out_dir.path_join("ticks.json"), FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(_rows))
			f.close()
		get_tree().quit()


func _perch_dbg(r: Node2D, h: Hero) -> String:
	var out: String = ""
	for c: Node in get_tree().get_nodes_in_group(&"perches"):
		var pc: Node2D = c as Node2D
		if absf(pc.global_position.x - h.global_position.x) < 200.0:
			out += "%s anc=%s kids=%d first=%s pos=%s to=%s shake_t=%s base=%s hstate=%s hpos=%s lifet=%s; " % [pc.name, r.is_ancestor_of(pc), pc.get_child_count(), pc.get_child(0).get_class() if pc.get_child_count() > 0 else "-", pc.global_position, pc.get("to_y"), pc.get_meta(&"r53_shake_t", "-"), pc.get_child(0).get_meta(&"r53_base_x", "-"), h.state, h.global_position, r.get_node(^"R53Life").get("_t") if r.has_node(^"R53Life") else "-"]
	return out


func _ring_dy(r: Node2D, h: Hero) -> String:
	var best: float = 1e9
	var out: String = ""
	for c: Node in get_tree().get_nodes_in_group(&"grapple_ring"):
		var rg: Node2D = c as Node2D
		var d: float = absf(rg.global_position.x - h.global_position.x)
		if r.is_ancestor_of(rg) and d < best:
			best = d
			out = "dx %d dy %d" % [roundi(rg.global_position.x - h.global_position.x), roundi(h.global_position.y - rg.global_position.y)]
	return out
