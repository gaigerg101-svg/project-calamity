class_name R63Waves
extends Control
## Run 63 lane K (W5 with G; GG 1 Dec: "more satisfying ... to go through these waves of enemies"): FEEL > R63 COMBAT, read-only over every SnowLock in
## the room (the Snow's sealed rooms and W's Wasteland gauntlets reuse it): no hunk in the lock's file.
##   * WAVE n / N at the top centre (y 16) while a lock is closed and not done;
##   * the wave's LAST foe: the moment it dies, a 12-tick freeze on it and on him (per-entity hit-stop, Actor.add_hitstop; never Engine.time_scale), the
##     picked "boss_big" burst (R29Fx.crunch_spark, as a boss's last blow) at it, and a wave bonus of Ichor that flies to him (EnemyIchor, wave_bonus);
##   * G's score: R63Grades.wave_cleared(lock id, wave i, waves n) (a static no-op with G's row OFF).
## HeroHud adds this node with the row ON (OFF: no node).

const FREEZE_F: int = 12
const WAVE_BONUS: int = 2  ## Ichor per cleared wave (flies to him from the last foe)
const REFRESH_F: int = 120
const NEAR_PX: float = 200.0

var hero: Hero = null
var locks_override: Array[Node] = []  ## tests: read these instead of the room's SnowLocks
var _locks: Array[Node] = []
var _t: int = 0
var _fired: Dictionary = {}  ## "<lock id>:<wave>" -> true
var _last_alive: Dictionary = {}  ## "<lock id>" -> Array of the wave's foes alive last tick
var _last_at: Dictionary = {}  ## "<lock id>" -> where the last of them stood last tick
var _last_kind: Dictionary = {}  ## "<lock id>" -> its kind
var _show: String = ""
static var log: Array[String] = []  ## tests, films: "wave:<id>:<i>/<n>", "last:<id>:<i>:<kind>:d=<px>:burst=<fx id>"
static var last_burst: String = ""  ## the burst's fx id ("" = none spawned)


static func on() -> bool:
	return R63Scope.combat()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(640.0, 360.0)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _physics_process(_d: float) -> void:
	_t += 1
	if hero == null or not is_instance_valid(hero) or not hero.is_inside_tree():
		return
	if not locks_override.is_empty():
		_locks = locks_override  # tests: the locks to read (a SnowLock needs a whole SnowRoom)
	elif _t % REFRESH_F == 1:
		_locks.clear()
		var sc: Node = hero.get_tree().current_scene
		if sc != null:
			for n: Node in sc.find_children("SnowLock*", "", true, false):  # by name (find_children's type ignores script classes): SnowLock.attach names it so
				if n is SnowLock:
					_locks.append(n)
	var show: String = ""
	for lk: Node in _locks:
		if not is_instance_valid(lk):
			continue
		for Lv: Variant in (lk.get(&"locks") as Array):
			var L: Dictionary = Lv as Dictionary
			var id: String = String(L.get("id", ""))
			var w: int = int(L.get("wave", -1))
			var n: int = (L.get("waves", []) as Array).size()
			if w < 0 or n <= 0:
				continue
			var alive: Array = L.get("alive", []) as Array
			if not bool(L.get("done", false)):
				show = "WAVE %d / %d" % [w + 1, n]
			var key: String = "%s:%d" % [id, w]
			var live_now: Array = _live_list(alive)
			var live_before: Array = _last_alive.get(id, []) as Array  # the foes alive LAST tick (a dead one's flag is already true now)
			if not _fired.has(key) and live_now.is_empty() and not live_before.is_empty():
				_fired[key] = true
				_finish(id, w, n, live_before, _last_at.get(id, hero.global_position) as Vector2, String(_last_kind.get(id, "?")))
			_last_alive[id] = live_now
			if not live_now.is_empty():  # where the last one stood (a foe may be freed the tick it dies)
				var e0: IchorEnemy = live_now[live_now.size() - 1] as IchorEnemy
				_last_at[id] = e0.global_position
				_last_kind[id] = String(e0.enemy_id)
	if show != _show:
		_show = show
		if show != "":
			log.append("wave:" + show)
		queue_redraw()


func _live_list(a: Array) -> Array:
	var out: Array = []
	for v: Variant in a:
		if is_instance_valid(v) and v is IchorEnemy and not (v as IchorEnemy).dead:
			out.append(v)
	return out


## The wave's last foe died: the freeze, the burst, the Ichor, G's score. `at` / `kind`: where it stood last tick (it may be freed now).
func _finish(id: String, w: int, n: int, was: Array, at: Vector2, kind: String) -> void:
	var last: IchorEnemy = null
	for v: Variant in was:
		if is_instance_valid(v):
			last = v as IchorEnemy  # the one alive last tick and dead now
	if last != null:
		at = last.global_position
		kind = String(last.enemy_id)
	if at.distance_to(hero.global_position) <= NEAR_PX:  # his blow ended it: both freeze (a foe lost in a pit far off: no freeze on him in mid-air)
		if last != null:
			last.add_hitstop(FREEZE_F)
		hero.add_hitstop(FREEZE_F)
	# the bigger burst: the picked enemy death burst (pick 47, EnemyFx "enemy_burst") twice more, above and on the foe's far side of its own (the
	# "boss_big" crunch spark resolves to the small hit_spark: data/fx_r29f_use.json's crunch map is empty); never over half his body
	var away: float = signf(at.x - hero.global_position.x)
	if away == 0.0:
		away = 1.0
	last_burst = ""
	for off: Vector2 in [Vector2(away * 12.0, -14.0), Vector2(away * 4.0, -30.0)]:
		if EnemyFx.play(hero.get_tree(), &"enemy_burst", (at + off).round(), away < 0.0):
			last_burst = "enemy_burst x2"
	EnemyIchor.spawn(hero.get_tree(), at + Vector2(0.0, -20.0), WAVE_BONUS)
	log.append("last:%s:%d:%s:d=%d:burst=%s" % [id, w, kind, int(at.distance_to(hero.global_position)), last_burst])
	R63Grades.wave_cleared(id, w, n)  # G's score (a no-op with STORY > R63 GRADES OFF; pays once per game per wave)


func _draw() -> void:
	if _show == "":
		return
	var w: int = UiStyle.width(_show) + 10
	var x0: int = 320 - w / 2
	var r: Rect2 = Rect2(Vector2(float(x0), 14.0), Vector2(float(w), 13.0))
	draw_rect(r, UiStyle.INK)
	draw_rect(r, UiStyle.DIM, false)
	UiStyle.text(self, Vector2(float(x0 + 5), 17.0), _show, UiStyle.CREAM, false)
