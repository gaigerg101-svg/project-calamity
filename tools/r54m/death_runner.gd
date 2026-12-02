extends Node
## Run 54 lane M (RULES R12, BUGS S8): death-to-control per area. Lives on the tree's root (a scene change never takes it). Per beat of
## data/test/jumps.json: JUMP TO it, wait until the hero has control, stand 60 ticks, then a killing blow (hp 1, take_hit 1); count the ticks until
## a hero (the same one or the restarted room's new one) has control again: input not locked, not hurt / stagger / death-held, visible. Also the
## ticks until no DeathFall ink is over the screen, the jump of the view (camera base) in its first 40 ticks back (S8: a far respawn re-frames at
## 8 px a tick), and the hp he comes back with. Never a Desire beat. One line a beat:
##   DEATH_PROBE <beat> ctrl=<ticks> ink=<ticks> how=<blink|chain|arena|...> back_at=(x,y) from=(x,y) d=<px> cam_max_step=<px> cam_settle=<ticks> hp=<n>/<max>

const CTRL_STATES: Array[StringName] = [&"idle", &"walk", &"run_start", &"run", &"skid", &"land", &"air", &"jumpsquat"]

var beats: Array[String] = []
var out: String = ""
var far: bool = false  ## --far=1: a checkpoint where he stands, then 4 s of running right before the blow (a far respawn: S8)
var _lines: PackedStringArray = PackedStringArray()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	for b: String in beats:
		await _one(b)
	var f: FileAccess = FileAccess.open(out.path_join("death_probe.txt"), FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(_lines) + "\n")
		f.close()
	get_tree().quit(0)


func _hero() -> Hero:
	for n: Node in get_tree().get_nodes_in_group(&"hero"):
		var h: Hero = n as Hero
		if h != null and h.is_inside_tree() and not h.is_queued_for_deletion():
			return h
	return null


func _has_control(h: Hero) -> bool:
	return h != null and h.input.enabled and h.visible and not h.death_hold and h.state in CTRL_STATES and not get_tree().paused


func _ink_up() -> bool:
	for n: Node in get_tree().root.get_children():
		if n is DeathFall:
			return true
	return false


func _cam() -> Camera2D:
	return get_viewport().get_camera_2d()


func _one(beat: String) -> void:
	if beat.begins_with("desire") or beat.begins_with("hall") or beat.begins_with("finale"):
		_say("DEATH_PROBE %s skipped (never the Desire fight)" % beat)
		return
	if not JumpTo.go(get_tree(), beat):
		_say("DEATH_PROBE %s no such beat" % beat)
		return
	var h: Hero = null
	var t: int = 0
	while t < 900:
		await get_tree().physics_frame
		t += 1
		h = _hero()
		if _has_control(h) and t > 30:
			break
	if not _has_control(h):
		_say("DEATH_PROBE %s never had control in 900 ticks (state %s)" % [beat, String(h.state) if h != null else "no hero"])
		return
	for i: int in 60:
		await get_tree().physics_frame
	h = _hero()
	if far and h != null:
		var room: Node = get_tree().current_scene
		if room != null and room.has_method(&"set_checkpoint"):
			room.call(&"set_checkpoint", h.global_position, "r54m_probe")
		Input.action_press(&"move_right")
		for i: int in 240:
			await get_tree().physics_frame
		Input.action_release(&"move_right")
		for i: int in 20:
			await get_tree().physics_frame
		h = _hero()
	if h == null:
		_say("DEATH_PROBE %s lost the hero" % beat)
		return
	var from: Vector2 = h.global_position
	var hp_max: int = h.max_hp
	h.extra_iframes = false
	h.hurt_iframes = false
	h.dash_iframes = false
	h.hp = 1
	var took: bool = h.take_hit(1, h.global_position + Vector2(20.0, 0.0))
	var how: String = ("chain" if DeathFall.holds() else "blink") + (" trials=%s" % Trials.active)
	var offscreen: int = 0
	var blinked: bool = false
	var ctrl: int = -1
	var ink: int = -1
	var back: Vector2 = Vector2.INF
	var cam_prev: Vector2 = Vector2.INF
	var cam_max: float = 0.0
	var cam_settle: int = -1
	var steps: PackedStringArray = PackedStringArray()
	var k: int = 0
	var back_k: int = -1
	while k < 600:
		await get_tree().physics_frame
		k += 1
		var hh: Hero = _hero()
		if _ink_up():
			blinked = true
		if ink < 0 and k > 2 and not _ink_up():
			ink = k
		if ctrl < 0 and _has_control(hh) and k > 1 and hh.hp > 0:
			ctrl = k
			back = hh.global_position
			back_k = k
		var cam: Camera2D = _cam()
		if cam != null and is_instance_valid(cam):
			var c: Vector2 = cam.get_screen_center_position()
			if cam_prev != Vector2.INF and back_k >= 0 and k - back_k <= 60:
				var st: float = c.distance_to(cam_prev)
				cam_max = maxf(cam_max, st)
				if k - back_k <= 40:
					steps.append(str(roundi(st)))
				if st > 0.5:
					cam_settle = k - back_k
			cam_prev = c
			if back_k >= 0 and hh != null and k - back_k <= 90:
				var half: Vector2 = get_viewport().get_visible_rect().size * 0.5
				var rel: Vector2 = hh.global_position + Vector2(0.0, -24.0) - c
				if absf(rel.x) > half.x or absf(rel.y) > half.y:
					offscreen += 1
		if ctrl >= 0 and ink >= 0 and k - back_k > 60:
			break
	hh_line(beat, how + " blink_seen=%s offscreen_after_ctrl=%d" % [blinked, offscreen], took, ctrl, ink, from, back, cam_max, cam_settle, steps, hp_max)


func hh_line(beat: String, how: String, took: bool, ctrl: int, ink: int, from: Vector2, back: Vector2, cam_max: float, cam_settle: int, steps: PackedStringArray, hp_max: int) -> void:
	var h: Hero = _hero()
	var d: float = from.distance_to(back) if back != Vector2.INF else -1.0
	_say("DEATH_PROBE %s ctrl=%d (%.2f s) ink=%d how=%s took=%s from=(%d,%d) back_at=(%d,%d) d=%.0f cam_max_step=%.1f cam_settle=%d hp=%d/%d cam_steps=[%s]" % [beat, ctrl,
		float(ctrl) / 60.0, ink, how, took, int(from.x), int(from.y), int(back.x) if back != Vector2.INF else -1, int(back.y) if back != Vector2.INF else -1, d, cam_max, cam_settle,
		h.hp if h != null else -1, hp_max, " ".join(steps)])


func _say(line: String) -> void:
	print(line)
	_lines.append(line)
