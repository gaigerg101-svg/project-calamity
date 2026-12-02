extends Node2D
## Run 57 lead (tools): the FAKE arena the balance stage uses while lane W's rooms/boss/wasteland_r57.tscn does not exist (or with --boss=fake).
## Section 8.3's shape: a trench 232..1512 on a floor at y 296 with walls at both seals, the hero, the boss (tools/r57/fake_boss.gd), a camera that
## frames them both (x only), and the members a stage reads: `hero`, `boss`, `cam`, `floor_y`, `trench`. Built in code (no .tscn); never shipped.

const HERO_SCENE: String = "res://game/actors/hero.tscn"
const BOSS_SCRIPT: String = "res://tools/r57/fake_boss.gd"

var hero: Hero = null
var boss: Actor = null
var cam: Camera2D = null
var floor_y: float = 296.0
var trench: Vector2 = Vector2(232.0, 1512.0)


## Builds the world as /root/World (removing an older one) and returns the arena node.
static func build(tree: SceneTree, seed_v: int, hero_spawn: Vector2) -> Node2D:
	var old: Node = tree.root.get_node_or_null("World")
	if old != null:
		tree.root.remove_child(old)
		old.free()
	Hero.default_preset = "crisp"
	var a: Node2D = (load("res://tools/r57/fake_arena.gd") as GDScript).new() as Node2D
	a.name = "World"
	tree.root.add_child(a)
	tree.current_scene = a
	a.call(&"_make", seed_v, hero_spawn)
	return a


func _make(seed_v: int, hero_spawn: Vector2) -> void:
	var fx: Node2D = Node2D.new()
	fx.name = "Effects"
	add_child(fx)
	var bg: Polygon2D = Polygon2D.new()
	bg.polygon = PackedVector2Array([Vector2(0, -400), Vector2(1800, -400), Vector2(1800, 400), Vector2(0, 400)])
	bg.color = Color("1a1724")
	bg.z_index = -10
	add_child(bg)
	MoveKit.box(self, Rect2(0.0, floor_y, 1800.0, 80.0))
	MoveKit.box(self, Rect2(trench.x - 32.0, -400.0, 32.0, floor_y + 400.0))
	MoveKit.box(self, Rect2(trench.y, -400.0, 32.0, floor_y + 400.0))
	for r: Rect2 in [Rect2(0.0, floor_y, 1800.0, 80.0), Rect2(trench.x - 32.0, -400.0, 32.0, floor_y + 400.0), Rect2(trench.y, -400.0, 32.0, floor_y + 400.0)]:
		var pv: Polygon2D = Polygon2D.new()
		pv.polygon = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
		pv.color = Color("2e2742")
		pv.z_index = -8
		add_child(pv)
	hero = (load(HERO_SCENE) as PackedScene).instantiate() as Hero
	hero.name = "Hero"
	hero.position = hero_spawn if hero_spawn != Vector2.INF else Vector2(trench.x + 60.0, floor_y)
	add_child(hero)
	boss = (load(BOSS_SCRIPT) as GDScript).new() as Actor
	boss.name = "FakeBoss"
	boss.position = Vector2(roundf((trench.x + trench.y) * 0.5), floor_y)
	add_child(boss)
	(boss.get(&"rng") as RandomNumberGenerator).seed = seed_v * 13 + 1
	boss.call(&"setup", self, hero)
	cam = Camera2D.new()
	cam.name = "Camera"
	add_child(cam)
	cam.make_current()
	_frame()


func _physics_process(_d: float) -> void:
	_frame()


## The camera: the middle of the hero and the boss in x (clamped to the trench), fixed in y (the view is y 0..360).
func _frame() -> void:
	if cam == null or hero == null or boss == null:
		return
	var mx: float = (hero.global_position.x + boss.global_position.x) * 0.5
	if absf(hero.global_position.x - boss.global_position.x) > 400.0:
		mx = hero.global_position.x + signf(boss.global_position.x - hero.global_position.x) * 200.0
	cam.global_position = Vector2(roundf(clampf(mx, trench.x - 32.0 + 320.0, trench.y + 32.0 - 320.0)), 180.0)
