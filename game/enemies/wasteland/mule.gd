class_name WlMule
extends OxCarrier
## Run 31 W: the Wasteland's Mule (docs/goal31/WASTELAND.md §4, room W4): the army's Ichor-fed draught beast in riveted iron barding, the
## Ox-Carrier's verb and numbers (data/enemies/wl_mule.json): an armoured front (takes 10 %), a rear-and-slam shockwave; its amber glass tank
## on the back takes x2 (assets/enemies/wl_mule, a recolour).

## Run 41 lane E (item 4, F2 BOSSES > R41 SNOW EXAM, OFF = Run 31): SLAM VENT, the move only this ground makes. The slam that hurts also CRACKS the floor: 30 ticks before it lands amber cracks run from under it to the
## point of impact (60 px in front, the shockwave's reach on his side), and where the slam lands a vent of heat opens for 90 ticks (B's HotVent: a steady column, 48 x 220 px; the heat lifts a hero who holds Jump
## in the air inside it, the PLACE's rule). He jumps the shockwave (the answer was always a jump), and the column lifts him up and over onto the back it cannot be hit on from the front (x2). The tell is the
## rear (30 ticks, red, no parry) and the spreading cracks, amber: heat is never crimson (danger) nor gold (parry). The vent is built from B's script at runtime (no vent script = no vent, no crash).
const VENT_LIFE_F: int = 90
const VENT_REACH_PX: float = 60.0
static var vent_script_path: String = "res://game/world/wasteland/hot_vent.gd"  ## tests point it at a stub

const CRACK_DARK: Color = Color("6b4230")
const CRACK_MID: Color = Color("8a4410")
const CRACK_CORE: Color = Color("bf5700")


## Run 44 E (set only by a data/wasteland/spawns44.json prop, so place41 is Run 43): > 0 = it never walks further than this from where it stood (the teach Mule stays in its
## room: a respawn at the exam's lamp never finds it beside him). 0 = off.
var leash_px: float = 0.0
var _home_x: float = INF


func _think() -> void:
	if _home_x == INF:
		_home_x = global_position.x
	super._think()
	if leash_px > 0.0 and velocity.x != 0.0 and signf(velocity.x) == signf(global_position.x - _home_x) and absf(global_position.x - _home_x) >= leash_px:
		velocity.x = 0.0
		if state == &"move":
			set_state(&"idle")


func _on_tell_start(id: StringName) -> void:
	super._on_tell_start(id)
	if id == &"slam" and SnowEnemies.fights_on():
		var cr: MuleCracks = MuleCracks.new()
		cr.name = "MuleCracks"
		cr.host = self
		add_child(cr)


func _on_attack_start(id: StringName) -> void:
	super._on_attack_start(id)
	if id == &"slam" and SnowEnemies.fights_on():
		_open_vent()


func _open_vent() -> void:
	if not ResourceLoader.exists(vent_script_path) or get_parent() == null:
		return
	var sc: GDScript = load(vent_script_path) as GDScript
	if sc == null:
		return
	var v: Node2D = sc.new() as Node2D
	if v == null:
		return
	v.set(&"column", Rect2(-24.0, -220.0, 48.0, 220.0))
	v.set(&"period", 0)
	v.set(&"rich", true)
	v.name = "SlamVent"
	v.position = get_parent().to_local(global_position + Vector2(float(facing) * VENT_REACH_PX, 0.0))
	get_parent().add_child(v)
	var life: VentLife = VentLife.new()
	v.add_child(life)


## Frees its parent (the slam's vent) after VENT_LIFE_F physics ticks.
class VentLife extends Node:
	var t: int = 0

	func _physics_process(_d: float) -> void:
		t += 1
		if t >= WlMule.VENT_LIFE_F:
			get_parent().queue_free()


## The cracks: amber, jagged, 1-2 px, spreading along the floor from under the mule to the point of impact while it rears; whole pixels, solid (never dotted), gone when the slam lands.
class MuleCracks extends Node2D:
	var host: WlMule = null

	func _ready() -> void:
		z_index = -1

	func _physics_process(_d: float) -> void:
		if host == null or not is_instance_valid(host) or host.state != &"tell" or host.atk_id != &"slam":
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var f: int = host.state_f
		var k: float = clampf(float(f) / float(maxi(1, int(host.atk.get("tell_f", 30)) - 4)), 0.0, 1.0)
		var len_px: int = int(WlMule.VENT_REACH_PX * k)
		var d: int = host.facing
		var jag: Array[int] = [0, 1, 1, 0, -1, 0, 1, 0, 0, -1, -1, 0]
		for x: int in range(8, len_px + 8):
			var y: int = jag[(x / 2) % jag.size()]
			draw_rect(Rect2(float(x * d), float(-2 + y), 1.0, 2.0), WlMule.CRACK_MID if x < len_px - 4 else WlMule.CRACK_CORE)
			if x % 9 == 0:
				draw_rect(Rect2(float(x * d), float(-5 + y), 1.0, 3.0), WlMule.CRACK_DARK)
		# Run 42 E (the lead: "the Mule's tell at 1x"): the amber cracks are heat (the way up), so the DANGER is marked apart, in crimson: the slam's reach as a solid ground line with a post each end from tick 8,
		# hot in the last 8 ticks (rule P9), the brightest thing on the floor
		var rr: Array = host.atk.get("rect", []) as Array
		if f >= 8 and rr.size() == 4:
			var ax: float = float(rr[0]) * float(d)
			var bx: float = (float(rr[0]) + float(rr[2])) * float(d)
			R42Enemies.draw_reach(self, ax, bx, f >= int(host.atk.get("tell_f", 30)) - 8, 8, R54EnemyGold.cue_gold(host))  # Run 54 E: gold on a gold beat
		var hot: bool = f >= int(host.atk.get("tell_f", 30)) - 12
		if hot:  # the last ticks: the impact point glows (a short solid bar, not a ring)
			draw_rect(Rect2(float(int(WlMule.VENT_REACH_PX) * d - 10), -3.0, 20.0, 3.0), WlMule.CRACK_CORE)
