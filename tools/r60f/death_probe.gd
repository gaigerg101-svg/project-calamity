extends Node
## Run 60 F (the lead's item 3): the death and retry screens READ with the F rows ON (UI > R60 FRAME, STORY > R60 CHECKPOINTS, SKILLS >
## R60 UPGRADES; set as ROWS). For each beat: JUMP TO, 3 s of standing, then a lethal hit (take_hit), then: wall seconds from the hit to
## control again (input on, alive, visible), the scene before / after, stills at +0.5 s, +1.5 s and at control, then Esc: the menu's rows as
## a person reads them. Prints one DEATH line per beat; stills (sRGB) in --out.
##   python tools/godot_slot.py --timeout 400 -- --path . --resolution 640x360 --windowed res://tools/r60f/death_probe.tscn -- --out=<abs dir>

const BEATS: Array[String] = ["t59_03", "forest_calm", "sapheart", "snow_boss49", "cairnspire_r59"]

var _out: String = ""
var _i: int = -1
var _t: int = 0
var _hit_ms: int = 0
var _scene0: String = ""
var _phase: StringName = &""
var _shots: Array[int] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(_out)
	var me: Node = self
	get_parent().remove_child.call_deferred(me)
	get_tree().root.add_child.call_deferred(me)
	for r: StringName in [R60Scope.ROW_FRAME, R60Scope.ROW_CHECKPOINTS, R60Scope.ROW_UPGRADES]:
		F2Tunables.set_value(r, true)
	F2Tunables.set_value(&"r59_final_boss", true)  # the final boss's arena exists only with its row (lane B's)
	_next.call_deferred()


func _next() -> void:
	_i += 1
	if _i >= BEATS.size():
		for r: StringName in [R60Scope.ROW_FRAME, R60Scope.ROW_CHECKPOINTS, R60Scope.ROW_UPGRADES, &"r59_final_boss"]:
			F2Tunables.set_value(r, false)
		print("DEATH_PROBE DONE")
		get_tree().quit()
		return
	_t = 0
	_phase = &"settle"
	get_tree().paused = false
	JumpTo.go(get_tree(), BEATS[_i])


func _hero() -> Node2D:
	return get_tree().get_first_node_in_group(&"hero") as Node2D


func _key(k: Key, down: bool) -> void:
	var e: InputEventKey = InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = down
	Input.parse_input_event(e)


func _shot(name: String) -> void:
	RenderingServer.force_draw()
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(_out.path_join("%s_%s.png" % [BEATS[_i], name]))


func _control(h: Node2D) -> bool:
	if h == null or not h.is_visible_in_tree() or int(h.get(&"hp")) <= 0:
		return false
	if ChainVeil.up() or StoryInk.up() or (DeathFall.current != null and is_instance_valid(DeathFall.current)):
		return false  # the screen is still under ink: a person cannot see to play
	var inp: Variant = h.get(&"input")
	return inp is InputSampler and (inp as InputSampler).enabled and not get_tree().paused


func _process(_d: float) -> void:
	_t += 1
	var h: Node2D = _hero()
	var sc: Node = get_tree().current_scene
	var p: String = sc.scene_file_path if sc != null else ""
	match _phase:
		&"settle":
			if _t >= 180 and h != null and _control(h):
				_scene0 = p
				h.set(&"invulnerable", false)
				h.call(&"take_hit", 9999, h.global_position + Vector2(-20.0, 0.0))
				_hit_ms = Time.get_ticks_msec()
				_phase = &"dead"
				_t = 0
			elif _t > 900:
				print("DEATH %s: no control in 15 s after the jump (scene %s)" % [BEATS[_i], p])
				_next()
		&"dead":
			if _t == 30:
				_shot("a_0.5s")
			elif _t == 90:
				_shot("b_1.5s")
			if _t > 20 and _t % 2 == 0 and _control(_hero()):
				var secs: float = float(Time.get_ticks_msec() - _hit_ms) / 1000.0
				print("DEATH %s: hit -> control %.2f s; scene %s -> %s; hp %d" % [BEATS[_i], secs, _scene0.get_file(), p.get_file(), int(_hero().get(&"hp"))])
				_shot("c_control")
				_phase = &"menu"
				_t = 0
			elif _t > 900:
				print("DEATH %s: no control 15 s after the hit (scene %s)" % [BEATS[_i], p])
				_shot("c_stuck")
				_next()
		&"menu":
			if _t == 20:
				_key(KEY_ESCAPE, true)
			elif _t == 24:
				_key(KEY_ESCAPE, false)
			elif _t == 40:
				_shot("d_esc")
				_key(KEY_ESCAPE, true)
			elif _t == 44:
				_key(KEY_ESCAPE, false)
			elif _t == 60:
				_next()
