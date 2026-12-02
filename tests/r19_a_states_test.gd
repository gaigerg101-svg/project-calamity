extends GdUnitTestSuite
## Run 19 lane A (the lead's walk on B2: 345 shared pixels under the kneeling monster; pinned 3 s in the Fall): the drawn resolver in EVERY
## state its body is drawn in play, measured with the walkthrough's own reader (DrawnOverlap, 40 px for more than 2 ticks fails). Each case
## puts him right on its body and gives it 3 ticks. DAMAGE x10.

const ROOM: String = "res://rooms/finale/finale.tscn"

var _room: FinaleRoom
var _hero: Hero
var _d: DesireFinale


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(CheatsPage.DAMAGE_X, 10.0)
	HeroHud.enabled = false
	GameState.reset()
	Projectile.clear_pool()
	FinaleRoom.skip_beats = true


func after_test() -> void:
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	HeroHud.enabled = true
	GameState.reset()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load(cp: int, form: StringName) -> void:
	FinaleRoom.start_checkpoint = cp
	_room = (load(ROOM) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	_hero = _room.hero
	_d = _room.desire
	await _wait(3)
	_hero.invulnerable = true
	if cp == 2:
		_hero.global_position = Vector2(1900.0, float(FinaleRoom.LEDGE_Y) - 1.0)
	for i: int in 300:
		await _wait(1)
		if _d.state == form:
			break
	F2Tunables.set_value(&"desire_ai", false)
	await _wait(30)


## He is put on its body; after 3 ticks no more than 39 of its drawn pixels may be on his (the walkthrough allows 2 ticks).
func _on_it(label: String) -> int:
	_hero.global_position = Vector2(_d.global_position.x, _hero.global_position.y)
	var worst: int = 0
	var run: int = 0
	for i: int in 12:
		await _wait(1)
		var n: int = DrawnOverlap.shared(_d, _hero)
		run = run + 1 if n >= 40 else 0
		worst = maxi(worst, run)
	print("[r19a states] %s: longest run on its body %d ticks (now %d px)" % [label, worst, DrawnOverlap.shared(_d, _hero)])
	return worst


func test_the_monster_in_its_stagger_and_held_on_the_final_blow() -> void:
	await _load(2, &"crawl")
	_d.crawl.stagger_left = 120
	_d.visual.play(&"parried_reel" if _d.visual.has_anim(&"parried_reel") else &"hurt")
	assert_int(await _on_it("crawl stagger")).is_less_equal(2)
	_d.end_phase()  # held, kneeling in its reel, the edge finisher's prompt up
	await _wait(2)
	assert_int(await _on_it("held at the edge")).is_less_equal(2)


func test_the_tall_form_in_its_stagger() -> void:
	await _load(1, &"tall")
	_d.tall.stagger_left = 120
	_d.visual.play(&"p1_stagger")
	_d.tall.hover = 10.0
	assert_int(await _on_it("tall stagger")).is_less_equal(2)


func test_the_winged_form_staggered_and_spent_yields() -> void:
	await _load(3, &"sky")
	_d.fall_open_left = 0
	_d.sky.stagger_left = 120
	_hero.global_position = _d.global_position + Vector2(0.0, 20.0)
	assert_int(await _on_it("sky stagger")).is_less_equal(2)
	_d.begin_spent()  # its change into the true form
	_hero.global_position = _d.global_position + Vector2(0.0, 20.0)
	assert_int(await _on_it("spent / true form")).is_less_equal(2)


## Pinned: he steers into it for 3 s in the Fall; he must keep moving (it flies off him), never held in place.
func test_he_is_never_pinned_against_it_in_the_fall() -> void:
	await _load(3, &"sky")
	_d.fall_open_left = 0
	var still: int = 0
	var worst: int = 0
	var last: Vector2 = _hero.global_position
	for i: int in 180:
		var dirx: float = signf(_d.global_position.x - _hero.global_position.x)
		Input.action_press(&"move_right" if dirx > 0.0 else &"move_left")
		Input.action_release(&"move_left" if dirx > 0.0 else &"move_right")
		await _wait(1)
		var moved: float = (_hero.global_position - last).length()
		still = still + 1 if moved < 0.2 else 0
		worst = maxi(worst, still)
		last = _hero.global_position
	Input.action_release(&"move_left")
	Input.action_release(&"move_right")
	print("[r19a states] steering into it: longest still %d ticks, resolves %d" % [worst, _d.drawn_resolves])
	assert_int(worst).is_less(90)
