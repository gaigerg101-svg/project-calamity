extends GdUnitTestSuite
## Run 31 F item 1 (GG note 12: "every enemy plays a looping animation after death"). The source: the Forest's death sheet r29f_bark_death is
## a LOOPING leaf storm and FxSpawner never frees a looping sheet, so every Forest kill left one spinning on the spot forever. Now:
##   * the leaf storm is gone within its one loop (~44 ticks), ON and OFF (a fix, not a look);
##   * ON (F2 FX > R31 ENEMY DEATHS): after the death drawing ends no other drawing plays: the body holds its last drawing still, then
##     dissolves (alpha 0/255 by the dither shader) and is freed; every kind of the Forest and the Trials;
##   * OFF = Run 30: the blink from DIE_F - 16, gone at DIE_F.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const KINDS: Array[String] = ["forest/mawroot", "forest/rot_crow", "forest/hanging_husk", "forest/logroller",
	"gilt_duelist/gilt_duelist", "gullet_miner/gullet_miner", "hollow_acolyte/hollow_acolyte", "ichor_thrall/ichor_thrall",
	"lens_warden/lens_warden", "ox_carrier/ox_carrier", "thrall_lancer/thrall_lancer", "warded_pilgrim/warded_pilgrim",
	"mote_moth/mote_moth", "bloat_hound/bloat_hound"]

var _hero: Hero
var _enemies: Array[Node] = []


func before_test() -> void:
	R29Fx._use = {}
	GameState.reset()
	F2Tunables.clear_for_test()
	EnemyFx.register_f2()
	FxSpawner.reload()


func after_test() -> void:
	for e: Node in _enemies:
		if is_instance_valid(e):
			e.free()
	_enemies.clear()
	for s: Node in get_tree().root.find_children("r29f_bark_death*", "AnimatedSprite2D", true, false):
		s.free()
	if is_instance_valid(_hero):
		ForestHazards.clear(get_tree())
		MoveKit.drop(_hero)
	_hero = null
	GameState.reset()
	F2Tunables.clear_for_test()


func _spawn(k: String) -> IchorEnemy:
	if _hero == null:
		_hero = MoveKit.arena(get_tree(), Vector2(120.0, FLOOR_Y))
	var e: IchorEnemy = (load("res://game/enemies/%s.tscn" % k) as PackedScene).instantiate() as IchorEnemy
	_hero.get_parent().add_child(e)
	e.global_position = Vector2(300.0, FLOOR_Y)
	_enemies.append(e)
	if e is Mawroot:
		(e as Mawroot).dormant = true
	for i: int in 30:
		await get_tree().physics_frame
	e.cooldown_f = 100000
	return e


func _storms() -> int:
	return get_tree().root.find_children("r29f_bark_death*", "AnimatedSprite2D", true, false).size()


func test_the_forest_death_storm_plays_once_and_goes_on_and_off() -> void:
	for on: bool in [true, false]:
		F2Tunables.set_value(IchorEnemy.DEATH_ROW, on)
		var e: IchorEnemy = await _spawn("forest/mawroot")
		var before: int = _storms()
		e.die()
		await get_tree().physics_frame
		assert_int(_storms() - before).override_failure_message("no storm spawned (on=%s)" % on).is_equal(1)
		for i: int in 120:
			await get_tree().process_frame
		assert_int(_storms()).override_failure_message("the leaf storm still runs 2 s after the kill (on=%s)" % on).is_equal(0)


## ON: from the tick the death drawing ends, the drawing never changes again until it is freed (a still body, then the dissolve).
func test_no_drawing_plays_after_the_death_drawing_every_kind() -> void:
	F2Tunables.set_value(IchorEnemy.DEATH_ROW, true)
	var bad: Array[String] = []
	for k: String in KINDS:
		var e: IchorEnemy = await _spawn(k)
		e.die()
		var rest: int = -1
		var last_tex: int = 0
		var changes_after: int = 0
		var gone_at: int = -1
		var blinks: int = 0
		var cut_seen: bool = false
		for t: int in 240:
			await get_tree().physics_frame
			if not is_instance_valid(e) or e.is_queued_for_deletion():
				gone_at = t
				break
			if not e.visual.visible:
				continue  # the Bloat Hound pops: no body left standing
			if not e.visible:
				blinks += 1
			var tex: int = e.body_sprite.texture.get_rid().get_id() if e.body_sprite.texture != null else 0
			if rest < 0 and e.state_f >= e.die_fade_f - IchorEnemy.DEATH_HOLD_F:
				rest = t
				last_tex = tex
			elif rest >= 0 and tex != last_tex:
				changes_after += 1
				last_tex = tex
			if e.death_cut() > 0.0:
				cut_seen = true
		if gone_at < 0:
			bad.append("%s never went" % k)
		if changes_after > 0:
			bad.append("%s changed drawing %d times after its death drawing ended" % [k, changes_after])
		if blinks > 0:
			bad.append("%s blinked %d ticks (ON dissolves, never blinks)" % [k, blinks])
		if not cut_seen and k != "bloat_hound/bloat_hound":
			bad.append("%s never dissolved" % k)
		print("R31F DEATH %-30s rest t%d gone t%d" % [k, rest, gone_at])
	assert_array(bad).is_empty()


## The still hold comes AFTER the whole death drawing: a 9-drawing clip is never cut by the fade (Run 30 blinked from tick 32 of 48).
func test_the_fade_waits_for_the_whole_death_drawing() -> void:
	F2Tunables.set_value(IchorEnemy.DEATH_ROW, true)
	var e: IchorEnemy = await _spawn("thrall_lancer/thrall_lancer")
	e.die()
	var clip_end: int = e.death_clip_f()
	assert_int(clip_end).is_greater(40)  # 9 drawings at 12 fps
	assert_int(e.die_fade_f).is_equal(clip_end + IchorEnemy.DEATH_HOLD_F)
	assert_int(e.die_end_f).is_equal(e.die_fade_f + IchorEnemy.DEATH_FADE_F)


func test_off_is_run_30_the_blink_and_48_ticks() -> void:
	F2Tunables.set_value(IchorEnemy.DEATH_ROW, false)
	var e: IchorEnemy = await _spawn("ichor_thrall/ichor_thrall")
	e.die()
	var hidden: int = 0
	var gone_at: int = -1
	for t: int in 80:
		await get_tree().physics_frame
		if not is_instance_valid(e) or e.is_queued_for_deletion():
			gone_at = t
			break
		if not e.visible:
			hidden += 1
		assert_object(e.body_sprite.material).is_null()
	assert_int(hidden).is_greater(0)
	assert_int(gone_at).is_between(IchorEnemy.DIE_F - 2, IchorEnemy.DIE_F + 2)
