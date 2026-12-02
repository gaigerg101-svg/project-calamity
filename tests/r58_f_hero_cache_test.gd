extends GdUnitTestSuite
## Run 58 F (lane F item 1, the lead's conditions at 10:17): the hero's build at a room's cut, cached. A hero built FRESH (no cache) and a hero
## built FROM THE CACHE (a second hero of the same run) wear the same body: every animation's name, frame count, speed, loop and every frame's
## texture (sheet path and region) on the body and the legs, and the same tables (clips, tick maps, sword keys, layer rows, moves).
## TuningData.derive() hands back the same numbers from its memo as a fresh derive. And the cache really serves the second hero.

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _heroes: Array[Hero] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	HeroPLVisual.r58f_forget()
	HeroPLVisual.r58f_cache_on = true
	TuningData.r58f_forget()


func after_test() -> void:
	for h: Hero in _heroes:
		if is_instance_valid(h):
			MoveKit.drop(h)
	_heroes.clear()
	HeroPLVisual.r58f_cache_on = true
	HeroPLVisual.r58f_forget()
	TuningData.r58f_forget()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _hero() -> Hero:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	var h: Hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y - 30.0), "crisp")
	_heroes.append(h)
	return h


## Every animation of a SpriteFrames as text: name, count, speed, loop, then each frame's sheet path and region and duration.
static func dump(sf: SpriteFrames) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if sf == null:
		out.append("<none>")
		return out
	var names: Array[StringName] = []
	for n: StringName in sf.get_animation_names():
		names.append(n)
	names.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	for an: StringName in names:
		out.append("%s n=%d speed=%s loop=%s" % [an, sf.get_frame_count(an), sf.get_animation_speed(an), sf.get_animation_loop(an)])
		for i: int in sf.get_frame_count(an):
			var t: Texture2D = sf.get_frame_texture(an, i)
			var at: AtlasTexture = t as AtlasTexture
			out.append("  %d %s %s d=%s" % [i, at.atlas.resource_path if at != null else (t.resource_path if t != null else "null"), str(at.region) if at != null else "", sf.get_frame_duration(an, i)])
	return out


func _children(h: Hero) -> Array:
	var out: Array = []
	for c: Node in h.get_children():
		out.append("%s:%s" % [c.name, c.get_class()])
	return out


func _tables(v: HeroPLVisual) -> String:
	return var_to_str([v._clips, v._anims, v._sword_keys, v._layer_rows, v._lclips, v._act_tips, v._acts, v.meta])


func test_a_second_hero_wears_the_same_frames_from_the_cache_as_a_fresh_build() -> void:
	HeroPLVisual.r58f_cache_on = false
	var fresh: HeroPLVisual = _hero().visual as HeroPLVisual
	assert_object(fresh).is_not_null()
	var body_fresh: PackedStringArray = dump(fresh.sprite.sprite_frames)
	var legs_fresh: PackedStringArray = dump(fresh.legs.sprite_frames if fresh.legs != null else null)
	var tables_fresh: String = _tables(fresh)
	assert_int(body_fresh.size()).is_greater(500)  # the real body: hundreds of drawings
	HeroPLVisual.r58f_cache_on = true
	var first: HeroPLVisual = _hero().visual as HeroPLVisual  # builds and keeps
	assert_int(HeroPLVisual._r58f_hits).is_equal(0)
	var second: HeroPLVisual = _hero().visual as HeroPLVisual  # from the cache
	assert_int(HeroPLVisual._r58f_hits).is_equal(1)
	for v: HeroPLVisual in [first, second]:
		assert_array(Array(dump(v.sprite.sprite_frames))).is_equal(Array(body_fresh))
		assert_array(Array(dump(v.legs.sprite_frames if v.legs != null else null))).is_equal(Array(legs_fresh))
		assert_str(_tables(v)).is_equal(tables_fresh)
	assert_object(second.legs).is_not_null()
	assert_str(String(second.legs.name)).is_equal("BodyLegs")
	assert_array(_children(second.hero)).is_equal(_children(fresh.hero))  # the hero's nodes in the same order (the legs behind the body, as _build_layers puts them)


func test_each_hero_gets_its_own_tables() -> void:
	var a: HeroPLVisual = _hero().visual as HeroPLVisual
	var b: HeroPLVisual = _hero().visual as HeroPLVisual
	(b._acts as Dictionary)["r58f_probe"] = {}
	assert_bool((a._acts as Dictionary).has("r58f_probe")).is_false()
	assert_bool((HeroPLVisual._r58f_bundle["acts"] as Dictionary).has("r58f_probe")).is_false()


func test_derive_from_the_memo_gives_the_same_numbers_as_a_fresh_derive() -> void:
	for id: String in Hero.PRESETS:
		var res: TuningData = load(Hero.PRESET_DIR + id + ".tres") as TuningData
		var a: TuningData = res.duplicate() as TuningData
		a.derive_fresh()
		var b: TuningData = res.duplicate() as TuningData
		b.derive()  # kept
		var c: TuningData = res.duplicate() as TuningData
		c.derive()  # from the memo
		var sa: Dictionary = (a.derived_summary() as Dictionary)
		assert_str(var_to_str(b.derived_summary())).is_equal(var_to_str(sa))
		assert_str(var_to_str(c.derived_summary())).is_equal(var_to_str(sa))
		assert_str(c._r58f_key()).is_equal(a._r58f_key())  # every value, derived or not, the same
