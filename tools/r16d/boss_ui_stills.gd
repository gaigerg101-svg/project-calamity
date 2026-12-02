extends Node
## Run 16 lane D: stills of the boss presence UI and the death lid at 1x. Windowed:
##   python tools/godot_slot.py --timeout 400 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r16d/boss_ui_stills.tscn
## Part A (a plain dark stage and a stand-in boss, so every state is reached on purpose): the bar at 100 / 60 / 30 % with its marks (one of
## them blinking), the name card through its life, the lid shutting and opening.
## Part B (the real finale from its entry scene): the entry scene's name card as this class paints it, the bar over the fight, and the lid
## over the real room (the signal is sent by hand here: lane A's own death is not played by this tool).
## Writes proofs/r16/d/boss_ui/<name>.png and index.json. Never saves GG's files.

const OUT: String = "res://proofs/r16/d/boss_ui/"

var _index: Array = []


class Dummy:
	extends Node
	var health: Health = Health.new()
	var started: bool = true
	var state: StringName = &"fight"
	var phase: int = 1


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	HeroHud.card_seen = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	await _part_a()
	await _part_b()
	var f: FileAccess = FileAccess.open(ProjectSettings.globalize_path(OUT + "index.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(_index, " "))
	f.close()
	get_tree().quit(0)


func _ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _part_a() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	add_child(layer)
	var bg: ColorRect = ColorRect.new()
	bg.color = Color("2e2742")
	bg.size = Vector2(640, 360)
	layer.add_child(bg)
	var sky: ColorRect = ColorRect.new()  # a pale band, so the card and the bar are seen on a bright ground too
	sky.color = Color("b5b4d0")
	sky.position = Vector2(320, 0)
	sky.size = Vector2(320, 360)
	layer.add_child(sky)
	var boss: Dummy = Dummy.new()
	boss.health.max_hp = 200
	boss.health.hp = 200
	boss.add_child(boss.health)
	layer.add_child(boss)
	var bar: BossBar = BossBar.new()
	bar.boss = boss
	bar.title = "DESIRE"
	bar.notch = 0.0
	bar.card_f = 1 << 20
	layer.add_child(bar)
	await _ticks(4)
	Events.boss_stage_changed.emit(boss, &"chamber", 0)
	Events.boss_intro.emit(boss, "DESIRE")
	for t: int in [3, 8, 14, 20, 40]:
		while bar.name_card.age < t and bar.name_card.age >= 0:
			await _ticks(1)
		await _save("a_card_%03d" % t)
	await _ticks(100)
	await _save("a_card_141")
	await _ticks(5)
	await _save("a_card_146")
	await _ticks(12)
	boss.health.hp = 124
	await _ticks(2)
	Events.boss_stage_changed.emit(boss, &"chamber", 1)
	await _ticks(2)
	await _save("a_bar_62_mark_blinks")
	await _ticks(60)
	await _save("a_bar_62")
	boss.health.hp = 60
	Events.boss_stage_changed.emit(boss, &"chamber", 2)
	await _ticks(70)
	await _save("a_bar_30")
	Events.finale_retry.emit(&"chamber", false)
	for t2: int in [7, 10, 13, 16, 19, 23, 40]:
		while bar.lid.f < t2:
			await _ticks(1)
		await _save("a_lid_shut_%02d" % t2)
	Events.finale_retry.emit(&"chamber", true)
	for t3: int in [2, 5, 8, 11, 14]:
		while bar.lid.f < t3 and bar.lid.mode == &"open":
			await _ticks(1)
		await _save("a_lid_open_%02d" % t3)
	remove_child(layer)
	layer.queue_free()
	await _ticks(2)


func _part_b() -> void:
	Beats.reset_for_test()
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	var room: Node = (load("res://rooms/finale/finale.tscn") as PackedScene).instantiate()
	room.name = "World"
	add_child(room)
	var card_shots: Array[int] = [8, 16, 40, 100]
	var bar_shot: bool = false
	var fight_at: int = -1
	for t: int in 2400:
		await get_tree().physics_frame
		var ov: BeatOverlay = Beats.overlay
		if ov.card_f > 0 and not card_shots.is_empty():
			var age: int = int(ov._card.age)
			if age >= card_shots[0]:
				await _save("b_entry_card_%03d" % card_shots[0])
				card_shots.pop_front()
		var bar: BossBar = room.get("bar") as BossBar
		if bar != null and bar.visible and not Beats.is_playing() and fight_at < 0:
			fight_at = t
		if fight_at >= 0 and t == fight_at + 40 and not bar_shot:
			bar_shot = true
			await _save("b_bar_fight")
			Events.finale_retry.emit(&"chamber", false)  # the look only: sent by hand
			for t2: int in [8, 14, 20, 34]:
				while bar.lid.f < t2:
					await get_tree().physics_frame
				await _save("b_lid_shut_%02d" % t2)
			Events.finale_retry.emit(&"chamber", true)
			for t3: int in [5, 8, 11]:
				while bar.lid.f < t3 and bar.lid.mode == &"open":
					await get_tree().physics_frame
				await _save("b_lid_open_%02d" % t3)
			break
	print("[r16d-bossui] part B: fight at tick %d, entry card shots left %s, card paints %d" % [fight_at, card_shots, BossNameCard.paints])
	_index.append({"file": "", "part_b_fight_at": fight_at, "entry_card_shots_missed": card_shots, "paints": BossNameCard.paints})


func _to_srgb(src: Image) -> Image:
	var out: Image = Image.create(src.get_width(), src.get_height(), false, Image.FORMAT_RGBA8)
	for y: int in src.get_height():
		for x: int in src.get_width():
			var c: Color = src.get_pixel(x, y).linear_to_srgb()
			c.a = 1.0
			out.set_pixel(x, y, c)
	return out


func _save(file: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img.get_format() != Image.FORMAT_RGBA8 and img.get_format() != Image.FORMAT_RGB8:
		img = _to_srgb(img)
	img.save_png(ProjectSettings.globalize_path(OUT + file + ".png"))
	_index.append({"file": file + ".png"})
	print("[r16d-bossui] %s" % file)
