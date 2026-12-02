class_name EnemyEntrance
extends Node2D
## Run 32 L (GG: "things just spawn in, it's so forced"; docs/goal32/LEVEL_DESIGN.md rule 4): an enemy that joins a fight after the room
## began comes in from a place he can see, never out of thin air.
##   &"burrow": it climbs out of the ground at its spot: its drawing starts under the floor (hidden by a strip of the ground's own
##              painting) and rises one whole pixel a tick, the ground shaking and throwing dust; it can't be hit until it stands.
##   &"drop":   it comes down from the canopy: it starts above the top of the screen and descends (a flyer or a hanging husk glides to its
##              spot; a walker falls under its own weight and lands).
## The enemy holds its "spawn" state (no AI, no hits) until it is in. Meta "entrance" = the kind (the no-pop-in test reads it).

const RISE_PX_F: float = 1.0
const DROP_PX_F: float = 3.0
const DUST_EVERY_F: int = 12
const COVER_H: float = 44.0

var enemy: IchorEnemy = null
var kind: StringName = &"burrow"
var target: Vector2 = Vector2.ZERO
var cam: PixelCamera = null
var cover_tex: Texture2D = null  ## the ground's painting under the spot (burrow), with its top-left in world px
var cover_origin: Vector2 = Vector2.ZERO
var f: int = 0
var done: bool = false
var _rise: float = 0.0
var _cover: Sprite2D = null
var _flyer: bool = false


## Adds `e` (not yet in the tree) to `host` through an entrance. Returns the entrance node.
static func bring(host: Node, e: IchorEnemy, at: Vector2, how: StringName, camera: PixelCamera, ground: Sprite2D) -> EnemyEntrance:
	var n: EnemyEntrance = EnemyEntrance.new()
	n.enemy = e
	n.kind = how
	n.target = at
	n.cam = camera
	if ground != null and ground.texture != null:
		n.cover_tex = ground.texture
		n.cover_origin = ground.global_position
	e.set_meta(&"entrance", how)
	if how == &"drop":
		e.position = Vector2(at.x, n._view_top() - 60.0)
	else:
		e.position = at
	host.add_child(n)
	host.add_child(e)
	n._begin()
	return n


func _view_top() -> float:
	if cam != null and is_instance_valid(cam):
		return cam.get_screen_center_position().y - 180.0
	return target.y - 240.0


func _begin() -> void:
	_flyer = enemy.weight == &"light" or enemy is HangingHusk or not enemy.collision_mask & Actor.L_ONEWAY
	if kind == &"burrow":
		var body: Array = enemy.data.get("body", [16, 40]) as Array
		_rise = float(body[1]) + 8.0
		enemy.visual.position.y = _rise
		if cover_tex != null:
			_cover = Sprite2D.new()
			_cover.texture = cover_tex
			_cover.centered = false
			_cover.region_enabled = true
			var lx: float = target.x - cover_origin.x - 30.0
			_cover.region_rect = Rect2(lx, target.y - cover_origin.y, 60.0, COVER_H)
			_cover.global_position = Vector2(target.x - 30.0, target.y)
			_cover.z_as_relative = false
			_cover.z_index = 2
			_cover.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			add_child(_cover)
		_dust()
		if cam != null and is_instance_valid(cam):
			cam.shake(1, int(_rise / RISE_PX_F))


func _physics_process(_d: float) -> void:
	if done:
		return
	if not is_instance_valid(enemy) or enemy.dead:
		_finish()
		return
	f += 1
	if enemy.state == &"spawn":
		enemy.state_f = 0  # held: no AI, no hits, until it is in
	if kind == &"burrow":
		_rise = maxf(0.0, _rise - RISE_PX_F)
		enemy.visual.position.y = _rise
		if f % DUST_EVERY_F == 0:
			_dust()
		if _rise <= 0.0:
			_finish()
	else:
		if _flyer:
			enemy.velocity = Vector2.ZERO
			enemy.global_position.y = minf(target.y, enemy.global_position.y + DROP_PX_F)
			if enemy.global_position.y >= target.y:
				_finish()
		elif enemy.is_on_floor() and f > 4:
			_dust()
			_finish()
		elif f > 240:
			_finish()


func _dust() -> void:
	FxSpawner.spawn_in(get_tree(), R29Fx.pick(&"dust_land", &"r29f_log_land"), target, 1, 0.0)


func _finish() -> void:
	done = true
	if is_instance_valid(enemy) and not enemy.dead:
		enemy.visual.position.y = 0.0
		if enemy.state == &"spawn":
			enemy.state_f = IchorEnemy.SPAWN_F - 6
	if is_instance_valid(_cover):
		_cover.queue_free()
	set_physics_process(false)
	queue_free.call_deferred()
