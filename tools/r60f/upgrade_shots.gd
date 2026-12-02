extends Node
## Run 60 F (U6 / U7): the lead's eye IN GAME at 1x (the ROW set): JUMP TO > forest_calm (BEGIN's story, Tab owned), the purse set to the 12 a
## player carries at s5, then: the HUD's TAB: UPGRADE READY cue, Tab open (the story opens it on the first node he can buy), and the weapon
## pages (tiers drawn locked). Run once with --row=on and once with --row=off. Stills linear -> sRGB after force_draw.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed res://tools/r60f/upgrade_shots.tscn -- --out=<abs dir> --row=on

var _out: String = ""
var _row: bool = true
var _t: int = 0
var _beat: String = "forest_calm"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--row="):
			_row = a.trim_prefix("--row=") == "on"
		elif a.begins_with("--beat="):
			_beat = a.trim_prefix("--beat=")
	DirAccess.make_dir_recursive_absolute(_out)
	var me: Node = self
	get_parent().remove_child.call_deferred(me)
	get_tree().root.add_child.call_deferred(me)
	F2Tunables.set_value(R60Scope.ROW_UPGRADES, _row)
	F2Tunables.set_value(R60Scope.ROW_FRAME, _row)
	(func() -> void: JumpTo.go(get_tree(), _beat)).call_deferred()


var _held: Key = KEY_NONE


func _key(k: Key, down: bool = true) -> void:
	var e: InputEventKey = InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = down
	Input.parse_input_event(e)
	_held = k if down else KEY_NONE


func _shot(name: String) -> void:
	RenderingServer.force_draw()
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	img.convert(Image.FORMAT_RGB8)
	var tag: String = "on" if _row else "off"
	img.save_png(_out.path_join("%s_%s.png" % [name, tag]))
	print("UPGRADE_SHOT %s_%s" % [name, tag])


func _process(_d: float) -> void:
	_t += 1
	if _beat == "cairnspire":  # U8: the Cairnspire card (it lists what Kit.unlock_rest gives)
		if _t in [60, 120]:
			_shot("card_%d" % _t)
		elif _t > 130:
			F2Tunables.set_value(R60Scope.ROW_FRAME, false)
			get_tree().quit()
		return
	match _t:
		140:
			for n: Node in get_tree().get_nodes_in_group(&"enemies"):  # the picture of the cue needs a calm spot: this beat's walkers are taken away (a capture, not a play)
				n.queue_free()
		150:
			Chain._set_purse(12)
		215:
			_shot("hud_cue")
		240:
			_key(KEY_TAB)
		246:
			_key(KEY_TAB, false)
		280:
			_shot("tab_open")
		300:
			_key(KEY_Q)
		306:
			_key(KEY_Q, false)
		330:
			_shot("tab_q1")
		350:
			_key(KEY_Q)
		356:
			_key(KEY_Q, false)
		380:
			_shot("tab_q2")
		400:
			_key(KEY_Q)
		406:
			_key(KEY_Q, false)
		430:
			_shot("tab_q3")
		450:
			F2Tunables.set_value(R60Scope.ROW_UPGRADES, false)
			F2Tunables.set_value(R60Scope.ROW_FRAME, false)
			print("UPGRADE_SHOTS DONE")
			get_tree().quit()
