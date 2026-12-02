extends Node
## Run 30 F item 2's probe: the Forest as a level, played from direct spots (never the whole game). Kit forced active (a story run with
## nothing but the weapon). Stills to --out, numbers to <out>/probe.json:
##   wake       he walks in from x 820: stills every 12 ticks through the wake (the pan, the rise, the pan home)
##   gold       the first gold tell held: ticks the gold showed, parry earned
##   shrine     the first Ichor (an enemy_died with Ichor), he walks to the shrine: tab earned; a still
##   secret     a still from the s3 floor (the burl seen); then from the giant's top: a running jump right WITHOUT the dash (where he lands),
##              then WITH a dash at the jump's top (does he stand on the snag?)
##   pit        from x 2450 a running jump at the lip WITHOUT the dash (falls?), then WITH a dash (crosses?)
##   python tools/godot_slot.py --timeout 280 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r30/f_level_probe.tscn -- --out=<abs dir>

var out: String = ""
var r: ForestRoom = null
var res: Dictionary = {}
var _held: Dictionary[StringName, bool] = {}


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	F2Tunables.persist = false
	await get_tree().process_frame
	CheatsPage.register_f2()
	F2Tunables.set_value(CheatsPage.GOD, true)
	ForestRoom.register_f2()
	HeroHud.card_seen = true  # the KEYS card (first launch) would cover him in every still
	Kit.force_active = 1
	Kit.reset_story()
	Kit.unlock(&"weapon")
	r = (load("res://rooms/forest/forest.tscn") as PackedScene).instantiate() as ForestRoom
	r.name = "World"
	get_tree().root.add_child(r)
	get_tree().current_scene = r
	await _w(150)
	await _wake()
	await _gold()
	await _shrine()
	await _secret()
	await _pit()
	await _cost()
	var f: FileAccess = FileAccess.open(out.path_join("probe.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(res, " "))
	f.close()
	print("F LEVEL PROBE ", JSON.stringify(res))
	get_tree().quit()


func _w(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _snap(name: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var raw: Image = get_viewport().get_texture().get_image()
	var img: Image = raw.duplicate() as Image
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()  # as tools/r29/w_strip.gd (8-bit first: the darks crushed to 0/13/22/28)
	img.save_png(out.path_join(name + ".png"))
	if raw.get_format() == Image.FORMAT_RGBH or raw.get_format() == Image.FORMAT_RGBAH:  # the true picture: the half-float buffer as is (tools/r30/f_fine.py converts it)
		var f: FileAccess = FileAccess.open(out.path_join(name + ".rgbah"), FileAccess.WRITE)
		f.store_32(raw.get_width())
		f.store_32(raw.get_height())
		f.store_32(4 if raw.get_format() == Image.FORMAT_RGBAH else 3)
		f.store_buffer(raw.get_data())
		f.close()


func _hold(a: StringName, on: bool) -> void:
	if on and not _held.has(a):
		Input.action_press(a)
		_held[a] = true
	elif not on and _held.has(a):
		Input.action_release(a)
		_held.erase(a)


func _release_all() -> void:
	for a: StringName in _held.keys():
		Input.action_release(a)
	_held.clear()


func _put(p: Vector2) -> void:
	_release_all()
	r.hero.global_position = p
	r.hero.velocity = Vector2.ZERO
	r.cam.snap_now()


func _wake() -> void:
	_put(Vector2(820.0, 320.0))
	await _w(20)
	_hold(&"move_right", true)
	for i: int in 16:
		await _w(12)
		if i == 2:
			_hold(&"move_right", false)
		await _snap("wake_%02d" % i)
	res["wake_log"] = r.level.log.duplicate()
	res["input_back"] = r.hero.input.enabled


func _gold() -> void:
	var m: Mawroot = r.level._maw
	if m == null:
		res["gold"] = "no mawroot"
		return
	_put(Vector2(m.global_position.x - 50.0, 320.0))
	var t: int = 0
	var gold: int = 0
	var shot: bool = false
	while t < 400:
		await _w(1)
		t += 1
		if is_instance_valid(m) and m.gold_now():
			gold += 1
			if not shot and gold == 20:
				shot = true
				await _snap("gold_held")
		elif gold > 0:
			break
	res["gold_ticks"] = gold
	res["parry"] = Kit.has(&"parry")


func _shrine() -> void:
	Events.enemy_died.emit(null, Vector2(1300.0, 300.0), 3)
	_put(Vector2(ForestLevel.SHRINE_X - 90.0, 320.0))
	await _w(10)
	await _snap("shrine_before")
	_hold(&"move_right", true)
	await _w(30)
	_hold(&"move_right", false)
	await _w(10)
	await _snap("shrine_after")
	res["tab"] = Kit.has(&"tab")


## A running jump right from `from` (feet), optionally a dash `dash_at` ticks after the jump; returns where he is once he stands (or fell).
var cross: Dictionary = {}  ## the last leap: his feet y as he passed watch_x (the top of a ledge must be >= this to land on it)
var watch_x: float = -1.0
var brake_x: float = 1.0e9  ## past this x (after the dash) he lets go of right and holds left: a player steering onto a ledge


func _leap(from: Vector2, run_f: int, dash_at: int) -> Vector2:
	cross = {}
	_put(from)
	await _w(6)
	_hold(&"move_right", true)
	await _w(run_f)
	_hold(&"jump", true)
	for i: int in 90:
		await _w(1)
		if i == 14:
			_hold(&"jump", false)
		if dash_at >= 0 and i == dash_at:
			_hold(&"dash", true)
		if dash_at >= 0 and i == dash_at + 3:
			_hold(&"dash", false)
		var hp: Vector2 = r.hero.global_position
		if watch_x > 0.0 and not cross.has("y") and hp.x >= watch_x:
			cross["y"] = hp.y
			cross["tick"] = i
		if hp.x >= brake_x and (dash_at < 0 or i > dash_at + 3):
			_hold(&"move_right", false)
			_hold(&"move_left", true)
		if i > 10 and r.hero.is_on_floor():
			break
	_release_all()
	await _w(4)
	return r.hero.global_position


func _secret() -> void:
	_put(Vector2(2150.0, 320.0))
	await _w(30)
	await _snap("secret_seen")
	Kit.unlock(&"dash")
	watch_x = ForestLevel.SNAG_X + 4.0
	var a: Vector2 = await _leap(Vector2(2244.0, 40.0), 14, -1)
	res["secret_no_dash"] = [a.x, a.y, cross.get("y", -1)]
	brake_x = ForestLevel.SNAG_X + 20.0
	var b: Vector2 = await _leap(Vector2(2244.0, 40.0), 14, 12)
	res["secret_dash"] = [b.x, b.y, cross.get("y", -1)]
	brake_x = 1.0e9
	watch_x = -1.0
	res["secret_taken"] = r.level.secret_taken
	await _snap("secret_landed")


func _pit() -> void:
	var a: Vector2 = await _leap(Vector2(2470.0, 320.0), 34, -1)
	res["pit_no_dash"] = [a.x, a.y]
	await _w(60)
	var b: Vector2 = await _leap(Vector2(2470.0, 320.0), 34, 10)
	res["pit_dash"] = [b.x, b.y]
	_put(Vector2(2560.0, 320.0))
	await _w(20)
	await _snap("pit")


## The falling leaves' cost on a busy screen (the pit, the Crow, the Mawroot): mean GPU + CPU render ms over 120 frames, leaves on vs off.
func _cost() -> void:
	_put(Vector2(2700.0, 320.0))
	var vp: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var out: Dictionary = {}
	for on: bool in [true, false, true]:
		for n: Node in r.get_children():
			if n is FallingLeaves:
				(n as FallingLeaves).strip.visible = on
		await _w(30)
		var g: float = 0.0
		var c: float = 0.0
		for i: int in 120:
			await get_tree().process_frame
			g += RenderingServer.viewport_get_measured_render_time_gpu(vp)
			c += RenderingServer.viewport_get_measured_render_time_cpu(vp)
		out["on" if on else "off"] = [snappedf(g / 120.0, 0.001), snappedf(c / 120.0, 0.001)]
	res["leaves_ms_gpu_cpu"] = out
