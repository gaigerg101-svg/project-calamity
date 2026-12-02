class_name RoomKit
extends RefCounted
## Small test rooms built from a text map with the SAME tiles as the movement lab (solid stone, one-way plank, spike).
## The lab builds its own tileset inside movement_lab.gd (lane A's side of the tree); this is the same drawing, so a light
## room reads like the lab. Legend (one char = one 16 x 16 tile):
##   '#' solid   '-' one-way plank   '^' spike   '.' empty   'P' hero start (feet on the cell floor)
##   '1'..'9' a door (the room script says where each one leads)   'B' the boss mark (the Golem's feet)
##   'L' a lantern light mark (the room puts a banded light there)
## build() returns {solid, oneway, hazards, rect, start, marks}; marks maps a char to the Array of cell-centre Vector2.

const TILE: int = 16
const SOLID: Vector2i = Vector2i(0, 0)
const ONEWAY: Vector2i = Vector2i(1, 0)
const SPIKE: Vector2i = Vector2i(2, 0)


## The room's tiles: solid / one-way / spike layers added to `room` under `before` (the hero), hazards in front of him.
static func build(room: Node2D, rows: PackedStringArray, hero: Node2D) -> Dictionary:
	var ts: TileSet = make_tileset()
	var solid: TileMapLayer = _layer(room, "Solid", ts, hero, false)
	var oneway: TileMapLayer = _layer(room, "OneWay", ts, hero, false)
	oneway.add_to_group(&"oneway")
	var hazards: TileMapLayer = _layer(room, "Hazards", ts, hero, true)
	hazards.add_to_group(&"hazard_tiles")
	var marks: Dictionary = {}
	var start: Vector2 = Vector2.ZERO
	var w: int = 0
	for y: int in rows.size():
		var row: String = rows[y]
		w = maxi(w, row.length())
		for x: int in row.length():
			var cell: Vector2i = Vector2i(x, y)
			var at: Vector2 = Vector2(x * TILE, y * TILE)
			var c: String = row[x]
			match c:
				"#":
					solid.set_cell(cell, 0, SOLID)
				"-":
					oneway.set_cell(cell, 0, ONEWAY)
				"^":
					hazards.set_cell(cell, 0, SPIKE)
				"P":
					start = at + Vector2(TILE * 0.5, TILE)
				".":
					pass
				_:
					if not marks.has(c):
						marks[c] = []
					(marks[c] as Array).append(at + Vector2(TILE * 0.5, TILE))  # the cell's floor centre
	return {"solid": solid, "oneway": oneway, "hazards": hazards, "rect": Rect2(0, 0, w * TILE, rows.size() * TILE),
		"start": start, "marks": marks}


static func _layer(room: Node2D, n: String, ts: TileSet, hero: Node2D, front: bool) -> TileMapLayer:
	var l: TileMapLayer = TileMapLayer.new()
	l.name = n
	l.tile_set = ts
	room.add_child(l)
	room.move_child(l, hero.get_index() + (1 if front else 0))
	return l


## The lab's tiles drawn in code: solid stone, one-way plank, spike (identical to MovementLab._make_tileset).
static func make_tileset() -> TileSet:
	var img: Image = Image.create(TILE * 3, TILE, false, Image.FORMAT_RGBA8)
	var stone: Color = Color(0.27, 0.29, 0.36)
	var stone_hi: Color = Color(0.38, 0.41, 0.5)
	var stone_lo: Color = Color(0.18, 0.19, 0.25)
	img.fill_rect(Rect2i(0, 0, TILE, TILE), stone)
	img.fill_rect(Rect2i(0, 0, TILE, 1), stone_hi)
	img.fill_rect(Rect2i(0, TILE - 1, TILE, 1), stone_lo)
	img.fill_rect(Rect2i(TILE - 1, 0, 1, TILE), stone_lo)
	img.set_pixel(5, 6, stone_lo)
	img.set_pixel(11, 10, stone_hi)
	var wood: Color = Color(0.52, 0.38, 0.24)
	img.fill_rect(Rect2i(TILE, 0, TILE, 4), wood)
	img.fill_rect(Rect2i(TILE, 0, TILE, 1), wood.lightened(0.3))
	img.fill_rect(Rect2i(TILE, 4, TILE, 1), wood.darkened(0.5))
	# Run 16 D (the polish sweep: "platforms with table legs"): no legs. A board joint at the tile's end and a 1 px dithered shadow under the plank.
	img.fill_rect(Rect2i(TILE + 15, 1, 1, 3), wood.darkened(0.3))
	for sx: int in range(0, TILE, 2):
		img.set_pixel(TILE + sx, 5, wood.darkened(0.72))
	var spike: Color = Color(0.78, 0.8, 0.86)
	var spike_lo: Color = Color(0.42, 0.44, 0.52)
	for k: int in 4:
		var cx: int = TILE * 2 + 2 + k * 4
		for h: int in 8:
			var half: int = h / 4
			for dx: int in range(-half, half + 1):
				img.set_pixel(cx + dx, TILE - 8 + h, spike if dx <= 0 else spike_lo)
	img.fill_rect(Rect2i(TILE * 2, TILE - 1, TILE, 1), spike_lo)
	var ts: TileSet = TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, Actor.L_WORLD)
	ts.set_physics_layer_collision_mask(0, 0)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(1, Actor.L_ONEWAY)
	ts.set_physics_layer_collision_mask(1, 0)
	var src: TileSetAtlasSource = TileSetAtlasSource.new()
	src.texture = ImageTexture.create_from_image(img)
	src.texture_region_size = Vector2i(TILE, TILE)
	ts.add_source(src, 0)
	for c: Vector2i in [SOLID, ONEWAY, SPIKE]:
		src.create_tile(c)
	var h: float = TILE * 0.5
	var sd: TileData = src.get_tile_data(SOLID, 0)
	sd.add_collision_polygon(0)
	sd.set_collision_polygon_points(0, 0, PackedVector2Array([Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)]))
	var od: TileData = src.get_tile_data(ONEWAY, 0)
	od.add_collision_polygon(1)
	od.set_collision_polygon_points(1, 0, PackedVector2Array([Vector2(-h, -h), Vector2(h, -h), Vector2(h, -h + 4), Vector2(-h, -h + 4)]))
	od.set_collision_polygon_one_way(1, 0, true)
	return ts


## Tape keys shared by the light rooms: `fx` = [{id, frame, dx, dy}]: at that physics frame the effect `id` (a catalog id such as parry_flash,
## arcanum_sigil_burst) is spawned at the hero's position + (dx, dy): the way a proof tape makes a gold or violet effect light the room.
static func tape_fx(room: Node, tape: Dictionary, frame: int, hero: Node2D) -> void:
	for e: Variant in (tape.get("fx", []) as Array):
		var d: Dictionary = e
		if int(d.get("frame", -1)) == frame:
			FxSpawner.spawn_in(room.get_tree(), StringName(String(d.get("id", ""))), hero.global_position + Vector2(float(d.get("dx", 0)), float(d.get("dy", -24))), hero.facing, 0.0)


## The dark brick wall behind a room (one texel = one pixel): night mortar, dusk bricks with a cloth_mid top edge, a few cracked ones.
## The dark rooms put it in the world layer so their lights have a wall to light.
static func brick_wall(w: int, h: int) -> Image:
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGB8)
	var mortar: Color = Color("1a1526")    # night
	var brick: Color = Color("2e2742")     # dusk
	var brick_hi: Color = Color("4a4166")  # cloth_mid
	img.fill(mortar)
	for row: int in h / 8:
		var shift: int = 8 if row % 2 == 1 else 0
		for bx: int in range(-1, w / 16 + 2):
			var x0: int = bx * 16 + shift
			var alt: bool = ((bx * 7 + row * 13) % 5) == 0
			for y: int in range(row * 8 + 1, row * 8 + 8):
				for x: int in range(maxi(x0 + 1, 0), mini(x0 + 16, w)):
					var c: Color = brick
					if y == row * 8 + 1:
						c = brick_hi if not alt else brick
					elif alt and (x + y) % 3 == 0:
						c = mortar
					img.set_pixel(x, y, c)
	return img
