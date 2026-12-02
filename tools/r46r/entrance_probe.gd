extends Node
## Run 46 lane R: the entrance, watched (windowed, Beats ON, its seen-list in memory only). Loads the frozen shaft (or Run 45's with --old=1 and the debug row ON),
## lets the entrance play and saves a 1x still every --every ticks (frame_NNNN.png, NNNN = the tick), plus entrance.json: the marks with their ticks, the
## total length, how it ended. --skip_at=<tick> holds Attack from that tick (the any-button hold-skip: it must end within 31 ticks of the press).
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r46r/entrance_probe.tscn -- --out=<abs dir> [--every=30] [--skip_at=300] [--retry=1]
## --retry=1 plays it twice in a row (the second visit must be the 60-tick re-entry).

var out: String = ""
var every: int = 30
var skip_at: int = -1
var retry: bool = false
var old: bool = false
var from_t: int = 0  ## --from / --to: the window of ticks that is shot (a 10 s strip: --every=10 --from=840 --to=1440)
var to_t: int = 2000
var _room: Node = null
var _t: int = 0
var _visit: int = 0
var _marks: Array = []
var _ended: Dictionary = {}
var _press_t: int = -1
var _start_t: int = 0
var _quit_at: int = -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--every="):
			every = int(a.substr(8))
		elif a.begins_with("--skip_at="):
			skip_at = int(a.substr(10))
		elif a.begins_with("--retry="):
			retry = a.substr(8) == "1"
		elif a.begins_with("--old="):
			old = a.substr(6) == "1"
		elif a.begins_with("--from="):
			from_t = int(a.substr(7))
		elif a.begins_with("--to="):
			to_t = int(a.substr(5))
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	HeroHud.card_seen = true
	Kit.force_active = 1
	Kit.reset_story()
	for k: String in ["weapon", "parry", "dash", "double_jump", "grapple"]:
		Kit.unlock(StringName(k))
	Beats.reset_for_test()
	Beats.marked.connect(func(id: StringName, m: StringName) -> void:
		if id == &"rimefang_entrance":
			_marks.append({"visit": _visit, "mark": String(m), "t": _t - _start_t}))
	Beats.finished.connect(func(id: StringName, skipped: bool) -> void:
		if id == &"rimefang_entrance":
			_ended[str(_visit)] = {"t": _t - _start_t, "skipped": skipped, "press_t": _press_t}
			if retry and _visit == 1:
				_load()
			else:
				_quit_at = _t + 60)
	_load()


func _load() -> void:
	_visit += 1
	Arena46.register_f2()
	if old:
		F2Tunables.set_value(Arena46.ENTRANCE_OLD_ROW, true)
	# the room must be the current scene while its _ready runs (Beats keeps a beat only in the scene that began it), as in the game's own scene change
	if get_tree().current_scene == self:
		get_tree().current_scene = null  # this probe stays (a child of the root), only the room changes
	_start_t = _t
	_room = null
	get_tree().change_scene_to_packed(load("res://rooms/snow/boss/rimefang_arena.tscn" if old else Arena46.SCENE) as PackedScene)
	await get_tree().process_frame
	await get_tree().process_frame
	_room = get_tree().current_scene


func _physics_process(_d: float) -> void:
	_t += 1
	if _room == null or not is_instance_valid(_room):
		return
	var h: Variant = _room.get("hero")
	if h is Hero:
		(h as Hero).invulnerable = true
	var lt: int = _t - _start_t
	if skip_at >= 0 and _visit == 1 and lt == skip_at:
		Input.action_press(&"attack_a")
		_press_t = lt
	if _press_t >= 0 and lt >= _press_t + 40:
		Input.action_release(&"attack_a")
	if out != "" and lt % every == 0 and lt >= from_t and lt < to_t:
		_shot("v%d_frame_%04d" % [_visit, lt])
	if _quit_at >= 0 and _t >= _quit_at or _t > 4200:
		Input.action_release(&"attack_a")
		_write()
		get_tree().quit(0)


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	ColliderDump.to_srgb8(img)
	img.save_png(out.path_join("%s.png" % tag))


func _write() -> void:
	if out == "":
		return
	var f: FileAccess = FileAccess.open(out.path_join("entrance.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"marks": _marks, "ended": _ended, "beats_log": Beats.log.slice(maxi(0, Beats.log.size() - 8))}, " "))
	f.close()
