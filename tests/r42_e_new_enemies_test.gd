extends GdUnitTestSuite
## Run 42 lane E (docs/goal42/ITER_E.md): the three new enemies.
##   * sheets: every clip the base class plays, every clip fps >= 5 (no drawing held > 12 ticks);
##   * F2 BOSSES > R42 NEW ENEMIES OFF: the scene frees itself in its first _ready with nothing built (no group, no child);
##   * Sap Lurker: a tell >= 30 (40), the crimson column line from tick 8, erupts after the tell, hangs open x2 afterwards, never starts it from far away;
##   * Glacier Tortoise: a blow from the front is a tink (no damage), from behind it lands whole, hanging out after the snap the head takes x2, it turns only after turn_f ticks;
##   * Flare Kite: tell >= 30 (36), the line shows from tick 8, a flare drops at the end, lands and burns; over a sleeping vent it sinks to head height, over a blowing one it rises.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const SHEETS: Dictionary = {
	"res://assets/enemies/forest/sap_lurker/sap_lurker": ["idle", "tell", "strike", "open", "hurt", "death"],
	"res://assets/enemies/snow/tortoise/tortoise": ["idle", "walk", "tell", "strike", "open", "hurt", "death"],
	"res://assets/enemies/wl_kite/wl_kite": ["idle", "walk", "tell", "strike", "hurt", "death"],
}
const LURKER: String = "res://game/enemies/forest/sap_lurker.tscn"
const TORT: String = "res://game/enemies/snow/glacier_tortoise.tscn"
const KITE: String = "res://game/enemies/wasteland/flare_kite.tscn"

var _hero: Hero = null
var _made: Array[Node] = []


class FakeVent extends Node2D:
	var column: Rect2 = Rect2(-24.0, -240.0, 48.0, 240.0)
	var st: int = 2

	func _ready() -> void:
		add_to_group(&"hot_vent")

	func state() -> int:
		return st


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r55()  # Run 55 lead (Build 1, 02:06): this suite proves the older behaviour (its OFF side is a whole system: kept); the R55 rows, ON by default since Build 1, are pinned OFF here; tests/r55_* are their proof
	for r55_id: StringName in [&"r55_attack_sets", &"r55_enemy_anim", &"r55_new_enemies", &"r55_world_art", &"r55_begin"]:
		F2Tunables.set_value(r55_id, false)
	HeroHud.enabled = false
	SnowEnemies.busy_until = 0


func after_test() -> void:
	for n: Node in _made:
		if is_instance_valid(n):
			n.free()
	_made.clear()
	for g: StringName in [&"enemy_shots", &"hot_vent"]:
		for n: Node in get_tree().get_nodes_in_group(g):
			if is_instance_valid(n):
				n.free()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _place(path: String, x: float, y: float = FLOOR_Y, hero_x: float = 40.0) -> IchorEnemy:
	if _hero == null:
		_hero = MoveKit.arena(get_tree(), Vector2(hero_x, FLOOR_Y), "crisp")
		_hero.invulnerable = true
	var e: IchorEnemy = (load(path) as PackedScene).instantiate() as IchorEnemy
	e.position = Vector2(x, y)
	_hero.get_parent().add_child(e)
	_made.append(e)
	return e


func _blow(e: IchorEnemy, dmg: int, from_x: float) -> void:
	var info: HitInfo = HitInfo.new()
	info.attacker = _hero
	info.team = &"hero"
	info.damage = dmg
	info.source_pos = Vector2(from_x, FLOOR_Y - 20.0)
	info.contact = e.global_position + Vector2(0.0, -20.0)
	e.hurtbox.receive(info)


func test_the_sheets_have_every_clip_and_no_drawing_is_held_over_12_ticks() -> void:
	for base: String in SHEETS.keys():
		assert_bool(ResourceLoader.exists(base + ".png")).override_failure_message("no sheet " + base).is_true()
		var js: Variant = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))
		assert_bool(js is Dictionary).is_true()
		var clips: Dictionary = (js as Dictionary).get("clips", {}) as Dictionary
		for c: String in SHEETS[base]:
			assert_bool(clips.has(c)).override_failure_message("%s has no clip %s" % [base, c]).is_true()
		for c: String in clips.keys():
			assert_bool(int((clips[c] as Dictionary)["fps"]) >= 5).override_failure_message("%s/%s holds a drawing > 12 ticks" % [base, c]).is_true()


func test_off_builds_nothing() -> void:
	F2Tunables.set_value(R42Enemies.ROW, false)  # the row defaults ON, so OFF is pinned (after clear_for_test)
	for p: String in [LURKER, TORT, KITE]:
		var e: IchorEnemy = _place(p, 0.0)
		await _wait(2)
		assert_bool(not is_instance_valid(e) or e.is_queued_for_deletion()).override_failure_message(p + ": OFF = the spawn stays empty").is_true()
		if is_instance_valid(e):
			assert_bool(e.is_in_group(&"enemies")).override_failure_message(p + ": OFF built a component").is_false()
			assert_int(e.get_child_count()).override_failure_message(p + ": OFF built children").is_equal(0)


func test_the_lurker_tells_40_shows_its_column_then_erupts_and_hangs_open() -> void:
	var e: SapLurker = _place(LURKER, 0.0, FLOOR_Y, 40.0) as SapLurker
	await _wait(30)  # the spawn beat
	assert_float(float(((e.data["attacks"] as Dictionary)["geyser"] as Dictionary)["tell_f"])).is_greater_equal(30.0)
	if e.state != &"tell":
		await _wait(6)
	assert_str(String(e.state)).override_failure_message("he stands by the pool: it tells").is_equal("tell")
	assert_bool(e.mark.visible).override_failure_message("no column line before tick 8").is_false()
	await _wait(10)
	assert_bool(e.mark.visible).override_failure_message("the solid crimson column line shows from tick 8").is_true()
	assert_int(e.erupts).is_equal(0)
	await _wait(34)
	assert_int(e.erupts).override_failure_message("it erupts after the 40-tick tell").is_equal(1)
	assert_bool(e.hitbox.active).override_failure_message("the thorns are a hitbox").is_true()
	await _wait(20)
	assert_bool(e.open_now()).override_failure_message("then it hangs open").is_true()
	var hp: int = e.health.hp
	_blow(e, 1, 60.0)
	assert_int(hp - e.health.hp).override_failure_message("open: every blow does x2").is_equal(2)


func test_the_lurker_never_starts_from_far_away() -> void:
	var e: SapLurker = _place(LURKER, 0.0, FLOOR_Y, 300.0) as SapLurker
	await _wait(80)
	assert_int(e.erupts).is_equal(0)
	assert_str(String(e.state)).is_not_equal("tell")


func test_the_tortoise_shell_tinks_the_front_takes_the_rump_whole_and_the_open_head_x2() -> void:
	var e: GlacierTortoise = _place(TORT, 0.0, FLOOR_Y, 150.0) as GlacierTortoise
	await _wait(30)
	e.facing = 1
	assert_float(float(((e.data["attacks"] as Dictionary)["snap"] as Dictionary)["tell_f"])).is_greater_equal(30.0)
	var hp: int = e.health.hp
	_hero.global_position = Vector2(80.0, FLOOR_Y)
	_blow(e, 2, 80.0)
	assert_int(e.health.hp).override_failure_message("a blow on the shell from the front does nothing").is_equal(hp)
	assert_int(e.tinks).is_equal(1)
	_hero.global_position = Vector2(-80.0, FLOOR_Y)
	_blow(e, 2, -80.0)
	assert_int(hp - e.health.hp).override_failure_message("a blow from behind lands whole").is_equal(2)
	e.cooldown_f = 0
	e.begin_attack(&"snap")
	await _wait(8)
	assert_str(String(e.state)).is_equal("tell")
	await _wait(60)
	assert_int(e.snaps).is_equal(1)
	assert_bool(e.shell_open_front()).override_failure_message("hanging out after the snap").is_true()
	hp = e.health.hp
	_hero.global_position = Vector2(80.0, FLOOR_Y)
	_blow(e, 1, 80.0)
	assert_int(hp - e.health.hp).override_failure_message("the head hanging out takes x2 from the front").is_equal(2)


func test_the_tortoise_turns_only_after_he_has_stood_behind_it_40_ticks() -> void:
	var e: GlacierTortoise = _place(TORT, 0.0, FLOOR_Y, 150.0) as GlacierTortoise
	await _wait(30)
	e.facing = 1
	_hero.global_position = Vector2(-150.0, FLOOR_Y)
	await _wait(30)
	assert_int(e.facing).override_failure_message("30 ticks behind it: still facing the other way").is_equal(1)
	await _wait(20)
	assert_int(e.facing).override_failure_message("40+ ticks behind it: it has turned").is_equal(-1)
	assert_int(e.turns).is_equal(1)


func test_the_kite_hovers_tells_36_drops_a_flare_and_the_flare_burns() -> void:
	var e: FlareKite = _place(KITE, 0.0, FLOOR_Y, 400.0) as FlareKite
	await _wait(120)
	assert_float(e.global_position.y).override_failure_message("no vent: it hangs hover_px over its spawn").is_between(FLOOR_Y - 108.0, FLOOR_Y - 92.0)
	assert_float(float(((e.data["attacks"] as Dictionary)["flare"] as Dictionary)["tell_f"])).is_greater_equal(30.0)
	e.cooldown_f = 0
	_hero.global_position = Vector2(26.0, FLOOR_Y)  # under it, a step beside the line the flare will take
	for _i: int in 120:  # it drifts back over him (it had hung at its leash's edge), then tells
		await get_tree().physics_frame
		if e.state == &"tell":
			break
	assert_str(String(e.state)).override_failure_message("he stands under it: it tells").is_equal("tell")
	await _wait(60)
	assert_int(e.flares).is_equal(1)
	assert_bool(is_instance_valid(e.last_flare) and e.last_flare.landed and e.last_flare.burning).override_failure_message("the flare lands and burns the floor").is_true()
	var fl: KiteFlare = e.last_flare
	await _wait(100)
	assert_bool(not is_instance_valid(fl) or fl.is_queued_for_deletion()).override_failure_message("it burns BURN_F ticks and goes out").is_true()


func test_the_kite_sinks_over_a_sleeping_vent_and_rises_over_a_blowing_one() -> void:
	var v: FakeVent = FakeVent.new()
	v.position = Vector2(0.0, FLOOR_Y)
	_hero = MoveKit.arena(get_tree(), Vector2(30.0, FLOOR_Y), "crisp")
	_hero.invulnerable = true
	_hero.get_parent().add_child(v)
	_made.append(v)
	var e: FlareKite = (load(KITE) as PackedScene).instantiate() as FlareKite
	e.position = Vector2(0.0, FLOOR_Y)
	_hero.get_parent().add_child(e)
	_made.append(e)
	e.cooldown_f = 100000  # this case is about altitude, not the flare
	v.st = 0
	await _wait(150)
	assert_float(e.global_position.y).override_failure_message("a sleeping vent: head height").is_between(FLOOR_Y - 68.0, FLOOR_Y - 52.0)
	v.st = 2
	await _wait(150)
	assert_float(e.global_position.y).override_failure_message("a blowing column carries it to its top").is_less(FLOOR_Y - 150.0)
