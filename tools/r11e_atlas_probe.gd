extends Node2D
## Run 11 lane E (E-2): is every light picture in use drawn exactly as its texture says? (the "glow box": a light's square showed
## lit where its picture is black). Windowed (lights need the renderer):
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r11e_atlas_probe.tscn
## A grey wall under a near-black CanvasModulate; every light picture the game makes (round radii, the beam and shot capsules) is
## put on its own light, all at once (so they share the light atlas as in play). Each is brought on screen in turn and its lit
## footprint compared texel by texel with its picture: "bad" = pixels lit where the picture is black (or dark where it is lit).
## Variants: as made (with BandedLight.PAD) and with the margin cut off. Writes proofs/r11e/atlas_probe.txt.

var OUT: String = "res://proofs/r11e/atlas_probe.txt"
var lines: PackedStringArray = PackedStringArray()


func _ready() -> void:
	if "--lit" in OS.get_cmdline_user_args():
		OUT = "res://proofs/r11e/atlas_probe_lit.txt"
	if "--churn" in OS.get_cmdline_user_args():
		OUT = OUT.replace(".txt", "_churn.txt")
	var wall: ColorRect = ColorRect.new()
	wall.color = Color(0.5, 0.5, 0.5)
	wall.size = Vector2(640, 360)
	if "--lit" in OS.get_cmdline_user_args():
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = load("res://game/shaders/lit_surface.gdshader") as Shader
		m.set_shader_parameter(&"wash", 0.3)
		wall.material = m
		wall.color = Color(0.11, 0.12, 0.16)
	add_child(wall)
	var cm: CanvasModulate = CanvasModulate.new()
	cm.color = Color(0.1, 0.1, 0.1)
	add_child(cm)
	var cam: Camera2D = Camera2D.new()
	cam.anchor_mode = Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT
	add_child(cam)
	await _frames(3)
	var texs: Array[Texture2D] = []
	var names: PackedStringArray = PackedStringArray()
	for r: int in [8, 12, 16, 20, 24, 32, 36, 40, 48, 64]:
		for n: int in [2, 3]:
			texs.append(BandedLight.band_texture(r, n))
			names.append("round r%d b%d" % [r, n])
		texs.append(BandedLight.band_texture(r, 3, true, 0.0))
		names.append("round r%d b3 hard" % r)
	for l: int in [24, 36, 48, 112, 254, 400, 558]:
		texs.append(BandedLight.capsule_texture(l, 7, 3, 0.0))
		names.append("capsule l%d h7 hard" % l)
	for l: int in [24, 36]:
		for h: int in [5, 6]:
			texs.append(BandedLight.capsule_texture(l, h, 3, -1.0, 4))
			names.append("capsule l%d h%d step4" % [l, h])
	var rots: Array[float] = [0.0, 0.0, 0.0]
	for l: int in [36, 36, 558]:
		texs.append(BandedLight.capsule_texture(l, 6, 3, -1.0, 4) if l == 36 else BandedLight.capsule_texture(l, 7, 3, 0.0))
		names.append("capsule l%d rotated" % l)
	var rot_of: Dictionary = {texs.size() - 3: -0.08, texs.size() - 2: -0.6, texs.size() - 1: 0.3}
	for variant: String in ["pad", "nopad"]:
		var lights: Array[PointLight2D] = []
		for i: int in texs.size():
			var t: Texture2D = texs[i]
			if variant == "nopad":
				var p: int = BandedLight.PAD
				var img: Image = t.get_image().get_region(Rect2i(p, p, t.get_width() - p * 2, t.get_height() - p * 2))
				t = ImageTexture.create_from_image(img)
			var l: PointLight2D = PointLight2D.new()
			l.texture = t
			l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			l.blend_mode = Light2D.BLEND_MODE_ADD
			l.energy = 1.0
			l.position = Vector2(-5000, -5000)
			l.rotation = float(rot_of.get(i, 0.0))  # pixel-ok: a probe of rotated light masks (the beam light is rotated in play)
			add_child(l)
			lights.append(l)
		await _frames(4)
		if "--churn" in OS.get_cmdline_user_args():
			# the rig's old way: a pooled light takes whatever picture its source needs this tick (pictures leave and rejoin the atlas)
			var rng: RandomNumberGenerator = RandomNumberGenerator.new()
			rng.seed = 7
			var pics: Array[Texture2D] = []
			for l: PointLight2D in lights:
				pics.append(l.texture)
			for f: int in 30:
				for k: int in 6:
					var a: int = rng.randi_range(0, lights.size() - 1)
					var b: int = rng.randi_range(0, lights.size() - 1)
					var t: Texture2D = lights[a].texture
					lights[a].texture = lights[b].texture
					lights[b].texture = t
				await get_tree().process_frame
			for i: int in lights.size():
				lights[i].texture = pics[i]
			await _frames(2)
		var bad_total: int = 0
		for i: int in lights.size():
			var l: PointLight2D = lights[i]
			var tw: int = l.texture.get_width()
			var th: int = l.texture.get_height()
			var at: Vector2i = Vector2i(320, 180)
			l.position = Vector2(at)
			await _frames(3)
			await RenderingServer.frame_post_draw
			var shot: Image = get_viewport().get_texture().get_image()
			shot.convert(Image.FORMAT_RGBAF)
			var tex_img: Image = l.texture.get_image()
			var base: float = shot.get_pixel(2, 2).r
			var bad: int = 0
			var lit_px: int = 0
			var ext: int = maxi(tw, th) / 2 + 2
			var bb: Rect2i = Rect2i()
			for sy: int in range(at.y - ext, at.y + ext):
				for sx: int in range(at.x - ext, at.x + ext):
					if sx < 0 or sy < 0 or sx >= 640 or sy >= 360:
						continue
					var lp: Vector2 = (Vector2(sx, sy) + Vector2(0.5, 0.5) - Vector2(at)).rotated(-l.rotation) + Vector2(tw, th) * 0.5
					var tx: int = floori(lp.x)
					var ty: int = floori(lp.y)
					var inside: bool = tx >= 0 and ty >= 0 and tx < tw and ty < th
					var want: bool = inside and tex_img.get_pixel(tx, ty).r > 0.001
					if l.rotation != 0.0 and inside and (absf(lp.x - roundf(lp.x)) < 0.02 or absf(lp.y - roundf(lp.y)) < 0.02):
						continue  # a texel edge under a turned light: either is fine
					var got: bool = shot.get_pixel(sx, sy).r > base + 0.004
					if got:
						lit_px += 1
					if want != got:
						bad += 1
						bb = Rect2i(sx, sy, 1, 1) if bb.size == Vector2i.ZERO else bb.expand(Vector2i(sx, sy))
			bad_total += bad
			lines.append("%s %s tex %dx%d lit %d bad %d at %s%s" % [variant, names[i], tw, th, lit_px, bad, bb, "  <-- BOX" if bad > 4 else ""])
			l.position = Vector2(-5000, -5000)
		lines.append("%s TOTAL bad %d" % [variant, bad_total])
		for l: PointLight2D in lights:
			l.queue_free()
		await _frames(3)
	var f: FileAccess = FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")
	f.close()
	get_tree().quit(0)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame
