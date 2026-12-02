class_name R63EnemyBar
extends Node2D
## Run 63 lane K (C2, FEEL > R63 COMBAT; GG 1 Dec: "give them hetah bars"): a small bar over an enemy once it is hurt. 2 px of fill in the foe's own
## ramp (its aura's light over its aura colour) inside a 1 px ink frame, as wide as its body (12-24 px), 4 px above its hurtbox; shown from the first
## blow, gone 2 s (bar.hide_after_f) after the last one and at once when it dies. Opaque palette colours on whole pixels (top_level, rounded):
## zero-mixel. Never over a boss (only IchorEnemy makes one; bosses are not IchorEnemy). A wave's last foe gets no special bar.

const INK: Color = Color("0b0912")  ## palette master "ink"
const NIGHT: Color = Color("1a1526")  ## palette master "night": the empty part

var enemy: IchorEnemy = null
var _last_hit_f: int = -100000
var _hide_f: int = 120
var _w: int = 16
var _h: int = 2
var _gap: int = 4
var _fill: Color = Color.WHITE
var _under: Color = Color.WHITE
var _shown_frac: float = -1.0


func _ready() -> void:
	top_level = true
	z_index = 40
	visible = false
	var b: Dictionary = R63Combat.data().get("bar", {}) as Dictionary
	_hide_f = int(b.get("hide_after_f", 120))
	_h = int(b.get("height", 2))
	_gap = int(b.get("gap_px", 4))
	if enemy == null:
		return
	var body: Array = enemy.data.get("body", [16, 40]) as Array
	_w = clampi(int(body[0]), int(b.get("min_w", 12)), int(b.get("max_w", 24)))
	var cols: Array = enemy._aura_colors()
	_fill = Color(cols[1] as Color, 1.0)
	_under = Color(cols[0] as Color, 1.0)
	enemy.health.damaged.connect(_on_damaged)
	set_physics_process(true)


func _on_damaged(_amount: int, _hp_left: int) -> void:
	_last_hit_f = Engine.get_physics_frames()


func _physics_process(_delta: float) -> void:
	if enemy == null or not is_instance_valid(enemy):
		queue_free()
		return
	var want: bool = not enemy.dead and enemy.health.hp > 0 and enemy.health.hp < enemy.health.max_hp \
		and Engine.get_physics_frames() - _last_hit_f < _hide_f
	if want != visible:
		visible = want
	if not visible:
		return
	var top: float = enemy.hurtbox.rect.position.y
	global_position = (enemy.global_position + Vector2(0.0, top - float(_gap + _h + 1))).round()
	var frac: float = float(enemy.health.hp) / float(maxi(1, enemy.health.max_hp))
	if not is_equal_approx(frac, _shown_frac):
		_shown_frac = frac
		queue_redraw()


func _draw() -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	var x0: int = -_w / 2
	draw_rect(Rect2i(x0 - 1, -1, _w + 2, _h + 2), INK)
	draw_rect(Rect2i(x0, 0, _w, _h), NIGHT)
	var fw: int = clampi(ceili(float(_w) * _shown_frac), 1, _w)
	draw_rect(Rect2i(x0, 0, fw, _h), _under)
	draw_rect(Rect2i(x0, 0, fw, 1), _fill)  # the light on top: the ramp reads as one small lit bar


## Tests read it.
func fill_px() -> int:
	return clampi(ceili(float(_w) * _shown_frac), 1, _w) if _shown_frac >= 0.0 else 0
