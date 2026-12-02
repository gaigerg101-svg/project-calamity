class_name R61BHookRing
extends Node2D
## Run 61 B (N17, WORLD > R61 ROUTE): the grapple's first safe use in the Rot Serpent's cleared arena. A Snow hook ring (steel, cold cyan studs:
## never gold) on a steel cord from a canopy root, lowered over LOWER_F ticks the moment the grapple is given, hanging where no jump reaches
## (260 px over the floor; the hook's reach is 300). `reached` turns true when he hangs on it (the hook pulled his chest onto the ring).
## Group "r61b_hook_ring" (the walk's bot finds it). Whole pixels; the cord is 1 px, drawn from the anchor to the ring.

const LOWER_F: int = 40
const CORD: Color = Color("9aa4c8")  ## steel, lit: it must read against the dark canopy at 1x
const CORD_HI: Color = Color("eef4ff")
const BACK: Color = Color("0b0912")  ## the dark edge around the cord and the ring (they hang over the light shaft)

var anchor: Vector2 = Vector2.ZERO  ## the root it hangs from (local to the parent, as `rest`)
var rest: Vector2 = Vector2.ZERO  ## where the ring hangs when lowered
var ring: SnowHook = null
var reached: bool = false
var hero: Hero = null
var _f: int = 0


func _ready() -> void:
	add_to_group(&"r61b_hook_ring")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 41  # over the arena's painted foreground (arena_fg is z 40: a ring under its trunks read as nothing at 1x)
	ring = SnowHook.new()
	ring.name = "Ring"
	ring.lit = true
	add_child(ring)
	_place()


func _physics_process(_d: float) -> void:
	if _f < LOWER_F:
		_f += 1
		_place()
	if not reached and hero != null and is_instance_valid(hero) and hero.grapple != null and hero.grapple.phase != Grapple.PHASE_NONE:
		if (hero.global_position + Vector2(0.0, -28.0)).distance_to(ring.global_position) <= 24.0:
			reached = true


func _place() -> void:
	var k: float = clampf(float(_f) / float(LOWER_F), 0.0, 1.0)
	var e: float = 1.0 - (1.0 - k) * (1.0 - k)  # eases in: the cord pays out fast, then settles
	var at: Vector2 = anchor.lerp(rest, e).round()
	ring.position = at
	queue_redraw()


func _draw() -> void:
	var a: Vector2i = Vector2i(anchor.round())
	var b: Vector2i = Vector2i(ring.position.round()) - Vector2i(0, SnowHook.RADIUS)
	var x: int = a.x
	for y: int in range(mini(a.y, b.y), maxi(a.y, b.y)):
		draw_rect(Rect2(Vector2(x - 1, y), Vector2(3, 1)), BACK)  # a dark edge each side: the cord reads on the light shaft too
		draw_rect(Rect2(Vector2(x, y), Vector2.ONE), CORD_HI if (y % 7) == 0 else CORD)
	var c: Vector2 = ring.position.round()
	if R61Scope.feel():
		return  # the big ring (D's, R61 FEEL) brings its own dark outline
	for p: Vector2i in GrappleRing._circle(SnowHook.RADIUS + 1):  # the ring's dark rim (drawn under it, a child): a steel ring on the light shaft read as nothing
		draw_rect(Rect2(c + Vector2(p), Vector2.ONE), BACK)
	for p: Vector2i in GrappleRing._circle(SnowHook.RADIUS - 1):
		draw_rect(Rect2(c + Vector2(p), Vector2.ONE), BACK)
