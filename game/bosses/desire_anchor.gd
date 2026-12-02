class_name DesireAnchor
extends Node2D
## A halo-shard anchor for Desire's second phase (Run 03 B2): a GrappleRing (the Leviathan Line latches on it, the pull brings the hero's chest
## exactly onto the node's origin) with a gold shard of her halo hanging in it. The ring node is lane A's script and is only instanced here.
## The shard is drawn in whole pixels from the palette (a gold diamond with an ivory edge and a white core), bobbing one pixel every 20 frames;
## when it appears it flickers for 12 frames and a gold spark pops (world_desire_smite_hit). No scale, no rotation, no translucency.

const GOLD_DARK: Color = Color("8a4410")
const GOLD_MID: Color = Color("e08a14")
const GOLD_BRIGHT: Color = Color("ffc934")
const GOLD_HI: Color = Color("fff08a")
const IVORY: Color = Color("f8f2e0")
const IVORY_MID: Color = Color("d9cbb0")
const WINE: Color = Color("9a1d3c")
const APPEAR_F: int = 12

var ring: GrappleRing = null
var ivory: bool = false  ## Run 13 A: the finale's anchors are ivory and wine (gold means parry only)
var age: int = 0
var gone: bool = false


func _init() -> void:
	name = "Anchor"


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_to_group(&"desire_anchor")
	add_to_group(LightRoom.EMISSIVE_GROUP)
	ring = FinaleRing.new() if ivory else GrappleRing.new()
	ring.name = "Ring"
	ring.add_to_group(LightRoom.EMISSIVE_GROUP)  # the steel ring and its gold studs stay visible in her dark arena
	add_child(ring)
	global_position = global_position.round()
	FxSpawner.spawn_in(get_tree(), &"world_desire_smite_hit", global_position, 1, 0.0)


static func spawn(parent: Node, at: Vector2, finale_look: bool = false) -> DesireAnchor:
	var a: DesireAnchor = DesireAnchor.new()
	a.ivory = finale_look
	parent.add_child(a)
	a.global_position = at.round()
	return a


func _physics_process(_delta: float) -> void:
	age += 1
	if age <= APPEAR_F or age % 20 == 0:
		queue_redraw()


func is_ready_to_grab() -> bool:
	return age > APPEAR_F and not gone


func _draw() -> void:
	if gone:
		return
	if age <= APPEAR_F and (age / 2) % 2 == 0:
		return  # the flicker of its arrival
	var bob: int = 1 if (age / 20) % 2 == 1 else 0
	# the shard: a tall diamond above-left of the ring, tilted by hand (a 7 x 13 px sliver), hanging so the ring stays the anchor point
	var rows: Array[Vector2i] = [  # (half width, y) from the top
		Vector2i(0, 0), Vector2i(1, 1), Vector2i(2, 2), Vector2i(2, 3), Vector2i(3, 4), Vector2i(3, 5), Vector2i(3, 6),
		Vector2i(2, 7), Vector2i(2, 8), Vector2i(1, 9), Vector2i(1, 10), Vector2i(0, 11),
	]
	var top: int = -15 + bob  # Run 15 A (critic B1): the shard sits on the ring, one solid piece; no thread, no bar
	for r: Vector2i in rows:
		var y: int = top + r.y
		for x: int in range(-r.x, r.x + 1):
			var c: Color = IVORY_MID if ivory else GOLD_BRIGHT
			if x == -r.x and r.x > 0:
				c = IVORY  # the lit edge
			elif x == r.x and r.x > 0:
				c = WINE if ivory else GOLD_MID
			elif x == 0 and r.y >= 3 and r.y <= 8:
				c = IVORY if ivory else GOLD_HI
			draw_rect(Rect2(Vector2(x, y), Vector2.ONE), c)
