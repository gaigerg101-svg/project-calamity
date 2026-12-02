class_name HitReaction
extends Node
## Run 11 lane C (FEEL_SPECS C11): the per-victim half of HitFeedback. One child node per victim (made on its first hit) that
##   * flashes the victim's drawing with the outline-keeping shader (game/feedback/hit_flash.gdshader): a full fill for FILL_F (2) ticks,
##     then only a 1 px bright rim for the rest of `tail` and of the victim's freeze (critic b1: a long full fill read as a broken
##     sprite); white, or white-gold alternating every 2 ticks for a poise break,
##   * jitters the drawing +/-px in x every 2 ticks while the victim is frozen (Actor.hitstop_f > 0), then puts it back.
## It runs BEFORE everything else each physics tick (process_physics_priority -50): it reads the victim's freeze before the victim
## counts it down, and it puts the drawing back before the victim's own tick can move it. The first flash and the first jitter
## step are applied inside the call (the same tick as the contact: 0 ticks of latency).

const NODE_NAME: String = "HitReaction"
const WHITE: Color = Color("f8f2e0")  ## the palette's warm white (the bosses' old flash colour)
const GOLD: Color = Color("ffc934")

static var _mat_white: ShaderMaterial = null
static var _mat_gold: ShaderMaterial = null
static var _mat_white_rim: ShaderMaterial = null
static var _mat_gold_rim: ShaderMaterial = null
const FILL_F: int = 2  ## ticks of full fill; after them only the 1 px rim is lit (for the rest of the flash and of the freeze)

var victim: Node = null
var flash_target: CanvasItem = null
var jitter_target: Node2D = null
var flash_left: int = 0  ## ticks the flash stays on
var max_flash_f: int = -1  ## Run 29 F: a hard cap on the flash in ticks (-1 = none; the Sapheart: 2, its rim never outlasts 2 frames however long the freeze)
var fill_f: int = FILL_F  ## Run 17 A: ticks of full fill for THIS victim (Desire sets 0: its flash is the 1 px rim only, never a white body)
var gold: bool = false   ## the poise-break flash: white and gold every 2 ticks
var jitter_px: int = 0
var flashes: int = 0     ## tests
var _flash_on: bool = false
var _old_mat: Material = null
var _base: Vector2 = Vector2.ZERO
var _jittering: bool = false
var _jit_t: int = 0
var _t: int = 0


static func material_for(gold_flash: bool, rim: bool = false) -> ShaderMaterial:
	if _mat_white == null:
		var sh: Shader = load("res://game/feedback/hit_flash.gdshader") as Shader
		_mat_white = _make(sh, WHITE, false)
		_mat_gold = _make(sh, GOLD, false)
		_mat_white_rim = _make(sh, WHITE, true)
		_mat_gold_rim = _make(sh, GOLD, true)
	if rim:
		return _mat_gold_rim if gold_flash else _mat_white_rim
	return _mat_gold if gold_flash else _mat_white


static func _make(sh: Shader, col: Color, rim: bool) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter(&"flash_color", col)
	m.set_shader_parameter(&"keep_outline", true)
	m.set_shader_parameter(&"rim_only", rim)
	return m


static func is_flash_material(m: Material) -> bool:
	return m != null and (m == _mat_white or m == _mat_gold or m == _mat_white_rim or m == _mat_gold_rim)


## The victim's reaction node (made and added on first use).
static func of(v: Node) -> HitReaction:
	var r: HitReaction = v.get_node_or_null(NodePath(NODE_NAME)) as HitReaction
	if r == null:
		r = HitReaction.new()
		r.name = NODE_NAME
		r.victim = v
		r.process_physics_priority = -50
		v.add_child(r)
	return r


func _frozen() -> bool:
	return victim is Actor and (victim as Actor).hitstop_f > 0


## Flash `target` now, for `tail` ticks (counting this one). A target with a material of its own (a lit sprite) wears
## the flash material meanwhile and gets its own back when the flash ends.
func flash(target: CanvasItem, tail: int, gold_flash: bool = false) -> bool:
	if target == null or not is_instance_valid(target):
		return false
	if _flash_on and flash_target != target:
		_end_flash()
	if not _flash_on:
		# a lit sprite (the room's character-light material) gives its material up for the flash and gets it back after: the flash is
		# unlit on purpose (the brightest thing on screen for 2-3 ticks)
		_old_mat = null if is_flash_material(target.material) else target.material
	flash_target = target
	gold = gold_flash or (gold and _flash_on)
	flash_left = maxi(flash_left if _flash_on else 0, tail)
	_flash_on = true
	_t = 0
	flashes += 1
	_paint()
	return true


## Shake `target` +/-px in x while the victim is frozen (the first step now).
func jitter(target: Node2D, px: int) -> void:
	if target == null or not is_instance_valid(target) or px <= 0:
		return
	if _jittering and jitter_target != target:
		_end_jitter()
	if not _jittering:
		_base = target.position
		_jit_t = 0
	jitter_target = target
	jitter_px = px
	_jittering = true
	jitter_target.position = _base + Vector2(float(px), 0.0)


func is_flashing() -> bool:
	return _flash_on


func is_jittering() -> bool:
	return _jittering


func _paint() -> void:
	if flash_target == null or not is_instance_valid(flash_target):
		return
	var g: bool = gold and (_t / 2) % 2 == 1
	flash_target.material = material_for(g, _t >= fill_f)


func _physics_process(_delta: float) -> void:
	var frozen: bool = _frozen()
	if _flash_on:
		_t += 1
		flash_left -= 1  # real ticks: the full fill shows FILL_F ticks, then the rim; the rim stays while the victim is frozen
		if (flash_left <= 0 and not frozen) or (max_flash_f >= 0 and _t >= max_flash_f):
			_end_flash()
		else:
			_paint()
	if _jittering:
		if frozen:
			_jit_t += 1
			var side: float = 1.0 if (_jit_t / 2) % 2 == 0 else -1.0
			if is_instance_valid(jitter_target):
				jitter_target.position = _base + Vector2(side * float(jitter_px), 0.0)
		else:
			_end_jitter()


func _end_flash() -> void:
	if flash_target != null and is_instance_valid(flash_target):
		if is_flash_material(flash_target.material):
			flash_target.material = _old_mat
	_flash_on = false
	flash_left = 0
	gold = false
	_old_mat = null


func _end_jitter() -> void:
	if jitter_target != null and is_instance_valid(jitter_target):
		jitter_target.position = _base
	_jittering = false


func _exit_tree() -> void:
	_end_flash()
	_end_jitter()
