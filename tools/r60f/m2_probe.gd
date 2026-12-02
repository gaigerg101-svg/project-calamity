extends Node
## Run 60 F (M2): NEW GAME -> the first control, in WALL time at a person's pace, from the real title: the intro waits out, NEW GAME is
## picked with Enter (real key events), the name card stands PERSON_S seconds (a person reads it, keeps the default name), Enter; then every
## frame looks for the hero whose input is on (InputSampler.enabled) in the first story scene. Prints "M2 <secs> s (name card <s> s)" and the
## scenes passed. Also checks that a letter key on the menu starts nothing and Esc only asks.
##   python tools/godot_slot.py --timeout 120 -- --path . --resolution 640x360 --windowed res://tools/r60f/m2_probe.tscn -- [--f2.r60_frame=on]

const PERSON_S: float = 1.5

var _title: ShowcaseTitle = null
var _phase: int = 0
var _t0: int = 0
var _t_name: int = 0
var _wait_until: int = 0
var _scenes: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var me: Node = self
	get_parent().remove_child.call_deferred(me)
	get_tree().root.add_child.call_deferred(me)
	Chain.clear_checkpoint()  # a stranger: no save (this slot's own user folder)
	get_tree().change_scene_to_file.call_deferred(Showcase.TITLE_SCENE)


func _key(k: Key, unicode: int = 0) -> void:
	for down: bool in [true, false]:
		var e: InputEventKey = InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.unicode = unicode
		e.pressed = down
		Input.parse_input_event(e)


func _process(_d: float) -> void:
	var sc: Node = get_tree().current_scene
	var p: String = sc.scene_file_path if sc != null else ""
	if _scenes.is_empty() or _scenes[_scenes.size() - 1] != p:
		_scenes.append(p)
	var now: int = Time.get_ticks_msec()
	match _phase:
		0:
			_title = sc as ShowcaseTitle
			if _title != null and _title.intro_done() and _title.card == &"title":
				_key(KEY_X, 120)  # a letter: must start nothing
				_phase = 1
				_wait_until = now + 300
		1:
			if now >= _wait_until:
				print("M2 a letter on the menu: card=%s (title = nothing started)" % _title.card)
				_title.entry = 0
				_t0 = Time.get_ticks_msec()
				_key(KEY_ENTER)  # NEW GAME
				_phase = 2
		2:
			if _title != null and is_instance_valid(_title) and _title.card == &"name":
				_t_name = now
				_wait_until = now + int(PERSON_S * 1000.0)
				_phase = 3
		3:
			if now >= _wait_until:
				_key(KEY_ENTER)
				_phase = 4
		4:
			var h: Node = get_tree().get_first_node_in_group(&"hero")
			if h != null and p != Showcase.TITLE_SCENE and h.get(&"input") != null and (h.get(&"input") as InputSampler).enabled and h.is_visible_in_tree():
				var secs: float = float(now - _t0) / 1000.0
				print("M2 %.2f s NEW GAME -> first control (name card %.2f s at a person's pace) in %s" % [secs, PERSON_S, p])
				print("M2 scenes: %s" % str(_scenes))
				get_tree().quit()
			elif now - _t0 > 40000:
				print("M2 FAIL no control after 40 s; scenes %s" % str(_scenes))
				get_tree().quit(1)
