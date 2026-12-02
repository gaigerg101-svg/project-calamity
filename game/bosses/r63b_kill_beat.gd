class_name R63BKillBeat
extends Node
## Run 63 lane B, B6 (GG 1 Dec: "killing bosses need to be more satiisfying"): the LAST BLOW on a route boss, the smallest version the lead asked for:
## 20 ticks of hit-stop on the boss and on him (per entity: Actor.add_hitstop, never Engine.time_scale = 0), the instant integer 2x smash zoom on the
## boss (an authored beat: Beats' own smash overlay, a quarter of the picture at exactly 2x, game/camera/smash.gdshader) for `zoom_f` ticks, a shake,
## a short ichor rain of sparks over the body, then R63Grades.boss_beat_done(id) (G's results card) when the beat ends. Behind the boss's row:
## forest / rimefang -> R63Scope.boss_fs() (B), machine / r59_boss -> R63Scope.boss_wh() (H's bosses call play() from their own kill start).
## Numbers: data/bosses/r63_bosses.json "kill_beat". OFF: nothing is made.

const SCREEN_HALF: Vector2i = Vector2i(320, 180)
const SMASH_HALF: Vector2i = Vector2i(160, 90)
static var log: Array[Dictionary] = []  ## tests / films: {id, t_hitstop, zoom_f, done}
static var force: int = -1  ## tests: 1 / 0 pins the row check, -1 reads the rows

var boss: Node2D = null
var hero: Node2D = null
var boss_id: StringName = &""
var _t: int = 0
var _cfg: Dictionary = {}
var _smash: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


static func row_on(id: StringName) -> bool:
	if force >= 0:
		return force == 1
	if id == &"forest" or id == &"rimefang":
		return R63BBoss.on()
	return R63Scope.boss_wh()


## Called once at the boss's kill start (its last blow). Returns the beat node (null with the row OFF).
static func play(b: Node2D, id: StringName) -> R63BKillBeat:
	if b == null or not b.is_inside_tree() or not row_on(id):
		return null
	var kb: R63BKillBeat = R63BKillBeat.new()
	kb.name = "R63BKillBeat"
	kb.boss = b
	kb.boss_id = id
	var h: Variant = b.get(&"hero")
	kb.hero = h as Node2D if h is Node2D else null
	b.get_parent().add_child(kb)
	return kb


func _ready() -> void:
	_cfg = R63BBoss.part("kill_beat")
	_rng.seed = 63
	var hs: int = int(_cfg.get("hitstop_f", 20))
	if boss != null and boss.has_method(&"add_hitstop"):
		boss.call(&"add_hitstop", hs)
	if hero != null and is_instance_valid(hero) and hero.has_method(&"add_hitstop"):
		hero.call(&"add_hitstop", hs)
	Events.camera_shake.emit(2, 12)
	_smash_on()
	log.append({"id": String(boss_id), "hitstop_f": hs, "zoom_f": int(_cfg.get("zoom_f", 36)), "smash": _smash, "done": false})


func _physics_process(_d: float) -> void:
	_t += 1
	var zf: int = int(_cfg.get("zoom_f", 36))
	if _smash and _t <= zf:
		_smash_follow()
	if _t == zf:
		_smash_off()
	var rain_f: int = int(_cfg.get("rain_f", 90))
	if _t > int(_cfg.get("hitstop_f", 20)) and _t <= rain_f and _t % 6 == 0 and boss != null and is_instance_valid(boss):
		var at: Vector2 = _boss_point() + Vector2(_rng.randf_range(-40.0, 40.0), _rng.randf_range(-50.0, 10.0))
		var sp: StringName = R29Fx.crunch_spark("boss_big", &"hit_spark")
		FxSpawner.spawn_in(get_tree(), sp if FxSpawner.has_fx(sp) else &"hit_spark", at.round(), 1, 0.0)
	if _t >= maxi(zf, rain_f):
		_done()


func _exit_tree() -> void:
	_smash_off()


## Where the boss's body is (its drawing's middle when the boss says so).
func _boss_point() -> Vector2:
	if boss == null or not is_instance_valid(boss):
		return Vector2.ZERO
	for m: StringName in [&"r63_kill_point", &"kill_point"]:
		if boss.has_method(m):
			return boss.call(m) as Vector2
	var hd: Variant = boss.get(&"head")
	if hd is Vector2:
		return hd as Vector2  # the Rot Serpent: its head
	var p: Variant = boss.get(&"_pos")
	if p is Vector2:
		return (p as Vector2) + Vector2(0.0, -40.0)  # Rimefang: its feet + its body's middle
	return boss.global_position


func _origin() -> Variant:
	var cam: Camera2D = get_viewport().get_camera_2d() if is_inside_tree() else null
	if cam == null or not cam.has_method(&"base_pos"):
		return null
	var base: Vector2i = (cam.call(&"base_pos") as Vector2i) - SCREEN_HALF
	var screen: Vector2i = Vector2i(_boss_point().round()) - base
	return (screen - SMASH_HALF).clamp(Vector2i.ZERO, SCREEN_HALF)


## The smash is switched by the BEAT PLAYER only (scene_lint: "only the beat player switches the smash zoom"): its own smash step on the boss's point
## (Beats._smash: the quarter at exactly 2x, the cut when the point is near the screen's edge), its own unsmash at the end.
func _smash_on() -> void:
	if Beats.is_playing() or Beats.overlay == null:
		return  # an authored beat owns the overlay
	if _origin() == null:
		return
	var p: Vector2 = _boss_point().round()
	Beats.call(&"_smash", [p.x, p.y], 0, false, true)
	_smash = true


func _smash_follow() -> void:
	pass  # the beat player keeps the quarter on its point


func _smash_off() -> void:
	if _smash:
		Beats.call(&"_end_smash")
	_smash = false


func _done() -> void:
	if not log.is_empty():
		log[log.size() - 1]["done"] = true
	for c: Dictionary in ProjectSettings.get_global_class_list():
		if String(c.get("class", "")) == "R63Grades":
			var s: Script = load(String(c.get("path", ""))) as Script
			if s != null:
				for m: Dictionary in s.get_script_method_list():
					if String(m.get("name", "")) == "boss_beat_done":
						s.call(&"boss_beat_done", boss_id)
						break
			break
	queue_free()
