class_name HollowAcolyte
extends IchorEnemy
## ENEMIES.md optional 8th, the Hollow Acolyte (human: a priest hollowed by Ichor). One verb: it WARDS up to ward_count allies within
## ward_px for ward_f ticks (every blow on them is blocked; a turning green ring on each and a dotted green tether back to it), and it
## keeps its distance (flees inside flee_px). Cornered, it swings its censer (red, 18 ticks).
## The answer: TARGET PRIORITY. It is frail (6 HP): reach it and kill it first; its wards drop the moment it dies.

var wards_cast: int = 0  ## tests
var _ward_wait: int = 30
var warded: Array[IchorEnemy] = []


func _think() -> void:
	if hero == null:
		return
	_ward_wait -= 1
	if _ward_wait <= 0:
		_ward_wait = int(data.get("ward_every_f", 300))
		_cast_ward()
	face_hero()
	var d: float = hero_dist()
	if cooldown_f <= 0 and d < 30.0 and absf(hero.global_position.y - global_position.y) < 40.0:
		begin_attack(&"censer")
		return
	if d < float(data.get("flee_px", 110)):
		velocity.x = -signf(hero_dx()) * speed()
		if is_on_wall():
			velocity.x = 0.0
	elif d > float(data.get("keep_px", 170)) + 40.0:
		velocity.x = signf(hero_dx()) * speed()
	else:
		velocity.x = idle_step()  # Run 24 C: a small step now and then while it keeps its distance (never a stand of 1-2 s)
	var want: StringName = &"move" if absf(velocity.x) > 0.0 else &"idle"
	if state != want:
		set_state(want)


## Wards the nearest living allies (never another acolyte), refreshing the ward on those it already holds.
func _cast_ward() -> void:
	var cands: Array[IchorEnemy] = []
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e: IchorEnemy = n as IchorEnemy
		if e == null or e == self or e.dead or e is HollowAcolyte:
			continue
		if e.global_position.distance_to(global_position) <= float(data.get("ward_px", 220)):
			cands.append(e)
	cands.sort_custom(func(a: IchorEnemy, b: IchorEnemy) -> bool: return a.global_position.distance_to(global_position) < b.global_position.distance_to(global_position))
	warded.clear()
	for i: int in mini(int(data.get("ward_count", 2)), cands.size()):
		var e2: IchorEnemy = cands[i]
		e2.shield_f = int(data.get("ward_f", 360))
		e2.shield_by = self
		warded.append(e2)
	if not warded.is_empty():
		wards_cast += 1
		play_sound(&"ward")


func _tick() -> void:
	super._tick()
	if Engine.get_physics_frames() % 3 == 0:
		queue_redraw()


func _on_died() -> void:
	for e: IchorEnemy in warded:
		if is_instance_valid(e) and e.shield_by == self:
			e.shield_f = 0
			e.shield_by = null
	warded.clear()


func _animate() -> void:
	if state in [&"tell", &"attack"]:
		_show(&"swing" if art.has_clip(&"swing") else &"idle")
		return
	super._animate()


## The tethers: from its censer to each body it wards. Run 21 B (the lead: green dots read as debug, and dotted lines fail the walk): a
## drawn, unbroken 1 px line in its own outline green, a 4 px bright pulse running along it from the censer to the body (every pixel
## whole). (Run 22 C1: the F2 switch is retired; Run 20's crawling dots are gone.)
func _draw() -> void:
	if dead:
		return
	var from: Vector2 = Vector2(float(facing) * 8.0, -22.0)
	var cols: Array = _aura_colors()
	for e: IchorEnemy in warded:
		if not is_instance_valid(e) or e.dead or e.shield_f <= 0:
			continue
		var to: Vector2 = e.global_position + Vector2(0.0, -e.hurtbox.rect.size.y * 0.5) - global_position
		var px: PackedVector2Array = line_px(from, to)
		var head: int = (Engine.get_physics_frames() * 2) % (px.size() + 24)
		for i: int in px.size():
			var lit: bool = i <= head and i > head - 4
			draw_rect(Rect2(px[i], Vector2.ONE), (cols[1] if lit else cols[0]) as Color)


## The whole pixels of an unbroken line from a to b (one per step along the longer axis: neighbours always touch).
static func line_px(a: Vector2, b: Vector2) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	var steps: int = maxi(int(ceilf(maxf(absf(b.x - a.x), absf(b.y - a.y)))), 1)
	for i: int in steps + 1:
		out.append(a.lerp(b, float(i) / float(steps)).round())
	return out
