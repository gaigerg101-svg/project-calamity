class_name SnowIce
extends RefCounted
## Run 37 W: ice walls (S3, S6): a wall in group "snow_ice" (SnowChunk.ice_walls) is slick: the wall slide is `r37w.ice_slide_mult` x faster (1.5: 72 -> 108 px/s)
## and the Grip Gauntlets' cling slips 3x faster ("a slight slide"). The hero asks once per sliding tick through ONE hook in Hero._wall_tick
## (`SnowIce.mult(self, side)`); everything else is here. F2 R37 SNOW HAZARDS OFF = every wall grips as before.

static var _probe: RectangleShape2D = RectangleShape2D.new()


## 1.0 on any ordinary wall; the slide multiplier when the wall beside `hero` on `side` (+1 right, -1 left) is ice.
static func mult(hero: Hero, side: int) -> float:
	if side == 0 or not SnowRoom.hazards_on() or hero.get_tree().get_nodes_in_group(&"snow_ice").is_empty():
		return 1.0
	_probe.size = Vector2(2.0, 24.0)
	var q: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
	q.shape = _probe
	q.transform = Transform2D(0.0, hero.global_position + Vector2(float(side) * (Hero.HALF_W + 1.0), -Hero.BODY_H * 0.5))
	q.collision_mask = Actor.L_WORLD
	q.exclude = [hero.get_rid()]
	for r: Dictionary in hero.get_world_2d().direct_space_state.intersect_shape(q, 4):
		var c: Object = r.get("collider") as Object
		if c is Node and (c as Node).is_in_group(&"snow_ice"):
			return SnowRoom.num_f("ice_slide_mult", 1.5)
	return 1.0
