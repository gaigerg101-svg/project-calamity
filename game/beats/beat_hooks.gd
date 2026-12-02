class_name BeatHooks
extends Node
## Run 13 lane C: the moments that need no line in anyone's script. It listens to Events and plays the catalogue (docs/design/BEATS.md); Beats refuses whatever the rules refuse.
## Boss intros and final blows are one line in the boss scripts instead, because the boss has to wait for them or start them on the right tick.

const MIN_HEADROOM_PX: int = 160
const PLACES_PATH: String = "res://data/beat_places.json"  ## rooms with an establishing pan: scene name -> {pan_to: [x, y]}
const IDLE_F: int = 1200  ## 20 s standing still before the idle look
const LOW_HP: int = 1
const DOOR_POLL_F: int = 10
const BOSS_DOOR_PATHS: Array[String] = ["/boss/", "/finale/"]
const NO_PLACE_NAME: Array[String] = ["movement_lab", "beat_sampler", "combat_lab"]
const QUIET_ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down", &"jump", &"attack_a", &"attack_b", &"dash", &"parry", &"interact", &"grapple", &"skill", &"pause"]

var _hero: Hero = null
var _scene_id: int = 0
var _idle_f: int = 0
var _low: bool = false
var _alive: int = 0
var _peak: int = 0
var _half_done: Dictionary[int, bool] = {}
var _poll: int = 0
var _arrived: bool = false
var _weapons_seen: Dictionary[String, bool] = {}
var _places: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	Events.boss_phase.connect(_on_boss_phase)
	Events.poise_broken.connect(_on_poise_broken)
	Events.skill_used.connect(_on_skill_used)
	GameState.awakening_changed.connect(_on_awakening)
	Events.parried.connect(_on_parried)
	Events.hero_hurt.connect(_on_hero_hurt)
	Events.hero_died.connect(_on_hero_died)
	Events.hero_respawned.connect(_on_hero_respawned)
	Events.enemy_spawned.connect(_on_enemy_spawned)
	Events.enemy_died.connect(_on_enemy_died)
	Events.hit_landed.connect(_on_hit_landed)
	if has_node(^"/root/Inventory"):
		Inventory.bought.connect(_on_bought)
	_places = BeatBook.read(PLACES_PATH) if FileAccess.file_exists(PLACES_PATH) else {}


func _physics_process(_delta: float) -> void:
	var cs: Node = get_tree().current_scene
	var now: int = cs.get_instance_id() if cs != null else 0
	if now != _scene_id:
		_scene_id = now
		_alive = 0
		_peak = 0
		_half_done.clear()
		_low = false
		_idle_f = 0
		_arrived = false
		_hero = null
	if _hero == null or not is_instance_valid(_hero):
		_hero = get_tree().get_first_node_in_group(&"hero") as Hero
		if _hero == null:
			return
		_hero.grapple.latched.connect(_on_latched)
	if not _arrived and cs != null:
		_arrived = true
		_arrive(cs)
	_tick_idle()
	_poll += 1
	if _poll % DOOR_POLL_F == 0:
		_check_boss_door()


func _finale_room() -> bool:
	var cs: Node = get_tree().current_scene
	return cs != null and cs.scene_file_path.begins_with("res://rooms/finale")


func _on_boss_phase(boss: Node, _phase: int) -> void:
	if not _finale_room() and not boss.has_method(&"beat_owns_phase"):
		Beats.play_soon(&"boss_phase", {"boss": boss})


func _on_poise_broken(victim: Node) -> void:
	if victim != null and victim.is_in_group(&"bosses"):
		Beats.play(&"poise_break", {"boss": victim})


func _on_skill_used(_weapon: StringName, _skill: StringName, _airborne: bool) -> void:
	Beats.play(&"big_skill")


func _on_awakening(value: int) -> void:
	if value > 0 and _hero != null:
		Beats.play(&"awakening")


func _on_parried(_victim: Node, info: HitInfo, perfect: bool) -> void:
	_check_reflected_kill(info)
	if perfect and info != null and info.attacker != null and is_instance_valid(info.attacker) and info.attacker.is_in_group(&"bosses"):
		Beats.play(&"parry_boss")


## Follow the reflected shot: the shot just parried flies back at its shooter, and it is the killing blow (its damage is at least the shooter's health).
## The beat starts as it leaves him, so the camera rides it in.
func _check_reflected_kill(info: HitInfo) -> void:
	if info == null or info.projectile == null or not is_instance_valid(info.projectile):
		return
	var shot: Node = info.projectile
	var shooter: Node = shot.get(&"origin_node") as Node
	if shooter == null or not is_instance_valid(shooter):
		return
	var h: Variant = shooter.get(&"health")
	if not (h is Health) or (h as Health).hp <= 0 or (h as Health).hp > int(shot.get(&"damage")):
		return
	Beats.play(&"reflected_kill", {"shot": shot, "boss": shooter})


## The first time an item of a weapon is acquired: its name, held. A minimal hook on Inventory.bought; locked sounds untouched.
func _on_bought(id: StringName) -> void:
	var r: Dictionary = Inventory.item(id)
	var weapon: String = String(id) if String(r.get("slot", "")).begins_with("weapon") else ""
	if weapon == "" or _weapons_seen.has(weapon):
		return
	_weapons_seen[weapon] = true
	Beats.play(&"first_weapon", {"text": String(r.get("name", id)).to_upper()})


func _on_hero_hurt(_pos: Vector2, _damage: int) -> void:
	if _hero == null or not is_instance_valid(_hero):
		return
	if _hero.hp <= LOW_HP and _hero.hp > 0 and not _low:
		_low = true
		Beats.play(&"low_health")
	elif _hero.hp > LOW_HP:
		_low = false


func _on_hero_died(_pos: Vector2) -> void:
	_low = false
	Beats.play(&"death")


func _on_hero_respawned(_pos: Vector2) -> void:
	Beats.play(&"respawn")


func _on_enemy_spawned(_enemy: Node2D) -> void:
	_alive += 1
	_peak = maxi(_peak, _alive)


func _on_enemy_died(_enemy: Node2D, _pos: Vector2, _ichor: int) -> void:
	_alive = maxi(_alive - 1, 0)
	if _alive == 0 and _peak >= 2:
		_peak = 0
		Beats.play(&"last_enemy")


func _on_hit_landed(_attacker: Node, victim: Node, _pos: Vector2, _damage: int) -> void:
	if victim == null or not victim.is_in_group(&"bosses") or _half_done.has(victim.get_instance_id()):
		return
	var h: Variant = victim.get(&"health")
	if h is Health and (h as Health).hp * 2 <= (h as Health).max_hp:
		_half_done[victim.get_instance_id()] = true
		if not _finale_room():
			Beats.play(&"boss_half", {"boss": victim})


func _on_latched(anchor: Vector2, _kind: StringName) -> void:
	# Run 16 E: never on a boss's chest ring: the stinger's round implosion would sit on Desire (nothing round on it, ever), and that latch
	# starts a story scene of its own
	for b: Node in get_tree().get_nodes_in_group(&"bosses"):
		var ring: Variant = b.get(&"chest_ring")
		if ring is Node2D and (ring as Node2D).global_position.distance_to(anchor) <= 32.0:
			return
	Beats.play(&"first_latch", {"hook": anchor})


## A room's first tick: rain rooms open high and tilt down; any other named place gets its small card.
func _arrive(cs: Node) -> void:
	var base: String = cs.scene_file_path.get_file().get_basename()
	if base.contains("rain") and _headroom() >= MIN_HEADROOM_PX and Beats.play(&"room_entry_rain"):
		return
	var place: Dictionary = _places.get(base, {})
	if place.has("pan_to"):
		var at: Array = place["pan_to"]
		if Beats.play(&"area_arrival", {"boss": Vector2(float(at[0]), float(at[1]))}):
			return
	if base in NO_PLACE_NAME or cs.scene_file_path.contains("/boss/") or cs.scene_file_path.contains("/finale/"):
		return
	if RoomDoor.PLATES.has(base):
		Beats.play(&"name_of_place", {"text": RoomDoor.PLATES[base]})


## Pass 1 catch: the one-screen rain room has a stone ceiling, and tilting down from above it showed a band of bricks across the sky. The tilt needs a room with
## real height above the view; until one exists it does not play.
func _headroom() -> int:
	var cam: PixelCamera = get_tree().root.get_camera_2d() as PixelCamera
	if cam == null:
		return 0
	return cam.base_pos().y - 180 - int(cam.room_rect.position.y)


## Stand still for 20 s and the camera drifts toward the horizon; any input brings it back.
func _tick_idle() -> void:
	var touched: bool = false
	for a: StringName in QUIET_ACTIONS:
		if Input.is_action_pressed(a):
			touched = true
			break
	if Beats.current() == &"idle_look":
		if touched:
			Beats.to_last_step()
		_idle_f = 0
		return
	if touched or _hero.state != &"idle" or _alive > 0 or not get_tree().get_nodes_in_group(&"bosses").is_empty():
		_idle_f = 0
		return
	_idle_f += 1
	if _idle_f >= IDLE_F:
		_idle_f = 0
		Beats.play(&"idle_look")


## The breath: the sound falls away as you reach a boss door.
func _check_boss_door() -> void:
	for n: Node in get_tree().get_nodes_in_group(&"room_doors"):
		var d: RoomDoor = n as RoomDoor
		if d == null or not d.near:
			continue
		for p: String in BOSS_DOOR_PATHS:
			if d.target_scene.contains(p):
				Beats.play(&"the_breath")
				return
