class_name WormParts
extends RefCounted
## Things that ride on the Veinwyrm's body (Run 04B C-s1), one per style of play:
##   Ring  an iron ring on a back segment: a grapple anchor that MOVES with the segment (group "grapple_ring", so the Leviathan Line latches it).
##         While the hero hangs from it he is carried along (the worm moves his anchor and him together): that is "riding its back".
##   Pad   on a lit (ripe) segment: a node of group "pogo" so a down-attack in the air bounces off it; the worm gets told which segment it was.
## Both are parked far away (and the hook released) while their segment is under the floor.

const PARK: Vector2 = Vector2(-99999.0, -99999.0)


class Ring:
	extends GrappleRing
	var worm: Veinwyrm = null
	var idx: int = 0
	var parked: bool = true
	var _prev: Vector2 = Vector2.ZERO

	func follow(at: Vector2, usable: bool) -> void:
		if not usable:
			if not parked:
				parked = true
				global_position = WormParts.PARK
				visible = false
			return
		_prev = global_position if not parked else at.round()
		parked = false
		visible = true
		global_position = at.round()

	## How far the ring moved this tick (what the hanging hero is carried by).
	func moved() -> Vector2:
		return global_position - _prev


class Pad:
	extends Node2D
	var worm: Veinwyrm = null
	var idx: int = 0
	var on: bool = false

	func _init() -> void:
		global_position = WormParts.PARK

	func set_on(want: bool, at: Vector2) -> void:
		if want and not on:
			on = true
			add_to_group(&"pogo")
		elif not want and on:
			on = false
			remove_from_group(&"pogo")
		global_position = at.round() if want else WormParts.PARK

	func pogo_rect() -> Rect2:
		return Rect2(global_position + Vector2(-13.0, -15.0), Vector2(26.0, 20.0))

	func on_pogo() -> void:
		if worm != null:
			worm.on_pad_pogo(idx)
