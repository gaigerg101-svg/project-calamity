extends GdUnitTestSuite
## Run 16 lane A: the fairness rules of docs/design/DESIRE_FIGHT.md section 4 that can be read straight from the contract
## (data/bosses/desire_moves.json), and the way a move's numbers are resolved (variants, F2 rows). Game-side rules: r16_a_lunge_test.gd;
## the brain's: r16_a_brain_test.gd.


func before_test() -> void:
	F2Tunables.clear_for_test()


func after_test() -> void:
	F2Tunables.end_test()


func _body_moves() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: StringName in DesireMoves.moves():
		var m: Dictionary = DesireMoves.moves()[id]
		if m.has("frames"):
			out.append(m)
	return out


func _rect(a: Array) -> Rect2:
	return Rect2(float(a[0]), float(a[1]), float(a[2]), float(a[3]))


func test_the_contract_has_every_phase_and_kind() -> void:
	var per: Dictionary = {"chamber": {}, "ledge": {}, "fall": {}}
	for id: StringName in DesireMoves.moves():
		var m: Dictionary = DesireMoves.moves()[id]
		var ph: String = String(m.get("phase", ""))
		if per.has(ph):
			(per[ph] as Dictionary)[String(m.get("class", ""))] = true
	for ph: String in per:
		var classes: Dictionary = per[ph]
		assert_bool(classes.has("string")).override_failure_message("%s has no string" % ph).is_true()
		assert_bool(classes.has("setpiece")).override_failure_message("%s has no set-piece" % ph).is_true()
		assert_bool(classes.has("desperation")).override_failure_message("%s has no desperation move" % ph).is_true()
		var kinds: int = 0
		for c: String in ["lunge", "sweep", "denial", "projectile", "grab", "dive"]:
			if classes.has(c):
				kinds += 1
		assert_int(kinds).override_failure_message("%s has %d kinds of attack" % [ph, kinds]).is_greater_equal(3)
	assert_bool(DesireMoves.has_move(&"veil")).is_true()
	assert_array(DesireMoves.data().get("stage_lines", []) as Array).contains_exactly([0.66, 0.33])


## F1: a stand-alone tell is never under 30 ticks, variants included; only an authored follow-up may be 20-29.
func test_f1_no_stand_alone_tell_under_30_ticks() -> void:
	for m: Dictionary in _body_moves():
		var id: String = String(m["id"])
		if String(m.get("kind", "")) == "none":
			continue
		var floor_t: int = DesireMoves.MIN_FOLLOW_TELL if bool(m.get("follow_up", false)) else DesireMoves.MIN_TELL
		assert_int(int(m.get("tell_ticks", 0))).override_failure_message("%s tell %d" % [id, int(m.get("tell_ticks", 0))]).is_greater_equal(floor_t)
		for v_var: Variant in (m.get("variants", []) as Array):
			var v: Dictionary = v_var
			if int(v.get("strike", 1)) == 0:
				continue  # a feint: no blow follows
			assert_int(int(v.get("windup", 0))).override_failure_message("%s wind-up %d" % [String(v["id"]), int(v.get("windup", 0))]).is_greater_equal(floor_t)


## F2: the body first. Gold, floor marks and effects wait at least 8 ticks; the first sound hook is in the first 4.
func test_f2_the_body_reads_first() -> void:
	for m: Dictionary in _body_moves():
		var id: String = String(m["id"])
		var ev: Dictionary = m.get("events", {}) as Dictionary
		if ev.has("gold_from"):
			assert_int(int(ev["gold_from"])).override_failure_message("%s gold on tick %d" % [id, int(ev["gold_from"])]).is_greater_equal(8)
		for h_var: Variant in (m.get("hazards", []) as Array):
			if (h_var as Dictionary).has("mark_from"):
				assert_int(int((h_var as Dictionary)["mark_from"])).override_failure_message("%s mark" % id).is_greater_equal(8)
		var sounds: Array = ev.get("sound", []) as Array
		assert_bool(sounds.is_empty()).override_failure_message("%s has no sound hook" % id).is_false()
		if not sounds.is_empty():
			assert_int(int((sounds[0] as Dictionary)["tick"])).override_failure_message("%s first sound" % id).is_less_equal(4)


## F3: every move names a way out, and a blow that says "jump" is low enough to jump (56 px).
func test_f3_every_move_has_a_way_out() -> void:
	for id: StringName in DesireMoves.moves():
		var m: Dictionary = DesireMoves.moves()[id]
		var ways: Array = m.get("way_out", []) as Array
		assert_bool(ways.is_empty()).override_failure_message("%s has no way out" % id).is_false()
		var jump: bool = false
		for w: Variant in ways:
			if String(w).to_lower().contains("jump"):
				jump = true
		for h_var: Variant in (m.get("hitboxes", []) as Array) if jump else []:
			var r: Rect2 = _rect((h_var as Dictionary)["rect"] as Array)
			assert_float(-r.position.y).override_failure_message("%s says jump but is %d px tall" % [id, int(-r.position.y)]).is_less_equal(56.0)
		if String(m.get("kind", "")) == "gold" and m.has("events"):
			var ev: Dictionary = m["events"] as Dictionary
			assert_bool(ev.has("parry_from") and int(ev["parry_to"]) > int(ev["parry_from"])).override_failure_message("%s is gold with no parry window" % id).is_true()


## F5: a punish window of at least 30 ticks (the phase-end blow: its parry is the punish; the Veil has no blow).
func test_f5_every_move_has_a_punish_window() -> void:
	for m: Dictionary in _body_moves():
		var id: String = String(m["id"])
		if String(m.get("class", "")) in ["end", "teleport"]:
			continue
		var ev: Dictionary = m["events"] as Dictionary
		assert_int(int(ev.get("punish_to", 0)) - int(ev.get("punish_from", 0))).override_failure_message("%s punish window" % id).is_greater_equal(30)
		assert_int(int(ev.get("punish_to", 0))).is_less_equal(int(m["total_ticks"]))


## F6: no hitbox is bigger than its drawing (the clip's draw_box now; lane B's pixels when the clip exists: r16_a_lunge_test).
func test_f6_hitboxes_sit_inside_the_drawing_box() -> void:
	for m: Dictionary in _body_moves():
		var boxes: Array = m.get("hitboxes", []) as Array
		if boxes.is_empty():
			continue
		var strike: Dictionary = (m["frames"] as Dictionary)["strike"] as Dictionary
		assert_bool(strike.has("draw_box")).override_failure_message("%s has a hitbox and no draw_box" % String(m["id"])).is_true()
		if not strike.has("draw_box"):
			continue
		var box: Rect2 = _rect(strike["draw_box"] as Array)
		for h_var: Variant in boxes:
			var r: Rect2 = _rect((h_var as Dictionary)["rect"] as Array)
			assert_bool(box.encloses(r)).override_failure_message("%s hitbox %s outside its drawing %s" % [String(m["id"]), r, box]).is_true()
			# and inside the sheet's cell round its feet (160 x 128, anchor 79, 122)
			assert_bool(Rect2(-79.0, -122.0, 160.0, 128.0).encloses(r)).is_true()


## F10 / F11 in the data: the hit ticks are inside the strike, the lock is at least 8 ticks before the blow, the clips add up.
func test_ticks_add_up_and_the_lock_comes_before_the_blow() -> void:
	for m: Dictionary in _body_moves():
		var id: String = String(m["id"])
		var fr: Dictionary = m["frames"] as Dictionary
		var w: int = int((fr["windup"] as Dictionary)["ticks"])
		var s: int = int((fr["strike"] as Dictionary)["ticks"])
		var r: int = int((fr["recovery"] as Dictionary)["ticks"])
		if not m.has("passes"):
			assert_int(w + s + r).override_failure_message("%s clips %d, total %d" % [id, w + s + r, int(m["total_ticks"])]).is_equal(int(m["total_ticks"]))
		var ev: Dictionary = m["events"] as Dictionary
		for h_var: Variant in (m.get("hitboxes", []) as Array):
			assert_int(int((h_var as Dictionary)["from"])).is_greater_equal(int(m["tell_ticks"]))
		if ev.has("aim_lock") and ev.has("hit_on"):
			assert_int(int(ev["hit_on"]) - int(ev["aim_lock"])).override_failure_message("%s locks %d ticks before the blow" % [id, int(ev["hit_on"]) - int(ev["aim_lock"])]).is_greater_equal(8)


## The bar move, resolved: the first-met Snatch (Run 17: its fast variant and feint are cut).
func test_the_snatch_resolves_with_its_variants() -> void:
	var a: Dictionary = DesireMoves.resolve(&"lunge")
	assert_int(int(a["windup"])).is_equal(44)
	assert_int(int(a["hit_on"])).is_equal(44)
	assert_int(int(a["hit_off"])).is_equal(52)
	assert_int(int(a["aim_lock"])).is_equal(32)
	assert_int(int(a["total"])).is_equal(100)
	# Run 17 A: retired (the move is cut from the Hall, docs/reports/run17/ITERATIONS_a.md; its data is kept)
	var d: AttackData = DesireMoves.build_move(a)
	assert_int(d.startup_f).is_equal(44)
	assert_int(d.active_f).is_equal(8)
	assert_int(d.total_f()).is_equal(100)
	assert_bool(d.parryable).is_true()


## Every number is an F2 row, and the wind-up row cannot be pulled under 30 ticks (GG: "attacks are way too fast").
func test_the_wind_up_row_cannot_go_under_30() -> void:
	DesireBrain.register_f2()
	DesireMoves.register_moves_f2()
	assert_bool(F2Tunables.has(&"mv_lunge_windup")).is_true()
	assert_bool(F2Tunables.has(&"brain_mercy_f")).is_true()
	F2Tunables.set_value(&"mv_lunge_windup", 10.0)
	assert_int(int(DesireMoves.resolve(&"lunge")["windup"])).is_greater_equal(30)
	F2Tunables.set_value(&"mv_lunge_windup", 60.0)
	var long: Dictionary = DesireMoves.resolve(&"lunge")
	assert_int(int(long["hit_on"])).is_equal(60)
	assert_int(int(long["hit_on"]) - int(long["aim_lock"])).is_equal(12)
