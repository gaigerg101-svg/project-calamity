extends Node2D
## Run 28 W spike (throwaway, not game code): one 640 px screen chunk of the greybox Forest.
## Its parallax layers are Sprite2D children with meta "pf" (the scroll factor); its banded lights are made in _ready
## with BandedLight.shape_texture, the way the game's room lights are (a real first-frame cost, measured by the spike).

@export var screen_index: int = 0
@export var light_sizes: PackedInt32Array = PackedInt32Array()
@export var tall: bool = false

var layers: Array[Sprite2D] = []
var base_x: Array[float] = []
var factors: Array[float] = []
var ready_ms: float = 0.0


func _ready() -> void:
	var t0: int = Time.get_ticks_usec()
	for c: Node in get_children():
		if c is Sprite2D and c.has_meta(&"pf"):
			var s: Sprite2D = c as Sprite2D
			layers.append(s)
			base_x.append(s.position.x)
			factors.append(float(s.get_meta(&"pf")))
	for k: int in light_sizes.size():
		var r: int = light_sizes[k]
		var l: PointLight2D = PointLight2D.new()
		l.texture = BandedLight.shape_texture("ellipse", r, maxi(8, r * 3 / 4), 4)
		l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		l.blend_mode = Light2D.BLEND_MODE_ADD
		l.color = Color("c88a3c") if k % 2 == 0 else Color("8fb0c8")
		l.energy = 0.8
		l.position = Vector2(90.0 + float(k) * 170.0, 250.0 - (360.0 if tall and k == 1 else 0.0))
		add_child(l)
	ready_ms = float(Time.get_ticks_usec() - t0) / 1000.0


## The parallax: a layer with factor f moves f as fast as the camera (f = 1: the play layer; f > 1: the foreground).
func parallax(cam_x: float) -> void:
	var cx: float = position.x + 320.0
	for k: int in layers.size():
		layers[k].position.x = base_x[k] + (cam_x - cx) * (1.0 - factors[k])
