class_name Shrine
extends Node2D
## A relic shrine (kickoff 6.1 beat 3): a small stone altar with the relic hovering over it. Touch it (the hero's
## body overlaps `trigger_rect()`) and the UnlockCeremony starts; once the relic is the hero's the altar is spent.
## Stand-in art is drawn in code at native size, master-palette colours; the relic glints in Ichor gold.
## Origin = bottom centre (on the floor). Group "shrines".

signal touched(shrine: Shrine)

const STONE: Array[Color] = [Color("b5b4d0"), Color("766c98"), Color("4a4166"), Color("2e2742")]
const INK: Color = Color("0b0912")
const GOLD: Array[Color] = [Color("8a4410"), Color("e08a14"), Color("ffc934"), Color("fff08a")]
const TRIGGER: Rect2 = Rect2(-14.0, -40.0, 28.0, 40.0)

@export var relic_id: StringName = &"sigh"

var hero: Hero
var spent: bool = false
var armed: bool = true  ## false while a ceremony runs or after it ended
var _age: int = 0


func _ready() -> void:
	add_to_group(&"shrines")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = -1  # behind the hero


func trigger_rect() -> Rect2:
	return Rect2(global_position + TRIGGER.position, TRIGGER.size)


func _physics_process(_delta: float) -> void:
	_age += 1
	if _age % 6 == 0:
		queue_redraw()
	if hero == null:
		hero = get_tree().get_first_node_in_group(&"hero") as Hero
		if hero == null:
			return
	if spent:
		# the relic was switched off again (F2 menu): once you stand clear of the altar it glows and works again
		if not hero.relics.has(relic_id) and not _hero_inside():
			spent = false
			armed = true
			queue_redraw()
		return
	if not armed:
		return
	if hero.relics.has(relic_id):
		spend()
		return
	if _hero_inside():
		armed = false
		touched.emit(self)


func _hero_inside() -> bool:
	var body: Rect2 = Rect2(hero.global_position + Vector2(-6.0, -46.0), Vector2(12.0, 46.0))
	return body.intersects(trigger_rect())


## The relic is taken: the altar goes dark.
func spend() -> void:
	spent = true
	armed = false
	queue_redraw()


func relic_world_pos() -> Vector2:
	return global_position + Vector2(0.0, -34.0)


func _draw() -> void:
	# altar: a stepped block, ink outline, light from the upper left
	draw_rect(Rect2(-12, -12, 24, 12), INK)
	draw_rect(Rect2(-11, -11, 22, 10), STONE[2])
	draw_rect(Rect2(-11, -11, 22, 1), STONE[1])
	draw_rect(Rect2(-11, -2, 22, 1), STONE[3])
	draw_rect(Rect2(-8, -22, 16, 11), INK)
	draw_rect(Rect2(-7, -21, 14, 10), STONE[2])
	draw_rect(Rect2(-7, -21, 14, 1), STONE[0])
	draw_rect(Rect2(-7, -21, 1, 9), STONE[1])
	draw_rect(Rect2(6, -21, 1, 9), STONE[3])
	if spent:
		return
	# the relic: a small bottle-shaped glint hovering and bobbing 2 px (whole pixels)
	var bob: int = [0, 0, -1, -1, -2, -1, -1, 0][(_age / 6) % 8]
	var y: int = -34 + bob
	draw_rect(Rect2(-3, y - 6, 6, 1), INK)
	draw_rect(Rect2(-2, y - 5, 4, 3), GOLD[2])
	draw_rect(Rect2(-1, y - 5, 1, 2), GOLD[3])
	draw_rect(Rect2(-5, y - 2, 10, 1), INK)
	draw_rect(Rect2(-4, y - 1, 8, 7), GOLD[1])
	draw_rect(Rect2(-3, y, 3, 4), GOLD[3])
	draw_rect(Rect2(-4, y + 5, 8, 1), GOLD[0])
	draw_rect(Rect2(-5, y - 1, 1, 8), INK)
	draw_rect(Rect2(4, y - 1, 1, 8), INK)
	draw_rect(Rect2(-4, y + 6, 8, 1), INK)
	# a glint that steps around the bottle (4 positions)
	var gl: Array[Vector2i] = [Vector2i(-6, y - 3), Vector2i(5, y + 1), Vector2i(-6, y + 4), Vector2i(5, y - 4)]
	var g: Vector2i = gl[(_age / 12) % 4]
	draw_rect(Rect2(g.x, g.y, 1, 1), GOLD[3])
	draw_rect(Rect2(g.x - 1, g.y, 3, 1), GOLD[3])
	draw_rect(Rect2(g.x, g.y - 1, 1, 3), GOLD[3])
