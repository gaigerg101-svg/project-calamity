extends GdUnitTestSuite
## Run 52 lane E: the Frozen Pilgrim at the full bar (assets/enemies_r52/snow/pilgrim, tools/r52e/pilgrim52.py).
## The DATA test: with F2 WORLD > R52 SNOW ENEMIES ON the shove's tell / active / recover ticks, hitbox rect and knock (and every other attack and body number) are EXACTLY the
## shipped ones (the row OFF = Run 51 + R45); the new sheet's raw tick holds add up to those ticks; idle and walk never hold a drawing over 4 ticks; the tell has
## ceil((tell_f - freeze) / 4) + 1 drawings; the strike has 3-4 drawings.

const ID: StringName = &"snow_pilgrim"


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r52()
	R45mAttacks.register_f2()
	EnemyArt._r52_has.clear()
	_r61_pin_rows()  # Run 61 flip proof


func after_test() -> void:
	_r61_unpin_rows()  # Run 61 flip proof
	EnemyArt._r52_has.clear()
	F2Tunables.end_test()


## The effective data and the shove's attack_data (what the game runs) with the R52 row `on`.
func _effective(on: bool) -> Dictionary:
	F2Tunables.set_value(F2Tunables.R52_SNOW_ENEMIES, on)
	var e: IchorEnemy = IchorEnemy.new()
	e.data = IchorEnemy.load_data(ID)
	e.r45_on = R45mAttacks.kind_on(e.data)
	if e.r45_on:
		e.data.merge(((e.data.get("r45m", {}) as Dictionary).get("data", {}) as Dictionary), true)
	e._r52_ov = IchorEnemy.r52_overlay(ID)
	if not e._r52_ov.is_empty():
		e.data = IchorEnemy.r52_deep_merge(e.data, e._r52_ov.get("data", {}) as Dictionary)
	var out: Dictionary = {"data": e.data.duplicate(true), "shove": e.attack_data(&"shove").duplicate(true), "overlay": not e._r52_ov.is_empty()}
	_free_enemy(e)
	return out


func test_the_numbers_are_the_shipped_ones() -> void:
	var off: Dictionary = _effective(false)
	var on: Dictionary = _effective(true)
	assert_bool(bool(on["overlay"])).override_failure_message("the overlay must load with the row ON").is_true()
	assert_bool(bool(off["overlay"])).is_false()
	var a: Dictionary = off["shove"] as Dictionary
	var b: Dictionary = on["shove"] as Dictionary
	assert_int(int(a["tell_f"])).is_equal(36)  # R45's numbers (the shipped ones with R45 REAL ATTACKS ON)
	assert_int(int(a["active_f"])).is_equal(8)
	assert_int(int(a["recover_f"])).is_equal(44)
	for k: String in ["tell_f", "active_f", "recover_f", "rect", "knock", "damage", "lunge_px_s", "tell_at", "tell", "clip_tell", "clip_attack", "clip_recover"]:
		assert_str(str(b.get(k))).override_failure_message("shove %s changed: %s != %s" % [k, str(b.get(k)), str(a.get(k))]).is_equal(str(a.get(k)))
	assert_str(JSON.stringify(b, "", true)).is_equal(JSON.stringify(a, "", true))
	assert_str(JSON.stringify(on["data"], "", true)).is_equal(JSON.stringify(off["data"], "", true))


func test_the_sheets_ticks_equal_the_data() -> void:
	F2Tunables.set_value(F2Tunables.R52_SNOW_ENEMIES, true)
	var art: EnemyArt = EnemyArt.get_for(ID, Color.WHITE)
	assert_bool(art.ok).is_true()
	assert_str(EnemyArt.key_for(ID, Color.WHITE)).ends_with("|r52")  # the R52 sheet is what loaded
	var sh: Dictionary = (_effective(true)["shove"] as Dictionary)
	for pair: Array in [["clip_tell", "tell_f"], ["clip_attack", "active_f"], ["clip_recover", "recover_f"]]:
		var cn: StringName = StringName(String(sh[pair[0]]))
		assert_bool(art.has_clip(cn)).override_failure_message("no clip " + String(cn)).is_true()
		var cd: Dictionary = art.clips[cn] as Dictionary
		assert_bool(bool(cd.get("raw", false))).override_failure_message(String(cn) + " must carry raw tick holds").is_true()
		var holds: Array = cd["holds"] as Array
		assert_int(holds.size()).is_equal(art.frame_count(cn))
		var sum: int = 0
		for h: Variant in holds:
			sum += int(h)
		assert_int(sum).override_failure_message("%s holds sum %d != %s %d" % [String(cn), sum, String(pair[1]), int(sh[pair[1]])]).is_equal(int(sh[pair[1]]))
	# the tell: at least ceil((tell_f - freeze) / 4) + 1 drawings
	var th: Array = (art.clips[StringName(String(sh["clip_tell"]))] as Dictionary)["holds"] as Array
	var freeze: int = 0
	for h: Variant in th:
		freeze = maxi(freeze, int(h))
	assert_int(freeze).is_between(10, 14)
	assert_int(th.size()).is_greater_equal(ceili(float(int(sh["tell_f"]) - freeze) / 4.0) + 1)
	assert_int(th.size()).is_equal(7)
	# the strike: 3-4 drawings, a smear on a 2-tick drawing
	var strike: Dictionary = art.clips[StringName(String(sh["clip_attack"]))] as Dictionary
	assert_int((strike["holds"] as Array).size()).is_between(3, 4)
	for h: Variant in (strike["holds"] as Array):
		assert_int(int(h)).is_between(1, 4)
	# the recovery: an end pose held 10-14 ticks, then drawings of <= 4 ticks, the last 3 looping
	var rh: Array = (art.clips[StringName(String(sh["clip_recover"]))] as Dictionary)["holds"] as Array
	assert_int(int(rh[0])).is_between(10, 14)
	for i: int in range(1, rh.size()):
		assert_int(int(rh[i])).is_less_equal(4)
	assert_int(int((art.clips[StringName(String(sh["clip_recover"]))] as Dictionary)["loop_from"])).is_equal(rh.size() - 3)


func test_idle_and_walk_never_hold_a_drawing_over_four_ticks() -> void:
	F2Tunables.set_value(F2Tunables.R52_SNOW_ENEMIES, true)
	var art: EnemyArt = EnemyArt.get_for(ID, Color.WHITE)
	for cn: StringName in [&"idle", &"walk"]:
		var cd: Dictionary = art.clips[cn] as Dictionary
		assert_bool(bool(cd["loop"])).is_true()
		var n: int = art.frame_count(cn)
		assert_int(n).is_greater_equal(6)
		var run: int = 0
		var last: int = -1
		var longest: int = 0
		for t: int in n * 4 * 3:  # three loops as the game plays them (the base clips play by fps: 15 = 4 ticks a drawing)
			var f: int = art.frame_at(cn, t)
			run = run + 1 if f == last else 1
			last = f
			longest = maxi(longest, run)
		assert_int(longest).override_failure_message("%s: a drawing held %d ticks" % [String(cn), longest]).is_less_equal(4)


## An IchorEnemy made with new() (never in the tree) owns member nodes its _ready would add: free them with it (no orphans).
static func _free_enemy(e: IchorEnemy) -> void:
	for v: Variant in [e.health, e.hurtbox, e.hitbox, e.poise, e.visual, e.body_sprite, e.aura_sprite, e.paint_sprite]:
		if v is Node and is_instance_valid(v) and (v as Node).get_parent() == null:
			(v as Node).free()
	e.free()


# Run 61 flip proof (the lead's helper, docs/goal61/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R61_PINNED: Array[StringName] = [&"r61_snow"]
var _r61_saved: Dictionary = {}


func _r61_pin_rows() -> void:
	for id: StringName in _R61_PINNED:
		if not _r61_saved.has(id):  # a re-pin after a clear keeps the first saved value
			_r61_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r61_unpin_rows() -> void:
	for id: StringName in _r61_saved:
		var v: Variant = _r61_saved[id]
		F2Tunables.set_value(id, v if v != null else _r61_default(id))
	_r61_saved.clear()


func _r61_default(id: StringName) -> bool:
	match id:
		&"r61_yard": return F2Tunables.R61_YARD_DEFAULT
		&"r61_menu": return F2Tunables.R61_MENU_DEFAULT
		&"r61_death": return F2Tunables.R61_DEATH_DEFAULT
		&"r61_feel": return F2Tunables.R61_FEEL_DEFAULT
		&"r61_no_choice": return F2Tunables.R61_NO_CHOICE_DEFAULT
		&"r61_route": return F2Tunables.R61_ROUTE_DEFAULT
		&"r61_snow": return F2Tunables.R61_SNOW_DEFAULT
		&"r61_sfx": return F2Tunables.R61_SFX_DEFAULT
		&"r61_songs": return F2Tunables.R61_SONGS_DEFAULT
	return false
