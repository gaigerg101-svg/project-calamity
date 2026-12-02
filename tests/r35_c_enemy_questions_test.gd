extends GdUnitTestSuite
## Run 35 lane C item 6 (rule C8; the class: "the game should not be just press the mouse"): every Forest enemy asks the player for one thing.
## The MASH PROBE: the hero holds right and holds attack (the sword string) walking at one enemy placed 260 px ahead, no dodge, no parry, real damage (5 hp), for up to
## 600 ticks. An enemy that asks something costs the masher hp or is not beaten by mashing; one that does neither is just a health bar. The result of each enemy is
## printed ("R35C ASK ...") and held in the table of docs/goal35/ITER_C.md. The probe asserts the table's own numbers (see `EXPECT`).

const FLOOR_Y: float = MoveKit.FLOOR_Y
const DIR: String = "res://game/enemies/forest/"
## id -> [scene, perch y above the floor (0 = on the floor), the verb its data names]
const ENEMIES: Dictionary = {
	"mawroot": ["mawroot.tscn", 0, "parry (Run 44; with F2 R45 REAL ATTACKS ON it teaches attack + dodge and the Gold Bloom teaches the parry)"],
	"root_thrall": ["root_thrall.tscn", 0, "jump / dash the lunge"],
	"logroller": ["logroller.tscn", 0, "jump the log"],
	"burrow_maw": ["burrow_maw.tscn", 0, "close the gap (range)"],
	"sporemoth": ["sporemoth.tscn", 40, "sweep"],
	"hanging_husk": ["hanging_husk.tscn", 90, "step out from under"],
	"rot_crow": ["rot_crow.tscn", 96, "step off the line / look up"],
}

var _hero: Hero
var _e: IchorEnemy


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	Projectile.clear_pool()


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_e):
		_e.free()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	_e = null
	ForestHazards.clear(get_tree())
	Projectile.clear_pool()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## One mash fight: returns {killed (tick or -1), hp_lost, first_hit_tick, enemy_hp_left}.
func _mash(file: String, perch: int) -> Dictionary:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	_hero.combat.set_slot(&"a", &"ferrum")
	_e = (load(DIR + file) as PackedScene).instantiate() as IchorEnemy
	_e.position = Vector2(260.0, FLOOR_Y - float(perch))
	_hero.get_parent().add_child(_e)
	await _wait(40)  # his spawn grace runs out
	_hero.facing = 1
	var hp0: int = _hero.hp
	var out: Dictionary = {"killed": -1, "hp_lost": 0, "first_hit": -1, "left": 0}
	Input.action_press(&"move_right")
	Input.action_press(&"attack_a")
	for i: int in 600:
		await _wait(1)
		if is_instance_valid(_e) and absf(_e.global_position.x - _hero.global_position.x) <= 46.0:
			Input.action_release(&"move_right")  # he walks up to it and stands and mashes: he does not walk through it
		if out["first_hit"] == -1 and _hero.hp < hp0:
			out["first_hit"] = i
		if out["killed"] == -1 and (not is_instance_valid(_e) or _e.dead):
			out["killed"] = i
			break
		if _hero.hp <= 0:
			break
	out["hp_lost"] = hp0 - _hero.hp
	out["left"] = _e.health.hp if is_instance_valid(_e) else 0
	Input.action_release(&"move_right")
	Input.action_release(&"attack_a")
	return out


func _table(tag: String) -> Dictionary:
	var lines: Array[String] = []
	var by: Dictionary = {}
	for id: String in ENEMIES.keys():
		var spec: Array = ENEMIES[id] as Array
		var r: Dictionary = await _mash(String(spec[0]), int(spec[1]))
		by[id] = r
		var verdict: String = "ASKS" if (int(r["hp_lost"]) >= 1 or int(r["killed"]) == -1) else "JUST A HEALTH BAR"
		lines.append("%-13s %-26s killed at tick %4d  hp lost %d  first hit at %4d  enemy hp left %d  -> %s" % [id, String(spec[2]), int(r["killed"]), int(r["hp_lost"]), int(r["first_hit"]), int(r["left"]), verdict])
		if is_instance_valid(_e):
			_e.free()
		_e = null
		MoveKit.drop(_hero)
		_hero = null
		ForestHazards.clear(get_tree())
		Projectile.clear_pool()
		await _wait(3)
	print("R35C ASK TABLE %s (mash probe: hold right + attack, 600 ticks, real damage)\n%s" % [tag, "\n".join(lines)])
	return by


## ON: the enemies whose tell the mash used to cancel now land it (hp lost >= 1) or are not beaten by it.
func test_with_fair_fights_on_the_mash_costs_hp_at_the_thrall_the_mawroot_and_the_logroller() -> void:
	var on: Dictionary = await _table("ON")
	for id: String in ["mawroot", "root_thrall", "logroller"]:
		var r: Dictionary = on[id] as Dictionary
		assert_bool(int(r["hp_lost"]) >= 1 or int(r["killed"]) == -1).override_failure_message("%s: the mash won for free (killed at %d, hp lost %d)" % [id, int(r["killed"]), int(r["hp_lost"])]).is_true()


## OFF = Run 34: the mash kills the thrall and the mawroot for nothing (the finding that started this item).
func test_off_side_the_mash_kills_the_thrall_and_the_mawroot_for_free() -> void:
	F2Tunables.set_value(R35Combat.FAIR_ROW, false)
	var off: Dictionary = await _table("OFF")
	for id: String in ["mawroot", "root_thrall"]:
		var r: Dictionary = off[id] as Dictionary
		assert_bool(int(r["killed"]) != -1 and int(r["hp_lost"]) == 0).override_failure_message("OFF = Run 34: %s should die for free to the mash (killed %d, hp lost %d)" % [id, int(r["killed"]), int(r["hp_lost"])]).is_true()
