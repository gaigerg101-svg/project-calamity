class_name R53Hazards
extends Node
## Run 53 lane A (F2 MUSIC > R53 AUDIO; SOUND_MAP gap 3): the Snow's hazards and objects are heard on their OWN state changes, read every tick
## (no hazard script is edited; their tells and timings are unchanged):
##   icicle         0 -> 1 (it cracks: the tell starts)  haz_crack;      3 -> 4 (it hits the ground)       haz_shatter
##   thin ice       warn passes 0.3 (the cracks show)    haz_strain;     0 -> 1 (it breaks away)            haz_shatter
##   crumbling ledge 0 -> 1 (the 20-tick shake)          haz_rubble;     1 -> 2 (it drops)                  haz_drop
##   brazier        lit false -> true (struck)           brazier_ignite
##   hot vent       DORMANT -> TELL (the grate glows)    vent_tell;      TELL -> BLOW (it lifts)               vent_blow   (the Wasteland; a steady vent: silent)
## Only nodes inside this room, and only while R53 AUDIO acts here. One node under the room (R53Audio.apply).
## Silence beats noise (the lead, 01:05: 29 hazard sounds in 100 s was too many): one play of a sound per object per 4 s, only when the object is on screen
## (or within 64 px of its edge), and a crumbling ledge sounds only for a cycle HE started (standing on it): one cycling on its own is silent.

var room: Node2D = null
var heard: Array[String] = []  ## tests: "<id>" per sound asked for
var _prev: Dictionary = {}  ## instance id -> the last state seen
var _last_play: Dictionary = {}  ## "<instance id>:<sound>" -> tick of its last play
var _his: Dictionary = {}  ## crumble instance id -> true while the cycle is one he started
var skipped: int = 0  ## tests: sounds held back by the caps
var _ticks: int = 0
const OBJECT_GAP_F: int = 240
const EDGE_PX: float = 64.0
static var screen_override: int = -1  ## tests: 1 = every object counts as on screen, 0 = none


static func attach(r: Node2D) -> R53Hazards:
	if r == null:
		return null
	var n: R53Hazards = R53Hazards.new()
	n.name = "R53Hazards"
	n.room = r
	r.add_child(n)
	return n


func _physics_process(_d: float) -> void:
	if room == null or not R53Scope.audio():
		return
	tick()


## One read of every hazard (tests call it after setting states).
func tick() -> void:
	var t: SceneTree = get_tree() if is_inside_tree() else null
	if t == null:
		return
	_ticks += 1
	if _ticks % 600 == 0:  # chunks stream out: forget the hazards that are gone (the maps never grow over a long room)
		for k: Variant in _prev.keys():
			if not is_instance_id_valid(int(k)):
				_prev.erase(k)
				_his.erase(k)
	for g: StringName in [&"icicle", &"thin_ice", &"crumble_ledge", &"brazier", &"hot_vent"]:
		for n: Node in t.get_nodes_in_group(g):
			if not room.is_ancestor_of(n):
				continue
			_read(g, n)


func _read(g: StringName, n: Node) -> void:
	var key: int = n.get_instance_id()
	var now: Variant = _state_of(g, n)
	if not _prev.has(key):
		_prev[key] = now  # first sight: a chunk streaming in never sounds
		return
	var was: Variant = _prev[key]
	_prev[key] = now
	if was == now:
		return
	match g:
		&"icicle":
			if int(was) == 0 and int(now) == 1:
				_play(&"haz_crack", n)
			elif int(now) == 4:
				_play(&"haz_shatter", n)
		&"thin_ice":
			var wb: int = int(was)
			var nb: int = int(now)
			if wb == 0 and nb == 1:
				_play(&"haz_strain", n)
			elif nb == 2:
				_play(&"haz_shatter", n)
		&"crumble_ledge":
			if int(was) == 0 and int(now) == 1:
				_his[key] = _on_it(n)
				if bool(_his[key]):
					_play(&"haz_rubble", n)
			elif int(now) == 2:
				if bool(_his.get(key, false)):
					_play(&"haz_drop", n)
				_his[key] = false
		&"brazier":
			if not bool(was) and bool(now):
				_play(&"brazier_ignite", n)
		&"hot_vent":
			if int(was) == HotVent.DORMANT and int(now) == HotVent.TELL:
				_play(&"vent_tell", n)
			elif int(was) == HotVent.TELL and int(now) == HotVent.BLOW:
				_play(&"vent_blow", n)


## thin ice: 0 whole, 1 cracks showing (warn > 0.3), 2 broken; the others their own `state` / `lit`.
func _state_of(g: StringName, n: Node) -> Variant:
	match g:
		&"thin_ice":
			if int(n.get("state")) == 1:
				return 2
			return 1 if float(n.get("warn")) > 0.3 else 0
		&"brazier":
			return bool(n.get("lit"))
		&"hot_vent":
			return int(n.call(&"state")) if n.has_method(&"state") else int(n.get("state"))
	return int(n.get("state"))


## He stands on this crumbling ledge (its own check when it has one).
func _on_it(n: Node) -> bool:
	if n.has_method(&"_hero_on"):
		return bool(n.call(&"_hero_on"))
	return bool(n.get_meta(&"r53_hero_on", false))


func _on_screen(n: Node) -> bool:
	if screen_override >= 0:
		return screen_override == 1
	if not n is CanvasItem or not is_inside_tree():
		return false
	var at: Vector2 = (n as CanvasItem).get_global_transform_with_canvas().origin
	var vr: Rect2 = get_viewport().get_visible_rect().grow(EDGE_PX)
	return vr.has_point(at)


func _play(id: StringName, n: Node) -> void:
	var key: String = "%d:%s" % [n.get_instance_id(), id]  # per object AND sound: a crumble's drop 20 ticks after its rubble still sounds
	var t: int = R53Sound.now()
	if (_last_play.has(key) and t - int(_last_play[key]) < OBJECT_GAP_F) or not _on_screen(n):
		skipped += 1
		return
	_last_play[key] = t
	heard.append(String(id))
	if heard.size() > 200:
		heard.pop_front()
	R53Sound.play(get_tree(), id)
