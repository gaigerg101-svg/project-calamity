extends Node
## Run 64 R (P4): the boss title IN GAME with FEEL > R64 POLISH ON (the row set here; every other row at its shipped default), one JUMP TO
## per route boss arena, played as the beat places him (no input but the Procession's and the Headmaster's walk to their seals: the beats
## stand him past them). For each: the tick the title showed, how ("entrance" = his input locked, the boss not started), the ticks until the
## fight started (control), the card's life in frames, a 1x still at the card's 40th tick (fully drawn); then a RETRY: the arena reloaded as
## its own retry does (reload_current_scene; its entrance plays again where R58 FLOW's skip is not set) and 600 ticks after it: the titles
## shown again (must be 0). Stills are linear -> sRGB. Tick numbers count from the JUMP TO call (the scene change lands a few ticks later).
##   python tools/godot_slot.py --timeout 600 -- --path . --audio-driver Dummy --fixed-fps 60 --resolution 640x360 --windowed res://tools/r64r/boss_title_shots.tscn -- --out=<abs dir> [--beats=a,b]
## Prints "R64R_TITLE <beat> ..." per beat and "R64R_RETRY <beat> shown_again=<n>", then "R64R_SHOTS DONE".

const BEATS: Array[String] = ["snow_boss46", "sapheart", "wasteland_r57", "cairnspire_r59"]
const WALK: Array[String] = ["wasteland_r57", "cairnspire_r59"]  ## the mouth beats: he is carried right 4 px a tick (a run) until the entrance locks him
const WALK_FROM_F: int = 60
const WAIT_MAX_F: int = 1500  ## 25 s for the title (Rimefang's entrance is about 6 s)
const RETRY_F: int = 600
const SHOT_AT: int = 40

var _out: String = ""
var _beats: Array[String] = []
var _i: int = -1
var _phase: String = "boot"
var _f: int = 0
var _card: Node = null
var _got: bool = false  ## a freed card compares equal to null: this flag says one was shown
var _card_f: int = 0
var _card_at: int = -1
var _start_at: int = -1
var _how: String = ""
var _log_n: int = 0
var _scene_id: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_beats.assign(BEATS)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--beats="):
			_beats.assign(a.trim_prefix("--beats=").split(",", false))
	DirAccess.make_dir_recursive_absolute(_out)
	var me: Node = self
	get_parent().remove_child.call_deferred(me)
	get_tree().root.add_child.call_deferred(me)
	ShowcaseTitle.r60_skip_intro = true
	get_tree().change_scene_to_file.call_deferred(Showcase.TITLE_SCENE)


func _shot(name: String) -> void:
	RenderingServer.force_draw()
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(_out.path_join(name + ".png"))


func _boss() -> Node:
	var bars: Array[Node] = get_tree().root.find_children("BossBar", "", true, false)  # BossBar._ready names itself (R57BossBar too)
	for b: Node in bars:
		var bb: BossBar = b as BossBar
		if bb != null and bb.boss != null and is_instance_valid(bb.boss):
			return bb.boss
	return null


func _next() -> void:
	_i += 1
	if _i >= _beats.size():
		print("R64R_SHOTS DONE")
		get_tree().quit()
		return
	F2Tunables.set_value(&"r64_polish", true)
	R64BossTitle.seen_path = "user://tests/r64r_shots_seen.cfg"
	R64BossTitle.new_game()
	_log_n = R64BossTitle.log.size()
	_card = null
	_got = false
	_card_f = 0
	_card_at = -1
	_start_at = -1
	_how = ""
	_f = 0
	_phase = "wait"
	var cs: Node = get_tree().current_scene
	_scene_id = cs.get_instance_id() if cs != null else 0
	if not JumpTo.go(get_tree(), _beats[_i]):
		print("R64R_TITLE %s FAIL not a beat" % _beats[_i])
		_next()


func _physics_process(_d: float) -> void:
	_f += 1
	match _phase:
		"boot":
			if get_tree().current_scene is ShowcaseTitle and _f > 30:
				_next()
		"wait":
			var cs0: Node = get_tree().current_scene
			if cs0 == null or cs0.get_instance_id() == _scene_id:
				return  # the jump's scene has not landed yet (the old arena's boss is not this beat's)
			var boss: Node = _boss()
			if _beats[_i] in WALK and _f >= WALK_FROM_F and not _got and boss != null and not bool(boss.get(&"started")) and not R64BossTitle.hero_locked(get_tree()):
				var hw: Node2D = get_tree().get_first_node_in_group(&"hero") as Node2D
				if hw != null:
					hw.global_position.x += 4.0
			if boss != null and _start_at < 0 and bool(boss.get(&"started")):
				_start_at = _f
			if R64BossTitle.log.size() > _log_n and not _got:
				_got = true
				_card = R64BossTitle.last_card
				_card_at = _f
				_how = R64BossTitle.log[R64BossTitle.log.size() - 1]
			if _got:
				if is_instance_valid(_card):
					_card_f += 1
					if _card_f == SHOT_AT:
						_shot("title_%s" % _beats[_i])
				else:
					_finish_beat()
					return
			if _f > WAIT_MAX_F and not _got:
				print("R64R_TITLE %s FAIL no title in %d ticks (boss %s, started %s)" % [_beats[_i], WAIT_MAX_F, "yes" if boss != null else "none", str(boss.get(&"started")) if boss != null else "-"])
				_next()
		"retry_wait":
			var cs: Node = get_tree().current_scene
			if cs != null and cs.get_instance_id() != _scene_id:
				_phase = "retry"
				_f = 0
			elif _f > 400:
				print("R64R_RETRY %s FAIL the arena never reloaded" % _beats[_i])
				_next()
		"retry":
			var boss2: Node = _boss()
			if _beats[_i] in WALK and _f >= WALK_FROM_F and boss2 != null and not bool(boss2.get(&"started")) and not R64BossTitle.hero_locked(get_tree()):
				var hw2: Node2D = get_tree().get_first_node_in_group(&"hero") as Node2D
				if hw2 != null:
					hw2.global_position.x += 4.0  # the retry walks in too: its entrance plays again (no title must come)
			if boss2 != null and _start_at < 0 and bool(boss2.get(&"started")):
				_start_at = _f
			if _f >= RETRY_F:
				print("R64R_RETRY %s shown_again=%d fight_started_after_reload=%s" % [_beats[_i], R64BossTitle.log.size() - _log_n - 1, "tick %d" % _start_at if _start_at >= 0 else "no"])
				_next()


func _finish_beat() -> void:
	var boss: Node = _boss()
	if _start_at < 0 and boss != null and bool(boss.get(&"started")):
		_start_at = _f
	print("R64R_TITLE %s %s card_at=%d fight_started_at=%s card_frames=%d before_control=%s" % [_beats[_i], _how, _card_at,
		str(_start_at) if _start_at >= 0 else "later", _card_f, "yes" if (_start_at < 0 or _start_at > _card_at) else "no"])
	# the retry: the arena's own death reload
	var cs: Node = get_tree().current_scene
	_scene_id = cs.get_instance_id() if cs != null else 0
	GameState.door_arrival = &""
	get_tree().reload_current_scene.call_deferred()  # the arenas' own retry line (forest_boss.gd, r57_arena.gd, r59_arena.gd: door_arrival cleared, the scene reloaded); no death beat, so an entrance with no R58 FLOW skip plays again
	_start_at = -1
	_phase = "retry_wait"
	_f = 0
