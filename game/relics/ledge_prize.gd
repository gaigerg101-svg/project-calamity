class_name LedgePrize
extends Node2D
## The payoff of the Bottled Sigh strip (kickoff 6.1 beat 8): a gold glint on the ledge only the double jump reaches.
## Touch it and it bursts (pixelfx) and Bridge logs a "payoff" event; it comes back a few seconds later so the lab can be
## replayed. Origin = bottom centre. Drawn in code at native size from the Ichor ramp (lab stand-in art).

const FX_BURST: StringName = &"relic_unlock_burst"
const RESPAWN_F: int = 240
const GOLD: Array[Color] = [Color("8a4410"), Color("e08a14"), Color("ffc934"), Color("fff08a")]
const INK: Color = Color("0b0912")

var taken: int = 0
var hero: Hero

var _gone_f: int = -1
var _age: int = 0


func _ready() -> void:
	add_to_group(&"prizes")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _physics_process(_delta: float) -> void:
	_age += 1
	if _gone_f >= 0:
		_gone_f += 1
		if _gone_f >= RESPAWN_F:
			_gone_f = -1
			visible = true
		return
	if _age % 8 == 0:
		queue_redraw()
	if hero == null:
		hero = get_tree().get_first_node_in_group(&"hero") as Hero
		if hero == null:
			return
	var body: Rect2 = Rect2(hero.global_position + Vector2(-6.0, -46.0), Vector2(12.0, 46.0))
	if body.intersects(Rect2(global_position + Vector2(-8.0, -20.0), Vector2(16.0, 20.0))):
		taken += 1
		_gone_f = 0
		visible = false
		if FxSpawner.has_fx(FX_BURST):
			FxSpawner.spawn_in(get_tree(), FX_BURST, global_position + Vector2(0.0, -8.0), hero.facing, 0.0)
		if has_node(^"/root/Bridge"):
			get_node(^"/root/Bridge").call("event", &"payoff", {"x": global_position.x, "y": global_position.y})


func _draw() -> void:
	var f: int = (_age / 8) % 4
	var y: int = -9 + [0, -1, -1, 0][f]
	# a diamond gem
	for dy: int in range(-4, 5):
		var w: int = 4 - absi(dy)
		draw_rect(Rect2(-w - 1, y + dy, (w + 1) * 2, 1), INK)
	for dy: int in range(-3, 4):
		var w2: int = 3 - absi(dy)
		draw_rect(Rect2(-w2, y + dy, w2 * 2 + 1, 1), GOLD[1] if dy >= 0 else GOLD[2])
	draw_rect(Rect2(-1, y - 2, 1, 2), GOLD[3])
	if f == 1 or f == 2:
		draw_rect(Rect2(5, y - 4, 1, 1), GOLD[3])
		draw_rect(Rect2(-6, y + 2, 1, 1), GOLD[3])
