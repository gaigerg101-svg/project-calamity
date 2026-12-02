class_name WlGrenadier
extends GulletMiner
## Run 31 W: the Wasteland's Grenadier (docs/goal31/WASTELAND.md §4): the Gullet Miner's verb (keeps 140-220 px away, lobs arcing globs
## that burn the ground) as a soldier behind sandbags lobbing Ichor grenades (data/enemies/wl_grenadier.json, assets/enemies/wl_grenadier).

const ICHOR_RAMP: Array[Color] = [Color("3b221f"), Color("6b4230"), Color("8a4410"), Color("bf5700")]  ## the grenades' Ichor amber


## Run 41 lane E (item 4, F2 BOSSES > R41 SNOW EXAM, OFF = Run 31): HEAT LOB, the move only this ground makes. When a BLOWING column of heat stands between it and him (its centre between the two, its foot on its
## floor), it lobs a gout of burning Ichor instead of its spit: the column carries the gout UP (HeatLob), so it lands late and far, and the landing ring is recomputed every tick through the columns.
## Tell 32 ticks (the throat glows, an ember grows over its helmet from amber to crimson, heat strokes rise: its own shape), red, no parry. Question: READ THE RING, not the first arc.
## Run 44 E (set only by data/wasteland/spawns44.json "props", so place41 is Run 43): wake_cd_f = its first spit waits this many ticks after it wakes (slot 1: >= 1.5 s from first
## sight to the first possible damage); lob_any_foot = a blowing column that spans its height counts as between them even when the column's foot is far below its feet (D's shelf
## over the pit in 3s; Run 41's rule: the foot within 60 px of its own floor).
var wake_cd_f: int = 0
var lob_any_foot: bool = false
## Run 44 E (the lead's note for D's 3s: the heat lob is a new attack, so its first look is safe): show_lob_x > 0 = its FIRST attack is a show lob, fired once he stands on the
## ground at x >= show_lob_at, aimed (through the columns as they blow now) to land at (show_lob_x, show_lob_y): in the empty pit, in view, out of his reach. It holds fire until then.
var show_lob_x: float = 0.0
var show_lob_y: float = 440.0
var show_lob_at: float = 0.0
var _show_state: int = 0  ## 0 waiting for him, 1 the show's tell, 2 done
var show_landing: Vector2 = Vector2.INF  ## tests: where the show lob was aimed to land


func _think() -> void:
	if wake_cd_f > 0:
		cooldown_f = maxi(cooldown_f, wake_cd_f)
		wake_cd_f = 0
	if show_lob_x > 0.0 and _show_state < 2:
		velocity.x = 0.0
		if _show_state == 0 and hero != null and is_on_floor() and hero.is_on_floor() and hero.global_position.x >= show_lob_at:
			_show_state = 1
			begin_attack(&"heat_lob")
		elif state != &"idle":
			set_state(&"idle")
		return
	if hero != null and cooldown_f <= 0 and is_on_floor() and SnowEnemies.fights_on():
		var d: float = hero_dist()
		if d >= float(data.get("min_spit_px", 70)) and d <= float(data.get("keep_max_px", 220)) + 60.0 and absf(hero.global_position.y - global_position.y) < 120.0 and _column_between():
			begin_attack(&"heat_lob")
			return
	super._think()


## The launch whose flight (HeatLob's own steps through the blowing columns, stopped by the world) lands nearest `goal`.
func _show_velocity(mouth: Vector2, goal: Vector2, g: float) -> Vector2:
	var cols: Array[Rect2] = []  # the show lob is never lifted (HeatLob.lift false): its arc is a plain one
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var best: Vector2 = Vector2((goal.x - mouth.x) / 40.0, 0.0)
	var best_d: float = INF
	var t: float = 26.0
	while t <= 96.0:
		var v0: Vector2 = Vector2((goal.x - mouth.x) / t, (goal.y - mouth.y - 0.5 * g * t * t) / t)
		var p: Vector2 = mouth
		var v: Vector2 = v0
		var land: Vector2 = Vector2.INF
		for _i: int in 240:
			var nx: Array[Vector2] = HeatLob.advance(cols, p, v, g)
			var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(p, nx[0], Actor.L_WORLD | (Actor.L_ONEWAY if nx[1].y > 0.0 else 0))
			var hit: Dictionary = space.intersect_ray(q)
			if not hit.is_empty():
				land = hit["position"] as Vector2
				break
			p = nx[0]
			v = nx[1]
		var d: float = land.distance_to(goal) if land != Vector2.INF else INF
		if d < best_d:
			best_d = d
			best = v0
			show_landing = land
		t += 5.0
	return best


func _column_between() -> bool:
	var lo: float = minf(global_position.x, hero.global_position.x) - 12.0
	var hi: float = maxf(global_position.x, hero.global_position.x) + 12.0
	for c: Rect2 in HeatLob.columns(get_tree()):
		var cx: float = c.get_center().x
		if cx >= lo and cx <= hi and absf(c.end.y - global_position.y) < 60.0:
			return true
		if lob_any_foot and cx >= lo and cx <= hi and c.position.y < global_position.y - 20.0 and c.end.y > global_position.y - 20.0:
			return true
	return false


func _on_tell_start(id: StringName) -> void:
	super._on_tell_start(id)
	if id == &"heat_lob":
		var ht: HeatTell = HeatTell.new()
		ht.name = "HeatTell"
		ht.host = self
		add_child(ht)


## The ember over the helmet and the heat strokes rising off the pack: it grows and goes from amber to crimson over the tell; gone when the gout leaves.
class HeatTell extends Node2D:
	var host: WlGrenadier = null

	func _ready() -> void:
		z_index = 4

	func _physics_process(_d: float) -> void:
		if host == null or not is_instance_valid(host) or host.state != &"tell" or host.atk_id != &"heat_lob":
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var f: int = host.state_f
		var k: float = clampf(float(f) / 32.0, 0.0, 1.0)
		var r: int = 2 + int(k * 4.0)
		var hot: bool = f >= 20
		var c0: Color = HeatLob.HOT if hot else HeatLob.AMBER[2]
		var c1: Color = HeatLob.PALE if (f / 3) % 2 == 0 and hot else HeatLob.AMBER[3]
		var ox: int = host.facing * 6
		HeatLob.disc(self, Vector2i(ox, -50), r + 1, HeatLob.INK)
		HeatLob.disc(self, Vector2i(ox, -50), r, c0)
		HeatLob.disc(self, Vector2i(ox, -50), maxi(1, r / 2), c1)
		for s: int in 3:  # heat strokes: 1 px, unbroken, rising
			var bx: int = ox - 6 + s * 6
			var top: int = int(float((f * 2 + s * 9) % 18))
			draw_rect(Rect2(bx, -58 - r - top, 1, 5), HeatLob.AMBER[1])


## Run 44 E (LADDERS item 2: the spit's 22-tick tell was under the 30-tick first-met rule; now 32): the tell's drawings are timed in data, "tell_ticks" = ticks per drawing 0-4 of
## the spit clip: the cocked flask (0-2) is held 8 ticks each, the swing (3-4) 4 + 4, so the longer tell is a long wind-up and a snap throw from the same nine drawings.
## An attack without the key keeps the Miner's even spread.
func _frame_index() -> int:
	if clip == &"spit" and state == &"tell" and atk.has("tell_ticks"):
		var t: int = state_f
		var ticks: Array = atk["tell_ticks"] as Array
		for i: int in ticks.size():
			t -= int(ticks[i])
			if t < 0:
				return mini(i, 4)
		return 4
	return super._frame_index()


## The Miner's spit, then the glob it just threw recoloured to Ichor amber (F's AcidGlob.ramp hook; without it the glob stays as it was).
func _on_attack_start(id: StringName) -> void:
	if id == &"heat_lob":
		if hero == null:
			return
		var mouth: Vector2 = global_position + Vector2(float(facing) * 12.0, -26.0)
		var target: Vector2 = hero.global_position + Vector2(0.0, -6.0)
		var g: float = float(data.get("glob_gravity", 0.16))
		if _show_state == 1:  # the show: the arc (of 15 tried) whose path through the columns lands nearest the pit point
			_show_state = 2
			var sv: Vector2 = _show_velocity(mouth, Vector2(show_lob_x, show_lob_y), g)
			HeatLob.spawn(get_tree(), self, mouth, sv, g, false)  # never lifted: the lead (D's 1x still): a vent that starts to blow mid-flight carried the show lob's ring onto his feet; the show always lands in the empty pit
			globs_spat += 1
			return
		var dx: float = target.x - mouth.x
		var t: float = clampf(absf(dx) / 3.2, 26.0, 60.0)
		var vx: float = dx / t
		var vy: float = (target.y - mouth.y - 0.5 * g * t * t) / t
		HeatLob.spawn(get_tree(), self, mouth, Vector2(vx, vy), g)
		globs_spat += 1
		return
	super(id)
	for n: Node in get_tree().get_nodes_in_group(&"enemy_shots"):
		var g: AcidGlob = n as AcidGlob
		if g != null and g.owner_enemy == self and g.age == 0 and &"ramp" in g:
			g.set(&"ramp", ICHOR_RAMP)
