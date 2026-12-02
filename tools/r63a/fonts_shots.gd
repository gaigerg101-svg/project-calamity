extends Node
## Run 63 A (L3, GG: "the mian header font is a little hard to read"): the title screen and the map panel IN GAME at 1x with each header
## option (UiStyle.header_path / header_caps), sRGB stills in --out: title_<tag>.png, map_<tag>.png. The map shows its header in the font
## (its lettering PNG key is cleared for the still, as the pick will do). Silent; a fresh tool profile.
##   python tools/godot_slot.py --timeout 240 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r63a/fonts_shots.tscn -- --out=<abs dir>

const OPTIONS: Array[Dictionary] = [
	{"tag": "a_now_blackletter", "path": "res://assets/approved/fonts/NotJamBlkltr16.ttf", "caps": false},
	{"tag": "b_alagard_caps", "path": "res://assets/approved/fonts/alagard.ttf", "caps": true},
	{"tag": "c_alkhemikal", "path": "res://assets/approved/fonts/Alkhemikal.ttf", "caps": false},
	{"tag": "d_m6x11_caps", "path": "res://assets/approved/fonts/m6x11.ttf", "caps": true},
]

var _out: String = ""
var _f: int = 0
var _wait: int = 0
var _i: int = 0
var _phase: int = 0
var _beat: String = "forest_edge"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--beat="):
			_beat = a.trim_prefix("--beat=")
	DirAccess.make_dir_recursive_absolute(_out)
	for a2: StringName in InputMap.get_actions():  # a plugged-in pad's drift must not move a menu
		for e: InputEvent in InputMap.action_get_events(a2):
			if e is InputEventJoypadMotion or e is InputEventJoypadButton:
				InputMap.action_erase_event(a2, e)
	Loadout.test_mode = false
	var me: Node = self
	get_parent().remove_child.call_deferred(me)
	get_tree().root.add_child.call_deferred(me)


func _set_opt(i: int) -> void:
	var o: Dictionary = OPTIONS[i]
	UiStyle.header_path = String(o["path"])
	UiStyle.header_caps = bool(o["caps"])


func _shot(name_: String) -> void:
	RenderingServer.force_draw()
	var img: Image = get_viewport().get_texture().get_image()
	if img == null:
		return
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	img.convert(Image.FORMAT_RGB8)
	var p: String = _out.path_join("%s.png" % name_)
	img.save_png(p)
	print("R63A_SHOT %s" % p)


func _control() -> bool:
	var h: Node2D = get_tree().get_first_node_in_group(&"hero") as Node2D
	var sc: Node = get_tree().current_scene
	if h == null or sc == null or sc is ShowcaseTitle or not h.is_visible_in_tree():
		return false
	var inp: Variant = h.get(&"input")
	return inp is InputSampler and (inp as InputSampler).enabled


func _map() -> R62Map:
	for n: Node in get_tree().root.find_children("*", "R62Map", true, false):
		return n as R62Map
	return null


func _process(_d: float) -> void:
	_f += 1
	if _f > 60 * 200:
		print("R63A_FONTS TIMEOUT phase=%d i=%d" % [_phase, _i])
		get_tree().quit(1)
		return
	if _wait > 0:
		_wait -= 1
		return
	match _phase:
		0:  # the title, once per option
			if _f < 5:
				return
			_set_opt(_i)
			ShowcaseTitle.r60_skip_intro = false
			get_tree().change_scene_to_file(Showcase.TITLE_SCENE)
			_wait = 10
			_phase = 1
		1:
			var t: ShowcaseTitle = get_tree().current_scene as ShowcaseTitle
			if t == null or t.card != &"title" or not t.intro_done():
				return
			_wait = 40
			_phase = 2
		2:
			_shot("title_%s" % String(OPTIONS[_i]["tag"]))
			_i += 1
			_phase = 0 if _i < OPTIONS.size() else 3
		3:  # the map panel: one jump, then every option
			_i = 0
			JumpTo.go(get_tree(), _beat)
			_phase = 4
		4:
			if not _control():
				return
			for n: Node in get_tree().get_nodes_in_group(&"enemies"):
				n.queue_free()
			var d: Dictionary = R62Map.data()
			d["lettering"] = ""  # the header drawn in the font (the pick's way), not lane D's blackletter PNGs
			_wait = 60
			_phase = 5
		5:
			_set_opt(_i)
			var ok: bool = R62Map.open_from(get_tree())
			print("R63A map open=%s" % str(ok))
			_wait = 40
			_phase = 6
		6:
			_shot("map_%s" % String(OPTIONS[_i]["tag"]))
			var m: R62Map = _map()
			if m != null:
				m.close()
			_i += 1
			_wait = 10
			_phase = 5 if _i < OPTIONS.size() else 7
		7:
			print("R63A_FONTS END")
			get_tree().quit(0)
