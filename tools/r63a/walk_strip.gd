extends Node
## Run 63 A (A1 v2, the lead 02:05: "one 6-frame 1x strip of him walking past a glowcap, row OFF above ON"): JUMP TO a beat, the nearest glow
## source ahead of him on his walk line (a PointLight2D the place made, not the rig's pool), him put SRC_BACK px before it, the move_right
## action held; from SRC_LEAD px before the source on, a 1x crop round him every STEP ticks, N crops: <out>/<tag>_<i>.png, and a line per crop:
## R63A_STRIP i hero_x src_x near=<R63CharLight.near_sources.size()> w=<top weight>. Silent; a fresh tool profile; the foes removed.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r63a/walk_strip.tscn -- --out=<abs dir> --tag=on --f2=r63_light:1 [--beat=forest_shrine]

const SRC_BACK: float = 150.0
const SRC_LEAD: float = 70.0
const STEP: int = 6
const N: int = 6
const CROP: Vector2i = Vector2i(120, 80)
const VWIN: float = 60.0  ## a source counts when its height is within this of his chest

var _out: String = ""
var _tag: String = "on"
var _beat: String = "forest_shrine"
var _f2: String = ""
var _phase: int = 0
var _wait: int = 0
var _f: int = 0
var _hero: Node2D = null
var _src: Vector2 = Vector2.ZERO
var _shots: int = 0
var _next_shot: int = -1
var _t: int = 0
var _place: bool = false  ## --place=1: put him at 6 spots past the nearest source (when no walk reaches one)
var _spot_y: float = 0.0
var _hold: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--tag="):
			_tag = a.trim_prefix("--tag=")
		elif a.begins_with("--beat="):
			_beat = a.trim_prefix("--beat=")
		elif a.begins_with("--f2="):
			_f2 = a.trim_prefix("--f2=")
		elif a == "--place=1":
			_place = true
	DirAccess.make_dir_recursive_absolute(_out)
	for a2: StringName in InputMap.get_actions():
		for e: InputEvent in InputMap.action_get_events(a2):
			if e is InputEventJoypadMotion or e is InputEventJoypadButton:
				InputMap.action_erase_event(a2, e)
	F2Tunables.persist = false
	Loadout.test_mode = false
	R62Titles.seen_path = "user://tests/r63a_titles_seen.cfg"
	for id: String in ["home", "forest", "deep", "snow", "wasteland", "cairnspire"]:
		R62Titles.mark_seen(id)
	var me: Node = self
	get_parent().remove_child.call_deferred(me)
	get_tree().root.add_child.call_deferred(me)


func _apply_f2() -> void:
	for kv: String in _f2.split(",", false):
		var p2: PackedStringArray = kv.split(":")
		var raw: String = p2[1]
		F2Tunables.set_value(StringName(p2[0]), (raw == "1" or raw == "true") if (raw in ["0", "1", "true", "false"]) else float(raw))


func _control() -> bool:
	var h: Node2D = get_tree().get_first_node_in_group(&"hero") as Node2D
	var sc: Node = get_tree().current_scene
	if h == null or sc == null or sc is ShowcaseTitle or not h.is_visible_in_tree():
		return false
	var inp: Variant = h.get(&"input")
	return inp is InputSampler and (inp as InputSampler).enabled


## The glow source to walk past: the nearest PointLight2D ahead whose height is within 40 px of his chest (not the rig's own pool).
func _pick_source() -> Vector2:
	var sc: Node = get_tree().current_scene
	var chest: Vector2 = _hero.global_position + Vector2(0.0, -26.0)
	var best: Vector2 = Vector2.INF
	for n: Node in sc.find_children("*", "PointLight2D", true, false):
		var l: PointLight2D = n as PointLight2D
		var p: Node = l.get_parent()
		var rig: bool = false
		while p != null and p != sc:
			rig = rig or p is LightRig
			p = p.get_parent()
		if rig or not l.enabled or _hero.is_ancestor_of(l):
			continue
		var g: Vector2 = l.global_position
		if absf(g.y - chest.y) < VWIN and g.x > chest.x + 30.0 and (best == Vector2.INF or g.x < best.x):
			best = g
	return best


func _shot(i: int) -> void:
	RenderingServer.force_draw()
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	img.convert(Image.FORMAT_RGB8)
	var sp: Vector2 = _hero.get_global_transform_with_canvas().origin
	var x0: int = clampi(roundi(sp.x) - CROP.x / 2, 0, 640 - CROP.x)
	var y0: int = clampi(roundi(sp.y) - CROP.y + 12, 0, 360 - CROP.y)
	img.get_region(Rect2i(x0, y0, CROP.x, CROP.y)).save_png(_out.path_join("%s_%d.png" % [_tag, i]))
	var w: float = float(R63CharLight.near_sources[0]["w"]) if not R63CharLight.near_sources.is_empty() else 0.0
	print("R63A_STRIP %d hero_x=%d src_x=%d near=%d w=%.2f" % [i, roundi(_hero.global_position.x), roundi(_src.x), R63CharLight.near_sources.size(), w])


func _physics_process(_d: float) -> void:
	_f += 1
	if _f > 60 * 120:
		print("R63A_STRIP TIMEOUT phase=%d" % _phase)
		get_tree().quit(1)
		return
	if _wait > 0:
		_wait -= 1
		return
	match _phase:
		0:
			if _f < 5:
				return
			_apply_f2()
			JumpTo.go(get_tree(), _beat)
			_wait = 10
			_phase = 1
		1:
			if not _control():
				return
			_hero = get_tree().get_first_node_in_group(&"hero") as Node2D
			for n: Node in get_tree().get_nodes_in_group(&"enemies"):
				n.queue_free()
			_hero.set(&"invulnerable", true)
			print("R63A_STRIP start hero %s" % str(_hero.global_position))
			_wait = 20
			_phase = 2
		2:
			if _place:
				_phase = 10
				return
			Input.action_press(&"move_right")
			_phase = 3
		10:  # --place=1: the nearest source on his line, him put at 6 spots past it (standing), a crop each: the light as he would pass
			var best: Vector2 = Vector2.INF
			var sc: Node = get_tree().current_scene
			var chest: Vector2 = _hero.global_position + Vector2(0.0, -26.0)
			for n: Node in sc.find_children("*", "PointLight2D", true, false):
				var l: PointLight2D = n as PointLight2D
				var p: Node = l.get_parent()
				var rig: bool = false
				while p != null and p != sc:
					rig = rig or p is LightRig
					p = p.get_parent()
				if rig or not l.enabled or _hero.is_ancestor_of(l) or absf(l.global_position.y - chest.y) > VWIN:
					continue
				if best == Vector2.INF or absf(l.global_position.x - chest.x) < absf(best.x - chest.x):
					best = l.global_position
			_src = best
			var all_l: Array[Node] = sc.find_children("*", "PointLight2D", true, false)
			var near_txt: PackedStringArray = PackedStringArray()
			for n2: Node in all_l:
				var l2: PointLight2D = n2 as PointLight2D
				if absf(l2.global_position.x - chest.x) < 900.0:
					near_txt.append("%s@(%d,%d)e=%s par=%s" % [l2.name, roundi(l2.global_position.x), roundi(l2.global_position.y), str(l2.enabled), l2.get_parent().name])
			print("R63A_STRIP lights=%d near: %s" % [all_l.size(), " ".join(near_txt.slice(0, 12))])
			print("R63A_STRIP place source %s hero %s" % [str(_src), str(_hero.global_position)])
			if _src == Vector2.INF:
				get_tree().quit(2)
				return
			_spot_y = _hero.global_position.y
			_phase = 11
		11:
			if _shots >= N:
				print("R63A_STRIP END shots=%d" % _shots)
				get_tree().quit(0)
				return
			_hero.global_position = Vector2(_src.x - 60.0 + 24.0 * float(_shots), _spot_y)
			_hero.set(&"velocity", Vector2.ZERO)
			_hold += 1
			if _hold >= 8:
				_hold = 0
				_shot(_shots)
				_shots += 1
		3:
			_t += 1
			if _t % 120 == 0:
				print("R63A_STRIP walk t=%d hero=%s" % [_t, str(_hero.global_position)])
			if _next_shot < 0 and _t % 4 == 0:  # he walks the room as it is; the strip starts SRC_LEAD px before the first glow source ahead on his line
				var s: Vector2 = _pick_source()
				if s != Vector2.INF and s.x - (_hero.global_position.x) <= SRC_LEAD:
					_src = s
					_next_shot = 0
					print("R63A_STRIP source %s hero %s" % [str(_src), str(_hero.global_position)])
			if _next_shot >= 0:
				if _next_shot == 0:
					_shot(_shots)
					_shots += 1
					_next_shot = STEP
				_next_shot -= 1
			if _shots >= N or _t > 1500:
				Input.action_release(&"move_right")
				print("R63A_STRIP END shots=%d" % _shots)
				get_tree().quit(0)
