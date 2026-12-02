class_name IchorBurst
extends Node2D
## Run 11 lane B: the Ichor burst when an Ichor-warped enemy dies (and the Bloat Hound's pop, bigger). Shards of Ichor gold and the
## family colour fly out from the body and fall; a 3-tick white-gold core flash first. Single whole pixels and 2x2 chips, palette
## colours, alpha 0 / 255, no randomness (the spread is fixed), so tapes match. Goes to /World/Effects.
## Lead pick 47 (pixelfx collect-burst, ichor ramp) plays instead through EnemyFx; this code burst is the F2 WORLD > ENEMY FX: PIXELFX = OFF look.

const GOLD: Array[Color] = [Color("fff08a"), Color("ffc934"), Color("e08a14")]
const RED: Array[Color] = [Color("f8f2e0"), Color("ff3b2f"), Color("7a3f48")]  ## the dodge red family, no Ferrum ramp step
const LIFE_F: int = 30

var family_color: Color = Color("86e03a")
var radius: float = 1.0  ## 1 = a death burst (about 20 px), 2.4 = the hound's blast (about 48 px)
var t: int = 0
var _bits: Array[Dictionary] = []  ## {p: Vector2, v: Vector2, c: Color, s: int}


static func spawn(tree: SceneTree, at: Vector2, fam: Color, size_mult: float = 1.0) -> IchorBurst:
	# the lead's pixelfx pick wins once it is approved (assets/enemies/fx/enemy_burst, enemy_blast for the hound): this code burst is the stand-in
	# pick 47; the hound's blast is pick 47 recoloured to the dodge red (b2 critic: the burst you dodge reads red)
	if EnemyFx.play(tree, &"enemy_burst" if size_mult <= 1.0 else &"enemy_blast", at + Vector2(0.0, 10.0)):
		return null
	var b: IchorBurst = IchorBurst.new()
	b.name = "IchorBurst"
	b.family_color = fam
	b.radius = size_mult
	b.position = at.round()
	IchorDrop.layer(tree).add_child(b)
	return b


func _ready() -> void:
	var n: int = 14 if radius <= 1.0 else 26
	for i: int in n:
		var ang: float = TAU * float(i) / float(n) + (0.21 if i % 2 == 0 else 0.0)
		var sp: float = (1.6 + float(i % 3) * 0.7) * radius
		var cols: Array[Color] = RED if radius > 1.0 else GOLD  # the hound's blast is a red you dodge
		_bits.append({"p": Vector2.ZERO, "v": Vector2(cos(ang), sin(ang) - 0.6) * sp,
			"c": family_color if (i % 4 == 0 and radius <= 1.0) else cols[i % 3], "s": 2 if i % 3 == 0 else 1})


func _physics_process(_delta: float) -> void:
	t += 1
	for b: Dictionary in _bits:
		var v: Vector2 = b["v"]
		v.y += 0.12
		v *= 0.95
		b["v"] = v
		b["p"] = (b["p"] as Vector2) + v
	queue_redraw()
	if t >= LIFE_F:
		queue_free()


func _draw() -> void:
	if t <= 3:
		var r: int = int(3.0 * radius) + t
		draw_rect(Rect2(Vector2(-r, -1), Vector2(r * 2 + 1, 3)), GOLD[0])
		draw_rect(Rect2(Vector2(-1, -r), Vector2(3, r * 2 + 1)), GOLD[0])
		draw_rect(Rect2(Vector2(-1, -1), Vector2(3, 3)), Color("f8f2e0"))
	for i: int in _bits.size():
		var b: Dictionary = _bits[i]
		if t > LIFE_F - 8 and (t + i) % 2 == 0:
			continue  # the tail blinks out (dither in time, never a fade)
		var s: int = int(b["s"]) if t < LIFE_F / 2 else 1
		draw_rect(Rect2((b["p"] as Vector2).round(), Vector2(s, s)), b["c"] as Color)
