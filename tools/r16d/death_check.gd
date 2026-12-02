extends Node
## Run 16 lane D: the death beat's look through a REAL death and lane A's own retry in the finale (the boss UI stills send the signal by hand).
## This node stays under the root across the reload. It starts the finale at a checkpoint, lets the fight run, hits him until he dies
## (Hero.take_hit), and follows the lid tick by tick: it shuts on Events.finale_retry(phase, false), the phase reloads, it opens on
## (phase, true), and he is back in play. Windowed:
##   python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r16d/death_check.tscn
## Writes proofs/r16/d/death/<checkpoint>_<n>.png and results.json.

const OUT: String = "res://proofs/r16/d/death/"
const FINALE: String = "res://rooms/finale/finale.tscn"

var _results: Array = []
var _retry_log: Array = []
var _tick: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	HeroHud.card_seen = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	Events.finale_retry.connect(func(phase: StringName, ready: bool) -> void: _retry_log.append([_tick, String(phase), ready]))
	_start.call_deferred()


func _physics_process(_delta: float) -> void:
	_tick += 1


func _start() -> void:
	if get_tree().current_scene == self:
		get_tree().current_scene = null
	for cp: int in [1, 3]:
		await _case(cp)
	var f: FileAccess = FileAccess.open(ProjectSettings.globalize_path(OUT + "results.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(_results, " "))
	f.close()
	var bad: int = 0
	for r: Variant in _results:
		if not bool((r as Dictionary)["ok"]):
			bad += 1
	print("[r16d-death] %d cases, %d failed" % [_results.size(), bad])
	get_tree().quit(0 if bad == 0 else 1)


func _ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _room() -> Node:
	var cs: Node = get_tree().current_scene
	return cs if cs != null and cs.scene_file_path == FINALE and cs.is_node_ready() else null


func _lid() -> DeathLid:
	var room: Node = _room()
	if room == null:
		return null
	var bar: BossBar = room.get("bar") as BossBar
	return bar.lid if bar != null and is_instance_valid(bar) else null


func _case(cp: int) -> void:
	var tree: SceneTree = get_tree()
	var r: Dictionary = {"checkpoint": cp, "ok": false, "problems": []}
	var problems: Array = r["problems"]
	_retry_log.clear()
	FinaleRoom.jump_to(tree, cp)
	for i: int in 600:
		await get_tree().process_frame
		if _room() != null:
			break
	if _room() == null:
		problems.append("the finale never loaded")
		_results.append(r)
		return
	await _ticks(220)
	var room0: Node = _room()
	var hero: Hero = tree.get_first_node_in_group(&"hero") as Hero
	var died_at: int = -1
	for i2: int in 240:  # hit him until he dies (his invincibility frames pass between two hits)
		if hero.hp <= 0:
			break
		hero.extra_iframes = false
		hero.take_hit(1, hero.global_position + Vector2(40, 0))
		await _ticks(1)
		if not _retry_log.is_empty():
			break
	if _retry_log.is_empty():
		for i3: int in 120:
			await _ticks(1)
			if not _retry_log.is_empty():
				break
	if _retry_log.is_empty():
		problems.append("he did not die or no finale_retry(false) came (hp %d)" % hero.hp)
		_results.append(r)
		return
	died_at = int(_retry_log[0][0])
	r["phase"] = _retry_log[0][1]
	var shares: Array = []
	var reloaded_at: int = -1
	var ready_at: int = -1
	var opened_at: int = -1
	var shots: Dictionary = {8: "shut_08", 14: "shut_14", 22: "shut_22", 60: "black_60"}
	for t: int in 400:
		await _ticks(1)
		var lid: DeathLid = _lid()
		var k: float = lid.closed_share() if lid != null else -1.0
		if shares.is_empty() or float(shares[-1][1]) != k:
			shares.append([_tick - died_at, k])
		var since: int = _tick - died_at
		if shots.has(since) and reloaded_at < 0:
			await _shot("cp%d_%s" % [cp, shots[since]])
		if reloaded_at < 0 and _room() != null and _room() != room0:
			reloaded_at = since
		if ready_at < 0 and _retry_log.size() >= 2 and bool(_retry_log[1][2]):
			ready_at = int(_retry_log[1][0]) - died_at
		if ready_at >= 0 and since in [ready_at + 2, ready_at + 6, ready_at + 9, ready_at + 12]:
			await _shot("cp%d_open_%02d" % [cp, since - ready_at])
		if ready_at >= 0 and lid != null and lid.mode == &"idle" and opened_at < 0 and since > ready_at + 2:
			opened_at = since
			break
	r["shares"] = shares
	r["reloaded_at"] = reloaded_at
	r["ready_at"] = ready_at
	r["opened_at"] = opened_at
	await _ticks(20)
	await _shot("cp%d_back_in" % cp)
	hero = tree.get_first_node_in_group(&"hero") as Hero
	var lid2: DeathLid = _lid()
	if ready_at < 0:
		problems.append("finale_retry(phase, true) never came")
	if opened_at < 0:
		problems.append("the lid did not finish opening")
	if lid2 == null or lid2.closed_share() != 0.0:
		problems.append("the lid is not wide open after the retry")
	if hero == null or hero.hp != hero.max_hp:
		problems.append("he is not back at full health")
	elif not hero.input.enabled:
		problems.append("his input is locked after the retry")
	if tree.paused or not is_equal_approx(Engine.time_scale, 1.0):
		problems.append("paused or slow after the retry")
	var max_share: float = 0.0
	for s: Variant in shares:
		max_share = maxf(max_share, float((s as Array)[1]))
	if max_share < 1.0:
		problems.append("the lid never shut (most %.2f)" % max_share)
	r["ok"] = problems.is_empty()
	print("[r16d-death] checkpoint %d: %s %s; reload at %d, live at %d, open at %d ticks after the death" % [cp, "OK" if r["ok"] else "FAILED", problems, reloaded_at, ready_at, opened_at])
	_results.append(r)


func _to_srgb(src: Image) -> Image:
	var out: Image = Image.create(src.get_width(), src.get_height(), false, Image.FORMAT_RGBA8)
	for y: int in src.get_height():
		for x: int in src.get_width():
			var c: Color = src.get_pixel(x, y).linear_to_srgb()
			c.a = 1.0
			out.set_pixel(x, y, c)
	return out


func _shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img.get_format() != Image.FORMAT_RGBA8 and img.get_format() != Image.FORMAT_RGB8:
		img = _to_srgb(img)
	img.save_png(ProjectSettings.globalize_path(OUT + file + ".png"))
