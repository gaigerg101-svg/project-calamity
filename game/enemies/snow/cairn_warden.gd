class_name CairnWarden
extends IchorEnemy
## Run 37 lane E, ENEMIES.md E2 (data/enemies/snow_warden.json). A waymarker cairn that woke: it never moves. Question: COMMIT (bait the beam, then rush in).
## Within range_px and in front of it, its slit swells crimson and the cracks between its stones go crimson for 60 ticks (the tell is its own body: a glint in the slit, and a short
## streak where the beam will end, never a ray), then a beam of ice and Ichor runs along the floor row (14 px thick, 30 px above the floor, 260 px) for 24 ticks. Afterwards its
## heart-gap is OPEN for 64 ticks (the "open" clip): full damage; while closed, a blow takes at most 1.
## Answer: stand off its row (a plank, a jump, a dash through), then run in and hit the open heart.

const CRIMSON: Color = Color("e0314a")
const HOT: Color = Color("ff5a5a")

var beam_layer: Node2D = Node2D.new()
var beams: int = 0  ## tests


func _setup() -> void:
	if not SnowEnemies.gate(self):
		return
	ShotLooks.register_f2()
	beam_layer.name = "Beam"
	beam_layer.z_index = 4
	beam_layer.draw.connect(_draw_beam)
	add_child(beam_layer)


func _think() -> void:
	velocity.x = 0.0
	if hero == null:
		return
	face_hero()
	var dx: float = hero_dx()
	if cooldown_f <= 0 and hero_dist() <= float(data.get("range_px", 300)) and absf(hero.global_position.y - global_position.y) <= float(data.get("dy_px", 90)) and signf(dx) == float(facing) and SnowEnemies.ready():
		var a: Dictionary = attack_data(&"beam")
		SnowEnemies.claim(int(a.get("tell_f", 60)) + (sweep_total() if sweeping() else int(a.get("active_f", 24))))
		begin_attack(&"beam")
		return
	if state != &"idle":
		set_state(&"idle")


func _modify_damage(info: HitInfo) -> int:
	if state == &"recover":
		return info.damage  # the heart is open
	return mini(info.damage, int(data.get("closed_dmg_cap", 1)))


## Run 38 E (rule P1, F2 R38 SHOT LOOKS): the beam SWEEPS: its row starts at head height and slides down to the floor row, slowly (about 1.1 px a tick), then holds low and fades.
func sweeping() -> bool:
	return ShotLooks.enabled() and ShotLooks.look_of(&"snow_warden") == &"slow_beam"


func sweep_total() -> int:
	return int(_sw("sweep_f", 54)) + int(_sw("sweep_hold_f", 8)) + int(_sw("sweep_fade_f", 8))


## Run 40 E (F2 R40 SNOW FAIR, the 2-hit bar): the sweep numbers. ON: data "r40_sweep" (a low band that a jump clears: ENEMIES.md and rule P4 say "jump or step off";
## Run 38's 70 -> 9 px slide over 54 ticks crossed his whole standing height, so only leaving its front worked). OFF: Run 38's numbers exactly.
func _sw(key: String, fallback: float) -> float:
	if SnowEnemies.fair_on():
		var alt: Dictionary = data.get("r40_sweep", {}) as Dictionary
		if alt.has(key):
			return float(alt[key])
	return float(data.get(key, fallback))


## The band's centre height above the floor at attack tick `f` (a straight slide, then it holds).
func band_center(f: int) -> float:
	var sf: float = float(maxi(1, int(_sw("sweep_f", 54))))
	return lerpf(float(_sw("sweep_from_px", 70)), float(_sw("sweep_to_px", 9)), clampf(float(f) / sf, 0.0, 1.0))


func _on_tell_start(_id: StringName) -> void:
	if sweeping():
		atk = atk.duplicate()
		atk["active_f"] = sweep_total()
		var hh: float = float(_sw("sweep_h_px", 12))
		atk["rect"] = [18, -int(band_center(0) + hh * 0.5), int(data.get("beam_len_px", 260)), int(hh)]


func _on_attack_start(_id: StringName) -> void:
	beams += 1


func _tell_tick(_id: StringName, _f: int) -> void:
	beam_layer.queue_redraw()


func _attack_tick(_id: StringName, f: int) -> void:
	beam_layer.queue_redraw()
	if sweeping() and hitbox.active:  # the hit follows the band (the box keeps its marks: one blow a beam)
		var hh: float = float(_sw("sweep_h_px", 12))
		var live: bool = f < int(_sw("sweep_f", 54)) + int(_sw("sweep_hold_f", 8))
		if live:
			hitbox.activate(Rect2(18.0, -(band_center(f) + hh * 0.5), float(data.get("beam_len_px", 260)), hh), facing)
		else:
			hitbox.deactivate()


func _on_attack_end(_id: StringName) -> void:
	beam_layer.queue_redraw()


func _on_interrupted(_id: StringName) -> void:
	beam_layer.queue_redraw()


func _draw_beam() -> void:
	if sweeping() and (state == &"tell" or state == &"attack"):
		_draw_sweep()
		return
	var d: float = float(facing)
	var reach: float = float(data.get("beam_len_px", 260))
	var h: int = int(data.get("beam_h_px", 14))
	var y0: int = -int(data.get("beam_y_px", 30))
	var x0: int = int(round(d * 18.0))
	if state == &"tell" and state_f >= 8:
		# the tell is its own body: the heart seam builds a crimson glow (the sheet's clip), and the beam's ROW lights up in a solid dithered strip that thickens (no outline, no line):
		# an ordered 4 x 4 fill of increasing density, ragged at its far end
		var tell_f: int = int(atk.get("tell_f", 60))
		var k: float = clampf(float(state_f - 8) / float(maxi(1, tell_f - 8)), 0.0, 1.0)
		var dens: int = 2 + int(k * 4.0)
		var hot: bool = state_f >= tell_f - 14
		var c: Color = HOT if hot else CRIMSON
		var n: int = int(reach)
		for i: int in range(0, n):
			var edge: int = mini(i, n - 1 - i)
			var dd: int = dens - (3 if edge < 3 else 0)
			for y: int in range(0, h):
				var yy: int = y if (state_f / 4) % 2 == 0 else (h - 1 - y)
				if int(BAYER[(yy % 4) * 4 + (i % 4)]) < dd:
					var rx: int = x0 + int(d) * i
					beam_layer.draw_rect(Rect2(rx, y0 + y, 1, 1), c)
	elif state == &"attack":
		# the beam: ONE continuous ribbon (lead 05:00): a solid crimson body, a continuous pale core line, a hot band between; the top and bottom edge breathe 0-2 px TOGETHER along the whole
		# length (a step every 3 ticks, never runs or alternating pieces), and it thins and dims in its last 8 active ticks
		var n2: int = int(reach)
		var grow: int = mini(n2, 40 + state_f * 28)
		var act: int = int(atk.get("active_f", 24))
		var left: float = clampf(float(act - state_f) / 8.0, 0.0, 1.0)  # 1 = full; the fade-out
		var thick: int = maxi(2, int(round(float(h) * left)))
		var breathe: int = (state_f / 3) % 3 if left >= 1.0 else 0
		var body: Color = CRIMSON if left >= 0.6 else RED_DIM
		for i: int in range(0, grow):
			var taper: int = 0 if i < n2 - 18 else (18 - (n2 - i)) / 6
			var rows: int = maxi(2, thick - breathe - taper * 2)
			var top: int = y0 + (h - rows) / 2
			var rx: int = x0 + int(d) * i
			beam_layer.draw_rect(Rect2(rx, top, 1, rows), body)
			if rows >= 6:
				beam_layer.draw_rect(Rect2(rx, top + 2, 1, rows - 4), HOT if left >= 0.4 else CRIMSON)
			if rows >= 4:
				beam_layer.draw_rect(Rect2(rx, top + rows / 2 - 1, 1, 2), WHITE_HOT)  # the pale core: a continuous line
		beam_layer.draw_rect(Rect2(x0 - 2 if d > 0.0 else x0 - 3, y0 - 1, 4, h + 2), HOT)  # the mouth at the seam


const BAYER: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
const WHITE_HOT: Color = Color("ffd8c0")
const CORE_WHITE: Color = Color("fff4ea")
const RED_DIM: Color = Color("8a2236")


## The Snow's death puff: solid ice shards, no ring (lead 05:00).
func _death_burst(at: Vector2) -> void:
	SnowEnemies.death_puff(get_parent(), at)


## The slow frost beam (pick r38e_slow_beam: pixelfx arcane/arcane-beam's body, in the Snow's frost ramp with the danger crimson in its core): a pale frost rim over a crimson body, a hot inner
## band, a pale core line, bright pulses that run down it, a flaring mouth and a spray of sparks at its far end. Drawn along the sliding row as 1 px columns (nothing rotated).
## The tell shows BOTH rows before it sweeps: a dithered strip at the start row that thickens, a solid thin guide on the floor row (never dotted).
const FROST_RIM: Color = Color("7aa0c8")
const FROST_DK: Color = Color("3a5a88")


func _draw_sweep() -> void:
	var d: float = float(facing)
	var reach: int = int(data.get("beam_len_px", 260))
	var hh: int = int(_sw("sweep_h_px", 12))
	var x0: int = int(round(d * 18.0))
	if state == &"tell":
		if state_f < 8:
			return
		# Run 38 lead: the start row is a thin SOLID line (never a dithered block); the beam itself carries the width. Each row is closed by a short tick at its far end.
		var tell_f: int = int(atk.get("tell_f", 60))
		var hot: bool = state_f >= tell_f - 14
		var c: Color = HOT if hot else (CRIMSON if state_f >= 26 else RED_DIM)
		var thick: int = 2 if state_f >= tell_f - 24 else 1
		var ys: int = -int(band_center(0))
		var ye: int = -int(float(_sw("sweep_to_px", 9)))
		for i: int in range(0, reach):
			beam_layer.draw_rect(Rect2(x0 + int(d) * i, ys, 1, thick), c)
		beam_layer.draw_rect(Rect2(x0 + int(d) * (reach - 1), ys - 2, 1, thick + 4), c)
		if state_f >= 24:  # where it ends: one solid thin guide on the floor row, as long as the beam
			var gc: Color = RED_DIM if state_f < tell_f - 14 else CRIMSON
			for i: int in range(0, reach):
				beam_layer.draw_rect(Rect2(x0 + int(d) * i, ye, 1, 1), gc)
			beam_layer.draw_rect(Rect2(x0 + int(d) * (reach - 1), ye - 2, 1, 5), gc)
		return
	var sf: int = int(_sw("sweep_f", 54))
	var hold: int = int(_sw("sweep_hold_f", 8))
	var fade: int = int(_sw("sweep_fade_f", 8))
	var f: int = state_f
	var cy: int = -int(band_center(f))
	var left: float = 1.0 if f < sf + hold else clampf(float(sf + hold + fade - f) / float(maxi(1, fade)), 0.0, 1.0)
	var thick: int = maxi(2, int(round(float(hh) * left)))
	var grow: int = mini(reach, 40 + f * 28)
	for i: int in range(0, grow):
		var taper: int = 0 if i < reach - 18 else (18 - (reach - i)) / 6
		var rows: int = maxi(2, thick - taper * 2)
		var top: int = cy - rows / 2
		var rx: int = x0 + int(d) * i
		var body: Color = CRIMSON if left >= 0.6 else RED_DIM
		var pulse: bool = ((i - f * 3) % 26 + 26) % 26 < 6  # a bright pulse runs down the beam
		beam_layer.draw_rect(Rect2(rx, top, 1, rows), body)
		if rows >= 6:
			beam_layer.draw_rect(Rect2(rx, top + 2, 1, rows - 4), HOT if (left >= 0.4 or pulse) else CRIMSON)
			beam_layer.draw_rect(Rect2(rx, top - 1, 1, 1), FROST_RIM if i % 3 != 2 else FROST_DK)  # the frost rim, top and bottom
			beam_layer.draw_rect(Rect2(rx, top + rows, 1, 1), FROST_DK if i % 3 != 1 else FROST_RIM)
		if rows >= 4:
			beam_layer.draw_rect(Rect2(rx, top + rows / 2 - 1, 1, 2), CORE_WHITE if pulse else WHITE_HOT)
	beam_layer.draw_rect(Rect2(x0 - 2 if d > 0.0 else x0 - 3, cy - hh / 2 - 1, 4, hh + 2), HOT)  # the mouth at the seam
	if grow >= reach - 4 and left >= 0.6:  # a spray of sparks where it ends (they flicker, 3 px, never a ring)
		var ex: int = x0 + int(d) * (reach - 1)
		for s2: int in 5:
			var ox: int = ((f * 7 + s2 * 13) % 9) - 4
			var oy: int = ((f * 5 + s2 * 11) % 13) - 6
			beam_layer.draw_rect(Rect2(ex + ox, cy + oy, 1 if s2 % 2 == 0 else 2, 1), WHITE_HOT if s2 % 2 == 0 else HOT)
