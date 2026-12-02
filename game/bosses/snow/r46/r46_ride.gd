class_name R46BackRing
extends SnowHook
## Run 46 lane F: the grapple point on Rimefang's back (GG: "maybe you have to grapple onto him"). It is the Snow's own hook ring (SnowHook: steel, cold CYAN studs; never
## crimson: crimson is danger; never gold: gold is parry), so RingIndicator draws its cyan reach / aim marks like any ring's. It shows only while he is staggered (OPEN) or
## ridden, sits on the drawing's `back_anchor` every tick (R46Look), and the boss carries a hanging hero with it (the Veinwyrm's way: veinwyrm.gd _update_parts).
## While ridden the four studs go dark one by one: the ride's clock. Parked far away (and invisible) the rest of the time: the hook never sees it.

const PARK: Vector2 = Vector2(-99999.0, -99999.0)

var parked: bool = true
var clock: float = 1.0  ## 1 = a full ride left, 0 = he throws you now (the studs that stay lit)
var _prev: Vector2 = PARK


func _ready() -> void:
	super._ready()
	park()


## Not SnowHook's whiteout show/hide (it would make a parked ring visible again): only the pulse.
func _physics_process(_d: float) -> void:
	_t += 1
	if _t % PULSE_F == 0:
		queue_redraw()


func park() -> void:
	parked = true
	visible = false
	global_position = PARK
	_prev = PARK
	clock = 1.0


func follow(at: Vector2) -> void:
	var p: Vector2 = at.round()
	_prev = global_position if not parked else p
	parked = false
	visible = true
	global_position = p


## How far the ring moved this tick (what a hanging hero is carried by).
func moved() -> Vector2:
	return Vector2.ZERO if parked else global_position - _prev


func _draw() -> void:
	for p: Vector2i in _px:
		var shade: float = -0.6 * float(p.x) - 0.8 * float(p.y)
		draw_rect(Rect2(Vector2(p), Vector2.ONE), STEEL_HI if shade > 2.0 else (STEEL_MID if shade > -2.5 else STEEL_LO))
	var lit_n: int = ceili(clampf(clock, 0.0, 1.0) * 4.0)
	var studs: Array[Vector2i] = [Vector2i(0, -RADIUS), Vector2i(RADIUS, 0), Vector2i(0, RADIUS), Vector2i(-RADIUS, 0)]
	for i: int in studs.size():
		var c: Color = (STUD_A if (_t / PULSE_F) % 2 == 0 else STUD_B) if i < lit_n else STUD_DARK
		draw_rect(Rect2(Vector2(studs[i]), Vector2.ONE), c)
	draw_rect(Rect2(Vector2(-1, -1), Vector2(2, 2)), STUD_A)  # the anchor point itself, always lit while it shows
