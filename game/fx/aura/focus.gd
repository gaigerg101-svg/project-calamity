class_name FocusLook
extends Node2D
## Run 12 lane D (contract 6; "magic gets 2-3 foci: an orb or sigil look on the cast hand"): the focus of the magic form he holds, a small drawing in
## code at his cast hand while the magic is in hand. Whole pixels, Arcanum palette, nothing scaled or rotated (the sigil steps through four drawn poses).
## The kind comes from data/gear.json `focus`: "orb" (a bobbing ball with a highlight), "sigil" (a turning cross in a ring), "prism" (a diamond that glints).

const RAMP: Array[Color] = [Color("2e2273"), Color("5b47c9"), Color("8f80f0"), Color("d0c8ff")]
const OFFSET: Vector2 = Vector2(4.0, -7.0)  ## above and in front of the casting hand, so the gesture shows
const REST: Vector2 = Vector2(11.0, -21.0)  ## from his feet: just off the hand at his side, when he is not casting (pass 2: it floated 20 px out)

var hero: Hero = null
var kind: StringName = &""
var _t: int = 0


static func attach(h: Hero) -> FocusLook:
	var f: FocusLook = FocusLook.new()
	f.name = "FocusLook"
	f.hero = h
	h.add_child(f)
	return f


func _ready() -> void:
	top_level = true
	z_index = 1
	material = LightRoom.emissive_material()


func _physics_process(_delta: float) -> void:
	_t += 1
	if hero == null or not is_instance_valid(hero) or hero.combat == null or hero.visual == null:
		visible = false
		return
	var id: StringName = WeaponForms.form_of(&"arcanum")
	kind = StringName(str(Inventory.item(id).get("focus", ""))) if id != &"" else &""
	var on: bool = kind != &"" and hero.combat.weapon == &"arcanum" and hero.visible
	visible = on
	if not on:
		return
	if hero.combat.runner.running and hero.combat.runner.data != null and hero.combat.runner.data.type == &"arcanum":
		var hand: Vector2 = hero.visual.socket(&"cast_r")
		global_position = (hand + Vector2(OFFSET.x * float(hero.facing), OFFSET.y)).round()
	else:
		global_position = (hero.global_position + Vector2(REST.x * float(hero.facing), REST.y)).round()
	queue_redraw()


func _px(x: int, y: int, c: Color) -> void:
	draw_rect(Rect2(float(x), float(y), 1.0, 1.0), c)


func _draw() -> void:
	match kind:
		&"orb":
			var bob: int = 1 if (_t / 14) % 2 == 0 else 0
			for y: int in range(-2, 3):
				for x: int in range(-2, 3):
					if absi(x) + absi(y) <= 3:
						_px(x, y - bob, RAMP[2] if y < 1 else RAMP[1])
			_px(-1, -1 - bob, RAMP[3])
		&"sigil":
			for q: Vector2i in [Vector2i(-1, -3), Vector2i(0, -3), Vector2i(1, -3), Vector2i(-3, -1), Vector2i(3, -1), Vector2i(-3, 0), Vector2i(3, 0), Vector2i(-3, 1), Vector2i(3, 1), Vector2i(-1, 3), Vector2i(0, 3), Vector2i(1, 3), Vector2i(-2, -2), Vector2i(2, -2), Vector2i(-2, 2), Vector2i(2, 2)]:
				_px(q.x, q.y, RAMP[1])
			var d: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1)]
			var a: Vector2i = d[(_t / 8) % 4]
			for i: int in range(-2, 3):
				_px(a.x * i, a.y * i, RAMP[3])
		&"prism":
			for y: int in range(-3, 4):
				var w: int = 2 - absi(y) / 2
				for x: int in range(-w, w + 1):
					_px(x, y, RAMP[3] if x < 0 else RAMP[2])
			if (_t / 10) % 4 == 0:
				_px(0, -3, Color("f8f2e0"))
				_px(1, -1, Color("f8f2e0"))
