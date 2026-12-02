class_name FlareKite
extends IchorEnemy
## Run 42 lane E, enemy 3 (docs/goal42/ITER_E.md; data/enemies/wl_kite.json; sheet assets/enemies/wl_kite, tools/r42e/e_kite_art.py). A signal lantern under a patched canvas kite. It flies on the
## Wasteland's vents (B's HotVent, group `hot_vent`, duck-typed like the Trooper's Rise Stab): over a BLOWING column it rises to the column's top, over a dormant vent (or none) it hangs at hover_px
## / sinks to low_px = head height (the moment he can cut it). It drifts over him within leash_px of its spawn. Question: LOOK UP / WAIT FOR THE BREATH. When he stands under it (within under_px,
## it above his head) the lantern's wick goes crimson and a solid 1 px line shows straight down to the floor (the tell, 36 ticks, line from tick 8: rule P9); then it drops a flare (KiteFlare) that
## burns the floor 90 ticks. Crimson, no parry. The Warden's Eye's Drone Flight uses the same drawing and flare. F2 BOSSES > R42 NEW ENEMIES (OFF: frees itself in its first _ready).

const BLOW: int = 2  ## HotVent.BLOW (duck-typed: the class lives with the Wasteland's rooms)
const LANTERN: Vector2 = Vector2(10.0, 22.0)  ## the lantern's centre from the node (the wing centre), facing right

var home: Vector2 = Vector2.ZERO
var leash_override_px: float = 0.0  ## Run 44 E (set only by a data/wasteland/spawns44.json prop, so place41 is Run 43): > 0 = its own leash (the exam's Kite keeps to the bridge, off the Mule's floor)
var flares: int = 0  ## tests
var last_flare: KiteFlare = null  ## tests
var aim_x: float = 0.0
var mark: Node2D = Node2D.new()
var _rise: bool = false


func _ready() -> void:
	if not R42Enemies.gate(self):
		mark.free()
		return
	super._ready()


func _setup() -> void:
	collision_mask = 0  # it flies: it never touches stone
	home = global_position
	light_color = Color("e0a040")
	light_energy = 0.3
	light_radius_px = 22
	mark.name = "Aim"
	mark.draw.connect(_draw_mark)
	add_child(mark)


## The altitude it wants now (world y of its centre): a blowing column under it carries it to the column's top, a sleeping one lets it sink to head height, no vent = hover_px over its spawn.
func target_y() -> float:
	var floor_y: float = home.y
	var y: float = floor_y - float(data.get("hover_px", 84))
	_rise = false
	for n: Node in get_tree().get_nodes_in_group(&"hot_vent"):
		var v: Node2D = n as Node2D
		if v == null:
			continue
		var c: Rect2 = v.get(&"column") as Rect2
		var cr: Rect2 = Rect2(v.global_position + c.position, c.size)
		if absf(global_position.x - cr.get_center().x) > cr.size.x * 0.5 + 26.0 or absf(floor_y - cr.end.y) > 40.0:
			continue
		if v.has_method(&"state") and int(v.call(&"state")) == BLOW:
			_rise = true
			return maxf(cr.position.y + 24.0, floor_y - 220.0)
		return floor_y - float(data.get("low_px", 60))
	return y


func _think() -> void:
	velocity = Vector2.ZERO
	if hero == null:
		return
	face_hero()
	var leash: float = leash_override_px if leash_override_px > 0.0 else float(data.get("leash_px", 150))
	var want: Vector2 = Vector2(clampf(hero.global_position.x, home.x - leash, home.x + leash), target_y())
	var d: Vector2 = want - global_position
	var sp: float = speed()
	velocity = Vector2(clampf(d.x * 3.0, -sp, sp), clampf(d.y * 3.0, -sp * 2.2, sp * 1.6)) if d.length() > 2.0 else Vector2.ZERO
	var below: float = hero.global_position.y - global_position.y  # how far under the kite his feet are
	if cooldown_f <= 0 and absf(hero.global_position.x - global_position.x) <= float(data.get("under_px", 36)) and below > 30.0 and below < 320.0:
		begin_attack(&"flare")
		return
	if absf(velocity.x) > 1.0 or absf(velocity.y) > 1.0:
		if state != &"move":
			set_state(&"move")
	elif state == &"move":
		set_state(&"idle")


func _move_body() -> void:
	if absf(_kb) > 1.0:
		velocity.x = _kb
		_kb = move_toward(_kb, 0.0, 900.0 * DT)
	elif state in [&"stagger", &"spawn", &"tell", &"attack"] or dead:
		velocity = Vector2.ZERO
	move_and_slide()


func _tick() -> void:
	super._tick()
	if dead:
		mark.visible = false
		return
	var warn: bool = (state == &"tell" and state_f >= 8) or state == &"attack"
	light_color = Color("e0314a") if warn else Color("e0a040")
	light_energy = 0.6 if warn else 0.3
	mark.visible = warn
	mark.queue_redraw()


func _on_tell_start(_id: StringName) -> void:
	velocity = Vector2.ZERO
	aim_x = global_position.x + float(facing) * LANTERN.x


func _on_attack_start(_id: StringName) -> void:
	flares += 1
	last_flare = KiteFlare.spawn(get_tree(), self, Vector2(aim_x, global_position.y + LANTERN.y), float(data.get("flare_fall_px_tick", 3.4)))


## The solid 1 px line from the lantern straight down to the floor it will fall to (rule P9), crimson, hot in the last 8 ticks and through the drop.
func _draw_mark() -> void:
	if not mark.visible:
		return
	var from: Vector2 = Vector2(aim_x - global_position.x, LANTERN.y + 5.0)
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(Vector2(aim_x, global_position.y + LANTERN.y), Vector2(aim_x, global_position.y + 700.0), Actor.L_WORLD | Actor.L_ONEWAY)
	var hit: Dictionary = space.intersect_ray(q)
	var end_y: float = (hit["position"] as Vector2).y - global_position.y if not hit.is_empty() else 400.0
	var hot: bool = state == &"attack" or (state == &"tell" and state_f >= int(attack_data(&"flare").get("tell_f", 36)) - 8)
	var col: Color = Color("ff5a5a") if hot else Color("e0314a")
	mark.draw_rect(Rect2(from.x, from.y, 1.0, end_y - from.y), col)
	mark.draw_rect(Rect2(from.x - 3.0, end_y - 2.0, 7.0, 2.0), col)  # the mark where it will land
