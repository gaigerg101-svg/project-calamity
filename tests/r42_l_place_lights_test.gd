extends GdUnitTestSuite
## Run 42 lane L (docs/goal42/ITER_L.md, F2 LIGHT > R42 PLACE LIGHTS): the light of a place from its data file (data/light_<place>.json).
## ON: the Wasteland's vents and rest lamps (nodes in groups hot_vent / wl_lantern) each carry flat banded lights that reach the PICTURES only (ROOM_MASK 8:
## never the hero's body), a vent's light follows its dormant / tell / blow state in flat steps, the Snow's lantern rows get a ground pool, and his near edge
## takes the nearest lit source's colour as a 1 px rim in 3 steps (never a fill) that goes back to the room's key when he walks away. OFF: nothing is added.
## Pins go after F2Tunables.clear_for_test(); the suite frees its rooms and restores every static it sets.

const WASTELAND: String = "res://rooms/wasteland/place41.tscn"
const SNOW_TRAIL: String = "res://rooms/snow/trail.tscn"
const FOREST: String = "res://rooms/forest/forest.tscn"
const ALLOWED_SHAPES: Array[String] = ["round", "ellipse", "strip", "shaft", "plume", "cone", "pool"]
const ALLOWED_MODES: Array[String] = ["steady", "fire", "pulse", "lamp", "vent"]

var _room: Node2D = null
var _spawn_was: bool = true
var _ridden_was: bool = false
var _entry_was: Vector2 = Vector2.INF
var _snow_entry_was: Vector2 = Vector2.INF
var _handler_was: Callable = Callable()


func before_test() -> void:
	F2Tunables.clear_for_test()
	PlaceLights.register_f2()
	HeroHud.enabled = false
	GameState.reset()
	Kit.force_active = 1
	Kit.reset_story()
	PlaceLights.override = {}
	_spawn_was = WastelandChunk.spawn_on
	_ridden_was = HotVent.ridden_once
	_entry_was = WastelandRoom.entry
	_snow_entry_was = SnowRoom.entry
	_handler_was = WastelandRoom.scene_handler
	WastelandChunk.spawn_on = false
	HotVent.ridden_once = true
	WastelandRoom.scene_handler = func(_p: String) -> void: pass
	for n: Node in get_tree().root.get_children():
		if n is WastelandRoom or n is SnowRoom or n is ForestRoom:
			n.free()


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	if get_tree().current_scene != null and not is_instance_valid(get_tree().current_scene):
		get_tree().current_scene = null
	WastelandChunk.spawn_on = _spawn_was
	HotVent.ridden_once = _ridden_was
	WastelandRoom.entry = _entry_was
	SnowRoom.entry = _snow_entry_was
	WastelandRoom.scene_handler = _handler_was
	PlaceLights.override = {}
	Kit.force_active = -1
	Kit.leave()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## The lights are made by a budgeted queue (a few a tick): wait until it is empty (at most 400 ticks).
func _settle() -> void:
	var pl: PlaceLights = PlaceLights.of(get_tree())
	var n: int = 0
	while pl != null and not pl._work.is_empty() and n < 400:
		await get_tree().physics_frame
		n += 1


func _load(path: String) -> void:
	_room = (load(path) as PackedScene).instantiate() as Node2D
	get_tree().root.add_child(_room)
	await _wait(4)


func _hero() -> Hero:
	return _room.get(&"hero") as Hero


func test_the_data_files_keep_the_locks() -> void:
	for place: String in ["wasteland", "snow", "forest"]:
		var d: Dictionary = PlaceLights.data(place)
		assert_bool(d.is_empty()).override_failure_message("data/light_%s.json exists and parses" % place).is_false()
		var kinds: Dictionary = d.get("kinds", {}) as Dictionary
		assert_int(kinds.size()).override_failure_message("%s has kinds" % place).is_greater(0)
		for k: Variant in kinds.keys():
			var kd: Dictionary = kinds[k] as Dictionary
			var col: Color = Color(str(kd.get("colour", "cf9d68")))
			assert_bool(col.is_equal_approx(Color("ffc934")) or col.is_equal_approx(Color("fff08a"))).override_failure_message("%s/%s: gold means parry only" % [place, k]).is_false()
			assert_bool(col.r > 0.9 and col.b > 0.3 and col.g < 0.35).override_failure_message("%s/%s: the danger colour is not a world light" % [place, k]).is_false()
			assert_bool(ALLOWED_MODES.has(String(kd.get("mode", "steady")))).override_failure_message("%s/%s: a known flat-step mode" % [place, k]).is_true()
			for pv: Variant in (kd.get("parts", []) as Array):
				var part: Dictionary = pv as Dictionary
				assert_bool(ALLOWED_SHAPES.has(String(part.get("shape", "round")))).override_failure_message("%s/%s: a known banded shape" % [place, k]).is_true()
			if kd.has("rim"):
				assert_float(float((kd["rim"] as Dictionary).get("reach", 0.0))).override_failure_message("%s/%s: a rim has a reach" % [place, k]).is_greater(0.0)
		for av: Variant in (d.get("auto", []) as Array):
			assert_bool(kinds.has(String((av as Dictionary).get("kind", "")))).override_failure_message("%s: every auto row names a kind" % place).is_true()


func test_a_vent_follows_its_state_in_flat_steps() -> void:
	var pl: PlaceLights = PlaceLights.new()
	pl.cfg = CombatConfig.section(PlaceLights.SECTION)
	var v: HotVent = HotVent.new()
	v.period = 270
	v.blow = 110
	v.tell = 30
	v.clock_override = 150  # dormant
	var dormant: float = pl._vent_k(v)
	v.clock_override = 245  # the first third of the tell
	var tell1: float = pl._vent_k(v)
	v.clock_override = 268  # the last third
	var tell3: float = pl._vent_k(v)
	v.clock_override = 10  # blowing
	var blow: float = pl._vent_k(v)
	v.free()
	pl.free()
	assert_float(dormant).override_failure_message("a dormant vent is a cold ember").is_less(tell1)
	assert_float(tell1).override_failure_message("the tell warms in steps").is_less(tell3)
	assert_float(tell3).override_failure_message("the tell stays under the blow").is_less(blow + 0.001)
	assert_float(blow).override_failure_message("a blowing vent is at full (or one flat step under it)").is_between(0.85, 1.001)


func test_wasteland_vents_and_lamps_light_the_pictures_only() -> void:
	F2Tunables.set_value(PlaceLights.ROW, true)
	WastelandRoom.entry = Vector2(1770.0, 440.0)
	await _load(WASTELAND)
	await _wait(90)
	var pl: PlaceLights = PlaceLights.of(get_tree())
	assert_object(pl).override_failure_message("the place's light is built").is_not_null()
	var kinds: Dictionary = {}
	for lv: Variant in pl.lights:
		if not is_instance_valid(lv):
			continue
		var l: PointLight2D = lv as PointLight2D
		kinds[String(l.get_meta(&"kind", ""))] = true
		assert_int(l.range_item_cull_mask).override_failure_message("a place light reaches the pictures only (ROOM_MASK)").is_equal(PlaceLights.ROOM_MASK)
		assert_int(l.range_item_cull_mask & 1).override_failure_message("never the hero's or an enemy's layer").is_equal(0)
	assert_bool(kinds.has("vent")).override_failure_message("the trench's vent has its light").is_true()
	assert_int(_hero().light_mask & PlaceLights.ROOM_MASK).override_failure_message("the hero is not on the pictures' layer").is_equal(0)


func test_his_near_edge_turns_to_a_lit_source_and_back() -> void:
	F2Tunables.set_value(PlaceLights.ROW, true)
	WastelandRoom.entry = Vector2(1770.0, 440.0)
	await _load(WASTELAND)
	await _wait(90)
	var pl: PlaceLights = PlaceLights.of(get_tree())
	var h: Hero = _hero()
	assert_str(pl.rim_kind).override_failure_message("standing in the vent's reach, the nearest lit source is the vent").is_equal("vent")
	assert_float(pl.rim_step).override_failure_message("a 1 px rim in one of three steps, never a fill").is_between(0.3, 1.001)
	assert_bool(pl.rig != null and pl.rig.hero_mat != null).is_true()
	var cr: Color = pl.rig.hero_mat.get_shader_parameter(&"rim_color") as Color
	assert_bool(cr.r > cr.b).override_failure_message("a vent's rim is warm amber").is_true()
	h.global_position = Vector2(900.0, 320.0)
	h.velocity = Vector2.ZERO
	await _wait(8)
	assert_float(pl.rim_step).override_failure_message("far from every source the rim goes back to the room's key").is_equal(0.0)


func test_off_adds_nothing() -> void:
	F2Tunables.set_value(PlaceLights.ROW, false)
	F2Tunables.set_value(PlaceLights.GLOW_ROW, false)
	WastelandRoom.entry = Vector2(1770.0, 440.0)
	await _load(WASTELAND)
	await _wait(30)
	assert_object(PlaceLights.of(get_tree())).override_failure_message("both rows OFF = Run 41: no place light node").is_null()
	assert_float(PostGrade.tune_gain).override_failure_message("the glow numbers are Run 41's").is_equal(1.0)


func test_glow_tune_lights_the_fortress_windows_and_resets_on_exit() -> void:
	F2Tunables.set_value(PlaceLights.ROW, false)  # the glow row works by itself
	F2Tunables.set_value(PlaceLights.GLOW_ROW, true)
	WastelandRoom.entry = Vector2(1770.0, 440.0)
	await _load(WASTELAND)
	var pl: PlaceLights = PlaceLights.of(get_tree())
	assert_object(pl).is_not_null()
	assert_int(pl.lights.size()).override_failure_message("the lights row is off: no pool").is_equal(0)
	assert_int(pl.emit_sprites.size()).override_failure_message("the Fortress's three painted windows are lit").is_equal(3)
	for sp: Sprite2D in pl.emit_sprites:
		assert_float(maxf(sp.self_modulate.r, maxf(sp.self_modulate.g, sp.self_modulate.b))).override_failure_message("above 1.0: the true glow blooms them").is_greater(1.15)
		assert_int(sp.light_mask).override_failure_message("unlit").is_equal(0)
	assert_float(PostGrade.tune_max).override_failure_message("the Wasteland's glow ceiling is set").is_less(1.0)
	_room.free()
	_room = null
	assert_float(PostGrade.tune_gain).override_failure_message("the next room starts from Run 41's glow").is_equal(1.0)
	assert_float(PostGrade.tune_max).is_equal(1.0)


func test_the_snow_lanterns_get_a_ground_pool() -> void:
	F2Tunables.set_value(PlaceLights.ROW, true)
	await _load(SNOW_TRAIL)
	await _settle()
	var pl: PlaceLights = PlaceLights.of(get_tree())
	assert_object(pl).is_not_null()
	var rows: int = 0
	var parts: int = 0
	var kinds: Dictionary = PlaceLights.data("snow").get("kinds", {}) as Dictionary
	for rv: Variant in ((_room.get(&"rd") as Dictionary).get("lights", []) as Array):
		var k: String = String((rv as Dictionary).get("kind", ""))
		if kinds.has(k) and not bool((kinds[k] as Dictionary).get("no_light", false)):
			rows += 1
			parts += ((kinds[k] as Dictionary).get("parts", []) as Array).size()
	assert_int(rows).override_failure_message("the Trail has lanterns").is_greater(0)
	assert_int(pl.lights.size()).override_failure_message("every lantern row gets the kind's banded parts (the pool along the snow and the glow round the foot)").is_equal(parts)


func test_the_forest_vein_turns_his_rim_amber() -> void:
	F2Tunables.set_value(PlaceLights.ROW, true)
	await _load(FOREST)
	_hero().global_position = Vector2(1500.0, 300.0)
	(_room.get(&"cam") as PixelCamera).reset()
	await _wait(80)
	var pl: PlaceLights = PlaceLights.of(get_tree())
	assert_object(pl).is_not_null()
	assert_str(pl.rim_kind).override_failure_message("beside the bleeding trunk the nearest light is its vein").is_equal("ichor")


func test_the_eyes_searchlight_gets_a_landing_pool() -> void:
	F2Tunables.set_value(PlaceLights.ROW, true)
	WastelandRoom.entry = Vector2(1770.0, 440.0)
	await _load(WASTELAND)
	var src: GDScript = GDScript.new()
	src.source_code = "extends Node2D
var light_color: Color = Color.WHITE
var light_energy: float = 0.0
var light_radius_px: int = 0
var beam_from: Vector2 = Vector2.ZERO
var beam_to: Vector2 = Vector2.ZERO
var beam_half_px: int = 12
var locked: bool = false
"
	src.reload()
	var shaft: Node2D = Node2D.new()
	shaft.set_script(src)
	_room.add_child(shaft)
	shaft.add_to_group(&"light_sources")
	shaft.set(&"beam_from", Vector2(1700.0, 100.0))
	shaft.set(&"beam_to", Vector2(1800.0, 330.0))
	await _wait(45)
	var pl: PlaceLights = PlaceLights.of(get_tree())
	var pool: PointLight2D = pl.get_node_or_null(^"PL_searchlight_0") as PointLight2D
	assert_object(pool).override_failure_message("a shaft in group light_sources with beam_from/beam_to gets a landing pool").is_not_null()
	assert_bool(pool.enabled).is_true()
	assert_vector(pool.global_position).override_failure_message("the pool sits where the ray ends").is_equal(Vector2(1800.0, 330.0))
	assert_int(pool.range_item_cull_mask).override_failure_message("pictures only").is_equal(PlaceLights.ROOM_MASK)
	var pale: Color = pool.color
	assert_bool(pale.b >= pale.r - 0.01).override_failure_message("pale while it sweeps (not crimson)").is_true()
	shaft.set(&"locked", true)
	await _wait(3)
	assert_bool(pool.color.r > pool.color.b and pool.energy < 1.5).override_failure_message("a readable crimson while locked (Run 43 note: 1.3, was 0.9) that still stays under the shaft's own lock colour").is_true()
	shaft.set(&"beam_to", Vector2(1700.0, 100.0))  # from == to: the shaft is absent
	await _wait(3)
	assert_bool(pool.enabled).override_failure_message("no shaft, no pool").is_false()


func _brazier_lights_on(pl: PlaceLights) -> int:
	var n: int = 0
	for lv: Variant in pl.lights:
		if is_instance_valid(lv) and String((lv as PointLight2D).get_meta(&"kind", "")) == "brazier" and (lv as PointLight2D).enabled:
			n += 1
	return n


func test_an_unlit_brazier_lights_nothing() -> void:
	F2Tunables.set_value(PlaceLights.ROW, true)
	SnowRoom.entry = Vector2(760.0, 250.0)
	await _load("res://rooms/snow/mountain.tscn")
	await _wait(4)
	await _settle()
	await _wait(10)
	var pl: PlaceLights = PlaceLights.of(get_tree())
	assert_object(pl).is_not_null()
	assert_int(_brazier_lights_on(pl)).override_failure_message("a brazier he has not struck is dark: its pool is off").is_equal(0)
	var struck: int = 0
	for bn: Node in get_tree().get_nodes_in_group(&"brazier"):
		bn.set(&"lit", true)
		struck += 1
	assert_int(struck).override_failure_message("the Mountain has braziers").is_greater(0)
	await _wait(6)
	assert_int(_brazier_lights_on(pl)).override_failure_message("a lit brazier lights the ledge and the rock round it").is_greater(0)


func test_the_cairnspire_card_opens_on_the_academy_when_on() -> void:
	var handler_was: Callable = ForestRoute.scene_handler
	ForestRoute.scene_handler = func(_p: String) -> void: pass
	F2Tunables.set_value(PlaceLights.ROW, true)
	var on_card: Node2D = (load("res://rooms/forest/cairnspire_card.tscn") as PackedScene).instantiate() as Node2D
	get_tree().root.add_child(on_card)
	await _wait(3)
	var has_picture: bool = on_card.get(&"academy") != null and bool(on_card.get(&"arrival"))
	on_card.free()
	F2Tunables.set_value(PlaceLights.ROW, false)
	var off_card: Node2D = (load("res://rooms/forest/cairnspire_card.tscn") as PackedScene).instantiate() as Node2D
	get_tree().root.add_child(off_card)
	await _wait(3)
	var off_picture: bool = off_card.get(&"academy") != null or bool(off_card.get(&"arrival"))
	off_card.free()
	ForestRoute.scene_handler = handler_was
	assert_bool(has_picture).override_failure_message("ON: the card opens on the academy picture").is_true()
	assert_bool(off_picture).override_failure_message("OFF = Run 28's black card").is_false()


func test_lights_are_made_by_a_budgeted_queue_not_in_one_frame() -> void:
	F2Tunables.set_value(PlaceLights.ROW, true)
	await _load(SNOW_TRAIL)
	var pl: PlaceLights = PlaceLights.of(get_tree())
	assert_object(pl).is_not_null()
	var queued: int = pl._work.size() + pl.work_done
	assert_int(queued).override_failure_message("the Trail's lanterns are queued as parts").is_greater(1)
	await _settle()
	assert_int(pl._work.size()).override_failure_message("the queue empties").is_equal(0)
	assert_int(pl.cost_max_us).override_failure_message("no tick of the place light costs a spike (cost_max_us < 45 ms)").is_less(45000)

