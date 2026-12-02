extends GdUnitTestSuite
## Run 45 W (GG 22 Nov: "a crow just floating on nothing", "why is there like a floating beehive"): FloatProbe reads the drawing's own lowest / highest opaque row and asks the physics world for the
## surface under it or the anchor over it. A bird on air FAILS, the same bird on a branch top PASSES, a sac with a cord that ends in nothing FAILS, one that ends in a branch PASSES, and a branch that
## itself floats FAILS (the anchor must be held).

var _host: Node2D = null


class Anchor extends StaticBody2D:
	var held: bool = true

	func float_anchor_supported() -> bool:
		return held


func before_test() -> void:
	_host = Node2D.new()
	add_child(_host)


func after_test() -> void:
	if _host != null and is_instance_valid(_host):
		_host.free()
	_host = null


## A StaticBody2D (the world layer) with a w x h box whose top-left is at (x, y).
func _solid(x: float, y: float, w: float, h: float, held: bool = true) -> Anchor:
	var b: Anchor = Anchor.new()
	b.held = held
	b.collision_layer = Actor.L_WORLD
	var cs: CollisionShape2D = CollisionShape2D.new()
	var r: RectangleShape2D = RectangleShape2D.new()
	r.size = Vector2(w, h)
	cs.shape = r
	b.add_child(cs)
	b.position = Vector2(x + w * 0.5, y + h * 0.5)
	_host.add_child(b)
	return b


## An opaque w x h block drawn with its top-left at (x, y) (a Sprite2D, not centred, a flat PNG-like image).
func _sprite(x: float, y: float, w: int, h: int) -> Sprite2D:
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.4, 0.4, 0.5, 1.0))
	var s: Sprite2D = Sprite2D.new()
	s.texture = ImageTexture.create_from_image(img)
	s.centered = false
	s.position = Vector2(x, y)
	_host.add_child(s)
	return s


func _space() -> PhysicsDirectSpaceState2D:
	return _host.get_world_2d().direct_space_state


func _settle() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame


func test_a_bird_on_air_fails_and_on_a_branch_passes() -> void:
	_solid(0.0, 200.0, 100.0, 8.0)  # the branch, top at y 200
	var bird: Sprite2D = _sprite(40.0, 168.0, 24, 32)  # lowest row ends at y 200: standing
	await _settle()
	var on: Dictionary = FloatProbe.stands(_space(), FloatProbe.rows(bird))
	assert_bool(bool(on["ok"])).is_true()
	bird.position.y = 140.0  # 28 px above the branch: floating
	var off: Dictionary = FloatProbe.stands(_space(), FloatProbe.rows(bird))
	assert_bool(bool(off["ok"])).is_false()
	assert_float(float(off["gap"])).is_equal_approx(28.0, 0.6)
	bird.position.y = 166.0  # 2 px over it: still a stand (the tolerance)
	assert_bool(bool(FloatProbe.stands(_space(), FloatProbe.rows(bird))["ok"])).is_true()
	bird.position.y = 165.0  # 3 px over it: a hover
	assert_bool(bool(FloatProbe.stands(_space(), FloatProbe.rows(bird))["ok"])).is_false()


func test_a_bird_over_nothing_at_all_reports_no_surface() -> void:
	var bird: Sprite2D = _sprite(40.0, 168.0, 24, 32)
	await _settle()
	var r: Dictionary = FloatProbe.stands(_space(), FloatProbe.rows(bird))
	assert_bool(bool(r["ok"])).is_false()
	assert_float(float(r["gap"])).is_equal(INF)


func test_a_sac_hangs_from_a_branch_not_from_air() -> void:
	var branch: Anchor = _solid(0.0, 100.0, 120.0, 8.0)  # bottom at y 108
	var sac: Sprite2D = _sprite(50.0, 102.0, 12, 60)  # the cord's top row sits inside the branch
	await _settle()
	var on: Dictionary = FloatProbe.hangs(_space(), FloatProbe.rows(sac))
	assert_bool(bool(on["ok"])).is_true()
	assert_bool(bool(on["anchor_supported"])).is_true()
	sac.position.y = 130.0  # the cord ends 22 px under the branch
	assert_bool(bool(FloatProbe.hangs(_space(), FloatProbe.rows(sac))["ok"])).is_false()
	sac.position.y = 102.0
	branch.held = false  # a branch with no trunk: the anchor itself floats
	var off: Dictionary = FloatProbe.hangs(_space(), FloatProbe.rows(sac))
	assert_bool(bool(off["ok"])).is_true()
	assert_bool(bool(off["anchor_supported"])).is_false()


func test_a_drawing_with_no_opaque_pixel_is_unreadable_never_a_pass() -> void:
	var img: Image = Image.create(8, 8, false, Image.FORMAT_RGBA8)
	var s: Sprite2D = Sprite2D.new()
	s.texture = ImageTexture.create_from_image(img)
	_host.add_child(s)
	assert_bool(FloatProbe.rows(s).is_empty()).is_true()
	var r: Dictionary = FloatProbe.stands(_space(), {})
	assert_bool(bool(r["ok"])).is_false()
	assert_bool(bool(r.get("unreadable", false))).is_true()
