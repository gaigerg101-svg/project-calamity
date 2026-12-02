extends SceneTree
## Run 28 W spike (throwaway): builds 6 greybox screen chunks (640x360 each; screen 3 is 640x720, it goes up) as
## PackedScenes in res://tools/r28/w_stream_spike/chunk_N.tscn. Each chunk: 6 parallax layers + 1 dark foreground layer
## from existing big arena PNGs (different PNGs per screen, so nothing is shared through the cache), 20 props from small
## arena pieces, 3 banded lights (made at _ready), a collision floor and 2 one-way platforms.
## Run: python tools/godot_slot.py --timeout 300 -- --headless --path . -s res://tools/r28/w_stream_spike_build.gd

const OUT_DIR: String = "res://tools/r28/w_stream_spike"
const SCREENS: int = 6
const TALL_SCREEN: int = 3
const FACTORS: Array[float] = [0.1, 0.25, 0.45, 0.65, 0.85, 1.0]
const FG_FACTOR: float = 1.2
const PROPS: int = 20


func _initialize() -> void:
	var big: Array[String] = []
	var small: Array[String] = []
	_scan("res://art/arenas", big, small)
	big.sort()
	small.sort()
	print("W_SPIKE_BUILD big=%d small=%d" % [big.size(), small.size()])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var bi: int = 0
	var si: int = 0
	var chunk_script: GDScript = load("res://tools/r28/w_stream_chunk.gd") as GDScript
	for i: int in SCREENS:
		var root: Node2D = Node2D.new()
		root.name = "Chunk%d" % i
		root.set_script(chunk_script)
		root.position = Vector2(float(i) * 640.0, 0.0)
		root.set("screen_index", i)
		root.set("tall", i == TALL_SCREEN)
		root.set("light_sizes", PackedInt32Array([40 + i * 7, 64 + i * 5, 90 + i * 3]))
		var rows: Array[float] = [0.0]
		if i == TALL_SCREEN:
			rows.append(-360.0)
		for row_y: float in rows:
			for k: int in FACTORS.size():
				var tex: Texture2D = load(big[bi % big.size()]) as Texture2D
				bi += 1
				_add_layer(root, tex, FACTORS[k], row_y, k)
		var fg: Texture2D = load(big[bi % big.size()]) as Texture2D
		bi += 1
		var fgs: Sprite2D = _add_layer(root, fg, FG_FACTOR, 0.0, 10)
		fgs.modulate = Color(0.08, 0.07, 0.09)
		for p: int in PROPS:
			var pt: Texture2D = load(small[si % small.size()]) as Texture2D
			si += 1
			var ps: Sprite2D = Sprite2D.new()
			ps.texture = pt
			ps.centered = false
			ps.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			ps.position = Vector2(float(p) * 31.0, 300.0 - float(pt.get_height()) - (360.0 if i == TALL_SCREEN and p % 3 == 0 else 0.0))
			ps.z_index = 1
			_own(root, ps)
		var floor_body: StaticBody2D = StaticBody2D.new()
		_own(root, floor_body)
		var shape: CollisionShape2D = CollisionShape2D.new()
		var rect: RectangleShape2D = RectangleShape2D.new()
		rect.size = Vector2(640.0, 40.0)
		shape.shape = rect
		shape.position = Vector2(320.0, 320.0)
		floor_body.add_child(shape)
		shape.owner = root
		for q: int in 2:
			var plat: CollisionShape2D = CollisionShape2D.new()
			var pr: RectangleShape2D = RectangleShape2D.new()
			pr.size = Vector2(96.0, 8.0)
			plat.shape = pr
			plat.one_way_collision = true
			plat.position = Vector2(180.0 + float(q) * 260.0, 230.0 - (180.0 if i == TALL_SCREEN else 0.0) * float(q + 1))
			floor_body.add_child(plat)
			plat.owner = root
		var packed: PackedScene = PackedScene.new()
		var err: int = packed.pack(root)
		var path: String = "%s/chunk_%d.tscn" % [OUT_DIR, i]
		var serr: int = ResourceSaver.save(packed, path)
		print("W_SPIKE_BUILD %s pack=%d save=%d nodes=%d" % [path, err, serr, root.get_child_count()])
		# the baked variant: the same chunk with its banded lights made HERE, saved as .res textures (no work at _ready)
		var sizes: PackedInt32Array = root.get("light_sizes") as PackedInt32Array
		for k: int in sizes.size():
			var r: int = sizes[k]
			var lt: Texture2D = BandedLight.shape_texture("ellipse", r, maxi(8, r * 3 / 4), 4)
			var img: Image = lt.get_image()
			var it: ImageTexture = ImageTexture.create_from_image(img)
			var tp: String = "%s/chunk_%d_light_%d.res" % [OUT_DIR, i, k]
			ResourceSaver.save(it, tp)
			var l: PointLight2D = PointLight2D.new()
			l.texture = load(tp) as Texture2D
			l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			l.blend_mode = Light2D.BLEND_MODE_ADD
			l.color = Color("c88a3c") if k % 2 == 0 else Color("8fb0c8")
			l.energy = 0.8
			l.position = Vector2(90.0 + float(k) * 170.0, 250.0 - (360.0 if i == TALL_SCREEN and k == 1 else 0.0))
			_own(root, l)
		root.set("light_sizes", PackedInt32Array())
		var packed_b: PackedScene = PackedScene.new()
		packed_b.pack(root)
		var path_b: String = "%s/chunk_%d_baked.tscn" % [OUT_DIR, i]
		print("W_SPIKE_BUILD %s save=%d" % [path_b, ResourceSaver.save(packed_b, path_b)])
		root.free()
	quit(0)


func _add_layer(root: Node2D, tex: Texture2D, pf: float, row_y: float, z: int) -> Sprite2D:
	var s: Sprite2D = Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.position = Vector2((640.0 - float(tex.get_width())) * 0.5, row_y + 360.0 - float(tex.get_height()))
	s.z_index = z - 10
	s.set_meta(&"pf", pf)
	_own(root, s)
	return s


func _own(root: Node2D, n: Node) -> void:
	root.add_child(n)
	n.owner = root


func _scan(dir: String, big: Array[String], small: Array[String]) -> void:
	var d: DirAccess = DirAccess.open(dir)
	if d == null:
		return
	for sub: String in d.get_directories():
		_scan(dir + "/" + sub, big, small)
	for f: String in d.get_files():
		if not f.ends_with(".png") or f.contains("_emit"):
			continue
		var p: String = dir + "/" + f
		if not ResourceLoader.exists(p):
			continue
		var t: Texture2D = load(p) as Texture2D
		if t == null:
			continue
		if t.get_width() >= 800 and t.get_height() == 360:
			big.append(p)
		elif t.get_width() <= 140 and t.get_height() <= 140 and t.get_width() >= 12:
			small.append(p)
