extends Node2D
## Run 19 B: shader probes. (1) a canvas shader's COLOR already holds the texture (rim_light); (2) undither turns a checker flat.

func _ready() -> void:
	var img: Image = Image.create(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color8(128, 64, 32))
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	var b: Sprite2D = Sprite2D.new()
	b.texture = tex
	b.centered = false
	b.position = Vector2(30, 10)
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load("res://game/story/rim_light.gdshader") as Shader
	m.set_shader_parameter(&"rim_on", 0.0)
	b.material = m
	add_child(b)
	var ck: Image = Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y: int in 16:
		for x: int in 16:
			ck.set_pixel(x, y, Color8(201, 127, 110) if (x + y) % 2 == 0 else Color8(28, 24, 56))
	var c: Control = Control.new()
	c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	c.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	var um: ShaderMaterial = ShaderMaterial.new()
	um.shader = load("res://game/story/undither.gdshader") as Shader
	c.material = um
	var ckt: ImageTexture = ImageTexture.create_from_image(ck)
	var sky: Texture2D = load("res://art/arenas/ride/dawn/00_sky.png") as Texture2D
	c.draw.connect(func() -> void:
		c.draw_texture(sky, Vector2(-64, 0))
		c.draw_texture(ckt, Vector2(60, 10)))
	add_child(c)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var im: Image = get_viewport().get_texture().get_image()
	im.convert(Image.FORMAT_RGBA8)
	im.linear_to_srgb()
	print("PROBE rim ", im.get_pixel(34, 14), " undither ", im.get_pixel(65, 15), " ", im.get_pixel(66, 15))
	var row: Array[String] = []
	for x: int in range(560, 572):
		row.append(im.get_pixel(x, 300 - 56 + 4).to_html(false))
	print("PROBE sky row ", " ".join(row))
	get_tree().quit(0)
