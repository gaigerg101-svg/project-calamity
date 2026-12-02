class_name RootGate
extends StaticBody2D
## Run 31 F (the lead: "an encounter blocks progress until cleared where it makes sense"): a tangle of roots across the walk (drawn:
## art/arenas/forest/deep/root_gate.png, cut from the root shaft's own wall), solid from the floor up GATE_H px. open() withers it: the
## collider goes at once and the drawing dissolves in the deaths' ordered dither (alpha 0/255) over WITHER_F ticks.

const TEX: Texture2D = preload("res://art/arenas/forest/deep/root_gate_tall.png")  ## Run 32 L: the root column to the canopy (he jumped the old 140 px gate)
const GATE_H: float = 270.0  ## Run 32 L: under the drawing's tapered top
const WITHER_F: int = 40

var _cs: CollisionShape2D = null
var _sprite: Sprite2D = null
var _mat: ShaderMaterial = null
var _f: int = -1
var _trunk: LockTrunk = null  ## Run 45 W (F2 WORLD > R45 ARENA LOCKS): the two grown trunks that replace the old root column
var _sink_f: int = -1
var is_open: bool = false
## Run 32 L (locked arena, announced): an entry gate starts open (no collider, not drawn) and close() grows it out of the ground behind
## him: the roots push up out of the ground (the drawing shown from its top down, its foot on the floor) over GROW_F ticks, the
## collider on at once. 0 = an exit gate (closed from the start, as Run 31).
var start_open: bool = false
const GROW_F: int = 20
var _grow_f: int = -1


func _ready() -> void:
	collision_layer = Actor.L_WORLD
	collision_mask = 0
	_cs = CollisionShape2D.new()
	var r: RectangleShape2D = RectangleShape2D.new()
	r.size = Vector2(48.0, GATE_H)  # Run 32 L: as wide as its drawn trunk (ragged sides, tapered top)
	_cs.shape = r
	_cs.position = Vector2(0.0, -GATE_H * 0.5)
	if not start_open:  # an entry gate has no collider at all until it closes (nothing invisible stands there)
		add_child(_cs)
	_sprite = Sprite2D.new()
	_sprite.texture = TEX
	_sprite.centered = false
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.position = Vector2(-float(TEX.get_width()) * 0.5, -float(TEX.get_height()) + 4.0)
	_sprite.z_index = -6
	add_child(_sprite)
	add_to_group(&"root_gates")
	if LockTrunk.on():  # Run 45 W: two gnarled trunks that grow out of the floor in dirt and clods (docs/goal45/ITER_W.md row 11); the collider and the lifecycle are unchanged
		_trunk = LockTrunk.new()
		_trunk.name = "LockTrunk"
		_trunk.full_h = GATE_H
		add_child(_trunk)
		_sprite.visible = false
		_trunk.set_shown(0.0 if start_open else GATE_H)
	if start_open:
		is_open = true
		_sprite.visible = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _cs != null and _cs.get_parent() == null:
		_cs.free()  # an entry gate that never closed: its collider was never in the tree


## Run 45 W: the dirt at both feet (whole pixels, brown) and the camera shake: heavy as the trunks rise, light as they sink.
func _burst(sinking: bool) -> void:
	if not is_inside_tree():
		return
	LockTrunk.puff(get_parent(), global_position, sinking)  # the pixelfx dirt at each foot as its trunk breaks the ground + the low billow and the falling clods
	Juice.shake(&"light" if sinking else &"heavy")


## Run 32 L: an open entry gate closes (grows up from the roots, the collider on now).
func close() -> void:
	if not is_open:
		return
	is_open = false
	if _cs.get_parent() == null:
		add_child.call_deferred(_cs)
	_cs.set_deferred(&"disabled", false)
	_f = -1
	_grow_f = 0
	set_physics_process(true)
	if _trunk != null:  # the trunks grow (the dirt, the shake and the height come in _physics_process)
		_sink_f = -1
		return
	_sprite.region_enabled = true
	_sprite.region_rect = Rect2(0.0, 0.0, float(TEX.get_width()), 1.0)
	_sprite.position.y = -1.0 + 4.0
	_sprite.visible = true


func open() -> void:
	if is_open:
		return
	is_open = true
	_cs.set_deferred(&"disabled", true)
	if _trunk != null:  # the trunks sink back the way they grew: a smaller burst, a light shake (the collider is already off)
		_grow_f = -1
		_sink_f = 0
		set_physics_process(true)
		_burst(true)
		return
	_mat = ShaderMaterial.new()
	_mat.shader = IchorEnemy.DITHER_SHADER
	_sprite.material = _mat
	_f = 0


func _physics_process(_d: float) -> void:
	if _trunk != null:
		if _grow_f >= 0:
			_grow_f += 1
			if _grow_f == 1:
				_burst(false)
			_trunk.set_age(_grow_f, true)  # one trunk leads, the others follow a few ticks later (LockTrunk.DELAY_F); each eases out: it leaps, then settles
			if _grow_f >= LockTrunk.END_F:
				_grow_f = -1
				set_physics_process(false)
		elif _sink_f >= 0:
			_sink_f += 1
			_trunk.set_age(_sink_f, false)
			if _sink_f >= LockTrunk.SINK_END_F:
				_sink_f = -1
				set_physics_process(false)
		return
	if _grow_f >= 0:
		_grow_f += 1
		var h: float = ceilf(float(TEX.get_height()) * clampf(float(_grow_f) / float(GROW_F), 0.0, 1.0))
		_sprite.region_rect = Rect2(0.0, 0.0, float(TEX.get_width()), maxf(h, 1.0))
		_sprite.position.y = -maxf(h, 1.0) + 4.0
		if _grow_f % 6 == 1 and is_inside_tree():  # Run 32 L: the cue: earth thrown up at its foot while it rises (no sound: none fits, sounds locked)
			FxSpawner.spawn_in(get_tree(), R29Fx.pick(&"dust_land", &"r29f_log_land"), global_position + Vector2(float((_grow_f / 6) % 3 - 1) * 14.0, 0.0), 1, 0.0)
		if _grow_f >= GROW_F:
			_grow_f = -1
			_sprite.region_enabled = false
		return
	if _f < 0:
		return
	_f += 1
	_mat.set_shader_parameter(&"cut", clampf(float(_f) / float(WITHER_F), 0.0, 1.0))
	if _f >= WITHER_F:
		_sprite.visible = false
		set_physics_process(false)
