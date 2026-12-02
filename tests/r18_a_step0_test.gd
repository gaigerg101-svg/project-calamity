extends GdUnitTestSuite
## Run 18 lane A, Step 0 (GG's screenshots after Run 17; each item has a test here):
##   1. no "BREAK" word under the boss bar and no damage number beside it (07_cloister_break.png): a stagger shows on its body only;
##   2. the hero is never drawn inside or on top of Desire's body in play (05_cloister_overlap.png): the push-out holds through its blows
##      (not only after them), and a dash through it is carried out the far side; at most 2 ticks inside (the walkthrough's rule);
##   3. no hooks in phase 2: no hook points, hook rings or chest-ring grapple over the Cloister; its end is a blow at the edge;
##   4. danger marks take the shape of their attack (06_cloister_box_mark.png): never a box.

const ROOM: String = "res://rooms/finale/finale.tscn"

var _room: FinaleRoom
var _hero: Hero
var _d: DesireFinale


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	GameState.reset()
	Projectile.clear_pool()
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = true


func after_test() -> void:
	_drop()
	DesireFinale.push_on = true
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	HeroHud.enabled = true
	GameState.reset()
	F2Tunables.end_test()


func _drop() -> void:
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null
	_hero = null
	_d = null


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load(checkpoint: int) -> void:
	_drop()
	FinaleRoom.start_checkpoint = checkpoint
	FinaleRoom.skip_beats = true
	_room = (load(ROOM) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	_hero = _room.hero
	_d = _room.desire
	await _wait(3)
	F2Tunables.set_value(&"desire_ai", false)  # it does only what the test starts


# ------------------------------------------------------------------ 1. no words on the boss bar
func test_boss_bar_draws_no_break_word_and_no_damage_number() -> void:
	var src: String = FileAccess.get_file_as_string("res://game/ui/boss_bar.gd")
	assert_bool(src.contains("\"BREAK\"")).override_failure_message("the boss bar still writes BREAK").is_false()
	assert_bool(src.contains("\"-%d\" % combo_dmg")).override_failure_message("the boss bar still writes the damage number").is_false()


# ------------------------------------------------------------------ 2. never inside its body
## The longest run of ticks his body is inside its drawn body from the blow's first active tick to the end of the move (he is invulnerable,
## so its hit does not knock him out: the push-out has to).
func _inside_run(checkpoint: int, move: StringName, gap: float) -> int:
	await _load(checkpoint)
	_hero.invulnerable = true
	_d._fx = clampf(_hero.global_position.x + gap, _d.bounds.x, _d.bounds.y)
	_d._snap()
	await _wait(2)
	_d.start_attack(move)
	var on: int = int(_d.mv.get("hit_on", 0))
	var total: int = int(_d.mv.get("total", 120))
	var run: int = 0
	var worst: int = 0
	for i: int in total + 20:
		await _wait(1)
		_hero.hp = maxi(_hero.hp, 3)
		if i < on:
			continue
		if _d.overlaps_hero():
			run += 1
			worst = maxi(worst, run)
		else:
			run = 0
	print("[r18a overlap] %s from %d px: at most %d ticks running inside its body (from its first active tick)" % [move, int(gap), worst])
	return worst


func test_never_inside_during_the_stoop() -> void:  # 05_cloister_overlap: its dive, and he on top of it
	for g: float in [0.0, 40.0]:
		var w: int = await _inside_run(2, &"stoop", g)
		assert_int(w).override_failure_message("the Stoop from %d px: %d ticks inside" % [int(g), w]).is_less_equal(2)


func test_never_inside_during_the_snatch() -> void:
	for g: float in [160.0, -180.0]:
		var w: int = await _inside_run(1, &"lunge", g)
		assert_int(w).override_failure_message("the Snatch from %d px: %d ticks inside" % [int(g), w]).is_less_equal(2)


func test_dash_through_it_comes_out_the_far_side() -> void:
	await _load(1)
	_d.started = true
	_d._fx = _hero.global_position.x + 70.0
	_d._snap()
	await _wait(2)
	var start_x: float = _hero.global_position.x
	Input.action_press(&"move_right")
	await _wait(1)
	Input.action_press(&"dash")
	await _wait(2)
	Input.action_release(&"dash")
	var inside: int = 0
	for i: int in 30:
		await _wait(1)
		if _d.overlaps_hero():
			inside += 1
	Input.action_release(&"move_right")
	print("[r18a overlap] dash through: inside %d ticks, from %.1f to %.1f (it at %.1f)" % [inside, start_x, _hero.global_position.x, _d.global_position.x])
	assert_int(inside).override_failure_message("inside %d ticks on a dash through" % inside).is_less_equal(4)
	assert_float(_hero.global_position.x).override_failure_message("never pushed back the way he came").is_greater(start_x)


# ------------------------------------------------------------------ 3. no hooks in phase 2
func test_no_hook_points_over_the_cloister() -> void:
	await _load(2)
	await _wait(10)
	assert_int(_d.anchors.size()).override_failure_message("hook anchors over the Cloister").is_equal(0)
	var frame: Rect2 = _room.ledge_frame()
	var seen: Array[String] = []
	for n: Node in get_tree().get_nodes_in_group(Grapple.RING_GROUP):
		if n is CanvasItem and (n as CanvasItem).is_visible_in_tree() and n is Node2D and frame.has_point((n as Node2D).global_position):
			seen.append(String(n.get_path()))
	assert_array(seen).override_failure_message("grapple rings in the Cloister: %s" % str(seen)).is_empty()
	assert_object(_room.buttress_hook).override_failure_message("the buttress ring is gone").is_null()
	assert_bool(_d.chest_ring.visible).is_false()


func test_cloister_ends_on_a_blow_at_the_edge_not_a_grapple() -> void:
	F2Tunables.set_value(&"r19_instant_end", false)  # Run 19 A: pins Run 18's ending behind its OFF switch (RETIRE_LIST R14)
	await _load(2)
	_d.begin_cracked()
	for i: int in 240:
		await _wait(1)
		if _d.cracked_f > 0:
			break
	assert_int(_d.cracked_f).override_failure_message("it reached the edge").is_greater(0)
	assert_bool(_d.chest_ring.visible).override_failure_message("no chest ring to grapple").is_false()
	var ended: Array[bool] = [false]
	_d.edge_struck.connect(func() -> void: ended[0] = true)
	var info: HitInfo = HitInfo.new()
	info.damage = 5
	info.attacker = _hero
	_d._on_hit(info)
	assert_bool(ended[0]).override_failure_message("a blow at the edge ends the phase").is_true()


# ------------------------------------------------------------------ 4. danger marks are shaped, never boxes
func test_each_mark_has_the_shape_of_its_attack() -> void:
	assert_str(String(DesireFinaleHazards.DangerMark.shape_for(&"stoop"))).is_equal("column")  # 06: the Stoop's box is now falling light
	assert_str(String(DesireFinaleHazards.DangerMark.shape_for(&"lance"))).is_equal("column")
	assert_str(String(DesireFinaleHazards.DangerMark.shape_for(&"rain"))).is_equal("column")
	assert_str(String(DesireFinaleHazards.DangerMark.shape_for(&"lunge"))).is_equal("line")
	assert_str(String(DesireFinaleHazards.DangerMark.shape_for(&"plunge"))).is_equal("line")
	assert_str(String(DesireFinaleHazards.DangerMark.shape_for(&"shards"))).is_equal("ring")
	assert_str(String(DesireFinaleHazards.DangerMark.shape_for(&"volley"))).is_equal("flare")
	assert_str(String(DesireFinaleHazards.DangerMark.shape_for(&"rake"))).is_equal("glow")


func test_the_marks_draw_no_box_outline() -> void:
	# the drawing code: no end-bar ticks, no outline rects round a whole box, no bracket corners (06_cloister_box_mark.png)
	var src: String = FileAccess.get_file_as_string("res://game/bosses/desire_finale_hazards.gd")
	var mark: String = src.substr(src.find("class DangerMark:"))
	assert_bool(mark.contains("draw_rect(Rect2(x0, y0 + h - 2, w, 2)")).override_failure_message("the old box's floor edge").is_false()
	assert_bool(mark.contains("DangerMark.tile(lvl), Rect2(cx, top_y + upper")).override_failure_message("the old box fill").is_false()
	var floor_mark: String = src.substr(src.find("class FloorMark:"), src.find("class Lance:") - src.find("class FloorMark:"))
	assert_bool(floor_mark.contains("Color(2.2, 2.0, 2.1, 1.0)")).override_failure_message("the floor mark's white end bars").is_false()


func test_a_stoop_mark_in_play_is_a_column() -> void:
	await _load(2)
	_d.start_attack(&"stoop")
	var shape: StringName = &""
	for i: int in 80:
		await _wait(1)
		for n: Node in get_tree().get_nodes_in_group(&"desire_danger_mark"):
			shape = (n as DesireFinaleHazards.DangerMark).shape
		if shape != &"":
			break
	assert_str(String(shape)).override_failure_message("the Stoop showed a mark").is_equal("column")


# ------------------------------------------------------------------ HALLFIX: the Hall always ends
## God mode (he is invulnerable for ever) and he parries: the Last Snatch still meets him (the push-out never takes him off its claw).
func test_last_snatch_parried_in_god_mode_ends_the_hall() -> void:
	F2Tunables.set_value(&"r19_instant_end", false)  # Run 19 A: pins Run 18's ending behind its OFF switch (RETIRE_LIST R14)
	await _load(1)
	F2Tunables.set_value(&"desire_ai", true)
	_hero.invulnerable = true
	_d.started = true
	_d.health.hp = 0
	_d._check_end()
	var ended: Array[bool] = [false]
	_d.last_gift_parried.connect(func() -> void: ended[0] = true)
	for i: int in 900:
		await _wait(1)
		if ended[0]:
			break
		if _d.attack_id == &"last_gift" and _d.state == &"attack" and _d.hitbox.active:
			Input.action_press(&"parry")
			await _wait(1)
			Input.action_release(&"parry")
	print("[r18a hallfix] parried: %s, Last Snatches %d" % [str(ended[0]), _d.last_gifts])
	assert_bool(ended[0]).is_true()


## Nobody parries: after LAST SNATCH TRIES it is spent and the Hall leads on anyway.
func test_unparried_last_snatch_still_ends_the_hall() -> void:
	F2Tunables.set_value(&"r19_instant_end", false)  # Run 19 A: pins Run 18's ending behind its OFF switch (RETIRE_LIST R14)
	await _load(1)
	F2Tunables.set_value(&"desire_ai", true)
	_hero.invulnerable = true
	_d.started = true
	_d.health.hp = 0
	_d._check_end()
	var ended: Array[bool] = [false]
	_d.last_gift_parried.connect(func() -> void: ended[0] = true)
	for i: int in 2400:
		await _wait(1)
		if ended[0]:
			break
	print("[r18a hallfix] unparried: ended %s after %d Last Snatches" % [str(ended[0]), _d.last_gifts])
	assert_bool(ended[0]).is_true()
