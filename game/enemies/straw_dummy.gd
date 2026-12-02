class_name StrawDummy
extends Actor
## Lab straw target (NOT an enemy): takes hits, rocks back by frame animation (pre-sheared drawings, never
## rotation), flashes white for 2 frames, shows damage numbers, never dies (refills). Pogo-able: it is in
## group "pogo" with pogo_rect() / on_pogo(). Drawn in code at native size from master-palette colours
## (a lab stand-in, so it has no approved art file). Cell 32x48, feet at the bottom centre.

const W: int = 32
const H: int = 48
const ANCHOR: Vector2 = Vector2(16.0, 47.0)
const LEAN: Array[int] = [0, 2, 4, 3, 1]  ## px the top leans away on rock frames 0..4
const ROCK_HOLD_F: int = 3  ## physics frames per rock drawing
const FLASH_F: int = 2
const INK: Color = Color("0b0912")
const STRAW: Array[Color] = [Color("b8a58a"), Color("9c6a42"), Color("6b4230")]  ## light, mid, dark
const POST: Array[Color] = [Color("6b4230"), Color("3b221f")]
const FLASH: Color = Color("f8f2e0")
const GOLD_FLASH: Color = Color("fff08a")  ## palette gold, light: the stun flash alternates this with the white
const PIP_ON: Color = Color("ffc934")
const PIP_OFF: Color = Color("2e2742")
static var _frames: Array[ImageTexture] = []
static var _flash: ImageTexture = null
static var _flash_gold: ImageTexture = null

var health: Health = Health.new()
var hurtbox: Hurtbox = Hurtbox.new()
var sprite: Sprite2D = Sprite2D.new()
var total_damage_taken: int = 0
var hit_count: int = 0
var parried_count: int = 0
var show_numbers: bool = true
## Lab pushes (a sigil burst, a Rampart ram): the dummy slides whole pixels away, waits, and walks back to where it stood.
var knockable: bool = true
var knocked: int = 0  ## pushes taken (tests)

var _rock_f: int = -1
var _flash_f: int = 0
var _away: int = 1
var _kn_left: int = 0  ## px still to slide
var _kn_dir: int = 1
var _kn_pause: int = 0
var _kn_home: float = 0.0  ## where it stood when the first push of a series came
var _kn_active: bool = false  ## a push series is running (sliding, waiting or walking back)
var _kn_ticks: int = 0
## Run 03 A2: the combo counter (hits in a row; it resets after COMBO_GAP_F ticks without one) and its two labels (shadow + text).
const COMBO_GAP_F: int = 75
const KNOCK_MAX_PX: int = 16  ## the slide from home never goes further than this, so a combo stays inside the sword's reach
var combo: int = 0
var best_combo: int = 0
var _combo_gap: int = 0
var _combo_label: Label = null
var _combo_shadow: Label = null
var last_freeze: int = 0  ## the hit-stop frames of the last hit it took (tests)
## Run 04B B1: stun (frames left, counted in the dummy's own ticks, so its hit-stop pauses it), the tier of the last blow, and the poise meter.
var stun_f: int = 0
var stuns: int = 0  ## stuns taken (tests)
var last_tier: StringName = &""
var poise: Poise = null
var _stag_t: int = 0
var _staggered: bool = false
var _pips: PoiseBar = null


func _ready() -> void:
	_build_art()
	add_to_group(&"pogo")
	add_to_group(&"dummies")
	collision_layer = 0
	collision_mask = 0
	health.max_hp = 40
	health.refill_after_f = 90
	health.floor_hp = 1
	health.name = "Health"
	add_child(health)
	hurtbox.name = "Hurtbox"
	hurtbox.team = &"enemy"
	hurtbox.rect = Rect2(-9, -46, 18, 46)
	hurtbox.layer_bit = Actor.L_ENEMY_HURT
	hurtbox.actor = self
	hurtbox.on_hit = on_hit
	add_child(hurtbox)
	sprite.centered = false
	sprite.offset = -ANCHOR
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.texture = _frames[0]
	add_child(sprite)
	Impact.register_f2()  # the IMPACT and POISE rows (a lab without a hero still has them)
	poise = Poise.new().setup(&"dummy", self)
	if poise.max_value > 0.0:
		_pips = PoiseBar.new()
		_pips.name = "PoiseBar"
		_pips.dummy = self
		add_child(_pips)
	if has_node(^"/root/Bridge"):
		get_node(^"/root/Bridge").call("watch", self)
	_draw_behind_hero.call_deferred()


func _tick() -> void:
	_tick_knock()
	_tick_combo()
	if poise != null:
		poise.tick()
	if stun_f > 0:
		stun_f -= 1
	if stun_f > 0 or (poise != null and poise.is_broken()):
		_pose_stagger()
		sprite.flip_h = _away < 0
		return
	if _staggered:  # the stun or the stagger just ended: stand up
		_staggered = false
		_stag_t = 0
		sprite.position = Vector2.ZERO
		sprite.texture = _frames[0]
		_rock_f = -1
		_flash_f = 0
	if _flash_f > 0:
		_flash_f -= 1
		if _flash_f == 0 and _rock_f < 0:
			sprite.texture = _frames[0]
	if _rock_f >= 0:
		_rock_f += 1
		var i: int = _rock_f / ROCK_HOLD_F
		if i >= LEAN.size():
			_rock_f = -1
			sprite.texture = _frames[0]
		elif _flash_f == 0:
			sprite.texture = _frames[i]
	sprite.flip_h = _away < 0


func _tick_combo() -> void:
	if combo <= 0:
		return
	if _combo_label != null and _combo_label.visible:
		_place_combo()
	_combo_gap += 1
	if _combo_gap > COMBO_GAP_F:
		combo = 0
		_show_combo()


## The stunned or staggered pose, once per own tick: the leaned drawing held, a white-gold flash on the first 6 ticks, and either a 1 px shake in
## place (a stun) or a sunk body (a broken poise: it kneels). Whole pixels only.
func _pose_stagger() -> void:
	_staggered = true
	var broken: bool = poise != null and poise.is_broken()
	if broken and _stag_t == 0:  # Run 09 C4: a broken poise drops Ichor (it flies to the hero; game/progression/ichor_drop.gd)
		IchorDrop.spawn(get_tree(), global_position + Vector2(0.0, -30.0), IchorDrop.DUMMY_BREAK_ICHOR)
	if _stag_t < 6:  # F2 HITS > HIT FLASH = OFF also turns the stun flash off (r3_a2)
		sprite.texture = _flash if (_stag_t / 2) % 2 == 0 else _flash_gold
	else:
		sprite.texture = _frames[2]
	if broken:
		sprite.position = Vector2(0.0, 3.0)
	else:
		sprite.position = Vector2(float(((_stag_t / 2) % 2) * 2 - 1), 0.0)
	_stag_t += 1


## A normal target's stun (Impact: finisher 30 f, special 42 f). A longer stun already running is kept.
func stun(frames: int) -> void:
	if frames <= 0:
		return
	if stun_f <= 0:
		_stag_t = 0
		stuns += 1
	stun_f = maxi(stun_f, frames)


func stunned() -> bool:
	return stun_f > 0


func staggered() -> bool:
	return poise != null and poise.is_broken()


## Run 09 C0 (audit V14): the hero is drawn in front of the dummies. Rooms add the dummies after the hero, so a dummy moves
## itself just before the first Hero sibling in its parent's draw order (no z_index change: the room backdrop sits at z 0).
func _draw_behind_hero() -> void:
	var p: Node = get_parent()
	if p == null:
		return
	for c: Node in p.get_children():
		if c is Hero and c.get_index() < get_index():
			p.move_child(self, c.get_index())
			return


## Run 09 C0 (audit V14): only one "N HITS" label on screen: the dummy hit last owns it, the others hide theirs.
static var _combo_owner: StrawDummy = null


## "N HITS" above the damage numbers once there are 2 in a row (F2 COMBO COUNTER). Pixel font at its native size, a 1 px shadow, whole pixels.
func _show_combo() -> void:
	var on: bool = combo >= 2 and F2Tunables.get_b(&"hit_combo", true)
	if on:
		if _combo_owner != null and _combo_owner != self and is_instance_valid(_combo_owner):
			_combo_owner._hide_combo()
		_combo_owner = self
	if _combo_label == null:
		if not on:
			return
		for off: Vector2 in [Vector2(1, 1), Vector2.ZERO]:
			var l: Label = Label.new()
			l.add_theme_font_override(&"font", DamageNumber.pixel_font())
			l.add_theme_font_size_override(&"font_size", DamageNumber.SIZE)
			l.add_theme_color_override(&"font_color", Color("f8f2e0") if off == Vector2.ZERO else Color("0b0912"))  # Run 13 (gold audit): ivory, gold means parry only
			l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			l.position = off + Vector2(-20.0, -76.0)
			l.z_index = 5  # Run 09 C0: the dummy now draws behind the hero; its counter stays on top
			add_child(l)
			if off == Vector2.ZERO:
				_combo_label = l
			else:
				_combo_shadow = l
	_combo_label.visible = on
	_combo_shadow.visible = on
	if on:
		_combo_label.text = "%d HITS" % combo
		_combo_shadow.text = _combo_label.text
		_place_combo()


## Run 11 lane C (critic b1: "4 HI12S", clipped at the top): the combo line sits centred 12 px above the poise pips (the numbers now pop
## beside the body, under the pips), and never leaves the screen: clipped at the top, it slides down to 2 px under the screen's edge.
const COMBO_GAP_PX: float = 12.0
const PIP_TOP_Y: float = -58.0


func _place_combo() -> void:
	if _combo_label == null or not HitFeedback.on():
		return
	var sz: Vector2 = _combo_label.get_combined_minimum_size()
	var glyph_bottom: float = PIP_TOP_Y - COMBO_GAP_PX
	var pos: Vector2 = Vector2(-floorf(sz.x * 0.5), glyph_bottom - sz.y + 3.0)  # the label's box has ~3 px under the glyphs
	if is_inside_tree():
		var screen_top: float = get_viewport().get_canvas_transform().affine_inverse().origin.y
		var top_world: float = global_position.y + pos.y
		if top_world < screen_top + 2.0:
			pos.y += (screen_top + 2.0) - top_world
	pos = pos.round()
	_combo_label.position = pos
	_combo_shadow.position = pos + Vector2(1, 1)


func _hide_combo() -> void:
	if _combo_label != null:
		_combo_label.visible = false
		_combo_shadow.visible = false


func _tick_knock() -> void:
	_kn_ticks += 1
	if _kn_left > 0:
		var step: int = ceili(float(_kn_left) / 3.0)
		position.x += float(_kn_dir * step)
		_kn_left -= step
		_kn_pause = 30
	elif _kn_pause > 0:
		_kn_pause -= 1
	elif _kn_active:
		if absf(position.x - _kn_home) < 1.0:
			position.x = _kn_home
			_kn_active = false
		elif _kn_ticks % 2 == 0:
			position.x += signf(_kn_home - position.x)


## A push: slides `px` whole pixels in direction dir (-1 / +1), then walks back home after a short pause.
func knock(dir: int, px: int) -> void:
	if not knockable or px <= 0 or F2Tunables.get_f(&"hit_knock", 4.0) <= 0.0:  # F2 DUMMY SLIDE 0 = it stays put
		return
	if not _kn_active:
		_kn_home = position.x
		_kn_active = true
	knocked += 1
	_kn_dir = dir
	_kn_left = px
	_kn_pause = 30


## The Rampart Sigil ram bumps it: a small knock and the white flash.
func on_ram(dir: int) -> void:
	knock(dir, 8)
	on_pogo()


func on_hit(info: HitInfo) -> bool:
	var dealt: int = health.take(poise.scaled(info.damage) if poise != null else info.damage)
	if dealt <= 0:
		return false
	total_damage_taken += dealt
	hit_count += 1
	last_freeze = info.hitstop_f
	last_tier = info.tier
	_away = 1 if global_position.x >= info.source_pos.x else -1
	_rock_f = 0
	_flash_f = HitFeel.flash_tail(dealt, info.crit)
	if _flash_f > 0:
		sprite.texture = _flash
	else:
		sprite.texture = _frames[0]
	# Run 04B B1: the tier's stun and poise (a normal hit does neither)
	if info.stun_f > 0:
		stun(info.stun_f)
		sprite.texture = _flash  # Run 22 (R22-L9): HIT FLASH retired, always white
		sprite.position = Vector2.ZERO
	if poise != null:
		poise.hit(info)
	# Run 11 lane C: the hit-feedback API (the weight freeze and Events.hit_feedback; the dummy keeps its own flash and number)
	HitFeedback.apply(get_tree(), self, info, {&"dealt": dealt, &"no_flash": true, &"no_number": true})
	# Run 03 A2: a small slide away from every hit (F2 DUMMY SLIDE), never further than KNOCK_MAX_PX from where it stood
	var slide: int = roundi(F2Tunables.get_f(&"hit_knock", 4.0)) + (2 if dealt >= 3 else 0)
	if Impact.enabled() and info.tier == Impact.FINISHER:
		slide = roundi(F2Tunables.get_f(&"imp_push_finisher", 10.0))
	elif Impact.enabled() and info.tier == Impact.SPECIAL:
		slide = roundi(F2Tunables.get_f(&"imp_push_special", 16.0))
	if slide > 0 and knockable:
		var from_home: float = absf(position.x - _kn_home) if _kn_active else 0.0
		var room: int = KNOCK_MAX_PX - int(ceilf(from_home)) if (_kn_active and signf(position.x - _kn_home) == float(_away)) else KNOCK_MAX_PX
		knock(_away, clampi(slide, 0, maxi(room, 0)))
	combo += 1
	best_combo = maxi(best_combo, combo)
	_combo_gap = 0
	_show_combo()
	if show_numbers and F2Tunables.get_b(&"hit_numbers", true):
		var num_col: Color = Color("ffc934") if (info.riposte or info.crit) else Color("fff08a")
		if HitFeedback.on():  # Run 11 lane C (critic b1): beside the body, below the pips and the combo line; a beam's ticks count up in one number
			HitFeedback.number(get_tree(), global_position + Vector2(float(_away) * 16.0, -36.0), dealt, num_col, info.crit, self)
		else:
			DamageNumber.spawn(get_tree(), global_position + Vector2(float(_away) * 6.0, -50.0), dealt, num_col)
	return true


func pogo_rect() -> Rect2:
	return Rect2(global_position + Vector2(-9, -46), Vector2(18, 10))  # inside the hurtbox: the blow lands on the bounce frame


func on_pogo() -> void:
	_rock_f = 0
	_flash_f = FLASH_F
	sprite.texture = _flash


func on_parried(_by: Node) -> void:
	parried_count += 1


func log_state() -> Dictionary:
	var d: Dictionary = super.log_state()
	d["hp"] = health.hp
	d["dmg"] = total_damage_taken
	d["hits"] = hit_count
	d["stun"] = stun_f
	return d


# ------------------------------------------------------------------ art (built once, shared)
func _build_art() -> void:
	if not _frames.is_empty():
		return
	var base: Image = _draw_base()
	for lean: int in LEAN:
		_frames.append(ImageTexture.create_from_image(_shear(base, lean)))
	var fl: Image = _draw_base()
	for y: int in H:
		for x: int in W:
			var c: Color = fl.get_pixel(x, y)
			if c.a > 0.0 and c != INK:
				fl.set_pixel(x, y, FLASH)
	_flash = ImageTexture.create_from_image(_shear(fl, 1))
	var fg: Image = _draw_base()
	for y: int in H:
		for x: int in W:
			var c2: Color = fg.get_pixel(x, y)
			if c2.a > 0.0 and c2 != INK:
				fg.set_pixel(x, y, GOLD_FLASH)
	_flash_gold = ImageTexture.create_from_image(_shear(fg, 1))


static func _shade(nx: float, ny: float) -> int:
	var d: float = nx * -0.55 + ny * -0.72
	if d > 0.3:
		return 0
	return 1 if d > -0.25 else 2


static func _fill_ellipse(img: Image, cx: float, cy: float, rx: float, ry: float) -> void:
	for y: int in range(int(cy - ry) - 1, int(cy + ry) + 2):
		for x: int in range(int(cx - rx) - 1, int(cx + rx) + 2):
			var nx: float = (float(x) + 0.5 - cx) / rx
			var ny: float = (float(y) + 0.5 - cy) / ry
			if nx * nx + ny * ny <= 1.0 and x >= 0 and y >= 0 and x < W and y < H:
				img.set_pixel(x, y, STRAW[_shade(nx, ny)])


static func _draw_base() -> Image:
	var img: Image = Image.create_empty(W, H, false, Image.FORMAT_RGBA8)
	# post and foot
	for y: int in range(30, 47):
		img.set_pixel(14, y, POST[0])
		img.set_pixel(15, y, POST[0])
		img.set_pixel(16, y, POST[1])
		img.set_pixel(17, y, POST[1])
	for x: int in range(9, 23):
		img.set_pixel(x, 45, POST[0] if x < 16 else POST[1])
		img.set_pixel(x, 46, POST[1])
	# cross beam (arms) with straw bundles at the ends
	for x: int in range(5, 27):
		img.set_pixel(x, 17, STRAW[1])
		img.set_pixel(x, 18, STRAW[2])
	_fill_ellipse(img, 5.0, 18.0, 3.0, 3.0)
	_fill_ellipse(img, 27.0, 18.0, 3.0, 3.0)
	# sack body and head
	_fill_ellipse(img, 16.0, 24.0, 8.0, 9.0)
	_fill_ellipse(img, 16.0, 8.0, 6.0, 6.0)
	# rope bands and a target mark on the chest
	for x: int in range(9, 24):
		if img.get_pixel(x, 29).a > 0.0:
			img.set_pixel(x, 29, POST[0])
	for x: int in range(11, 22):
		if img.get_pixel(x, 14).a > 0.0:
			img.set_pixel(x, 14, POST[0])
	for p: Vector2i in [Vector2i(15, 22), Vector2i(16, 22), Vector2i(14, 23), Vector2i(17, 23), Vector2i(15, 24), Vector2i(16, 24)]:
		img.set_pixel(p.x, p.y, Color("7a3f48"))
	img.set_pixel(13, 8, INK)
	img.set_pixel(18, 8, INK)
	# ink outline: every transparent pixel 4-adjacent to the body
	var out: Image = img.duplicate() as Image
	for y: int in H:
		for x: int in W:
			if img.get_pixel(x, y).a > 0.0:
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + d
				if q.x >= 0 and q.y >= 0 and q.x < W and q.y < H and img.get_pixel(q.x, q.y).a > 0.0:
					out.set_pixel(x, y, INK)
					break
	return out


## Rows above the post lean away by up to `lean` px (whole pixels, baked here, never a runtime skew).
static func _shear(src: Image, lean: int) -> Image:
	var out: Image = Image.create_empty(W, H, false, Image.FORMAT_RGBA8)
	for y: int in H:
		var shift: int = roundi(float(lean) * clampf(float(30 - y) / 30.0, 0.0, 1.0))
		for x: int in W:
			var c: Color = src.get_pixel(x, y)
			if c.a > 0.0 and x + shift >= 0 and x + shift < W:
				out.set_pixel(x + shift, y, c)
	return out


## The poise pips above the head: one 3x3 cell per finisher it takes to break (gold = filled, dark = empty), 1 px ink outline, whole pixels. Shown
## only while some poise is filled or broken. A broken meter blinks white and gold.
class PoiseBar extends Node2D:
	var dummy: StrawDummy = null

	func _ready() -> void:
		position = Vector2(0.0, -57.0)
		z_index = 5

	func _physics_process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if dummy == null or dummy.poise == null or dummy.poise.max_value <= 0.0:
			return
		var p: Poise = dummy.poise
		if p.value <= 0.0 and not p.is_broken():
			return
		var n: int = maxi(1, ceili(p.max_value))
		var w: int = n * 4 + 1
		var x0: int = -w / 2
		draw_rect(Rect2(x0, -1, w, 5), Color("0b0912"))
		for i: int in n:
			var filled: bool = p.is_broken() or float(i) < p.value - 0.0001
			var col: Color = StrawDummy.PIP_OFF
			if filled:
				col = StrawDummy.PIP_ON
				if p.is_broken() and (p.stagger_left / 6) % 2 == 0:
					col = StrawDummy.FLASH
			draw_rect(Rect2(x0 + 1 + i * 4, 0, 3, 3), col)
