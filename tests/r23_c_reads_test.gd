extends GdUnitTestSuite
## Run 23 lane C (leftover 1): two reads without text, from the drawings each type already has.
##   * the Lens Warden's open side: with the hero on the side its pavise does NOT cover, it stands up out of its crouch (the aim clip's half-raised
##     drawings 1 and 2, trading every 8 ticks: caught in the open) instead of hunching behind a shield that is behind it; on the covered side it
##     crouches as before.
##   * the Gilt Duelist's guard: standing between strings (its front guarded: a blow does 25 %) it holds its blade en garde (the thrust row's
##     drawings 0 and 1, trading every 8 ticks) instead of the plain idle loop, so the guard reads as a pose and the thrust / tell / stagger as its
##     open moments.

const ROOM: String = "res://rooms/trials/trials_room.tscn"

var _room: TrialsRoom


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	GameState.reset()
	Trials.active = false
	Trials.room_index = 1
	Trials.run_no = 0


func after_test() -> void:
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null
	Trials.active = false
	Trials.room_index = -1
	HeroHud.enabled = true
	F2Tunables.end_test()


func _load() -> void:
	_room = (load(ROOM) as PackedScene).instantiate() as TrialsRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	_room.wave = 99
	_room.hero.invulnerable = true
	await get_tree().physics_frame


## The textures the body showed over `n` ticks while the hero stands at x.
func _shown(e: IchorEnemy, hero_x: float, n: int) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	for _i: int in n:
		_room.hero.global_position.x = hero_x
		await get_tree().physics_frame
		if e.state == &"idle" and not out.has(e.body_sprite.texture):
			out.append(e.body_sprite.texture)
	return out


func test_the_warden_stands_up_on_its_open_side() -> void:
	await _load()
	var hx: float = 300.0
	var w: LensWarden = _room.spawn(&"lens_warden", hx + 200.0) as LensWarden
	w.cooldown_f = 9999  # never fires: only its stance is read
	for _i: int in 40:  # it plants its pavise toward him (the right side faces him: cover_side -1)
		_room.hero.global_position.x = hx
		await get_tree().physics_frame
	assert_int(w.cover_side).is_not_equal(0)
	var covered: Array[Texture2D] = await _shown(w, hx, 60)
	var open_x: float = w.global_position.x + float(-w.cover_side) * 120.0
	var open: Array[Texture2D] = await _shown(w, open_x, 60)
	var art: EnemyArt = w.art
	print("R23C READ warden: covered side %d drawings, open side %d drawings" % [covered.size(), open.size()])
	assert_bool(covered.has(art.tex(&"crouch", 0)) or covered.has(art.tex(&"crouch", 1))).override_failure_message("on the covered side it should crouch").is_true()
	assert_bool(open.has(art.tex(&"aim", 1)) and open.has(art.tex(&"aim", 2))).override_failure_message("on its open side it should stand half-raised (aim 1 / 2)").is_true()
	for t: Texture2D in open:
		assert_bool(t == art.tex(&"crouch", 0) or t == art.tex(&"crouch", 1) or t == art.tex(&"crouch", 2) or t == art.tex(&"crouch", 3)).override_failure_message("it crouched on its open side").is_false()


func test_the_duelist_holds_its_guard_en_garde() -> void:
	await _load()
	var hx: float = 300.0
	var d: GiltDuelist = _room.spawn(&"gilt_duelist", hx + 52.0) as GiltDuelist
	d.speed_px_s = 0.0
	d.cooldown_f = 9999  # it stands in its guard, never thrusts
	for _i: int in 30:
		_room.hero.global_position.x = hx
		await get_tree().physics_frame
	var seen: Array[Texture2D] = await _shown(d, hx, 60)
	print("R23C READ duelist guard: %d drawings" % seen.size())
	assert_bool(seen.has(d.art.tex(&"thrust", 0)) and seen.has(d.art.tex(&"thrust", 1))).override_failure_message("its guard should show the thrust row's 0 / 1 (en garde)").is_true()


## i23c (the critic: "the band is only about 25 px tall, his head and shoulders sit on the dark wall above it"): the Gallery's lit wainscot
## stands behind his whole body: every row from 56 px above the floor down to the skirting reads a calm, lighter step (mean luminance
## >= 28 of 255; the dark wall above it reads ~18-23).
func test_the_gallery_band_sits_behind_his_whole_body() -> void:
	var img: Image = (load("res://art/arenas/trials/gallery/far.png") as Texture2D).get_image()
	var floor_y: int = 320
	for y: int in range(floor_y - 56, floor_y - 9):
		var s: float = 0.0
		var n: int = 0
		for x: int in range(0, img.get_width(), 2):
			var c: Color = img.get_pixel(x, y)
			if c.a > 0.5:
				s += (0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b) * 255.0
				n += 1
		assert_float(s / maxf(1.0, float(n))).override_failure_message("row %d (%d px above the floor) is dark wall" % [y, floor_y - y]).is_greater_equal(28.0)


## i23c (the critic, 0040_trials_room3: "the Ox and Hound are flat solid red over the whole body, it hides the drawing"): a region tell paint
## is a rim and a sparse dither, so during the warning most of the body's own pixels still show, and the warning is still loud (a real share
## painted). Both tells are the dodge red, never gold.
func test_the_dodge_paint_lets_the_drawing_read() -> void:
	for pair: Array in [[&"ox_carrier", &"rear"], [&"bloat_hound", &"tell"]]:
		var id: StringName = pair[0] as StringName
		var clip_n: StringName = pair[1] as StringName
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/enemies/%s.json" % id)) as Dictionary
		var tp: Dictionary = d.get("tell_paint", {})
		assert_bool(tp.is_empty()).is_false()
		for atk: Variant in (d.get("attacks", {}) as Dictionary).values():
			assert_str(String((atk as Dictionary).get("tell", "red"))).is_not_equal("gold")
		var art: EnemyArt = EnemyArt.get_for(id, Color.WHITE)
		for i: int in art.frame_count(clip_n):
			var body: Image = (art.tex(clip_n, i) as ImageTexture).get_image()
			var mask: Image = (art.paint_mask(clip_n, i, tp) as ImageTexture).get_image()
			var region: int = 0
			var painted: int = 0
			var r: Array = tp.get("rect", [-999, -999, 999, 999])
			for y: int in body.get_height():
				for x: int in body.get_width():
					var p: Color = body.get_pixel(x, y)
					var lx: int = x - art.anchor.x
					var ly: int = y - art.anchor.y
					if p.a < 0.5 or p.is_equal_approx(EnemyArt.INK) or lx < int(r[0]) or ly < int(r[1]) or lx > int(r[2]) or ly > int(r[3]):
						continue
					region += 1
					if mask.get_pixel(x, y).a > 0.5:
						painted += 1
			if region < 20:
				continue
			var shown: float = 1.0 - float(painted) / float(region)
			assert_float(shown).override_failure_message("%s %s %d: only %.0f%% of the drawing shows under the paint" % [id, clip_n, i, shown * 100.0]).is_greater_equal(0.4)
			assert_float(float(painted) / float(region)).override_failure_message("%s %s %d: the warning is too faint" % [id, clip_n, i]).is_greater_equal(0.15)


## i23c (a capture-free probe, hit-stop excluded: the Pilgrim held each recovery drawing 15 ticks, the Miner 13, the Lancer its coil 15):
## through a whole tell, strike and recovery no drawing is held more than 12 ticks.
func test_no_drawing_holds_through_a_long_recovery() -> void:
	await _load()
	for id: StringName in [&"thrall_lancer", &"warded_pilgrim", &"gullet_miner"]:
		var e: IchorEnemy = _room.spawn(id, _room.hero.global_position.x + 300.0)
		await get_tree().physics_frame
		var d: Dictionary = (e.data.get("attacks", {}) as Dictionary).values()[0] as Dictionary
		e.set_physics_process(false)
		e.atk = d
		for ph: Array in [[&"tell", "clip_tell", "tell_f"], [&"recover", "clip_recover", "recover_f"]]:
			e.set_state(ph[0] as StringName)
			e.clip = StringName(String(d.get(String(ph[1]), "idle")))
			var span: int = maxi(int(d.get(String(ph[2]), 15)), IchorEnemy.MIN_TELL_F)
			var last: int = -1
			var run: int = 0
			var worst: int = 0
			for t: int in span:
				e.clip_t = t
				e.state_f = t
				var i: int = e._frame_index()
				run = run + 1 if i == last else 1
				last = i
				worst = maxi(worst, run)
			assert_int(worst).override_failure_message("%s holds one drawing %d ticks in its %d-tick %s" % [id, worst, span, ph[0]]).is_less_equal(12)


## i23c (lane A, iter_magic_big_live: a white DOTTED ring round a dying enemy, a hard fail): the death burst and the Hound's blast keep
## their solid opening ring (drawings 0-2) and then only the star sparkles: from drawing 3 on, no lone pixel (a dotted line's dots).
func test_the_death_burst_draws_no_dotted_ring() -> void:
	for n: String in ["enemy_burst", "enemy_blast"]:
		var img: Image = (load("res://assets/enemies/fx/%s/%s.png" % [n, n]) as Texture2D).get_image()
		if img.is_compressed():
			img.decompress()
		var lone: int = 0
		for y: int in img.get_height():
			for x: int in range(52 * 3, img.get_width()):
				if img.get_pixel(x, y).a < 0.5:
					continue
				var nb: int = 0
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
					var q: Vector2i = Vector2i(x, y) + d
					if q.x >= 0 and q.y >= 0 and q.x < img.get_width() and q.y < img.get_height() and img.get_pixel(q.x, q.y).a >= 0.5:
						nb += 1
				if nb == 0:
					lone += 1
		assert_int(lone).override_failure_message("%s: %d lone pixels after drawing 2 (a dotted ring)" % [n, lone]).is_equal(0)
		# (the lead: a thin ring round a centre cross reads as a crosshair) drawings 1-2 draw no ring: 17+ px from the flash's centre only a few
		# sparkle pixels (7 now), never a ring (a ring there is 100+ px; it was 170)
		var far: int = 0
		for f: int in [1, 2]:
			for y2: int in img.get_height():
				for x2: int in 52:
					if img.get_pixel(f * 52 + x2, y2).a >= 0.5 and Vector2(float(x2) - 24.5, float(y2) - 10.5).length() >= 16.5:
						far += 1
		assert_int(far).override_failure_message("%s: %d ring pixels in drawings 1-2 (a crosshair)" % [n, far]).is_less_equal(12)
