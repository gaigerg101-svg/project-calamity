extends GdUnitTestSuite
## Run 09 B1 (lane B): sockets and dye regions on every hero drawing (tools/paperdoll/sockets_masks.py) and the paper doll skeleton
## (game/hero/paperdoll/paper_doll.gd, HeroPLVisual.set_gear). Checks the brief's numbers:
##   * every strip the hero draws has a mask of the same size and sockets for every drawing; every socket is an opaque pixel of its drawing;
##   * the boots region is found on 100% of the drawings where the feet show;
##   * a boots dye changes only boots pixels, never above the ankle row, only palette colours, alpha stays 0 / 255;
##   * on the live hero set_gear dyes the body on the same tick, the empty list puts the drawings back, and a socket layer's root sits on its socket (gap 0).

const SOCK_DIR: String = "res://data/anim/hero_pl/sockets/"
const STRIP_DIR: String = "res://assets/approved/hero_pl/"

var _hero: Hero


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	Inventory.reset_to_defaults()
	HeroHud.enabled = false
	Hero.body_new()  # registers HERO BODY NEW; headless suites wear the rig unless they turn the PixelLab body on
	F2Tunables.set_value(&"hero_body_new", true)


func after_test() -> void:
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Loadout.reset_to_defaults()  # Run 09 (lead): every suite that equips gear leaves Loadout and Inventory as it found them
	Inventory.reset_to_defaults()
	Loadout.persist = false
	GameSettings.reset_store()
	HeroHud.enabled = true
	F2Tunables.end_test()


## strip res path -> {cell: Vector2i, drawings: Array, mask: String}
func _strips() -> Dictionary:
	var out: Dictionary = {}
	for f: String in DirAccess.get_files_at(SOCK_DIR):
		if not f.ends_with("_sockets.json"):
			continue
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SOCK_DIR + f)) as Dictionary
		for k: Variant in (d["strips"] as Dictionary).keys():
			var s: Dictionary = (d["strips"] as Dictionary)[k] as Dictionary
			var cell: Array = s.get("cell", d.get("cell_size", [64, 64])) as Array
			var png: String = String(s["mask"]).trim_prefix("masks/")
			out[STRIP_DIR + png] = {"cell": Vector2i(int(cell[0]), int(cell[1])), "drawings": s["drawings"], "mask": STRIP_DIR + "masks/" + png}
	return out


func _img(path: String) -> Image:
	var im: Image = (load(path) as Texture2D).get_image()
	if im.is_compressed():
		im.decompress()
	im.convert(Image.FORMAT_RGBA8)
	return im


func test_every_drawing_has_a_mask_and_its_sockets_sit_on_the_body() -> void:
	var strips: Dictionary = _strips()
	assert_int(strips.size()).is_greater_equal(120)
	var off: Array[String] = []
	var drawings: int = 0
	for p: Variant in strips.keys():
		var e: Dictionary = strips[p] as Dictionary
		assert_bool(ResourceLoader.exists(String(p))).override_failure_message("no strip %s" % p).is_true()
		assert_bool(ResourceLoader.exists(String(e["mask"]))).override_failure_message("no mask for %s" % p).is_true()
		var im: Image = _img(String(p))
		var mk: Image = _img(String(e["mask"]))
		assert_vector(Vector2(mk.get_size())).override_failure_message("mask size of %s" % p).is_equal(Vector2(im.get_size()))
		var cell: Vector2i = e["cell"]
		var dr: Array = e["drawings"] as Array
		assert_int(dr.size()).override_failure_message("drawings of %s" % p).is_equal(im.get_width() / cell.x)
		for d: Variant in dr:
			var row: Dictionary = d as Dictionary
			drawings += 1
			for s: String in ["hand", "hand_back", "back", "head", "foot_l", "foot_r"]:
				if not row.has(s):
					continue
				var q: Array = row[s] as Array
				var x: int = int(row["i"]) * cell.x + int(q[0])
				var y: int = int(q[1])
				if int(q[0]) < 0 or int(q[0]) >= cell.x or y < 0 or y >= cell.y or im.get_pixel(x, y).a8 != 255:
					off.append("%s#%d:%s" % [String(p).get_file(), int(row["i"]), s])
			if String(p).get_file() == "idle.png":
				for s2: String in ["hand", "back", "head", "foot_l", "foot_r"]:
					assert_bool(row.has(s2)).override_failure_message("idle has no %s" % s2).is_true()
	assert_int(drawings).is_greater_equal(800)
	assert_array(off).override_failure_message("sockets off the body: %s" % str(off)).is_empty()


## Every strip the game can draw (any clip JSON in data/anim/hero_pl with a strip: full clips, upper aim strips, layer cuts, the new
## bow clips) must have sockets and a mask of the right size; a new or redrawn clip fails here until the script is re-run.
func test_every_strip_the_game_draws_has_sockets_and_a_mask() -> void:
	var clip_dir: String = "res://data/anim/hero_pl/"
	var strips: Dictionary = _strips()
	var want: Array[String] = []
	for f: String in DirAccess.get_files_at(clip_dir):
		if not f.ends_with(".json") or ["layers.json", "upper_clips.json", "sword.json"].has(f):
			continue
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(clip_dir + f))
		if not d is Dictionary or not (d as Dictionary).has("cell") or not (d as Dictionary).has("anchor"):
			continue
		var info: Dictionary = d as Dictionary
		if info.has("dirs"):
			for k: Variant in (info["dirs"] as Dictionary).keys():
				want.append(STRIP_DIR + String((info["dirs"] as Dictionary)[k]))
		elif info.has("holds"):
			want.append(STRIP_DIR + f.get_basename() + ".png")
	var lay: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string(clip_dir + "layers.json")) as Dictionary).get("clips", {}) as Dictionary
	for k: Variant in lay.keys():
		want.append(STRIP_DIR + "layers/%s.png" % String(k))
	var missing: Array[String] = []
	var stale: Array[String] = []
	for p: String in want:
		if not ResourceLoader.exists(p):
			continue  # a JSON without its strip is the clip's own problem (HeroPLVisual skips it)
		if not strips.has(p):
			missing.append(p.trim_prefix(STRIP_DIR))
			continue
		var e: Dictionary = strips[p] as Dictionary
		var w: int = (load(p) as Texture2D).get_width()
		if (e["drawings"] as Array).size() != w / (e["cell"] as Vector2i).x:
			stale.append(p.trim_prefix(STRIP_DIR))
	assert_int(want.size()).is_greater_equal(120)
	assert_array(missing).override_failure_message("these strips have no sockets / region mask: %s. Run: python tools/paperdoll/sockets_masks.py (then the Godot import) and commit data/anim/hero_pl/sockets/ + assets/approved/hero_pl/masks/" % str(missing)).is_empty()
	assert_array(stale).override_failure_message("these strips changed since their sockets were made (drawing count differs): %s. Run: python tools/paperdoll/sockets_masks.py" % str(stale)).is_empty()


func test_boots_are_found_on_every_drawing_where_the_feet_show() -> void:
	var feet: int = 0
	var found: int = 0
	var missing: Array[String] = []
	var strips: Dictionary = _strips()
	for p: Variant in strips.keys():
		for d: Variant in (strips[p] as Dictionary)["drawings"] as Array:
			var row: Dictionary = d as Dictionary
			if not bool(row.get("feet_show", false)):
				continue
			feet += 1
			if int(row.get("boots_px", 0)) > 0:
				found += 1
			else:
				missing.append("%s#%d" % [String(p).get_file(), int(row["i"])])
	assert_int(feet).is_greater_equal(600)
	assert_array(missing).override_failure_message("no boots on %s" % str(missing)).is_empty()
	assert_int(found).is_equal(feet)


func test_a_boots_dye_changes_only_boot_pixels_below_the_ankle_with_palette_colours() -> void:
	var red: Array[Color] = PaperDoll.ramp("ferrum")
	assert_int(red.size()).is_greater(0)
	var strips: Dictionary = _strips()
	for key: String in ["idle.png", "run_start.png", "sword_hit1_run.png", "layers/run_legs.png", "jump_fall.png"]:
		var p: String = STRIP_DIR + key
		var e: Dictionary = strips[p] as Dictionary
		var im: Image = _img(p)
		var mk: Image = _img(String(e["mask"]))
		var out: Image = PaperDoll.dye_image(im, mk, {"boots": "ferrum"}, {"boots": "sole"})
		var cell: Vector2i = e["cell"]
		var changed: int = 0
		for d: Variant in e["drawings"] as Array:
			var row: Dictionary = d as Dictionary
			var ankle: int = int(row.get("ankle_y", 0))
			for y: int in cell.y:
				for x: int in cell.x:
					var gx: int = int(row["i"]) * cell.x + x
					var a: Color = im.get_pixel(gx, y)
					var b: Color = out.get_pixel(gx, y)
					assert_int(b.a8).is_equal(a.a8)
					if a.r8 == b.r8 and a.g8 == b.g8 and a.b8 == b.b8:
						continue
					changed += 1
					assert_bool(bool(row.get("feet_show", false))).override_failure_message("%s#%d dyed without feet" % [key, int(row["i"])]).is_true()
					assert_int(y).override_failure_message("%s#%d red above the ankle at %d,%d" % [key, int(row["i"]), x, y]).is_greater_equal(ankle)
					var on_ramp: bool = false
					for c: Color in red:
						if c.r8 == b.r8 and c.g8 == b.g8 and c.b8 == b.b8:
							on_ramp = true
					assert_bool(on_ramp).override_failure_message("off-ramp colour %s" % b.to_html(false)).is_true()
		assert_int(changed).override_failure_message("%s: nothing dyed" % key).is_greater(20)


func test_set_gear_dyes_the_live_hero_and_comes_off_again() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await get_tree().physics_frame
	assert_bool(_hero.visual is HeroPLVisual).override_failure_message("the hero wears the PixelLab body").is_true()
	var v: HeroPLVisual = _hero.visual as HeroPLVisual
	var at: AtlasTexture = v.sprite.sprite_frames.get_frame_texture(&"idle", 0) as AtlasTexture
	var before: Texture2D = at.atlas
	v.set_gear([{"id": "test_boots", "tier": 1, "dye": {"boots": "ferrum"}, "glow": {}}])
	assert_object(at.atlas).is_not_same(before)  # the same tick: the body's frames already show the dyed strip
	assert_str(String((v.gear_debug()["dyes"] as Dictionary).get("boots", ""))).is_equal("ferrum")
	var img: Image = at.atlas.get_image()
	img.convert(Image.FORMAT_RGBA8)
	var reds: int = 0
	var red: Array[Color] = PaperDoll.ramp("ferrum")
	for y: int in 64:
		for x: int in 64:
			var c: Color = img.get_pixel(x, y)
			for r: Color in red:
				if c.a8 == 255 and c.r8 == r.r8 and c.g8 == r.g8 and c.b8 == r.b8:
					reds += 1
	assert_int(reds).is_greater(20)
	v.set_gear([])
	assert_object(at.atlas).is_same(before)
	assert_dict(v.gear_debug()["dyes"] as Dictionary).is_empty()


func test_the_hero_wears_what_inventory_says() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await get_tree().physics_frame
	assert_bool(_hero.visual is HeroPLVisual).is_true()
	Loadout.test_mode = true  # free (reset_to_defaults in after_test puts it back)
	assert_bool(Inventory.buy(&"ember_greaves") or Inventory.owns(&"ember_greaves")).is_true()
	assert_bool(Inventory.equip(&"ember_greaves")).is_true()
	assert_str(String((_hero.visual.gear_debug()["dyes"] as Dictionary).get("boots", ""))).is_equal("soul_ink")  # Run 22 A (RETIRE_LIST R22-A3): the Ember Greaves are dyed off gold
	Inventory.unequip(&"boots")
	assert_dict(_hero.visual.gear_debug()["dyes"] as Dictionary).is_empty()


func test_sockets_follow_the_drawing_on_screen_and_flip_with_facing() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await get_tree().physics_frame
	assert_bool(_hero.visual is HeroPLVisual).is_true()
	var v: HeroPLVisual = _hero.visual as HeroPLVisual
	var r: Vector2 = v.gear_socket(&"back")
	var f: Vector2 = v.gear_socket(&"foot_r")
	assert_bool(r != Vector2.INF and f != Vector2.INF).is_true()
	assert_float(r.y).is_less(f.y - 20.0)  # the back is well above the boots
	assert_float(absf(f.y)).is_less_equal(2.0)  # the front boot's sole is on the floor line (the hero's origin)
	_hero.facing = -1
	await get_tree().physics_frame
	await get_tree().process_frame
	var r2: Vector2 = v.gear_socket(&"back")
	assert_float(signf(r.x) * signf(r2.x)).override_failure_message("back %s then %s" % [r, r2]).is_less_equal(0.0)
