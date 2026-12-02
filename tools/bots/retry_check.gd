extends Node
## Run 16 lane A: a REAL death and retry in the finale, measured. It opens the finale as the game's current scene at a checkpoint (the reload on
## death only works there), lets the phase start, kills the hero with one real hit, and counts the ticks from his death to
## Events.finale_retry(phase, true): the phase live again. Prints one line `RETRY_CHECK {json}` and quits.
##
##   python tools/godot_slot.py --timeout 120 -- --headless --fixed-fps 60 --path . res://tools/bots/retry_check.tscn -- --from=1
##
## --from=1 the Hall, 2 the Cloister, 3 the Fall. A test tool: nothing is written but the one line.


class Watcher:
	extends Node
	var from: int = 1
	var ticks: int = 0
	var killed_at: int = -1
	var died_at: int = -1
	var ready_at: int = -1
	var phase: String = ""
	var tries: int = 0

	func _ready() -> void:
		process_physics_priority = -50
		Events.hero_died.connect(func(_p: Vector2) -> void:
			if died_at < 0:
				died_at = ticks)
		Events.finale_retry.connect(func(ph: StringName, ready: bool) -> void:
			if ready and died_at >= 0 and ready_at < 0:
				ready_at = ticks
				phase = String(ph))

	func _physics_process(_delta: float) -> void:
		ticks += 1
		var room: FinaleRoom = get_tree().current_scene as FinaleRoom
		if ready_at >= 0 and room != null and ticks >= ready_at + 20:
			# live again: the hero is whole and the same phase is running
			_done(room, true)
			return
		if ticks > 1500:
			_done(room, false)
			return
		if room == null or died_at >= 0:
			return
		if ticks >= 90 and ticks % 10 == 0 and tries < 40:  # the phase has started: one real hit kills him
			tries += 1
			room.hero.invulnerable = false
			room.hero.hp = 1
			if room.hero.take_hit(1, room.hero.global_position + Vector2(20.0, 0.0)) and killed_at < 0:
				killed_at = ticks

	func _done(room: FinaleRoom, ok: bool) -> void:
		var res: Dictionary = {"from": from, "ok": ok, "phase": phase, "retry_delay_row": F2Tunables.get_f(&"finale_retry_f", -1.0),
				"death_to_live_ticks": ready_at - died_at if ok else -1, "death_to_live_s": snappedf(float(ready_at - died_at) / 60.0, 0.01) if ok else -1.0,
				"hero_hp_after": room.hero.hp if room != null else -1, "stage_after": String(room.stage) if room != null else "", "kill_tries": tries}
		print("RETRY_CHECK " + JSON.stringify(res))
		get_tree().quit(0)


func _ready() -> void:
	var from: int = 1
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--from="):
			from = int(a.trim_prefix("--from="))
	HeroHud.card_seen = true
	GameState.reset()
	FinaleRoom.start_checkpoint = from
	FinaleRoom.skip_beats = true
	var w: Watcher = Watcher.new()
	w.name = "RetryWatcher"
	w.from = from
	get_tree().root.add_child.call_deferred(w)
	get_tree().change_scene_to_file.call_deferred("res://rooms/finale/finale.tscn")
