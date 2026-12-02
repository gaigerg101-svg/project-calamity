extends Node
## Run 62 M (D3, STORY > R62 MAP): the map IN GAME at 1x for the lead's eye, real key events through Input.parse_input_event (the ROW set with
## --row=on|off, never a private pin). For each step of --plan (default below): JUMP TO the beat, wait for control, put the enemies away (not in
## "fight"), press M, wait past the reveal, save a still (linear -> sRGB) and print one R62M line (here, next, selected, paused, open us, hero moved).
##   fresh:<beat>  a fresh game (no boss results)           mid:<beat>  the results as he would have them (the bosses behind him)
##   done:<beat>   every route boss beaten (the fight's own dead boss is not there: the fight check is overridden and said so)
##   fight:<beat>  M next to a living boss: must be REFUSED   esc:<beat>  R62Map.open_from (lane F's Esc > MAP) in a fight: must open
##   kill:<beat>   the boss of that arena brought to 0 through its own Health (its real death, plea and record), M once it is down and he is free
##   pad:<beat>    after the open: the left stick at 0.5 (drift: no select), 0.9 (one select), held 0.9 (no more), 0.1 then 0.9 (one more);
##                 then the mouse rests on the Snow's boss icon (its name plate) and a still
##   title:<ENTRY> the title, the cursor on ENTRY (CONTINUE / NEW GAME), Enter, then the first place with control (a fresh profile or a COPY of
##                 his folder in this run's user folder: CALAMITY_USER_TAG picks it)
## Also: Right / Left / a mouse hover select, M closes, the world stays paused while open.
##   python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r62m/map_shots.tscn -- --out=<abs dir> --row=on

var _out: String = ""
var _row: bool = true
var _f: int = 0
var _wait: int = 0
var _release: Dictionary = {}
var _plan: Array[String] = ["fresh:t59_02", "fresh:forest_shrine", "mid:deep_end", "mid:wasteland_w1", "fight:cairnspire_r59_hall", "esc:cairnspire_r59_hall", "done:cairnspire_r59_hall"]
var _step: int = -1
var _phase: int = 0
var _beat: String = ""
var _kind: String = ""
var _hero_at: Vector2 = Vector2.ZERO
var _fails: int = 0
var _killed_f: int = -1


func _boss_left() -> int:
	var n: int = 0
	for b: Node in get_tree().get_nodes_in_group(&"bosses"):
		var hv: Variant = b.get(&"health")
		if hv is Health and not (hv as Health).is_dead():
			n += 1
	return n


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--row="):
			_row = a.trim_prefix("--row=") == "on"
		elif a.begins_with("--plan="):
			_plan.assign(a.trim_prefix("--plan=").split(","))
	DirAccess.make_dir_recursive_absolute(_out)
	for a2: StringName in InputMap.get_actions():  # the plugged-in pad's drift must not move anything
		for e: InputEvent in InputMap.action_get_events(a2):
			if e is InputEventJoypadMotion or e is InputEventJoypadButton:
				InputMap.action_erase_event(a2, e)
	F2Tunables.set_value(R62Scope.ROW_MAP, _row)
	Loadout.test_mode = false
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
	var p: String = _out.path_join("%s_%s_1x.png" % [name, "on" if _row else "off"])
	img.save_png(p)
	var big: Image = img.duplicate() as Image
	big.resize(img.get_width() * 3, img.get_height() * 3, Image.INTERPOLATE_NEAREST)
	big.save_png(_out.path_join("%s_%s_3x.png" % [name, "on" if _row else "off"]))
	print("R62M_SHOT %s" % p)


func _hero() -> Node2D:
	return get_tree().get_first_node_in_group(&"hero") as Node2D


func _map() -> R62Map:
	var h: Node2D = _hero()
	if h == null:
		return null
	for c: Node in h.get_children():
		if c is R62Map:
			return c as R62Map
	return null


func _control() -> bool:
	var h: Node2D = _hero()
	var sc: Node = get_tree().current_scene
	if h == null or sc == null or sc is ShowcaseTitle or not h.is_visible_in_tree() or get_tree().paused:
		return false
	var inp: Variant = h.get(&"input")
	return inp is InputSampler and (inp as InputSampler).enabled


func _next() -> void:
	_step += 1
	_phase = 0
	R62Map.fight_override = -1
	_killed_f = -1
	if _step >= _plan.size():
		print("R62M_SHOTS END fails=%d" % _fails)
		get_tree().quit(0 if _fails == 0 else 1)
		return
	_kind = _plan[_step].get_slice(":", 0)
	_beat = _plan[_step].get_slice(":", 1)
	if _kind == "title":
		get_tree().change_scene_to_file(Showcase.TITLE_SCENE)
		_phase = -1
		return
	GameState.boss_results = {}
	JumpTo.go(get_tree(), _beat)


func _say(what: String, ok: bool) -> void:
	if not ok:
		_fails += 1
	print("R62M %s %s:%s %s" % ["OK  " if ok else "FAIL", _kind, _beat, what])


func _state() -> String:
	var m: R62Map = _map()
	if m == null:
		return "no map node"
	return "here=%d next=%d selected=%d open=%s paused=%s open_us=%d refused=%s" % [m.here, R62Map.next_goal(m.here), m.selected, str(m.is_open), str(get_tree().paused), R62Map.last_open_us, str(R62Map.refused.slice(-2))]


func _process(_d: float) -> void:
	_f += 1
	for k: Variant in _release.keys():
		if _f >= int(_release[k]):
			_key(k as Key, false)
			_release.erase(k)
	if _f > 60 * 280:
		print("R62M_SHOTS TIMEOUT at %s" % (_plan[_step] if _step >= 0 and _step < _plan.size() else "-"))
		get_tree().quit(1)
		return
	if _wait > 0:
		_wait -= 1
		return
	if _step < 0:
		if _f > 5:
			_next()
		return
	match _phase:
		-1:
			var t: ShowcaseTitle = get_tree().current_scene as ShowcaseTitle
			if t == null or t.card != &"title" or not t.intro_done():
				return
			var i: int = t.shown.find(_beat.replace("_", " "))
			print("R62M title shown=%s pick=%s at %d results=%s" % [str(t.shown), _beat, i, str(GameState.boss_results)])
			if i < 0:
				_say("no %s on the title" % _beat, false)
				_next()
				return
			t.entry = i
			_tap(KEY_ENTER)
			_wait = 60
			_phase = 0
		0:
			if _kind == "title" and _f % 300 == 0:
				var hh: Node2D = _hero()
				var iv: Variant = hh.get(&"input") if hh != null else null
				print("R62M waiting scene=%s paused=%s hero=%s enabled=%s talk=%s" % [R62Map.current_scene_path(get_tree()), str(get_tree().paused), str(hh != null), str((iv as InputSampler).enabled if iv is InputSampler else false), str(Beats.scene_playing())])
			if _kind == "kill" and _f % 300 == 0:
				print("R62M kill wait scene=%s bosses_left=%d control=%s paused=%s talk=%s results=%s" % [R62Map.current_scene_path(get_tree()), _boss_left(), str(_control()), str(get_tree().paused), str(Beats.scene_playing()), str(GameState.boss_results)])
			if _kind == "kill" and _hero() != null:
				_hero().set(&"invulnerable", true)  # the boss would kill a level-1 JUMP TO hero (the death screen then holds the tree)
			if _kind == "kill" and _boss_left() > 0 and _hero() != null:  # not waiting for control
				for n: Node in get_tree().get_nodes_in_group(&"bosses"):
					var hv: Variant = n.get(&"health")
					if hv is Health and not (hv as Health).is_dead():
						(hv as Health).take((hv as Health).hp)
				_wait = 30
				return
			if _kind == "kill" and _boss_left() == 0 and _killed_f < 0:
				_killed_f = _f
			if _kind == "kill" and (_killed_f < 0 or _f - _killed_f < 600):
				return  # the death, the plea, the record: 10 s after the boss is down
			if _control():
				if _kind == "title":
					print("R62M title landed in %s results=%s level=%d" % [R62Map.current_scene_path(get_tree()), str(GameState.boss_results), Loadout.level()])
				if _kind != "fight" and _kind != "esc":
					for n: Node in get_tree().get_nodes_in_group(&"enemies"):
						n.queue_free()
				if _kind == "done":  # mid: no results at all (a JUMP TO past a boss counts it by the area: the route is linear)
					for id: StringName in [&"forest", &"rimefang", &"machine", &"r59_boss"]:
						GameState.boss_results[id] = &"killed"
				if _kind == "done":
					R62Map.fight_override = 0  # the fight's own boss stands in the hall (it would be dead after the real fight): said in the still's name
				_wait = 70
				_phase = 1
		1:
			var h: Node2D = _hero()
			_hero_at = h.global_position if h != null else Vector2.ZERO
			if _kind == "esc":
				var ok: bool = R62Map.open_from(get_tree())
				_say("open_from in a fight -> %s" % str(ok), ok)
			else:
				_tap(KEY_M)
			_wait = 30
			_phase = 2
		2:
			var m: R62Map = _map()
			if _kind == "fight":
				_say("M next to a living boss: refused (%s)" % _state(), m != null and not m.is_open and R62Map.refused.size() > 0 and R62Map.refused[-1] == "fight")
				_shot("fight_refused_%s" % _beat)
				_next()
				return
			_say("opened: %s" % _state(), m != null and m.is_open and get_tree().paused and R62Map.last_open_us < 300000)
			_shot("%s_%s" % [_kind, _beat])
			_wait = 60
			_phase = 3
		3:
			var h: Node2D = _hero()
			var moved: float = (h.global_position - _hero_at).length() if h != null else -1.0
			_say("world paused while open: hero moved %.1f px in 60 frames" % moved, moved >= 0.0 and moved < 0.5)
			if _kind == "pad":
				var m0: R62Map = _map()
				var s0: int = m0.selected
				var seq: Array[float] = [0.1, 0.5, 0.9, 0.9, 0.1, 0.9]
				for v: float in seq:
					var jm: InputEventJoypadMotion = InputEventJoypadMotion.new()
					jm.axis = JOY_AXIS_LEFT_X
					jm.axis_value = v
					m0._input(jm)  # straight to the map (Input.parse_input_event would also move the game's own pad state)
				_say("the stick: drift 0.5 selects nothing, two pushes select two: %d -> %d" % [s0, m0.selected], m0.selected == mini(s0 + 2, R62Map.areas().size() - 1))
				var mm2: InputEventMouseMotion = InputEventMouseMotion.new()
				mm2.position = (R62Map.at_of(3) + Vector2(0.0, -38.0)) * (Vector2(DisplayServer.window_get_size()) / Vector2(640.0, 360.0))
				Input.parse_input_event(mm2)
				_wait = 12
				_phase = 7
				return
			_tap(KEY_RIGHT)
			_wait = 12
			_phase = 4
		4:
			var m: R62Map = _map()
			_say("Right selects the next area: %s" % _state(), m != null and m.selected == mini(R62Map.open_selection(m.here) + 1, R62Map.areas().size() - 1))
			var mm: InputEventMouseMotion = InputEventMouseMotion.new()
			mm.position = R62Map.at_of(2) * (Vector2(DisplayServer.window_get_size()) / Vector2(640.0, 360.0))  # THE DEEP's emblem, in window pixels (the real mouse's own)
			Input.parse_input_event(mm)
			_wait = 12
			_phase = 5
		5:
			var m: R62Map = _map()
			_say("the mouse over THE DEEP selects it: %s" % _state(), m != null and m.selected == 2)
			if _kind == "mid" and _beat.begins_with("wasteland"):
				_shot("%s_%s_deep_selected" % [_kind, _beat])
			_tap(KEY_M)
			_wait = 20
			_phase = 6
		6:
			var m: R62Map = _map()
			_say("M closes, the world runs: %s" % _state(), m != null and not m.is_open and not get_tree().paused)
			_next()
		7:
			var m: R62Map = _map()
			_say("the mouse on the Snow's boss icon: hover=%d selected=%d" % [m.hover if m != null else -9, m.selected if m != null else -9], m != null and m.hover == 3 and m.selected == 3)
			_shot("%s_%s_hover_snow_boss" % [_kind, _beat])
			_tap(KEY_M)
			_wait = 20
			_phase = 6
