extends Node
## Run 63 A (A2, the lead 02:50: "film the Procession's attacks in game, each move as a 12 fps strip, name the two worst to H"): JUMP TO a boss
## beat, the hero held invulnerable where he gets control (the boss comes to him), every 5 ticks (12 fps) while the boss is in a move a 1x crop
## round the boss: <out>/<move>_<nn>.png, the FIRST time each move plays only; one line per move: R63A_MOVE <id> frames=<n> phase=<p>.
## Silent; a fresh tool profile; up to --secs (default 80) of fight.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r63a/boss_film.tscn -- --out=<abs dir> [--beat=wasteland_r57_trench] [--group=r57_boss]

const CROP: Vector2i = Vector2i(360, 220)

var _out: String = ""
var _beat: String = "wasteland_r57_trench"
var _group: String = "r57_boss"
var _secs: int = 80
var _only: Array[String] = []  ## --only=ram,stomp: the boss picks only these (R57Boss.only_moves)
var _f: int = 0
var _phase: int = 0
var _wait: int = 0
var _hero: Node2D = null
var _spot: Vector2 = Vector2.ZERO
var _boss: Node2D = null
var _seen: Dictionary = {}  ## move id -> frames saved (done once the move ends)
var _cur: String = ""
var _n: int = 0
var _t: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--beat="):
			_beat = a.trim_prefix("--beat=")
		elif a.begins_with("--group="):
			_group = a.trim_prefix("--group=")
		elif a.begins_with("--secs="):
			_secs = int(a.trim_prefix("--secs="))
		elif a.begins_with("--only="):
			_only.assign(a.trim_prefix("--only=").split(",", false))
		elif a.begins_with("--f2="):
			for kv: String in a.trim_prefix("--f2=").split(",", false):
				var p2: PackedStringArray = kv.split(":")
				F2Tunables.set_value(StringName(p2[0]), p2[1] == "1")
	DirAccess.make_dir_recursive_absolute(_out)
	for a2: StringName in InputMap.get_actions():
		for e: InputEvent in InputMap.action_get_events(a2):
			if e is InputEventJoypadMotion or e is InputEventJoypadButton:
				InputMap.action_erase_event(a2, e)
	F2Tunables.persist = false
	Loadout.test_mode = false
	var me: Node = self
	get_parent().remove_child.call_deferred(me)
	get_tree().root.add_child.call_deferred(me)


func _control() -> bool:
	var h: Node2D = get_tree().get_first_node_in_group(&"hero") as Node2D
	var sc: Node = get_tree().current_scene
	if h == null or sc == null or sc is ShowcaseTitle or not h.is_visible_in_tree():
		return false
	var inp: Variant = h.get(&"input")
	return inp is InputSampler and (inp as InputSampler).enabled


func _shot(name_: String) -> void:
	RenderingServer.force_draw()
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	img.convert(Image.FORMAT_RGB8)
	var sp: Vector2 = _boss.get_global_transform_with_canvas().origin
	var x0: int = clampi(roundi(sp.x) - CROP.x / 2, 0, 640 - CROP.x)
	var y0: int = clampi(roundi(sp.y) - CROP.y + 40, 0, 360 - CROP.y)
	img.get_region(Rect2i(x0, y0, CROP.x, CROP.y)).save_png(_out.path_join("%s.png" % name_))


func _physics_process(_d: float) -> void:
	_f += 1
	if _wait > 0:
		_wait -= 1
		return
	match _phase:
		0:
			if _f < 5:
				return
			JumpTo.go(get_tree(), _beat)
			_wait = 10
			_phase = 1
		1:
			if not _control() and _f < 60 * 30:
				return
			_hero = get_tree().get_first_node_in_group(&"hero") as Node2D
			_boss = get_tree().get_first_node_in_group(StringName(_group)) as Node2D
			if _hero == null or _boss == null:
				print("R63A_MOVE none (hero %s boss %s)" % [str(_hero), str(_boss)])
				get_tree().quit(2)
				return
			_spot = _hero.global_position
			if not _only.is_empty() and _boss.get(&"only_moves") != null:
				var om: Array[StringName] = []
				for s: String in _only:
					om.append(StringName(s))
				_boss.set(&"only_moves", om)
			_phase = 2
		2:
			_t += 1
			if not is_instance_valid(_boss) or _t > _secs * 60:
				for k: Variant in _seen.keys():
					print("R63A_MOVE %s frames=%d" % [String(k), int(_seen[k])])
				print("R63A_FILM END t=%d moves=%d" % [_t, _seen.size()])
				get_tree().quit(0)
				return
			_hero.global_position = _spot
			_hero.set(&"velocity", Vector2.ZERO)
			_hero.set(&"invulnerable", true)
			var mv: String = String(_boss.get(&"move_id"))
			if mv != _cur:
				if _cur != "" and not _seen.has(_cur):
					_seen[_cur] = _n
					print("R63A_MOVE %s frames=%d phase=%s" % [_cur, _n, str(_boss.get(&"phase"))])
				_cur = mv
				_n = 0
			if _cur != "" and not _seen.has(_cur) and _t % 5 == 0 and _n < 40:
				_shot("%s_%02d" % [_cur, _n])
				_n += 1
