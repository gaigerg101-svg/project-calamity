class_name SnowIcicle
extends Node2D
## Run 37 W: an icicle that falls when he passes under it (S3). It shows itself first: a CRACK drawing for `r37w.icicle_crack_f` ticks, then a DRIP
## (a bead falls from the tip every 14 ticks) for `r37w.icicle_drip_f` ticks (40), then it falls at 7 px a tick and shatters on the first solid;
## one heart if it touches him. It regrows after `r37w.icicle_regrow_f` ticks. Origin = the root (the top). F2 R37 SNOW HAZARDS OFF = it hangs.

const ICE: Color = Color("507a76")
const ICE_HI: Color = Color("7fa3a0")
const ICE_LO: Color = Color("2c545b")
const DRIP: Color = Color("9fc6c8")
const FALL_PX: float = 7.0
const TRIGGER_X: float = 28.0

var length: int = 22
var reach: float = 420.0  ## Run 41 A: how far under its root he sets it off (px). R38's first and second shaft icicles take 110: it cracks when he is near it, and falls after he has climbed past (E's probe: three of three cold runs were hit at the shaft's foot, 370 px below the root).
var state: int = 0  ## 0 hanging, 1 cracked, 2 dripping, 3 falling, 4 shattered
var warn: float = 0.0
var drops: int = 0  ## times it fell (tests)
var _f: int = 0
var _fall_y: float = 0.0
var _land_y: float = 0.0
var _room: SnowRoom = null


static func make(it: Dictionary) -> SnowIcicle:
	var c: SnowIcicle = SnowIcicle.new()
	c.length = int(it.get("len", 22))
	c.reach = float(it.get("reach", 420.0))
	return c


func _ready() -> void:
	add_to_group(&"icicle")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var p: Node = get_parent()
	while p != null and not (p is SnowRoom):
		p = p.get_parent()
	_room = p as SnowRoom


func _physics_process(_d: float) -> void:
	if _room == null or _room.hero == null or not SnowRoom.hazards_on():
		return
	var crack_f: int = SnowRoom.num_i("icicle_crack_f", 6)
	var drip_f: int = SnowRoom.num_i("icicle_drip_f", 40)
	var h: Vector2 = _room.hero.global_position - global_position
	match state:
		0:
			if absf(h.x) <= TRIGGER_X and h.y > float(length) and h.y < reach:
				state = 1
				_f = 0
				_land_y = _ground_below()
				queue_redraw()
		1, 2:
			_f += 1
			warn = clampf(float(_f) / float(crack_f + drip_f), 0.0, 1.0)
			if state == 1 and _f >= crack_f:
				state = 2
			if state == 2 and (_f - crack_f) % 14 == 0:
				queue_redraw()
			if _f >= crack_f + drip_f:
				state = 3
				_fall_y = 0.0
				drops += 1
				queue_redraw()
		3:
			_fall_y += FALL_PX
			var tip: Vector2 = global_position + Vector2(0.0, _fall_y + float(length))
			var hero_pos: Vector2 = _room.hero.global_position
			if absf(hero_pos.x - tip.x) <= 7.0 and hero_pos.y - 44.0 <= tip.y and hero_pos.y >= tip.y - float(length):
				# R55D begin: lane D (Run 55, RULES R6): the icicle is a hazard: its knock stops at an edge and it never takes his last heart (every other hazard's rule)
				if R55Scope.attack_sets():
					R55AttackSets.icicle_hit(_room.hero, tip)
				else:
					_room.hero.take_hit(1, tip)
				# R55D end
				_shatter()
			elif tip.y >= _land_y:
				_shatter()
			else:
				queue_redraw()
		_:
			_f += 1
			if _f >= SnowRoom.num_i("icicle_regrow_f", 300):
				state = 0
				warn = 0.0
				visible = true
				queue_redraw()


func _shatter() -> void:
	state = 4
	_f = 0
	visible = false


## The first solid under the tip (a world ray once, when it cracks): where it will land.
func _ground_below() -> float:
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(global_position + Vector2(0.0, float(length)), global_position + Vector2(0.0, 900.0), Actor.L_WORLD | Actor.L_ONEWAY)
	var r: Dictionary = get_world_2d().direct_space_state.intersect_ray(q)
	return float((r["position"] as Vector2).y) if not r.is_empty() else global_position.y + 900.0


func _draw() -> void:
	var dy: int = int(_fall_y) if state == 3 else 0
	var w: int = 7
	for i: int in length:  # a tapering spike, widest at the root
		var row_w: int = maxi(1, int(round(float(w) * (1.0 - float(i) / float(length)))))
		var x0: int = -(row_w >> 1)
		draw_rect(Rect2(x0, dy + i, row_w, 1), ICE)
		draw_rect(Rect2(x0, dy + i, 1, 1), ICE_HI)
		if row_w > 2:
			draw_rect(Rect2(x0 + row_w - 1, dy + i, 1, 1), ICE_LO)
	if state >= 1 and state <= 2:  # the crack
		draw_rect(Rect2(0, 3, 1, 6), ICE_LO)
		draw_rect(Rect2(-1, 8, 1, 4), ICE_LO)
	if state == 2:  # the drip: a bead falling from the tip
		var k: int = ((_f - SnowRoom.num_i("icicle_crack_f", 6)) % 14)
		draw_rect(Rect2(0, length + k, 1, 2), DRIP)
