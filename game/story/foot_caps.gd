class_name FootCaps
extends StoryKeyPrompt
## Run 31 lane S (GG note 1: "movement is taught after he already knows it"; research A: no text box, the caps fade after use): the drawn
## key caps standing by his feet (not over his head) the moment he has control. MOVE (the arrows) goes when he has walked a little, JUMP
## when he has jumped once. One cap at a time; it sinks 1 px a few times and is gone (whole pixels, no alpha).

const FEET_GAP: float = 6.0  ## px under his feet (the plate's top)
const SIDE_GAP: float = 14.0  ## px from his middle to the plate when it stands beside his legs
const SINK_F: int = 12  ## ticks the cap sinks before it is gone
const MAX_F: int = 1800  ## 30 s: never stays forever
const MOVE_PX: float = 28.0  ## walked this far: MOVE is learnt
const LAYER: int = 49

static var shown: Array[String] = []  ## tests: every lesson shown, in order
static var learnt: Array[String] = []  ## tests: every lesson used
static var enabled: bool = DisplayServer.get_name() != "headless"  ## the unit tests opt in

var hero: Hero = null
var f: int = 0
var done_f: int = -1
var _x0: float = 0.0


static func show_for(h: Hero, lesson: String) -> FootCaps:
	if not enabled or h == null or h.get_parent() == null:
		return null
	var host: Node = h.get_parent()
	var old: Node = host.get_node_or_null(^"FootCapsLayer")
	if old != null:
		old.free()
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "FootCapsLayer"
	layer.layer = LAYER
	var c: FootCaps = FootCaps.new()
	c.name = "FootCaps"
	c.hero = h
	c._x0 = h.global_position.x
	layer.add_child(c)
	host.add_child(layer)
	c.show_lesson(lesson)
	shown.append(lesson)
	return c


static func reset_for_test() -> void:
	shown.clear()
	learnt.clear()


func used() -> bool:
	if hero == null or not is_instance_valid(hero):
		return true
	match lesson_id:
		"drift", "move":
			return absf(hero.global_position.x - _x0) >= MOVE_PX
		"jump":
			return f > 6 and not hero.is_on_floor() and hero.velocity.y < 0.0
		_:
			return f > 20


func is_done() -> bool:
	return done_f >= 0


func _place() -> void:
	if hero == null or not is_instance_valid(hero):
		return
	if HintTable.on():  # Run 34 U: a signpost on the floor ahead of him, like every other cap (it sinks 1 px a few times when it is learnt)
		avoid = hero
		sink_px = float(mini(maxi(done_f, 0) / 3, 4)) if done_f >= 0 else 0.0
		if _place_planted():
			return
	var at: Vector2 = hero.get_global_transform_with_canvas().origin
	var sink: float = float(mini(maxi(done_f, 0) / 3, 4)) if done_f >= 0 else 0.0
	var y: float = at.y + FEET_GAP + sink
	var x: float = at.x - float(_w) * 0.5
	if y > 360.0 - 36.0:  # no room under him (a floor low on the screen): beside his legs, on the side away from the screen's edge
		y = at.y - 34.0 + sink
		x = at.x + SIDE_GAP if at.x + SIDE_GAP + float(_w) <= 632.0 else at.x - SIDE_GAP - float(_w)
	position = Vector2(roundf(clampf(x, 8.0, 632.0 - float(_w))), roundf(clampf(y, 4.0, 324.0)))
	size = Vector2(float(_w), 34.0)


func _physics_process(_d: float) -> void:
	f += 1
	if done_f < 0 and (used() or f >= MAX_F):
		done_f = 0
		learnt.append(lesson_id)
	elif done_f >= 0:
		done_f += 1
		if done_f >= SINK_F:
			var p: Node = get_parent()
			if p != null and p.name == "FootCapsLayer":
				p.queue_free()
			else:
				queue_free()
