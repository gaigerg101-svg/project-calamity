class_name CrunchPop
extends Node
## Run 28 lane F (Crunch): what a crunch hit does to its target AFTER the contact tick, one child node per target (a new hit restarts it).
##   * the squash: its drawing (feedback_jitter_target, else the body) drops `squash_px` whole pixels for exactly one drawn tick (the
##     contact tick), then comes back by the same delta (never a Godot scale; zero-mixel);
##   * the push: the tick after the target's hit-stop ends it slides `px` whole pixels away from the hitter over `ticks` ticks, easing out,
##     through move_and_collide (a wall stops it). A boss is never pushed (px 0).

const NODE_NAME: String = "CrunchPop"

var victim: Actor = null
var visual: Node2D = null
var dir: int = 1
var px: int = 0
var ticks: int = 6
var squash: int = 0
var born: int = 0
var _moved: int = 0  ## whole pixels of the push already moved
var _t: int = 0  ## ticks of the push done
var _squashed: int = 0  ## pixels the drawing is down now
var _free_seen: bool = false


static func start(v: Actor, d: int, push: int, push_ticks: int, squash_px: int) -> CrunchPop:
	if v == null or not v.is_inside_tree():
		return null
	var c: CrunchPop = v.get_node_or_null(NodePath(NODE_NAME)) as CrunchPop
	if c == null:
		c = CrunchPop.new()
		c.name = NODE_NAME
		c.victim = v
		v.add_child(c)
	c._restore()
	c.dir = d
	c.px = maxi(push, 0)
	c.ticks = maxi(push_ticks, 1)
	c._moved = 0
	c._t = 0
	c._free_seen = false
	c.set_physics_process(true)
	c.born = Engine.get_physics_frames()
	c.visual = null
	if v.has_method(&"feedback_jitter_target"):
		c.visual = v.call(&"feedback_jitter_target") as Node2D
	if squash_px > 0 and c.visual != null:
		c.visual.position.y += float(squash_px)
		c._squashed = squash_px
	return c


func _restore() -> void:
	if _squashed != 0 and is_instance_valid(visual):
		visual.position.y -= float(_squashed)
	_squashed = 0


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(victim):
		queue_free()
		return
	if Engine.get_physics_frames() <= born:
		return  # the contact tick: the squash shows in this tick's drawing
	_restore()
	if px <= 0 or _t >= ticks:
		set_physics_process(false)
		return
	if victim.hitstop_f > 0:
		_free_seen = false
		return
	if not _free_seen:
		_free_seen = true  # its last frozen tick (the Actor counted down to 0 and skipped its tick): the push starts on the next one
		return
	_t += 1
	var f: float = float(_t) / float(ticks)
	var want: int = roundi(float(px) * (1.0 - (1.0 - f) * (1.0 - f)))  # ease out
	var step: int = want - _moved
	if step != 0:
		var col: KinematicCollision2D = victim.move_and_collide(Vector2(float(step * dir), 0.0))
		if col != null:
			_t = ticks  # a wall: the push ends where it stands
		victim.global_position.x = roundf(victim.global_position.x)
		_moved = want


func push_done() -> bool:
	return _t >= ticks or px <= 0
