extends GdUnitTestSuite
## Run 64 lane E (P5, GG live 2 Dec 09:10: "also in general all enemies need contact damage"; BOSSES > R64 CONTACT, `r64_contact`, pinned on both
## sides with R64Contact.force). Every non-boss kind touches through lane B's one rule (R64Contact, id "enemy"): IchorEnemy._r64_contact_tick.
## THE PROBE PER KIND: one kind on the flat arena, the hero (99 HP) set into its body's centre EVERY tick for 200 ticks (the grace included):
##   touched (>= 2 touches), each touch costs exactly 1, no second touch inside 60 ticks (the hero's own hurt grace refuses it), the grace
##   refuses (refused > 0). Printed: "R64E KIND <id> touches=.. first=.. min_gap=.. refused=.. pushed=..".
##   A kind that frees itself in _ready (its own row OFF) is printed "gated" and skipped; the Rime Wisp may read 0 (dim = its hurtbox off: exempt).
## OFF: Run 63 exactly: no R64 touch is made (r64_contact stays null) on the same kinds.
## THE NO-INPUT PROBE: four foes (a Root Thrall, a Trooper, a Mawroot, a Cairn Warden) stacked on a hero who presses nothing for 600 ticks: every loss
##   from the bodies is >= 60 ticks from the one before (one grace for all of them), the push moves him (never held inside), he stays alive.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const TICKS: int = 200
## id -> [scene, height above the floor]
const KINDS: Dictionary = {
	"forest_mawroot": ["res://game/enemies/forest/mawroot.tscn", 0],
	"forest_root_thrall": ["res://game/enemies/forest/root_thrall.tscn", 0],
	"forest_logroller": ["res://game/enemies/forest/logroller.tscn", 0],
	"forest_burrow_maw": ["res://game/enemies/forest/burrow_maw.tscn", 0],
	"forest_sporemoth": ["res://game/enemies/forest/sporemoth.tscn", 40],
	"forest_hanging_husk": ["res://game/enemies/forest/hanging_husk.tscn", 90],
	"forest_rot_crow": ["res://game/enemies/forest/rot_crow.tscn", 96],
	"forest_sap_lurker": ["res://game/enemies/forest/sap_lurker.tscn", 0],
	"forest_gold_bloom": ["res://game/enemies/forest/gold_bloom.tscn", 0],
	"forest_lantern_bloom": ["res://game/enemies/forest/lantern_bloom.tscn", 0],
	"mote_moth": ["res://game/enemies/mote_moth/mote_moth.tscn", 40],
	"snow_pilgrim": ["res://game/enemies/snow/frozen_pilgrim.tscn", 0],
	"snow_warden": ["res://game/enemies/snow/cairn_warden.tscn", 0],
	"snow_bell": ["res://game/enemies/snow/prayer_bell.tscn", 0],
	"snow_wisp": ["res://game/enemies/snow/rime_wisp.tscn", 40],
	"snow_cub": ["res://game/enemies/snow/ichor_cub.tscn", 0],
	"snow_ram": ["res://game/enemies/snow/votive_ram.tscn", 0],
	"snow_stump": ["res://game/enemies/snow/rime_stump.tscn", 0],
	"snow_tortoise": ["res://game/enemies/snow/glacier_tortoise.tscn", 0],
	"fencer_r54": ["res://game/enemies/r54/rime_fencer_r54.tscn", 0],
	"cantor_r55": ["res://game/enemies/r55/rime_cantor_r55.tscn", 0],
	"sapper_r55": ["res://game/enemies/r55/wire_sapper_r55.tscn", 0],
	"wl_trooper": ["res://game/enemies/wasteland/trooper.tscn", 0],
	"wl_mule": ["res://game/enemies/wasteland/mule.tscn", 0],
	"wl_grenadier": ["res://game/enemies/wasteland/grenadier.tscn", 0],
	"wl_kite": ["res://game/enemies/wasteland/flare_kite.tscn", 60],
	"ichor_thrall": ["res://game/enemies/ichor_thrall/ichor_thrall.tscn", 0],
	"thrall_lancer": ["res://game/enemies/thrall_lancer/thrall_lancer.tscn", 0],
	"gullet_miner": ["res://game/enemies/gullet_miner/gullet_miner.tscn", 0],
	"hollow_acolyte": ["res://game/enemies/hollow_acolyte/hollow_acolyte.tscn", 0],
	"lens_warden": ["res://game/enemies/lens_warden/lens_warden.tscn", 0],
	"warded_pilgrim": ["res://game/enemies/warded_pilgrim/warded_pilgrim.tscn", 0],
	"gilt_duelist": ["res://game/enemies/gilt_duelist/gilt_duelist.tscn", 0],
	"bloat_hound": ["res://game/enemies/bloat_hound/bloat_hound.tscn", 0],
	"ox_carrier": ["res://game/enemies/ox_carrier/ox_carrier.tscn", 0],
}
const MAY_BE_EMPTY: Array[String] = ["snow_wisp", "bloat_hound"]  ## the wisp dim = its hurtbox off (intangible); the Bloat Hound bursts itself on reaching him (its death: no living body to touch; the Trials only)

var _hero: Hero = null
var _foes: Array[IchorEnemy] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	Projectile.clear_pool()
	R64Contact._d = {}


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	for e: IchorEnemy in _foes:
		if is_instance_valid(e):
			e.free()
	_foes.clear()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	ForestHazards.clear(get_tree())
	Projectile.clear_pool()
	HeroHud.enabled = true
	R64Contact.force = -1
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _arena() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	_hero.max_hp = 99
	_hero.hp = 99


func _spawn(path: String, x: float, up: float) -> IchorEnemy:
	var e: IchorEnemy = (load(path) as PackedScene).instantiate() as IchorEnemy
	e.position = Vector2(x, FLOOR_Y - up)
	_hero.get_parent().add_child(e)
	_foes.append(e)
	return e


## Set his body's centre on the body's first part. Returns false when it shows none this tick.
func _step_in(e: IchorEnemy) -> bool:
	if not is_instance_valid(e):
		return false
	var parts: Array[Rect2] = e.r64_contact_parts()
	if parts.is_empty():
		return false
	var hr: Rect2 = R64Contact.hero_rect(_hero)
	_hero.global_position += parts[0].get_center() - hr.get_center()
	_hero.velocity = Vector2.ZERO
	return true


## One kind: {gated, touches, first, min_gap, refused, cost_ok, pushed_max, hp_lost}.
func _probe(id: String) -> Dictionary:
	var spec: Array = KINDS[id] as Array
	_arena()
	var e: IchorEnemy = _spawn(String(spec[0]), 120.0, float(spec[1]))
	await _wait(40)  # his spawn grace runs out; its spawn state ends
	var out: Dictionary = {"gated": not is_instance_valid(e), "touches": 0, "first": -1, "min_gap": 9999, "refused": 0, "cost_ok": true, "pushed_max": 0, "hp_lost": 0}
	if out["gated"]:
		return out
	var hp0: int = _hero.hp
	var last: int = -1
	var seen: int = 0
	for f: int in TICKS:
		if is_instance_valid(e):
			_step_in(e)
		var hp_before: int = _hero.hp
		await _wait(1)
		if not is_instance_valid(e) or e.r64_contact == null:
			continue
		var n: int = e.r64_contact.touches
		if n > seen:
			if out["first"] == -1:
				out["first"] = f
			if last >= 0:
				out["min_gap"] = mini(int(out["min_gap"]), f - last)
			last = f
			if hp_before - _hero.hp != 1:
				out["cost_ok"] = false
			seen = n
	if is_instance_valid(e) and e.r64_contact != null:
		out["touches"] = e.r64_contact.touches
		out["refused"] = e.r64_contact.refused
		for row: Dictionary in e.r64_contact.log:
			out["pushed_max"] = maxi(int(out["pushed_max"]), int(row.get("pushed", 0)))
	out["hp_lost"] = hp0 - _hero.hp
	return out


func _clear() -> void:
	for e: IchorEnemy in _foes:
		if is_instance_valid(e):
			e.free()
	_foes.clear()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	ForestHazards.clear(get_tree())
	Projectile.clear_pool()


func test_on_every_kind_touches_once_per_grace() -> void:
	R64Contact.force = 1
	var bad: Array[String] = []
	for id: String in KINDS:
		var r: Dictionary = await _probe(id)
		print("R64E KIND %s %s" % [id, "gated (its row OFF: freed itself)" if r["gated"] else "touches=%d first=%d min_gap=%d refused=%d cost_ok=%s pushed_max=%d hp_lost=%d" % [r["touches"], r["first"], r["min_gap"], r["refused"], r["cost_ok"], r["pushed_max"], r["hp_lost"]]])
		_clear()
		if r["gated"]:
			continue
		if int(r["touches"]) == 0 and id in MAY_BE_EMPTY:
			continue
		if int(r["touches"]) < 2 or int(r["min_gap"]) < 60 or not bool(r["cost_ok"]) or int(r["refused"]) <= 0:
			bad.append("%s %s" % [id, str(r)])
	assert_array(bad).is_empty()


func test_off_is_run63() -> void:
	R64Contact.force = 0
	for id: String in ["forest_root_thrall", "wl_trooper", "snow_warden", "forest_mawroot"]:
		_arena()
		var e: IchorEnemy = _spawn(String((KINDS[id] as Array)[0]), 120.0, 0.0)
		await _wait(40)
		for _f: int in 120:
			if is_instance_valid(e):
				_step_in(e)
			await _wait(1)
		assert_bool(is_instance_valid(e) and e.r64_contact == null).override_failure_message("%s made an R64 touch with the row OFF" % id).is_true()
		_clear()


func test_no_input_stacked_foes_never_chain_or_hold() -> void:
	R64Contact.force = 1
	_arena()
	var ids: Array[String] = ["forest_root_thrall", "wl_trooper", "forest_mawroot", "snow_warden"]
	var dx: Array[float] = [0.0, 6.0, -6.0, 3.0]
	for i: int in ids.size():
		_spawn(String((KINDS[ids[i]] as Array)[0]), dx[i], 0.0)
	await _wait(30)  # his spawn grace (they stand on him from the first tick)
	var touches: Array[int] = []  # frame of every R64 touch, all foes together
	var seen: Dictionary = {}
	var x0: float = _hero.global_position.x
	var moved: float = 0.0
	for f: int in 600:
		await _wait(1)
		moved = maxf(moved, absf(_hero.global_position.x - x0))
		for e: IchorEnemy in _foes:
			if not is_instance_valid(e) or e.r64_contact == null:
				continue
			var k: int = e.get_instance_id()
			var n: int = e.r64_contact.touches
			while int(seen.get(k, 0)) < n:
				touches.append(f)
				seen[k] = int(seen.get(k, 0)) + 1
	touches.sort()
	var min_gap: int = 9999
	for i: int in range(1, touches.size()):
		min_gap = mini(min_gap, touches[i] - touches[i - 1])
	print("R64E NOINPUT touches=%d min_gap=%d moved_px=%d hp=%d/%d" % [touches.size(), min_gap, roundi(moved), _hero.hp, _hero.max_hp])
	assert_int(touches.size()).is_greater_equal(1)
	assert_int(min_gap).is_greater_equal(60)
	assert_float(moved).is_greater(8.0)
	assert_int(_hero.hp).is_greater(0)
