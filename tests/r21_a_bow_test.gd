extends GdUnitTestSuite
## Run 21 lane A (P2, the bow finished): every aim band has its own body drawings standing, running and in the air; the release drawings
## hold <= 12 ticks; The per-tick numbers (pops, holds in play) come from
## tools/r21/a_bow_audit.gd + a_bow_pops.py (proofs/r21/a_bow/audit_b1.json); this suite checks the data and the saved audit.

const DIR: String = "res://data/anim/hero_pl/"
const AUDIT: String = "res://proofs/r21/a_bow/audit_b1.json"


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)


func after_test() -> void:
	HeroHud.enabled = true
	F2Tunables.end_test()


func _clip(n: String) -> Dictionary:
	var p: String = DIR + n + ".json"
	assert_bool(FileAccess.file_exists(p)).override_failure_message("missing clip " + n).is_true()
	return JSON.parse_string(FileAccess.get_file_as_string(p)) as Dictionary


## Every band x place has a drawn clip of its own (no standing drawing in the air, no sliding standing drawing on the run).
func test_every_band_is_drawn() -> void:
	for n: String in ["bow_draw_up", "bow_loose_up", "bow_draw_upfwd", "bow_loose_upfwd", "bow_draw", "bow_loose", "bow_draw_downfwd", "bow_loose_downfwd",
			"bow_run_aim_up", "bow_run_aim_upfwd", "bow_run_aim_fwd", "bow_run_aim_downfwd",
			"bow_draw_up_air", "bow_loose_up_air", "bow_draw_upfwd_air", "bow_loose_upfwd_air", "bow_draw_air", "bow_loose_air",
			"bow_draw_downfwd_air", "bow_loose_downfwd_air", "bow_draw_down", "bow_loose_down"]:
		var c: Dictionary = _clip(n)
		assert_bool(c.has("bow")).override_failure_message(n + " has no bow keys").is_true()
		assert_bool(ResourceLoader.exists("res://assets/approved/hero_pl/%s.png" % n)).is_true()


## A loose shows a release drawing (the back hand off the string) and no one picture holds more than 12 ticks.
func test_looses_release_and_hold_at_most_12() -> void:
	for n: String in ["bow_loose_up", "bow_loose_up_air", "bow_loose_upfwd_air", "bow_loose_downfwd_air", "bow_loose_down", "bow_loose_air"]:
		var c: Dictionary = _clip(n)
		var dr: Array = c["drawings"] as Array
		var srcs: Array[String] = []
		for d: Variant in dr:
			srcs.append(String((d as Dictionary)["src"]))
		assert_bool(srcs[1] != srcs[0]).override_failure_message(n + ": no release drawing").is_true()
		var run: int = 0
		var worst: int = 0
		for i: int in dr.size():
			var h: int = int((dr[i] as Dictionary)["hold"])
			run = run + h if i > 0 and srcs[i] == srcs[i - 1] else h
			worst = maxi(worst, run)
		assert_int(worst).override_failure_message("%s holds one picture %d ticks" % [n, worst]).is_less_equal(12)


## The saved per-tick audit: every quick shot in every band, standing, running and in the air: no body pop over 6 px, no hold over 12 ticks,
## and the air / run bands show their own clips.
func test_audit_numbers() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(AUDIT)) as Dictionary
	var n: int = 0
	for s: Variant in d["shots"] as Array:
		var sh: Dictionary = s as Dictionary
		if String(sh["kind"]) != "quick":
			continue
		n += 1
		var tag: String = "%s %s" % [sh["ctx"], sh["band"]]
		assert_float(float(sh.get("shift_pop", 99.0))).override_failure_message(tag + " pop").is_less_equal(6.0)
		assert_int(int(sh["hold"])).override_failure_message(tag + " hold").is_less_equal(12)
		for c: Variant in sh["clips"] as Array:
			if String(sh["ctx"]) == "air" and String(c).begins_with("bow_loose"):
				assert_bool(String(c).ends_with("_air") or String(c) == "bow_loose_down").override_failure_message(tag + " shows " + String(c)).is_true()
			if String(sh["ctx"]) == "run":
				assert_bool(String(c).begins_with("bow_run_aim")).override_failure_message(tag + " shows " + String(c)).is_true()
	assert_int(n).is_equal(13)


## The charged shot (right click): once the charge is full the braced full-power drawing shows (in the air its air twin). (The OFF side is retired: RETIRE_LIST R22-A1.)
func test_full_charge_shows_the_brace() -> void:
	for on: bool in [true]:
		var h: Hero = (load("res://game/actors/hero.tscn") as PackedScene).instantiate() as Hero
		add_child(h)
		await get_tree().physics_frame
		h.combat.set_option(&"infinite_mana", true)
		h.combat.set_slot(&"a", &"sagitta")
		await get_tree().physics_frame
		Input.action_press(&"attack_b")
		var seen: bool = false
		for i: int in 40:
			await get_tree().physics_frame
			var spr: AnimatedSprite2D = h.get_node(^"Sprite") as AnimatedSprite2D
			if String(spr.animation).begins_with("bow_charge_full"):
				seen = true
		Input.action_release(&"attack_b")
		assert_bool(seen).override_failure_message("brace shown with the row %s" % on).is_equal(on)
		h.queue_free()
		await get_tree().physics_frame


## The eye light sits on his face, never on the raised bow fist (the eye finder took the fist on the up band since Run 16), on every bow drawing.
func test_eye_is_not_on_the_bow_fist() -> void:
	for f: String in DirAccess.get_files_at(DIR):
		if not f.begins_with("bow_") or not f.ends_with(".json") or f == "bow_layer.json":
			continue
		var c: String = f.get_basename()
		var info: Dictionary = _clip(c)
		var sp: String = DIR + "sockets/%s_sockets.json" % c
		if not info.has("bow") or not FileAccess.file_exists(sp):
			continue
		var dr: Array = ((JSON.parse_string(FileAccess.get_file_as_string(sp)) as Dictionary)["strips"] as Dictionary)[c]["drawings"] as Array
		var keys: Array = info["bow"] as Array
		for i: int in mini(dr.size(), keys.size()):
			var d: Dictionary = dr[i] as Dictionary
			var k: Dictionary = keys[i] as Dictionary
			if not d.has("eye") or not k.has("x"):
				continue
			var e: Array = d["eye"] as Array
			var on_fist: bool = absi(int(e[0]) - int(k["x"])) <= 4 and absi(int(e[1]) - int(k["y"])) <= 4
			assert_bool(on_fist).override_failure_message("%s[%d] eye %s on the bow fist (%d, %d)" % [c, i, str(e), int(k["x"]), int(k["y"])]).is_false()


## Back-pedalling while aiming up, up-forward or down-forward has its own legs (Run 20: the standing drawing slid backward).
func test_back_pedal_bands_are_drawn() -> void:
	for n: String in ["bow_run_aim_back_up", "bow_run_aim_back_upfwd", "bow_run_aim_back_downfwd"]:
		var c: Dictionary = _clip(n)
		assert_int((c["stride"] as Array).size()).is_equal((c["holds"] as Array).size())
		assert_int((c["bow"] as Array).size()).is_equal((c["holds"] as Array).size())
