class_name R63RingRim
extends Node2D
## Run 63 lane K (FEEL > R63 COMBAT, the grapple's rim): the ONE ring a press of E would take now (R63Grapple.target) wears an opal rim BEFORE the press:
## a 1 px ring of radius RIM_R around it, its colour stepping through the eye's opal cycle every 8 ticks (silver-white, cyan, violet, rose; never gold),
## whole pixels (top_level, rounded). Nothing while the hook is out, sealed, or the row is OFF.

const RIM_R: int = 16  ## outside the Snow's drawn hook ring (its edge sits at about 13 px: the first room still put the rim ON it)
const STEP_F: int = 8

var hero: Hero = null
var target: Node2D = null  ## tests read it
var _t: int = 0


func _ready() -> void:
	top_level = true
	z_index = 7
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _physics_process(_d: float) -> void:
	_t += 1
	var tg: Node2D = null
	if hero != null and is_instance_valid(hero) and hero.grapple != null and R63Grapple.on() and hero.grapple.phase == Grapple.PHASE_NONE:
		tg = R63Grapple.target(hero.grapple)
	if tg != target:
		target = tg
		queue_redraw()
	if target != null:
		global_position = target.global_position.round()
		if _t % STEP_F == 0:
			queue_redraw()


func _draw() -> void:
	if target == null:
		return
	var col: Color = R63Grapple.OPAL[(_t / STEP_F) % R63Grapple.OPAL.size()]
	for p: Vector2i in GrappleRing._circle(RIM_R):
		draw_rect(Rect2(Vector2(p), Vector2.ONE), col)
