class_name MoveKit
extends RefCounted
## Shared helpers for the movement test suites (night 01 block B): a flat arena, one-call tape play,
## and row queries. Every suite sets Hero.default_preset itself and puts it back to Hero.DEFAULT_PRESET (Day 01: "classic")
## afterwards. arena() without a preset still means Crisp, so the Night 01 suites keep their numbers.

const HERO_SCENE: String = "res://game/actors/hero.tscn"
const FLOOR_Y: float = 448.0


static func box(parent: Node, rect: Rect2, layer: int = Actor.L_WORLD) -> StaticBody2D:
	var body: StaticBody2D = StaticBody2D.new()
	body.collision_layer = layer
	var cs: CollisionShape2D = CollisionShape2D.new()
	var rs: RectangleShape2D = RectangleShape2D.new()
	rs.size = rect.size
	cs.shape = rs
	cs.position = rect.get_center()
	body.add_child(cs)
	parent.add_child(body)
	return body


## A flat world named "World" (so FxSpawner and the dash trail find /root/World/Effects) with a hero on it.
static func arena(tree: SceneTree, hero_pos: Vector2, preset: String = "crisp", ledge: bool = false) -> Hero:
	Hero.default_preset = preset
	var old: Node = tree.root.get_node_or_null("World")
	if old != null:  # a world a test queue_free()d is still there until the end of the frame and would take the name "World"
		tree.root.remove_child(old)
		old.queue_free()
	var world: Node2D = Node2D.new()
	world.name = "World"
	tree.root.add_child(world)
	var fx: Node2D = Node2D.new()
	fx.name = "Effects"
	world.add_child(fx)
	if ledge:
		box(world, Rect2(-2000, FLOOR_Y, 2200, 64))
		box(world, Rect2(-2000, FLOOR_Y + 160, 6000, 64))
	else:
		box(world, Rect2(-2000, FLOOR_Y, 6000, 64))
	var hero: Hero = (load(HERO_SCENE) as PackedScene).instantiate() as Hero
	hero.position = hero_pos
	world.add_child(hero)
	return hero


static func drop(hero: Hero) -> void:
	var w: Node = hero.get_parent()
	if is_instance_valid(w):
		if w.get_parent() != null:
			w.get_parent().remove_child(w)  # the name "World" is free again at once
		w.queue_free()
	Hero.default_preset = Hero.DEFAULT_PRESET
	var bridge: Node = Engine.get_main_loop().root.get_node("Bridge")
	bridge.call("stop")


## Plays a tape to its end and returns the hero's log rows (row i = after tick i).
static func play(tree: SceneTree, tape_dict: Dictionary) -> Array[Dictionary]:
	var bridge: Node = tree.root.get_node("Bridge")
	bridge.call("play", tape_dict)
	while bridge.get("playing"):
		await tree.physics_frame
	var rows: Array[Dictionary] = []
	for r: Dictionary in (bridge.get("log_rows") as Array[Dictionary]):
		rows.append(r["Hero"] as Dictionary)
	return rows


static func tape(length: int, holds: Dictionary, extra: Dictionary = {}) -> Dictionary:
	var t: Dictionary = {"name": "move_test", "length": length, "holds": holds}
	t.merge(extra)
	return t


static func first(rows: Array[Dictionary], from: int, cond: Callable) -> int:
	for i: int in range(from, rows.size()):
		if cond.call(rows[i]):
			return i
	return -1


static func count_state(rows: Array[Dictionary], state_name: String) -> int:
	var n: int = 0
	for r: Dictionary in rows:
		if r["state"] == state_name:
			n += 1
	return n
