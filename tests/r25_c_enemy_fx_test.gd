extends GdUnitTestSuite
## Run 25 lane C (C2): every enemy type has its own attack effect (GG: "why are multiple enemies using the same animated attack ... just one
## of them is a different color"). data/enemies/<id>.json "attack_fx_r25" (the Miner's is its spit's landing splash, EnemyFx.spit_land_id);
## the sheets are new pixelfx effects (tools/pixelfx/src/fx/calamity/en25-*.js, picked by eye on proofs/r25/c/fx_pick_<enemy>.png).
## No two types share a pixelfx base or a sheet; no gold pixel; drawn behind the bodies; played on the strike tick. F2 WORLD > R25 ENEMY FX
## OFF = Run 24's nature touches.

const ROOM: String = "res://rooms/trials/trials_room.tscn"
const TYPES: Array[String] = ["ichor_thrall", "bloat_hound", "mote_moth", "hollow_acolyte", "warded_pilgrim", "gilt_duelist", "gullet_miner",
	"lens_warden", "ox_carrier", "thrall_lancer"]
const GOLD: Array[Color] = [Color("ffc934"), Color("e08a14"), Color("fff08a"), Color("8a4410"), Color("b08d57")]

var _room: TrialsRoom


func before_test() -> void:
	_drop_leftovers()
	F2Tunables.clear_for_test()
	EnemyFx.register_f2()
	HeroHud.enabled = false
	GameState.reset()
	Trials.scene_handler = func(_p: String) -> void: pass
	Chain.scene_handler = func(_p: String) -> void: pass


## (gate shard 3, order-dependent: an earlier suite's room or hero left in the tree could steer the Thrall) drop every leftover World now.
func _drop_leftovers() -> void:
	for n: Node in get_tree().root.get_children():
		if n is TrialsRoom or String(n.name).begins_with("World"):
			get_tree().root.remove_child(n)
			n.free()


func after_test() -> void:
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.free()
	_room = null
	Trials.active = false
	Trials.chain = false
	Trials.room_index = -1
	Trials.scene_handler = Callable()
	Chain.scene_handler = Callable()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _data(id: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/enemies/%s.json" % id)) as Dictionary


## The effect id each type's attack plays now (R25 ENEMY FX on).
func _fx_of(id: String) -> StringName:
	if id == "gullet_miner":
		return EnemyFx.spit_land_id()
	var rows: Array = EnemyFx.rows_of(_data(id))
	assert_int(rows.size()).override_failure_message("%s has no attack effect" % id).is_greater(0)
	return StringName(String((rows[0] as Dictionary)["fx"]))


func test_every_type_has_its_own_effect() -> void:
	assert_bool(EnemyFx.r25_on()).is_true()
	var seen_fx: Dictionary = {}
	var seen_hash: Dictionary = {}
	var seen_base: Dictionary = {}
	for id: String in TYPES:
		var fx: StringName = _fx_of(id)
		assert_bool(EnemyFx.has_fx(fx)).override_failure_message("%s: no sheet for %s" % [id, fx]).is_true()
		assert_bool(seen_fx.has(fx)).override_failure_message("%s and %s share %s" % [id, seen_fx.get(fx, ""), fx]).is_false()
		seen_fx[fx] = id
		var base: String = "res://assets/enemies/fx/%s/%s" % [fx, fx]
		var h: String = FileAccess.get_md5(base + ".png")
		assert_bool(seen_hash.has(h)).override_failure_message("%s's sheet is the same picture as %s's" % [id, seen_hash.get(h, "")]).is_false()
		seen_hash[h] = id
		var meta: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string(base + ".json")) as Dictionary).get("meta", {})
		var px: Dictionary = meta.get("pixelfx", {}) as Dictionary
		var eff: String = String(px.get("id", fx))  # the pixelfx effect the sheet was rendered from
		print("R25C FX %s -> %s (%s)" % [id, fx, eff])
		assert_bool(seen_base.has(eff)).override_failure_message("%s and %s share the pixelfx base %s" % [id, seen_base.get(eff, ""), eff]).is_false()
		seen_base[eff] = id
	assert_int(seen_fx.size()).is_equal(10)


## A pixel that reads gold by eye (the critic, 15 Nov: the Ox's pale cream crack read gold at 3x): hue 30-60 deg, saturation >= 0.15, value >= 0.6.
static func gold_band(c: Color) -> bool:
	return c.h >= 30.0 / 360.0 and c.h <= 60.0 / 360.0 and c.s >= 0.15 and c.v >= 0.6


static func lime(c: Color) -> bool:
	return c.h >= 70.0 / 360.0 and c.h <= 115.0 / 360.0 and c.s >= 0.4 and c.v >= 0.35


func test_the_gold_band_sees_cream_gold() -> void:
	assert_bool(gold_band(Color("d9cbb0"))).is_true()  # the Run 25 Ox's crack before the critic
	assert_bool(gold_band(Color("ffc934"))).is_true()
	assert_bool(gold_band(Color("f8f2e0"))).is_false()  # bone white
	assert_bool(gold_band(Color("efb893"))).is_false()  # the ember peach


## (the critic: six of ten shared one lime) no more than two types' effects are mostly lime.
func test_no_more_than_two_share_the_lime() -> void:
	var limes: Array[String] = []
	for id: String in TYPES:
		var fx: StringName = _fx_of(id)
		var img: Image = (load("res://assets/enemies/fx/%s/%s.png" % [fx, fx]) as Texture2D).get_image()
		var n: int = 0
		var l: int = 0
		for y: int in img.get_height():
			for x: int in img.get_width():
				var c: Color = img.get_pixel(x, y)
				if c.a < 0.5:
					continue
				n += 1
				if lime(c):
					l += 1
		if n > 0 and float(l) / float(n) > 0.3:
			limes.append(id)
	print("R25C LIME %s" % str(limes))
	assert_int(limes.size()).override_failure_message("these share the lime: %s" % str(limes)).is_less_equal(2)


func test_no_gold_and_alpha_is_whole() -> void:
	for id: String in TYPES:
		var fx: StringName = _fx_of(id)
		var img: Image = (load("res://assets/enemies/fx/%s/%s.png" % [fx, fx]) as Texture2D).get_image()
		var gold: int = 0
		var part: int = 0
		for y: int in img.get_height():
			for x: int in img.get_width():
				var c: Color = img.get_pixel(x, y)
				if c.a > 0.004 and c.a < 0.996:
					part += 1
				if c.a < 0.5:
					continue
				if gold_band(c):
					gold += 1
					continue
				for g: Color in GOLD:
					if absf(c.r - g.r) + absf(c.g - g.g) + absf(c.b - g.b) < 0.16:
						gold += 1
						break
		assert_int(gold).override_failure_message("%s (%s): %d gold px (gold = parry only)" % [id, fx, gold]).is_equal(0)
		assert_int(part).override_failure_message("%s (%s): %d half-alpha px" % [id, fx, part]).is_equal(0)


## The before: Run 24's set (R25 ENEMY FX OFF) has two types on one pixelfx base (nature/leaf-storm: the Thrall green, the Hound bone).
func test_run_24_shared_a_base() -> void:
	F2Tunables.set_value(EnemyFx.R25_ROW, false)
	var by_base: Dictionary = {}
	var shared: Array[String] = []
	for id: String in TYPES:
		var fx: StringName = _fx_of(id) if id != "gullet_miner" else EnemyFx.spit_land_id()
		if not EnemyFx.has_fx(fx):
			continue
		var meta: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/fx/%s/%s.json" % [fx, fx])) as Dictionary).get("meta", {})
		var eff: String = String((meta.get("pixelfx", {}) as Dictionary).get("id", fx))
		if by_base.has(eff):
			shared.append("%s+%s:%s" % [by_base[eff], id, eff])
		by_base[eff] = id
	print("R25C RUN24 SHARED %s" % str(shared))
	assert_str(" ".join(shared)).contains("nature/leaf-storm")


func test_off_is_run_24() -> void:
	F2Tunables.set_value(EnemyFx.R25_ROW, false)
	assert_str(String(((EnemyFx.rows_of(_data("ichor_thrall"))[0]) as Dictionary)["fx"])).is_equal("en22_thrall")
	assert_str(String(((EnemyFx.rows_of(_data("bloat_hound"))[0]) as Dictionary)["fx"])).is_equal("en22_hound")
	assert_str(String(EnemyFx.spit_land_id())).is_equal("en22_miner")
	F2Tunables.set_value(EnemyFx.R25_ROW, true)
	assert_str(String(((EnemyFx.rows_of(_data("ichor_thrall"))[0]) as Dictionary)["fx"])).is_equal("en25_thrall")


func _find_fx(prefix: String) -> AnimatedSprite2D:
	for n: Node in get_tree().root.find_children("*", "AnimatedSprite2D", true, false):
		if String(n.name).begins_with(prefix):
			return n as AnimatedSprite2D
	return null


## The effect appears on the tick the enemy's blow starts (its state turns to "attack"), behind the body (z below the enemy's).
func _strike(id: String, scene: String, atk: StringName, fx: String) -> void:
	Trials.active = true
	Trials.chain = true
	for k: int in Trials.room_count():
		if String(Trials.room(k).get("id", "")) == "chapel":
			Trials.room_index = k
	_room = (load(ROOM) as PackedScene).instantiate() as TrialsRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	_room.hero.invulnerable = true
	_room.wave = 999  # no waves of its own
	await get_tree().physics_frame
	var e: IchorEnemy = (load(scene) as PackedScene).instantiate() as IchorEnemy
	e.position = _room.hero.position + Vector2(36, 0)
	_room.add_child(e)
	await get_tree().physics_frame
	e.hero = _room.hero
	e.facing = -1
	e.begin_attack(atk)
	var strike_tick: int = -1
	var fx_tick: int = -1
	for tick: int in 120:
		await get_tree().physics_frame
		if strike_tick < 0 and e.state == &"attack":
			strike_tick = tick
		if fx_tick < 0 and _find_fx(fx) != null:
			fx_tick = tick
			var s: AnimatedSprite2D = _find_fx(fx)
			assert_int(s.z_index).override_failure_message("%s is not behind the body" % fx).is_less(e.z_index if e.z_index != 0 else 0)
			assert_bool(s.flip_h).override_failure_message("%s does not face where the enemy faces (facing %d)" % [fx, e.facing]).is_equal(e.facing < 0)
		if strike_tick >= 0 and fx_tick >= 0:
			break
	print("R25C STRIKE %s attack at tick %d, %s at tick %d" % [id, strike_tick, fx, fx_tick])
	assert_int(strike_tick).is_greater_equal(0)
	assert_int(fx_tick).override_failure_message("%s: the effect played on tick %d, the blow on %d" % [id, fx_tick, strike_tick]).is_equal(strike_tick)


func test_the_thrall_effect_plays_on_its_strike() -> void:
	await _strike("ichor_thrall", "res://game/enemies/ichor_thrall/ichor_thrall.tscn", &"swing", "en25_thrall")


func test_the_ox_effect_plays_on_its_slam() -> void:
	F2Tunables.set_value(EnemyFx.R26_ROW, false)  # (Run 26: R26 ENEMY FX ON plays en26_ox_3; this pins Run 25's path, the row's OFF side)
	await _strike("ox_carrier", "res://game/enemies/ox_carrier/ox_carrier.tscn", &"slam", "en25_ox")
