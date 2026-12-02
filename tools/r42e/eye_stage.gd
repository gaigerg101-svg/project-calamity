class_name EyeStage
extends RefCounted
## Run 42 lane E: a stage for the Warden's Eye without lane A's scene: the arena's polygons as collision (floor with its pits, the cover piles, the one-way gantry), the hero on it, the Eye at its lens.
## Used by tests/r42_e_eye_test.gd, tools/r42e/eye_balance.gd and tools/r42e/eye_look.gd. The real arena (rooms/boss/wasteland_eye.tscn) is lane A's.

const HERO_SCENE: String = "res://game/actors/hero.tscn"


## Returns {world, hero, eye}. The caller frees `world` (and calls MoveKit.drop(hero) in tests).
static func build(tree: SceneTree, hero_x: float = 380.0) -> Dictionary:
	var a: Dictionary = WardenEye.load_arena()
	Hero.default_preset = "crisp"
	var old: Node = tree.root.get_node_or_null("World")
	if old != null:
		tree.root.remove_child(old)
		old.queue_free()
	var world: Node2D = Node2D.new()
	world.name = "World"
	tree.root.add_child(world)
	var fx: Node2D = Node2D.new()
	fx.name = "Effects"
	world.add_child(fx)
	var sol: Dictionary = a.get("solids", {}) as Dictionary
	var fl: PackedVector2Array = PackedVector2Array()
	for p: Variant in (sol.get("floor", []) as Array):
		fl.append(Vector2(float((p as Array)[0]), float((p as Array)[1])))
	var vis: Polygon2D = Polygon2D.new()  # the stage's own look: flat stone so a still shows the geometry (lane A's scene has the real art)
	vis.polygon = fl
	vis.color = Color("2e2742")
	vis.z_index = -8
	world.add_child(vis)
	var body: StaticBody2D = StaticBody2D.new()
	body.collision_layer = Actor.L_WORLD
	var cp: CollisionPolygon2D = CollisionPolygon2D.new()
	cp.polygon = fl
	body.add_child(cp)
	world.add_child(body)
	for pd: Variant in (a.get("cover_piles", []) as Array):
		var xs: Array = (pd as Dictionary)["x"] as Array
		var top: float = float((pd as Dictionary)["top_y"])
		MoveKit.box(world, Rect2(float(xs[0]), top, float(xs[1]) - float(xs[0]), float(a.get("floor_y", 336.0)) - top))
		var pv: Polygon2D = Polygon2D.new()
		pv.polygon = PackedVector2Array([Vector2(float(xs[0]), top), Vector2(float(xs[1]), top), Vector2(float(xs[1]), float(a.get("floor_y", 336.0))), Vector2(float(xs[0]), float(a.get("floor_y", 336.0)))])
		pv.color = Color("6a5a44")
		pv.z_index = -7
		world.add_child(pv)
	var g: Dictionary = a.get("gantry", {}) as Dictionary
	var gx: Array = g.get("x", [700, 1220]) as Array
	var gb: StaticBody2D = MoveKit.box(world, Rect2(float(gx[0]), float(g.get("y", 184.0)), float(gx[1]) - float(gx[0]), 8.0), Actor.L_ONEWAY)
	(gb.get_child(0) as CollisionShape2D).one_way_collision = true
	var hero: Hero = (load(HERO_SCENE) as PackedScene).instantiate() as Hero
	hero.position = Vector2(hero_x, float(a.get("floor_y", 336.0)))
	world.add_child(hero)
	var eye: WardenEye = WardenEye.new()
	eye.name = "WardenEye"
	world.add_child(eye)
	eye.setup(a, hero)
	return {"world": world, "hero": hero, "eye": eye}
