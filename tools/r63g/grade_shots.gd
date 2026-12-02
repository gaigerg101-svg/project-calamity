extends Node
## Run 63 G (G1 tally, G2 card; STORY > R63 GRADES set with --row=on|off, never a private pin): the score IN GAME at 1x for the lead's eye.
## For each step of --plan: JUMP TO the beat, wait for control, then
##   tally:<beat>  the foes near him die one by one through their own Health (real deaths: Events.enemy_died), stills after the first
##                 kill (the +100 rising) and after the last (the medal so far); one R63G line per kill (points, medal, kills / foes)
##   card:<beat>   the arena's boss brought to 0 through its own Health (its real death and record), then the results card: stills at
##                 card ticks 12 (the lines coming in), 50 (the grade), 80 (the medal stamped), a key closes it: the world runs again
##   python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r63g/grade_shots.tscn -- --out=<abs dir> --row=on

var _out: String = ""
var _row: bool = true
var _f: int = 0
var _wait: int = 0
var _release: Dictionary = {}
var _plan: Array[String] = ["tally:wasteland_w1", "card:wasteland_r57"]
var _step: int = -1
var _phase: int = 0
var _beat: String = ""
var _kind: String = ""
var _fails: int = 0
var _killed: int = 0
var _shots: Array[int] = [6, 30, 70, 100, 119, 122, 160]  ## the card's reveal, its lines, the count, the grade, the stamp's flash, the stamp, held
var _t0: int = 0
var _tc: int = -1
var _scene0: int = 0
var _rows_on: Array[String] = []
var _rows_off: Array[String] = []
var _x0: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--row="):
			_row = a.trim_prefix("--row=") == "on"
		elif a.begins_with("--plan="):
			_plan.assign(a.trim_prefix("--plan=").split(","))
		elif a == "--film=1":
			_film = true
		elif a.begins_with("--rows="):  # every R63 row ON ("all") or the listed ones: the shipping state
			_rows_on.assign(a.trim_prefix("--rows=").split(","))
		elif a.begins_with("--without="):  # ... less these (the bisect)
			_rows_off.assign(a.trim_prefix("--without=").split(","))
	DirAccess.make_dir_recursive_absolute(_out)
	for a2: StringName in InputMap.get_actions():  # a plugged-in pad's drift must not move anything
		for e: InputEvent in InputMap.action_get_events(a2):
			if e is InputEventJoypadMotion or e is InputEventJoypadButton:
				InputMap.action_erase_event(a2, e)
	F2Tunables.set_value(R63Scope.ROW_GRADES, _row)
	F2Tunables.set_value(R63Scope.ROW_PROFILE, _row)
	if not _rows_on.is_empty():
		R63Scope.register_f2()
		var rows: Array[StringName] = []
		if _rows_on.has("all"):
			rows.assign(R63Scope.ROWS)
		else:
			for r: String in _rows_on:
				rows.append(StringName(r))
		for r: StringName in rows:
			F2Tunables.set_value(r, not _rows_off.has(String(r)))
		print("R63G ROWS ON: %s; OFF: %s" % [str(rows.filter(func(x: StringName) -> bool: return not _rows_off.has(String(x)))), str(_rows_off)])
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
	print("R63G_SHOT %s" % p)


func _hero() -> Node2D:
	return get_tree().get_first_node_in_group(&"hero") as Node2D


func _control() -> bool:
	var h: Node2D = _hero()
	var sc: Node = get_tree().current_scene
	if h == null or sc == null or not h.is_visible_in_tree() or get_tree().paused:
		return false
	var inp: Variant = h.get(&"input")
	return inp is InputSampler and (inp as InputSampler).enabled


func _card() -> R63Card:
	for c: Node in get_tree().root.get_children():
		if c is R63Card and not c.is_queued_for_deletion():
			return c as R63Card
	return null


func _line(what: String) -> void:
	var a: String = R63Grades.here
	print("R63G %s %s:%s here=%s score=%d medal=%s grade=%s kills=%d/%d max=%d cards=%s" % [what, _kind, _beat, a,
		int(R63Grades.sheet(a).get("score", 0)) if R63Grades.graded(a) else -1, R63Grades.MEDALS[R63Grades.medal(a)] if R63Grades.graded(a) else "-",
		R63Grades.grade(a) if R63Grades.graded(a) else "-", int(R63Grades.sheet(a).get("kills", 0)) if R63Grades.graded(a) else 0,
		R63Grades.foes(a) if R63Grades.graded(a) else 0, R63Grades.max_of(a), str(R63Grades.cards)])


func _say(what: String, ok: bool) -> void:
	if not ok:
		_fails += 1
	print("R63G %s %s:%s %s" % ["OK  " if ok else "FAIL", _kind, _beat, what])


func _next() -> void:
	_step += 1
	_phase = 0
	_killed = 0
	_tc = -1
	if _step >= _plan.size():
		print("R63G_SHOTS END fails=%d" % _fails)
		get_tree().quit(0 if _fails == 0 else 1)
		return
	_kind = _plan[_step].get_slice(":", 0)
	_beat = _plan[_step].get_slice(":", 1)
	if _kind == "finish":  # where he stands: the chapter's end hook (Z's Chain.r63_before_finished -> R63Profile.snapshot), then Chain.finished
		F2Tunables.set_value(R63Scope.ROW_PROFILE, _row)
		GameState.boss_results = {&"forest": &"killed", &"rimefang": &"killed", &"machine": &"killed", &"r59_boss": &"killed"}
		Loadout.xp = 400
		_say("snapshot written", R63Profile.snapshot())
		Chain.finished()
		_say("FINISHED: CONTINUE has no checkpoint but the profile is finished", not Chain.has_checkpoint() and R63Profile.finished())
		_wait = 10
		_phase = 7
		return
	_scene0 = get_tree().current_scene.get_instance_id() if get_tree().current_scene != null else 0
	if _kind == "continue":  # the title's CONTINUE of a FINISHED chapter (the same call its R63G hunk makes)
		_t0 = _f
		_say("continue_finished", R63Profile.continue_finished(get_tree()))
		_phase = 8
		return
	if _kind == "title":  # the title (a FINISHED save: CONTINUE lit, the chapter's line beside it)
		get_tree().change_scene_to_file(Showcase.TITLE_SCENE)
		_wait = 150
		_phase = 12
		return
	if _kind == "maptravel" or _kind == "mapboss":  # a person's way: M, the area selected, ENTER (GO) or B (BOSS): the map's own input
		_tap(KEY_M)
		_wait = 40
		_phase = 13
		return
	if _kind == "chapter":  # where he stands: the chapter's card (Z's call at the chapter's end), its stills at the same beats as an area's
		R63Grades.chapter_card(get_tree())
		_beat = "chapter"
		_shots = [6, 70, 122, 200]
		_phase = 4
		return
	if _kind == "climb":  # where he stands (a boss-only area: no kill gate): a SEEDED climb to SILVER, said in the log: the MEDAL UP moment
		R63Grades.add(int(float(R63Grades.max_of(R63Grades.here)) * 0.65), "SEEDED climb (the probe)")
		_wait = 8
		_phase = 16
		return
	if _kind == "streak":  # where he stands: three foes die in a chain (the streak plate), then the quiet (NO HIT), then a seeded climb (MEDAL UP)
		_phase = 14
		_killed = 0
		return
	if _kind == "travel" or _kind == "refight":  # the map's ENTER / B (the same call _r63_travel_input makes)
		_t0 = _f
		_say("travel %s" % _beat, R63Profile.travel(get_tree(), _beat, _kind == "refight"))
		_phase = 8
		return
	if _kind == "seed":  # SEEDED (said in every later still's line): the three areas behind him finished as a fighter / an average player / a runner
		for row: Array in [["forest", 2600, 9, 0], ["deep", 6700, 19, 2], ["snow", 900, 8, 0]]:
			var s: Dictionary = R63Grades.sheet(String(row[0]))
			s["score"] = int(row[1])
			s["kills"] = int(row[2])
			s["deaths"] = int(row[3])
			s["done"] = true
			if String(row[0]) == "deep":
				s["finds"] = 2
		print("R63G SEEDED forest / deep / snow: medals %d %d %d" % [R63Grades.medal("forest"), R63Grades.medal("deep"), R63Grades.medal("snow")])
		_wait = 10
		_phase = 7
		return
	if _kind == "map":  # in the place he stands: M, a still of the map (a finished area's medal rim, the panel's grade line), M again
		_tap(KEY_M)
		_wait = 50
		_phase = 6
		return
	if _kind == "record":  # in the place he stands: the boss's own record line (GameState.record_boss, as its arena writes it), then the card
		GameState.record_boss(StringName(_beat), &"killed")
		_phase = 4
		return
	GameState.boss_results = {}
	JumpTo.go(get_tree(), _beat)
	_wait = 30


func _alive(group: StringName) -> Array[Node]:
	var out: Array[Node] = []
	for n: Node in get_tree().get_nodes_in_group(group):
		var hv: Variant = n.get(&"health")
		if hv is Health and not (hv as Health).is_dead():
			out.append(n)
	return out


## --film=1: a JPEG still every FILM_EVERY ticks while a step runs (a person-paced strip; tools/r63g/strip_sheet.py makes the sheet).
const FILM_EVERY: int = 6
var _film: bool = false
var _film_n: int = 0
var _fight_f: int = 0
var _stuck_f: int = 0
var _last_x: float = 0.0


func _film_still() -> void:
	var img: Image = get_viewport().get_texture().get_image()
	if img == null:
		return
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	img.convert(Image.FORMAT_RGB8)
	var d: String = _out.path_join("film_%s_%s" % [_kind, _beat])
	DirAccess.make_dir_recursive_absolute(d)
	img.save_jpg(d.path_join("f%04d.jpg" % _film_n), 0.9)
	_film_n += 1


## A person-paced fight (fight:<beat>): run at the nearest foe ahead, stop at 60 px, an attack every 22 ticks (a person's rhythm, ~2.7 a
## second), a jump when stuck for 30 ticks; mortal (real hits). Ends after 15 s or when no foe is left within 700 px.
func _person_tick(h: Node2D) -> bool:
	_fight_f += 1
	var best: Node2D = null
	var bd: float = 1600.0
	for e: Node in _alive(&"enemies"):
		var d: float = (e as Node2D).global_position.distance_to(h.global_position)
		if d < bd:
			bd = d
			best = e as Node2D
	for a: StringName in [&"move_left", &"move_right", &"attack_a", &"jump"]:
		Input.action_release(a)
	if _fight_f > 1200 or int(R63Grades.sheet(R63Grades.here).get("kills", 0)) >= 3:
		return false
	var dx: float = best.global_position.x - h.global_position.x if best != null else 400.0  # none near: walk on (the room's way)
	if absf(dx) > 60.0:
		Input.action_press(&"move_right" if dx > 0.0 else &"move_left")
		if absf(h.global_position.x - _last_x) < 0.5:
			_stuck_f += 1
		else:
			_stuck_f = 0
		if _stuck_f > 30:
			Input.action_press(&"jump")
			_stuck_f = 0
	elif _fight_f % 22 < 4:
		if absf(dx) > 4.0 and _fight_f % 22 == 0:
			Input.action_press(&"move_right" if dx > 0.0 else &"move_left")  # a tap toward it: he faces it
		Input.action_press(&"attack_a")
	_last_x = h.global_position.x
	return true


func _process(_d: float) -> void:
	_f += 1
	for k: Variant in _release.keys():
		if _f >= int(_release[k]):
			_key(k as Key, false)
			_release.erase(k)
	if _film and _f % FILM_EVERY == 0 and _step >= 0 and _step < _plan.size() and _kind in ["fight", "record", "travel", "refight", "continue", "maptravel", "mapboss", "streak"]:
		_film_still()
	if _f > 60 * 280:
		print("R63G_SHOTS TIMEOUT at %s" % (_plan[_step] if _step >= 0 and _step < _plan.size() else "-"))
		get_tree().quit(1)
		return
	if _wait > 0:
		_wait -= 1
		return
	if _step < 0:
		if _f > 5:
			_next()
		return
	var h: Node2D = _hero()
	if h != null and _kind != "fight":
		h.set(&"invulnerable", true)  # a JUMP TO hero at level 1 would die before the still (a fight: mortal, real hits)
	match _phase:
		0:
			if _kind == "card" and not _alive(&"bosses").is_empty() and h != null:
				_phase = 2
				return
			if not _control() or R62Titles.up():
				return  # the area's big title hides the tally (by design): the stills come after it
			_line("landed")
			_say("the watcher is up", get_tree().root.get_node_or_null(NodePath(R63Grades.WATCH_NAME)) != null or not _row)
			_phase = 11 if _kind == "fight" else 1
			_fight_f = 0
			_wait = 40
		11:  # fight: a person-paced fight through the room
			if h == null or not _person_tick(h):
				for a: StringName in [&"move_left", &"move_right", &"attack_a", &"jump"]:
					Input.action_release(a)
				_line("fight over after %.1f s: hits %d, kills %d" % [float(_fight_f) / 60.0, int(R63Grades.sheet(R63Grades.here).get("hits", 0)), int(R63Grades.sheet(R63Grades.here).get("kills", 0))])
				_shot("fight_%s_end" % _beat)
				_wait = 200  # the fight's quiet tail: a CLEAN is paid after 3 s
				_phase = 7
		1:  # tally: the nearest foes die one by one
			var foes: Array[Node] = _alive(&"enemies")
			if foes.is_empty() or _killed >= 4:
				_line("after %d kills" % _killed)
				_shot("tally_%s_after" % _beat)
				_next()
				return
			foes.sort_custom(func(x: Node, y: Node) -> bool: return (x as Node2D).global_position.distance_to(h.global_position) < (y as Node2D).global_position.distance_to(h.global_position))
			var hv: Health = foes[0].get(&"health") as Health
			hv.take(hv.hp)
			if foes[0].has_method(&"die"):
				foes[0].call(&"die")  # the hit path's own end (IchorEnemy.take_hit calls die() when the health is empty): Events.enemy_died
			_killed += 1
			_wait = 8
			_phase = 3
		3:
			_line("kill %d" % _killed)
			if _killed == 1:
				_shot("tally_%s_first_kill" % _beat)
			_wait = 40
			_phase = 1
		2:  # card: the boss to 0
			var bs: Array[Node] = _alive(&"bosses")
			for b: Node in bs:
				var hv2: Health = b.get(&"health") as Health
				hv2.take(hv2.hp)
			if bs.is_empty() or _f % 60 == 0:
				_phase = 4
			_wait = 20
		4:
			var c: R63Card = _card()
			if c == null:
				if _f % 120 == 0:
					_line("waiting for the card (bosses left %d, results %s)" % [_alive(&"bosses").size(), str(GameState.boss_results)])
					if _kind == "card" and not _alive(&"bosses").is_empty():
						_phase = 2
				return
			if not _shots.is_empty() and c.t >= _shots[0]:
				_shot("card_%s_t%02d" % [_beat, _shots[0]])
				_shots.remove_at(0)
				if _shots.is_empty():
					_line("card up, paused=%s" % str(get_tree().paused))
					_say("the world is paused under the card", get_tree().paused)
					_tap(KEY_SPACE)
					_wait = 30
					_phase = 5
		5:
			_say("a key closed the card: %s, paused=%s" % [str(_card() == null), str(get_tree().paused)], _card() == null and not get_tree().paused)
			_shot("card_%s_closed" % _beat)
			_wait = 30
			_phase = 7
		7:
			_next()
		12:  # the title, once its menu stands (the intro done)
			var tt: ShowcaseTitle = get_tree().current_scene as ShowcaseTitle
			if tt == null or tt.card != &"title" or not tt.intro_done():
				return  # no key: a press after the intro would take an entry
			tt.r59_refresh()
			var ci: int = tt.shown.find(ShowcaseTitle.CONTINUE)
			if ci >= 0:
				tt.entry = ci
			_wait = 20
			_phase = 17
		17:
			_line("title: finished=%s chapter=%s shown=%s" % [str(R63Profile.finished()), str(R63Profile.chapter()), str((get_tree().current_scene as ShowcaseTitle).shown if get_tree().current_scene is ShowcaseTitle else [])])
			_shot("title_finished")
			_next()
		13:  # the open map: select the area, then ENTER / B as a person presses them
			var mp: R62Map = null
			if h != null:
				for ch: Node in h.get_children():
					if ch is R62Map:
						mp = ch as R62Map
			if mp == null or not mp.is_open:
				_say("%s:%s the map did not open" % [_kind, _beat], false)
				_next()
				return
			for i: int in R62Map.areas().size():
				if String((R62Map.areas()[i] as Dictionary).get("id", "")) == _beat:
					mp.select(i)
			_shot("%s_%s_map" % [_kind, _beat])
			_t0 = _f
			_scene0 = get_tree().current_scene.get_instance_id()
			_tap(KEY_B if _kind == "mapboss" else KEY_ENTER)
			_phase = 8
		14:  # streak: the nearest foes die one every 30 ticks (a chain), a still at x3
			var foes: Array[Node] = _alive(&"enemies")
			if _killed >= 3 or foes.is_empty():
				_line("streak %d" % R63Grades.streak_n)
				_shot("streak_%s" % _beat)
				_wait = 120
				_phase = 15
				return
			foes.sort_custom(func(x: Node, y: Node) -> bool: return (x as Node2D).global_position.distance_to(h.global_position) < (y as Node2D).global_position.distance_to(h.global_position))
			var hv: Health = foes[0].get(&"health") as Health
			hv.take(hv.hp)
			if foes[0].has_method(&"die"):
				foes[0].call(&"die")
			_killed += 1
			_wait = 30
		15:  # the quiet after the chain: the fight ends clean (NO HIT +100), the streak plate fades
			_line("after the quiet: clean=%d" % int(R63Grades.sheet(R63Grades.here).get("clean", 0)))
			_shot("noHit_%s" % _beat)
			_next()
		16:
			_line("medal up: %s" % str(R63Grades.medal_ups))
			_shot("medalUp_%s" % _beat)
			_next()
		8:  # after a travel / CONTINUE: control within 3 s, then he walks right for 40 ticks (the way on is open)
			if _f - _t0 > 600:
				_say("%s:%s no control in 10 s (scene %s)" % [_kind, _beat, get_tree().current_scene.scene_file_path if get_tree().current_scene != null else "-"], false)
				_shot("%s_%s_stuck" % [_kind, _beat])
				_next()
				return
			var cs0: Node = get_tree().current_scene
			if cs0 == null or cs0.get_instance_id() == _scene0:
				return  # the change is deferred: the old room's hero is not the travel's
			if _control() and _tc < 0:
				_tc = _f  # the first tick he can act
			if _tc < 0 or R62Titles.up() or not _control():
				return  # then the area's big title has its 2.2 s (he can move under it; the walk waits so the still is clear)
			var dt: int = _tc - _t0
			_x0 = h.global_position.x if h != null else 0.0
			_line("%s control after %d ticks (%.1f s) scene=%s xp=%d kit_all=%s results=%s" % [_kind, dt, float(dt) / 60.0, get_tree().current_scene.scene_file_path, Loadout.xp, str(Kit._all), str(GameState.boss_results)])
			_say("%s %s: he can act in %.1f s" % [_kind, _beat, float(dt) / 60.0], dt <= 180)
			_key(KEY_D, true)
			_wait = 40
			_phase = 9
		9:
			_key(KEY_D, false)
			var moved: float = (h.global_position.x - _x0) if h != null else 0.0
			var boss_here: bool = not get_tree().get_nodes_in_group(&"bosses").is_empty()
			_say("%s %s: he walked %.0f px right; boss in the room: %s" % [_kind, _beat, moved, str(boss_here)], moved > 20.0 and (boss_here or (_kind != "refight" and _kind != "mapboss")))
			_shot("%s_%s" % [_kind, _beat])
			if _kind == "mapboss" or _kind == "maptravel":
				_wait = 240  # the film runs on: the refight's (or the place's) first seconds
				_phase = 7
				return
			_next()
		6:
			if _killed == 0:
				var h2: Node2D = _hero()
				if h2 != null:
					for ch: Node in h2.get_children():
						if ch is R62Map:
							(ch as R62Map).select((ch as R62Map).here)  # the area he stands in (a fresh open selects the next goal)
				_killed = 1
				_wait = 20
				return
			_line("map open=%s map_medal=%d line='%s'" % [str(get_tree().paused), R63Grades.map_medal(R63Grades.here), R63Grades.map_line(R63Grades.here)])
			_shot("map_%s_%s" % [R63Grades.here, _beat])
			_tap(KEY_M)
			_wait = 30
			_phase = 7
