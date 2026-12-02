extends Node
## Run 61 F (N12, FEEL > R61 DEATH): a person's death, in game, per place. JUMP TO <beat>, a calm second, a killing blow (take_hit), then:
## stills of the drawn death (0.5 s, 1.1 s), the ink half way, the card; a person reads the card 1.5 s and presses Enter (CONTINUE) with a
## real key event; it prints the ticks from the death to the ink, to the card, and from the press to his control again (a boss arena: the
## new room's hero), his health and where he stands. Run with the row set on the command line:
##   python tools/godot_slot.py --timeout 280 -- --path . --resolution 640x360 --windowed res://tools/r61f/death_shots.tscn -- --out=<abs dir> --plan=forest_calm,sapheart --f2.r61_death=on

var _out: String = ""
var _plan: Array[String] = ["forest_calm"]
var _step: int = -1
var _phase: int = 0
var _f: int = 0
var _t: int = 0
var _wait: int = 0
var _release: Dictionary = {}
var _beat: String = ""
var _press_t: int = -1
var _death_t: int = -1
var _scene_at_press: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--plan="):
			_plan.assign(a.trim_prefix("--plan=").split(","))
	DirAccess.make_dir_recursive_absolute(_out)
	for a2: StringName in InputMap.get_actions():
		for e: InputEvent in InputMap.action_get_events(a2):
			if e is InputEventJoypadMotion or e is InputEventJoypadButton:
				InputMap.action_erase_event(a2, e)
	var me: Node = self
	get_parent().remove_child.call_deferred(me)
	get_tree().root.add_child.call_deferred(me)


func _key(k: Key, down: bool) -> void:
	var e: InputEventKey = InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = down
	Input.parse_input_event(e)


func _tap(k: Key) -> void:
	if _release.has(k):
		return
	_key(k, true)
	_release[k] = _f + 6


func _shot(name: String) -> void:
	RenderingServer.force_draw()
	var img: Image = get_viewport().get_texture().get_image()
	if img == null:
		return
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(_out.path_join("%s_%s.png" % [_beat, name]))


func _hero() -> Node2D:
	return get_tree().get_first_node_in_group(&"hero") as Node2D


func _control() -> bool:
	var h: Node2D = _hero()
	var sc: Node = get_tree().current_scene
	if h == null or sc == null or not h.is_visible_in_tree():
		return false
	var inp: Variant = h.get(&"input")
	return inp is InputSampler and (inp as InputSampler).enabled and not bool(h.get(&"death_hold")) and String(h.get(&"state")) != "hurt"


func _next() -> void:
	_step += 1
	_phase = 0
	_t = 0
	if _step >= _plan.size():
		print("R61F_DEATH END")
		get_tree().quit(0)
		return
	_beat = _plan[_step]
	JumpTo.go(get_tree(), _beat)


func _process(_d: float) -> void:
	_f += 1
	for k: Variant in _release.keys():
		if _f >= int(_release[k]):
			_key(k as Key, false)
			_release.erase(k)
	if _f > 60 * 270:
		print("R61F_DEATH TIMEOUT %s phase %d" % [_beat, _phase])
		get_tree().quit(1)
		return
	if _step < 0:
		if _f > 5:
			_next()
		return
	_t += 1
	if _wait > 0:
		_wait -= 1
		return
	match _phase:
		0:
			if _control():
				_wait = 60
				_phase = 1
		1:
			var h: Node2D = _hero()
			print("R61F_DEATH %s before hp=%s x=%.0f safe=%s" % [_beat, str(h.get(&"hp")), h.global_position.x, str(h.get(&"last_safe_pos"))])
			h.call(&"take_hit", 999, h.global_position + Vector2(24.0, 0.0))
			_death_t = _t
			_phase = 2
		2:
			var dt: int = _t - _death_t
			if dt == 4:
				_shot("a0_hitstop")  # the killing blow held (polish)
			elif dt == 30:
				_shot("a_drawn_0.5s")
			elif dt == 66:
				_shot("b_drawn_1.1s")
			var d: R61Death = R61Death.current
			if d != null and d.phase == &"fade" and d.level == 8:
				_shot("c_ink_half")
			if d != null and d.phase == &"card":
				print("R61F_DEATH %s card at %d ticks after the death (drawn %d ticks) paused=%s" % [_beat, dt, R61Death.drawn_ticks, str(get_tree().paused)])
				_wait = 20
				_phase = 3
			elif d == null and dt > 200:
				print("R61F_DEATH %s NO SCREEN (log %s)" % [_beat, str(R61Death.log)])
				_next()
		3:
			_shot("d_card")
			var ost: Object = Music.get(&"ost") as Object
			var gof: float = float(ost.call(&"r61s_game_over_fade")) if ost != null and ost.has_method(&"r61s_game_over_fade") else -2.0
			var dop: Variant = ost.get(&"r61s_death_open") if ost != null else null
			print("R61F_DEATH %s music at the card: lane S hook %s, death_open=%s, ost_13_game_over fade=%.2f (-1 none, -2 no hook)" % [_beat, str(Music.has_method(&"r61s_death_screen")), str(dop), gof])
			_wait = 70  # a person reads the card
			_phase = 4
		4:
			_shot("d_card_full")  # the card as a person reads it (its entries arrive one after the other)
			_scene_at_press = get_tree().current_scene.get_instance_id()
			_tap(KEY_ENTER)
			_press_t = _t
			_phase = 5
		5:
			if _control() and (R61Death.current == null or R61Death.current.phase == &"open"):
				var h2: Node2D = _hero()
				var new_room: bool = get_tree().current_scene.get_instance_id() != _scene_at_press
				print("R61F_DEATH %s control again %.2f s after the press (new room %s) hp=%s/%s x=%.0f log=%s" % [_beat, float(_t - _press_t) / 60.0, str(new_room), str(h2.get(&"hp")), str(h2.get(&"max_hp")), h2.global_position.x, str(R61Death.log)])
				_wait = 30
				_phase = 6
			elif _t - _press_t > 600:
				print("R61F_DEATH %s NO CONTROL 10 s after the press" % _beat)
				_next()
		6:
			_shot("e_back")
			_next()
