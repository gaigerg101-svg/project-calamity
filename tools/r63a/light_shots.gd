extends Node
## Run 63 A (A1, WORLD > R63 LIGHT): the hero in one pose (standing, facing right, held at the spot he gets control) in every area and boss
## arena, IN GAME at 1x, sRGB. Per beat two stills a frame apart: <tag>_<beat>.png (him) and <tag>_<beat>_nohero.png (him hidden: the
## difference is his exact silhouette, the still beside it is what is behind him), and one line R63A_HERO <beat> <screen x> <screen y>.
## tools/r63a/light_sheet.py makes the sheet and the contrast numbers from them. Silent; a fresh tool profile; enemies freed outside arenas.
##   python tools/godot_slot.py --timeout 290 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r63a/light_shots.tscn -- --out=<abs dir> --tag=before [--beats=a,b] [--f2=row:1,..]

const BEATS: Array[String] = ["t59_02", "forest_shrine", "deep_mid", "snow_s2", "wasteland_w2", "wasteland_approach", "cairnspire_r59",
	"sapheart", "snow_boss49", "wasteland_r57_trench", "cairnspire_r59_hall"]
const ARENAS: Array[String] = ["sapheart", "snow_boss49", "wasteland_r57_trench", "cairnspire_r59_hall"]

var _out: String = ""
var _tag: String = "before"
var _beats: Array[String] = []
var _f2: String = ""
var _keep: bool = false  ## --keep=1: the foes stay (frozen in place) for the enemy light stills
var _ember_dx: int = 0
var _f: int = 0
var _wait: int = 0
var _i: int = -1
var _phase: int = 0
var _beat_f: int = 0
var _spot: Vector2 = Vector2.ZERO
var _hero: Node2D = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_beats.assign(BEATS)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--tag="):
			_tag = a.trim_prefix("--tag=")
		elif a.begins_with("--beats="):
			_beats.assign(a.trim_prefix("--beats=").split(",", false))
		elif a.begins_with("--f2="):
			_f2 = a.trim_prefix("--f2=")
		elif a == "--keep=1":
			_keep = true
		elif a.begins_with("--ember="):
			_ember_dx = int(a.trim_prefix("--ember="))
	DirAccess.make_dir_recursive_absolute(_out)
	for a2: StringName in InputMap.get_actions():  # a plugged-in pad's drift must not move him
		for e: InputEvent in InputMap.action_get_events(a2):
			if e is InputEventJoypadMotion or e is InputEventJoypadButton:
				InputMap.action_erase_event(a2, e)
	F2Tunables.persist = false
	Loadout.test_mode = false
	R62Titles.seen_path = "user://tests/r63a_titles_seen.cfg"
	for id: String in ["home", "forest", "deep", "snow", "wasteland", "cairnspire"]:
		R62Titles.mark_seen(id)  # no big area title over the still (the tool's own profile)
	var me: Node = self
	get_parent().remove_child.call_deferred(me)
	get_tree().root.add_child.call_deferred(me)


func _apply_f2() -> void:
	for kv: String in _f2.split(",", false):
		var p2: PackedStringArray = kv.split(":")
		var raw: String = p2[1]
		F2Tunables.set_value(StringName(p2[0]), (raw == "1" or raw == "true") if (raw in ["0", "1", "true", "false"]) else float(raw))


func _shot(name_: String) -> void:
	RenderingServer.force_draw()
	var img: Image = get_viewport().get_texture().get_image()
	if img == null:
		return
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(_out.path_join("%s.png" % name_))


func _control() -> bool:
	var h: Node2D = get_tree().get_first_node_in_group(&"hero") as Node2D
	var sc: Node = get_tree().current_scene
	if h == null or sc == null or sc is ShowcaseTitle or not h.is_visible_in_tree():
		return false
	var inp: Variant = h.get(&"input")
	return inp is InputSampler and (inp as InputSampler).enabled


## Him and his drawing (hero.visual may be drawn outside his own node) shown or hidden for the no-hero still: alpha 0 by modulate, so
## nothing that reads `visible` (his light, his systems) changes between the two stills.
func _show(on: bool) -> void:
	if _hero == null or not is_instance_valid(_hero):
		return
	var roots: Array[Node] = [_hero]
	var v: Variant = _hero.get(&"visual")
	if v is Node:
		roots.append(v as Node)
	while not roots.is_empty():  # every drawn piece of him, each one (a top-level piece does not follow its parent)
		var n: Node = roots.pop_back()
		if n is CanvasItem:
			(n as CanvasItem).self_modulate.a = 1.0 if on else 0.0
		for c: Node in n.get_children():
			roots.append(c)


func _next() -> void:
	_i += 1
	_phase = 0
	_beat_f = 0
	if _i >= _beats.size():
		print("R63A_LIGHT END")
		get_tree().quit(0)
		return
	_apply_f2()
	JumpTo.go(get_tree(), _beats[_i])
	_wait = 10
	_phase = 1


func _physics_process(_d: float) -> void:
	if _phase >= 2 and _hero != null and is_instance_valid(_hero):
		_hero.global_position = _spot
		_hero.set(&"velocity", Vector2.ZERO)
		_hero.set(&"facing", 1)
		_hero.set(&"invulnerable", true)


func _process(_d: float) -> void:
	_f += 1
	if _f > 60 * 280:
		print("R63A_LIGHT TIMEOUT at %s" % (_beats[_i] if _i >= 0 and _i < _beats.size() else "-"))
		get_tree().quit(1)
		return
	if _wait > 0:
		_wait -= 1
		return
	if _i < 0:
		if _f > 5:
			_next()
		return
	_beat_f += 1
	var beat: String = _beats[_i]
	match _phase:
		1:
			if not _control() and _beat_f < 60 * 22:
				return
			_hero = get_tree().get_first_node_in_group(&"hero") as Node2D
			if _hero == null:
				print("R63A_HERO %s NONE" % beat)
				_next()
				return
			if not ARENAS.has(beat) and not _keep:
				for n: Node in get_tree().get_nodes_in_group(&"enemies"):
					n.queue_free()
			if _keep:  # the foes held where they stand (their light, not their moves): every foe in the room paused in place
				for n: Node in get_tree().get_nodes_in_group(&"enemies"):
					if not n.is_in_group(&"bosses"):
						n.process_mode = Node.PROCESS_MODE_DISABLED
			_spot = _hero.global_position
			if _ember_dx != 0:  # --ember=dx: a burning drum (R63Ember) on his floor dx px from him (the night arena's play-line light)
				R63Ember.place(get_tree().current_scene, _spot + Vector2(float(_ember_dx), 0.0))
			_wait = 70
			_phase = 2
		2:
			if _hero == null or not is_instance_valid(_hero) or get_tree().get_first_node_in_group(&"hero") != _hero:
				_phase = 1  # the room made him again (a scene change after the jump): wait for control once more
				return
			_shot("%s_%s" % [_tag, beat])
			var sp: Vector2 = _hero.get_global_transform_with_canvas().origin
			print("R63A_HERO %s %d %d control=%s scene=%s foes_lit=%d by_source=%d near=%d scan_us=%d scan_max_us=%d sources=%d" % [beat, roundi(sp.x), roundi(sp.y), str(_control()), get_tree().current_scene.scene_file_path,
				R63CharLight.enemies_lit, R63CharLight.enemies_by_source, R63CharLight.near_sources.size(), R63CharLight.scan_us, R63CharLight.scan_max_us, R63CharLight._src.size()])
			R63CharLight.scan_max_us = 0
			var jf: FileAccess = FileAccess.open(_out.path_join("%s_%s.json" % [_tag, beat]), FileAccess.WRITE)
			if jf != null:
				jf.store_string(JSON.stringify({"x": roundi(sp.x), "y": roundi(sp.y), "scene": get_tree().current_scene.scene_file_path}))
				jf.close()
			_show(false)
			_wait = 2
			_phase = 3
		3:
			_shot("%s_%s_nohero" % [_tag, beat])
			_show(true)
			_wait = 2
			_phase = 4
		4:  # him again: a pixel that changed between the two stills WITH him is the world moving (a boss), not him (light_sheet.py)
			_shot("%s_%s_again" % [_tag, beat])
			_hero = null
			_next()
