class_name LensWarden
extends IchorEnemy
## ENEMIES.md row 6, the Lens Warden (human: a watchman whose eye became a lens). One verb: from behind its MANTLET (cover it plants on
## the side it first sees you from) it rises and FIRES a charged beam across the room: a 1 px red aim line that tracks you for the tell,
## locks lock_f ticks before the shot (step out of the line), then the beam (2 dmg, to the wall or beam_len_px).
## Crouched, the mantlet stops every blow and shot from its side unless it comes from well above (from_above_px).
## The answer: aimed shots at angles (from above, over the mantlet) or get behind it; it is only exposed while it aims.

const STEEL: Array[Color] = [Color("2e2742"), Color("4a4166"), Color("766c98"), Color("b5b4d0")]
const INK_C: Color = Color("0b0912")
const OPEN_SWAY_F: int = 8  ## Run 23 C: ticks per drawing of its open-side stance

var cover_side: int = 0  ## -1 / 1: the side the mantlet stands on (0 until it first sees him)
var beams: int = 0  ## tests
var beam_hits: int = 0
var _aim_dir: Vector2 = Vector2.RIGHT
var _beam_end: Vector2 = Vector2.ZERO
var _beam_f: int = 0
var _crouch_rect: Rect2
var _stand_rect: Rect2
var mantlet: Mantlet = null


func _setup() -> void:
	_crouch_rect = hurtbox.rect
	var hs: Array = data.get("hurtbox_stand", [-9, -44, 18, 44])
	_stand_rect = Rect2(float(hs[0]), float(hs[1]), float(hs[2]), float(hs[3]))
	mantlet = Mantlet.new()
	mantlet.name = "Mantlet"
	mantlet.warden = self
	add_child(mantlet)


func _think() -> void:
	if hero == null:
		return
	face_hero()
	if cover_side == 0:
		cover_side = facing
		mantlet.queue_redraw()
	velocity.x = 0.0
	if cooldown_f <= 0 and hero_dist() < float(data.get("sight_px", 420)):
		begin_attack(&"beam")
	elif state != &"idle":
		set_state(&"idle")


func _on_tell_start(_id: StringName) -> void:
	_aim()


func _tell_tick(_id: StringName, f: int) -> void:
	var tell_f: int = maxi(int(atk.get("tell_f", 40)), min_tell())
	if f < tell_f - int(data.get("lock_f", 10)):
		face_hero()
		_aim()  # tracks him; the last lock_f ticks it holds still
	queue_redraw()


func _muzzle() -> Vector2:
	return global_position + Vector2(float(facing) * 14.0, -36.0)


func _aim() -> void:
	if hero == null:
		return
	var to: Vector2 = hero.global_position + Vector2(0.0, -24.0) - _muzzle()
	_aim_dir = to.normalized() if to.length() > 1.0 else Vector2(float(facing), 0.0)
	_beam_end = _ray_end(_muzzle(), _aim_dir)


func _ray_end(from: Vector2, dir: Vector2) -> Vector2:
	var to: Vector2 = from + dir * float(data.get("beam_len_px", 640))
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(from, to, Actor.L_WORLD)
	var hit: Dictionary = get_world_2d().direct_space_state.intersect_ray(q)
	return (hit["position"] as Vector2) if not hit.is_empty() else to


## The shot: the line from the muzzle along the locked aim; the hero is hit if the line crosses his hurtbox.
func _on_attack_start(_id: StringName) -> void:
	beams += 1
	_beam_f = 8
	var from: Vector2 = _muzzle()
	for n: Node in get_tree().get_nodes_in_group(Hurtbox.GROUP):
		var hb: Hurtbox = n as Hurtbox
		if hb == null or not hb.enabled or hb.team != &"hero":
			continue
		var r: Rect2 = hb.global_rect().grow(2.0)
		var hitp: Variant = _segment_hits(from, _beam_end, r)
		if hitp != null:
			if strike(hb, int(data.get("beam_dmg", 2)), &"red", (hitp as Vector2).round()):
				beam_hits += 1
	Events.camera_shake.emit(1, 6)
	queue_redraw()


func _segment_hits(a: Vector2, b: Vector2, r: Rect2) -> Variant:
	var steps: int = maxi(1, int(a.distance_to(b) / 3.0))
	for i: int in steps + 1:
		var p: Vector2 = a.lerp(b, float(i) / float(steps))
		if r.has_point(p):
			return p
	return null


func _attack_tick(_id: StringName, _f: int) -> void:
	queue_redraw()


func _tick() -> void:
	super._tick()
	if _beam_f > 0:
		_beam_f -= 1
		queue_redraw()


## The pavise covers its side (cover_side) up to cover_top (it peeks over it): from that side every melee blow and every shot that comes
## in below the top is stopped; a shot over the top, or anything from well above (from_above_px), lands. Behind it, it is open.
func _modify_damage(info: HitInfo) -> int:
	if cover_side == 0 or state == &"stagger":
		return info.damage
	var src: Vector2 = info.source_pos
	if info.attacker is Node2D and info.projectile == null:
		src = (info.attacker as Node2D).global_position + Vector2(0.0, -24.0)
	var on_cover_side: bool = signf(src.x - global_position.x) == float(cover_side)
	var from_above: bool = src.y < global_position.y - float(data.get("from_above_px", 44))
	if not on_cover_side or from_above:
		return info.damage
	if info.projectile == null:
		return -1
	var over_top: bool = info.contact.y < global_position.y + float(data.get("cover_top", -40)) - 1.0
	return info.damage if over_top else -1


func _on_blocked(info: HitInfo) -> void:
	var at: Vector2 = global_position + Vector2(float(cover_side) * 16.0, -18.0)
	FxSpawner.spawn_in(get_tree(), &"hit_spark", at.round(), -cover_side, 0.0)
	play_sound(&"block")
	if info == null:
		return


func _animate() -> void:
	match state:
		&"tell", &"attack", &"recover":
			_show(&"aim")
		&"stagger":
			_show(&"hurt")
		_:
			if open_to_hero() or peeking():
				_show(&"aim")  # Run 23 C (leftover 1): caught on its open side, it stands half-raised out of its crouch (aim 1 / 2)
			else:
				_show(&"crouch" if art.has_clip(&"crouch") else &"idle")


## Run 24 C (item 4: it crouched 2+ s still between shots): every PEEK_EVERY_F ticks of a crouch it rises half out of cover for PEEK_F ticks (its aim
## drawings 1 / 2, the open-side stance), a watchman checking the room, then ducks again. Its hurtbox and cover do not change.
const PEEK_EVERY_F: int = 60
const PEEK_F: int = 16


func peeking() -> bool:
	return state == &"idle" and not dead and cover_side != 0 and state_f % (PEEK_EVERY_F + PEEK_F) >= PEEK_EVERY_F


## The hero stands on the side its pavise does not cover (the side a blow lands on).
func open_to_hero() -> bool:
	return cover_side != 0 and hero != null and not dead and absf(hero_dx()) > 2.0 and signf(hero_dx()) != float(cover_side)


## The aim clip: 0-3 rise and raise (the first ticks of the tell), 4-5 hold the aim, 6-7 the shot and the recoil.
func _frame_index() -> int:
	if clip == &"aim":
		var tell_f: int = maxi(int(atk.get("tell_f", 40)), min_tell())
		match state:
			&"tell":
				return mini(5, (state_f * 6) / tell_f)
			&"attack":
				return 6
			&"idle", &"move":
				return 1 + (clip_t / OPEN_SWAY_F) % 2  # the open-side stance: half-raised, the rifle low, swaying between two drawings
			_:
				# Run 22 C (the all-types review: drawing 5 held 34 ticks of the 44-tick recovery): the recoil, then the aim drawings backward,
				# one every 6 ticks, back down behind the mantlet
				return 7 if state_f < 10 else [5, 4, 3, 2, 1, 0][mini(5, (state_f - 10) / 6)]
	return super._frame_index()


## The aim line (1 px, red, bright / mid every 2 ticks; solid once locked) and the beam (3 px: red edges, white core) for 8 ticks.
func _draw() -> void:
	var tc: Array = IchorEnemy.TELL_COLORS[&"red"]
	var m: Vector2 = _muzzle() - global_position
	var e: Vector2 = _beam_end - global_position
	if state == &"tell" and not dead:
		var tell_f: int = maxi(int(atk.get("tell_f", 40)), min_tell())
		var locked: bool = state_f >= tell_f - int(data.get("lock_f", 10))
		var col: Color = (tc[0] if locked or (state_f / 2) % 2 == 0 else tc[1]) as Color
		var n: int = int(m.distance_to(e))
		for i: int in range(0, n, 1 if locked else 2):  # dashed while it tracks, solid once it locks
			draw_rect(Rect2((m + _aim_dir * float(i)).round(), Vector2.ONE), col)
	if _beam_f > 0:
		var n2: int = int(m.distance_to(e))
		var perp: Vector2 = Vector2(-_aim_dir.y, _aim_dir.x)
		for i: int in n2:
			var p: Vector2 = m + _aim_dir * float(i)
			draw_rect(Rect2(p.round(), Vector2.ONE), tc[2] as Color)
			if _beam_f > 3:
				draw_rect(Rect2((p + perp).round(), Vector2.ONE), tc[0] as Color)
				draw_rect(Rect2((p - perp).round(), Vector2.ONE), tc[0] as Color)


## The pavise: a tall steel shield on a spike (10 x up to cover_top), planted on cover_side, with a viewing slit in the family colour
## and two rivet bands. Drawn in code at native size, palette colours.
class Mantlet extends Node2D:
	var warden: LensWarden = null

	func _physics_process(_delta: float) -> void:
		if warden != null and warden.dead and IchorEnemy.deaths_on():
			visible = warden.death_cut() < 0.5  # Run 31 F: the pavise goes halfway through the body's dissolve (no blink)
		elif warden != null and warden.dead and warden.state_f > IchorEnemy.DIE_F - 16:
			visible = (warden.state_f / 2) % 2 == 0

	func _draw() -> void:
		if warden == null or warden.cover_side == 0:
			return
		var top: float = float(warden.data.get("cover_top", -40))
		var x: float = 12.0 if warden.cover_side > 0 else -22.0
		var r: Rect2 = Rect2(x, top, 10, -top - 2.0)
		draw_rect(r.grow(1.0), LensWarden.INK_C)
		draw_rect(r, LensWarden.STEEL[1])
		draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), LensWarden.STEEL[3])
		var edge: float = r.end.x - 1.0 if warden.cover_side > 0 else r.position.x
		draw_rect(Rect2(edge, r.position.y, 1, r.size.y), LensWarden.STEEL[2])
		draw_rect(Rect2(r.get_center().x, r.position.y + 2.0, 1, r.size.y - 4.0), LensWarden.STEEL[0])  # the centre ridge
		for by: float in [r.position.y + 8.0, r.end.y - 8.0]:
			draw_rect(Rect2(r.position.x, by, r.size.x, 1), LensWarden.STEEL[0])
			draw_rect(Rect2(r.position.x + 2.0, by - 1.0, 1, 1), LensWarden.STEEL[3])
			draw_rect(Rect2(r.end.x - 3.0, by - 1.0, 1, 1), LensWarden.STEEL[3])
		draw_rect(Rect2(r.get_center().x, r.end.y, 1, 2), LensWarden.STEEL[0])  # the spike in the floor
		draw_rect(Rect2(r.position.x + 2.0, r.position.y + 3.0, r.size.x - 4.0, 1), warden.aura_color)  # the viewing slit
