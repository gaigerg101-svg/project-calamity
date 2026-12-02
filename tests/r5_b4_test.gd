extends GdUnitTestSuite
## Run 05 lane B, B4 (V3_RUN_05.md): sounds on the frame. Every attack that can hit carries an event table: the whoosh on the smear frame (the frame before
## the first active frame), the layered hit on the contact frame (the first active frame; it plays when the blow connects), the swing about 8 dB under
## the hit. Round robin (never the same file twice in a row), pitch +/- 5%. Session 1: the sword (ferrum_*) is required; every other attack that has an
## event table must follow the same rule, and lane A's `<id>_pl.tres` twins use the base ids and the same frames.

const ATTACK_DIR: String = "res://data/attacks/"
const SWORD: Array[StringName] = [&"ferrum_slash_1", &"ferrum_slash_2", &"ferrum_slash_3", &"ferrum_air_slash", &"ferrum_up_slash", &"ferrum_pogo", &"ferrum_dash_slash"]


func before_test() -> void:
	F2Tunables.clear_for_test()
	SoundCues.id_log.clear()
	SoundCues.log.clear()


func after_test() -> void:
	F2Tunables.end_test()


func _all() -> Array[AttackData]:
	var out: Array[AttackData] = []
	for f: String in DirAccess.get_files_at(ATTACK_DIR):
		var fn: String = f.trim_suffix(".remap")
		if fn.get_extension() == "tres":
			var d: AttackData = load(ATTACK_DIR + fn) as AttackData
			if d != null:
				out.append(d)
	return out


static func base_id(d: AttackData) -> String:
	return String(d.id).trim_suffix("_pl")


func _can_hit(d: AttackData) -> bool:
	return not d.is_parry() and not d.is_parry_catch() and d.damage > 0 and (not d.hit_rects.is_empty() or d.is_projectile() or d.beam_len_px > 0.0)


func _whoosh(d: AttackData) -> Dictionary:
	for e: Dictionary in d.events:
		if String(e.get("sound", "")).begins_with("whoosh_"):
			return e
	return {}


func _cast(d: AttackData) -> Dictionary:
	for e: Dictionary in d.events:
		if String(e.get("sound", "")).begins_with("cast_"):
			return e
	return {}


func _hit(d: AttackData) -> Dictionary:
	for e: Dictionary in d.events:
		if String(e.get("sound", "")).begins_with("hit_"):
			return e
	return {}


## The engine imports the wavs as QOA (the .import default), so their AudioStreamWAV.data is not PCM. The tests read the source file instead: a RIFF
## 16-bit PCM wav (what tools/sound writes): {rate, chans, mono: PackedFloat32Array} ({} when it is not one).
static var _pcm_cache: Dictionary = {}


func _read_pcm(path: String) -> Dictionary:
	if _pcm_cache.has(path):
		return _pcm_cache[path]
	var out: Dictionary = {}
	var b: PackedByteArray = FileAccess.get_file_as_bytes(path)
	if b.size() > 44 and b.slice(0, 4).get_string_from_ascii() == "RIFF":
		var pos: int = 12
		var chans: int = 1
		var rate: int = 48000
		var bits: int = 16
		while pos + 8 <= b.size():
			var tag: String = b.slice(pos, pos + 4).get_string_from_ascii()
			var size: int = b.decode_u32(pos + 4)
			if tag == "fmt ":
				chans = b.decode_u16(pos + 10)
				rate = b.decode_u32(pos + 12)
				bits = b.decode_u16(pos + 22)
			elif tag == "data" and bits == 16:
				var n: int = mini(size, b.size() - pos - 8) / (2 * chans)
				var mono: PackedFloat32Array = PackedFloat32Array()
				mono.resize(n)
				for k: int in n:
					var acc: float = 0.0
					for c: int in chans:
						acc += float(b.decode_s16(pos + 8 + (k * chans + c) * 2)) / 32768.0
					mono[k] = acc / float(chans)
				out = {"rate": rate, "chans": chans, "mono": mono}
				break
			pos += 8 + size + (size & 1)
	_pcm_cache[path] = out
	return out


## Peak of a registry layer in dB: the loudest of its files plus the layer's gain.
func _layer_peak_db(layer: Dictionary) -> float:
	var best: float = -120.0
	for fv: Variant in (layer.get("files", []) as Array):
		var path: String = MoveRunner.sfx_path(StringName(String(fv)))
		var pcm: Dictionary = _read_pcm(path) if path != "" else {}
		if pcm.is_empty():
			continue
		var peak: float = 0.0
		for v: float in (pcm["mono"] as PackedFloat32Array):
			peak = maxf(peak, absf(v))
		if peak > 0.0:
			best = maxf(best, linear_to_db(peak))
	return best + float(layer.get("db", 0.0))


func _id_peak_db(id: StringName) -> float:
	var best: float = -120.0
	for layer_var: Variant in SoundCues.id_layers(id):
		best = maxf(best, _layer_peak_db(layer_var as Dictionary))
	return best


# ------------------------------------------------------------------ the tables
func test_every_sword_attack_has_its_whoosh_on_the_smear_frame_and_its_hit_on_the_contact_frame() -> void:
	var checked: int = 0
	for id: StringName in SWORD:
		var d: AttackData = load(ATTACK_DIR + "%s.tres" % id) as AttackData
		assert_object(d).is_not_null()
		var w: Dictionary = _whoosh(d)
		var h: Dictionary = _hit(d)
		assert_bool(not w.is_empty()).override_failure_message("%s has no whoosh event" % id).is_true()
		assert_bool(not h.is_empty()).override_failure_message("%s has no hit event" % id).is_true()
		assert_int(int(w["frame"])).override_failure_message("%s whoosh frame" % id).is_equal(d.startup_f - 1)
		assert_int(int(h["frame"])).override_failure_message("%s hit frame" % id).is_equal(d.startup_f)
		assert_int(int(w["frame"])).is_equal(d.sfx_frame())
		assert_str(String(w["sound"])).is_equal("whoosh_%s" % id)
		assert_str(String(h["sound"])).is_equal("hit_%s" % id)
		checked += 1
	assert_int(checked).is_equal(SWORD.size())


func test_every_attack_with_an_event_table_follows_the_rule_twins_included() -> void:
	var tabled: int = 0
	var hitters: int = 0
	var missing: Array[String] = []
	for d: AttackData in _all():
		if not _can_hit(d):
			continue
		hitters += 1
		if d.events.is_empty():
			if SWORD.has(StringName(base_id(d))):
				missing.append(String(d.id))
			continue
		tabled += 1
		var base: String = base_id(d)
		if d.is_projectile():
			# a shot / beam / bolt: the cast sound on the release frame; its impact is the projectile's own proj_impact_<kind>
			var cast: Dictionary = _cast(d)
			assert_bool(not cast.is_empty()).override_failure_message("%s: a projectile move needs a cast event" % d.id).is_true()
			assert_int(int(cast["frame"])).override_failure_message("%s: cast on the release frame" % d.id).is_equal(d.release_f)
			assert_str(String(cast["sound"])).is_equal("cast_%s" % base)
			continue
		var w: Dictionary = _whoosh(d)
		var h: Dictionary = _hit(d)
		assert_bool(not w.is_empty() and not h.is_empty()).override_failure_message("%s: the table needs a whoosh and a hit" % d.id).is_true()
		assert_int(int(w["frame"])).override_failure_message("%s: whoosh on the smear frame" % d.id).is_between(maxi(0, d.startup_f - 2), maxi(0, d.startup_f - 1))  # main: the smear is 1-2 frames (brief); lane A twins whoosh on the first of 2 smear frames
		assert_int(int(h["frame"])).override_failure_message("%s: hit on the contact frame" % d.id).is_equal(d.startup_f)
		assert_str(String(w["sound"])).override_failure_message("%s uses the base id" % d.id).is_equal("whoosh_%s" % base)
		assert_str(String(h["sound"])).is_equal("hit_%s" % base)
	print("B4 EVENT TABLES: %d of %d attacks that can hit have one" % [tabled, hitters])
	assert_array(missing).override_failure_message("sword attacks without events: %s" % str(missing)).is_empty()
	assert_int(tabled).is_greater_equal(SWORD.size())


func test_every_sword_sound_id_is_registered_with_real_files_and_pools_for_round_robin() -> void:
	for id: StringName in SWORD:
		for prefix: String in ["whoosh_", "hit_"]:
			var sid: StringName = StringName(prefix + String(id))
			assert_bool(SoundCues.has_id(sid)).override_failure_message("%s is not registered" % sid).is_true()
			var layers: Array = SoundCues.id_layers(sid)
			assert_bool(layers.size() > 0).override_failure_message("%s has no layers" % sid).is_true()
			for layer_var: Variant in layers:
				var files: Array = (layer_var as Dictionary).get("files", [])
				assert_bool(files.size() >= 2).override_failure_message("%s: a pool of %d file(s) cannot round robin" % [sid, files.size()]).is_true()
				for fv: Variant in files:
					assert_str(MoveRunner.sfx_path(StringName(String(fv)))).override_failure_message("%s: %s has no stream" % [sid, fv]).is_not_empty()


func test_the_contract_ids_of_the_other_lanes_are_registered() -> void:
	for id: StringName in [&"cloth_jump", &"cloth_land", &"foot_stone", &"foot_dirt", &"proj_flight_bolt", &"proj_impact_bolt", &"proj_flight_missile",
			&"proj_impact_chain", &"proj_flight_arrow", &"proj_impact_plasma"]:
		assert_bool(SoundCues.has_id(id)).override_failure_message("%s is not a registered sound id" % id).is_true()
	SoundCues.play_id(null, &"proj_flight_bolt")  # an id with no stream is logged and silent
	assert_bool(SoundCues.log.has(&"proj_flight_bolt")).is_true()


func test_the_swing_sits_about_8_db_under_the_hit() -> void:
	for id: StringName in SWORD:
		var hit_db: float = _id_peak_db(StringName("hit_%s" % id))
		var swing_db: float = _id_peak_db(StringName("whoosh_%s" % id))
		var gap: float = hit_db - swing_db
		assert_float(gap).override_failure_message("%s: the hit is %.1f dB over the swing (want 6 to 12)" % [id, gap]).is_between(6.0, 12.0)


# ------------------------------------------------------------------ the playing
func test_round_robin_never_plays_the_same_file_twice_in_a_row_and_pitch_stays_within_5_percent() -> void:
	var last: String = ""
	var pitch_lo: float = 9.0
	var pitch_hi: float = 0.0
	for i: int in 60:
		SoundCues.play_id(null, &"whoosh_ferrum_slash_1")
		var e: Dictionary = SoundCues.id_log.back()
		var f: String = String((e["files"] as Array)[0])
		assert_str(f).override_failure_message("the same file twice in a row at play %d: %s" % [i, f]).is_not_equal(last)
		last = f
		for p: Variant in (e["pitches"] as Array):
			pitch_lo = minf(pitch_lo, float(p))
			pitch_hi = maxf(pitch_hi, float(p))
	assert_float(pitch_lo).is_greater_equal(0.95)
	assert_float(pitch_hi).is_less_equal(1.05)
	assert_float(pitch_hi - pitch_lo).override_failure_message("the pitch never varied").is_greater(0.02)


class StubActor extends Actor:
	var runner: MoveRunner

	func _tick() -> void:
		if runner != null:
			runner.tick()


func _rig(at: Vector2 = Vector2(100, 200)) -> Dictionary:
	var effects: Node2D = auto_free(Node2D.new())
	effects.name = "Effects"
	effects.add_to_group(FxSpawner.FX_GROUP)
	add_child(effects)
	var actor: StubActor = auto_free(StubActor.new())
	actor.position = at
	add_child(actor)
	var hb: Hitbox = Hitbox.new()
	actor.add_child(hb)
	var runner: MoveRunner = MoveRunner.new()
	runner.actor = actor
	runner.hitbox = hb
	runner.tuning = TuningData.new()
	runner.socket_cb = func(_n: StringName) -> Vector2: return actor.global_position + Vector2(8.0, -26.0)
	runner.drawing_cb = func(_a: StringName, _i: int) -> void: pass
	runner.release_cb = func() -> void: pass
	runner.has_anim_cb = func(_a: StringName) -> bool: return false
	actor.runner = runner
	return {"actor": actor, "runner": runner, "hitbox": hb}


func _dummy(at: Vector2) -> StubActor:
	var d: StubActor = auto_free(StubActor.new())
	d.position = at
	add_child(d)
	var hurt: Hurtbox = Hurtbox.new()
	hurt.team = &"enemy"
	hurt.rect = Rect2(-10, -40, 20, 40)
	hurt.actor = d
	hurt.on_hit = func(_i: HitInfo) -> bool: return true
	d.add_child(hurt)
	return d


func test_a_whiff_plays_the_whoosh_on_the_smear_frame_and_no_hit_and_a_connecting_blow_plays_the_hit_after_it() -> void:
	for id: StringName in SWORD:
		var d: AttackData = load(ATTACK_DIR + "%s.tres" % id) as AttackData
		# a whiff: nothing in reach
		var rig: Dictionary = _rig()
		var runner: MoveRunner = rig["runner"]
		runner.start(d, 1)
		while runner.running:
			runner.tick()
		var whoosh_frames: Array[int] = []
		var hit_seen: bool = false
		for e: Dictionary in runner.event_log:
			if String(e["sound"]).begins_with("whoosh_"):
				whoosh_frames.append(int(e["frame"]))
			elif String(e["sound"]).begins_with("hit_"):
				hit_seen = true
		assert_array(whoosh_frames).override_failure_message("%s: whoosh frames on a whiff" % id).is_equal([d.startup_f - 1])
		assert_bool(hit_seen).override_failure_message("%s: a whiff played a hit sound" % id).is_false()
		(rig["actor"] as Node).queue_free()
	# a connecting blow (slash 1 against a dummy in reach)
	var d1: AttackData = load(ATTACK_DIR + "ferrum_slash_1.tres") as AttackData
	var rig2: Dictionary = _rig()
	var runner2: MoveRunner = rig2["runner"]
	_dummy(Vector2(124, 200))
	runner2.start(d1, 1)
	while runner2.running:
		runner2.tick()
	var order: Array[String] = []
	for e2: Dictionary in runner2.event_log:
		order.append("%s@%d" % [e2["sound"], int(e2["frame"])])
	assert_int(runner2.hits).is_equal(1)
	assert_str(order[0]).is_equal("whoosh_ferrum_slash_1@%d" % (d1.startup_f - 1))
	assert_bool(order.size() >= 2 and order[1].begins_with("hit_ferrum_slash_1")).override_failure_message("order %s" % str(order)).is_true()
	assert_int(int(runner2.event_log[1]["frame"])).override_failure_message("the hit sound plays on the contact frame").is_equal(d1.startup_f)


# ------------------------------------------------------------------ B-s2: the transient lands on the frame
const ONSET_MAX_MS: float = 20.0  ## one frame (16.7 ms) and a little slack; tools/sound/build_sword_picks.py trims every copy to about 5 ms


## Onset of a picked file: the first moment the 2 ms RMS envelope reaches -6 dB (whoosh) or -12 dB (anything else) under its own peak.
func _onset_ms(pcm: Dictionary, is_whoosh: bool) -> float:
	var mono: PackedFloat32Array = pcm["mono"]
	var rate: int = int(pcm["rate"])
	var n: int = mono.size()
	var win: int = maxi(1, int(float(rate) * 0.002))
	var env: PackedFloat32Array = PackedFloat32Array()
	env.resize(n)
	var run: float = 0.0
	for i: int in n:  # trailing 2 ms mean square (a causal window)
		run += mono[i] * mono[i]
		if i >= win:
			run -= mono[i - win] * mono[i - win]
		env[i] = sqrt(maxf(run, 0.0) / float(win))
	var pk: float = 0.0
	for v: float in env:
		pk = maxf(pk, v)
	var thr: float = pk * db_to_linear(-6.0 if is_whoosh else -12.0)
	for i: int in n:
		if env[i] >= thr:
			return 1000.0 * float(maxi(0, i - win / 2)) / float(rate)
	return 0.0


func test_every_picked_swing_and_hit_file_has_its_transient_within_a_frame_of_its_start() -> void:
	var seen: Dictionary = {}
	var worst: float = 0.0
	var worst_name: String = ""
	for id_var: Variant in SoundCues.registered_ids():
		var id: String = String(id_var)
		for layer_var: Variant in SoundCues.id_layers(StringName(id)):
			var layer: Dictionary = layer_var
			if bool(layer.get("loop", false)):
				continue  # a flight loop has no event to land on
			for fv: Variant in (layer.get("files", []) as Array):
				var name: String = String(fv)
				if seen.has(name):
					continue
				seen[name] = true
				var path: String = MoveRunner.sfx_path(StringName(name))
				var pcm: Dictionary = _read_pcm(path) if path != "" else {}
				assert_bool(not pcm.is_empty()).override_failure_message("%s (%s): not a 16-bit PCM wav at %s" % [name, id, path]).is_true()
				if pcm.is_empty():
					continue
				var on: float = _onset_ms(pcm, id.begins_with("whoosh_"))
				if on > worst:
					worst = on
					worst_name = name
				assert_float(on).override_failure_message("%s: its transient is at %.1f ms (limit %.0f): rebuild the pick with the onset trim" % [name, on, ONSET_MAX_MS]).is_less_equal(ONSET_MAX_MS)
	print("B4 ONSETS: %d files, the latest transient is %.1f ms (%s)" % [seen.size(), worst, worst_name])
	assert_int(seen.size()).is_greater_equal(47)


func test_every_sound_that_goes_out_during_a_tape_is_written_to_the_tape_log_with_its_id() -> void:
	var was_playing: bool = Bridge.playing
	Bridge.playing = true
	Bridge.events.clear()
	SoundCues.play_id(get_tree(), &"whoosh_ferrum_slash_1")
	MoveRunner.play_sfx(get_tree(), &"fx_hit_sword_light_01", -3.0, 1.0)
	Bridge.playing = was_playing
	var sfx: Array[Dictionary] = []
	for e: Dictionary in Bridge.events:
		if String(e.get("kind", "")) == "sfx":
			sfx.append(e)
	Bridge.events.clear()
	MoveRunner.stop_all_sfx()
	assert_int(sfx.size()).is_equal(2)
	assert_str(String(sfx[0]["id"])).is_equal("whoosh_ferrum_slash_1")
	assert_bool(String(sfx[0]["stem"]).begins_with("fx_whoosh_sword_light_")).is_true()
	assert_float(float(sfx[0]["db"])).is_equal_approx(-9.0, 0.6)  # the layer's -9 dB plus the 100 % row
	assert_float(float(sfx[0]["pitch"])).is_between(0.95, 1.05)
	assert_str(String(sfx[1]["id"])).override_failure_message("a plain play_sfx has no id").is_empty()
	assert_int(int(sfx[1]["tick"])).is_greater_equal(0)


# ------------------------------------------------------------------ B-s2: the other weapons, the movement foley, the projectile loops
const DAGGERS: Array[StringName] = [&"umbra_flurry_l", &"umbra_flurry_r", &"umbra_flurry_3", &"umbra_air_l", &"umbra_air_r", &"umbra_air_3", &"umbra_up", &"umbra_dive", &"umbra_dash"]
const CASTERS: Array[StringName] = [&"arcanum_bolt_l", &"arcanum_bolt_r", &"arcanum_air_l", &"arcanum_air_r", &"arcanum_down", &"arcanum_beam", &"arcanum_beam_small",
		&"sagitta_quick", &"sagitta_heavy", &"sagitta_quick_air", &"sagitta_heavy_air", &"sagitta_down", &"sagitta_backstep", &"sagitta_plasma", &"sagitta_plasma_small"]


func test_every_dagger_attack_has_its_whoosh_and_hit_and_every_shot_its_cast_on_the_release_frame() -> void:
	for id: StringName in DAGGERS:
		var d: AttackData = load(ATTACK_DIR + "%s.tres" % id) as AttackData
		var w: Dictionary = _whoosh(d)
		var h: Dictionary = _hit(d)
		assert_bool(not w.is_empty() and not h.is_empty()).override_failure_message("%s: no whoosh / hit events" % id).is_true()
		assert_int(int(w["frame"])).override_failure_message("%s whoosh frame" % id).is_equal(maxi(0, d.startup_f - 1))
		assert_int(int(h["frame"])).override_failure_message("%s hit frame" % id).is_equal(d.startup_f)
		assert_str(String(w["sound"])).is_equal("whoosh_%s" % id)
		assert_str(String(h["sound"])).is_equal("hit_%s" % id)
		_assert_pools(StringName("whoosh_%s" % id))
		_assert_pools(StringName("hit_%s" % id))
		var gap: float = _id_peak_db(StringName("hit_%s" % id)) - _id_peak_db(StringName("whoosh_%s" % id))
		assert_float(gap).override_failure_message("%s: the hit is %.1f dB over the swing (want 4 to 14)" % [id, gap]).is_between(4.0, 14.0)
	for id2: StringName in CASTERS:
		var c: AttackData = load(ATTACK_DIR + "%s.tres" % id2) as AttackData
		var ce: Dictionary = _cast(c)
		assert_bool(not ce.is_empty()).override_failure_message("%s: no cast event" % id2).is_true()
		assert_int(int(ce["frame"])).override_failure_message("%s: cast on the release frame (%d)" % [id2, c.release_f]).is_equal(c.release_f)
		_assert_pools(StringName("cast_%s" % id2))
	var burst: AttackData = load(ATTACK_DIR + "arcanum_burst.tres") as AttackData
	assert_bool(not _whoosh(burst).is_empty() and not _hit(burst).is_empty()).is_true()


func _assert_pools(sid: StringName) -> void:
	assert_bool(SoundCues.has_id(sid)).override_failure_message("%s is not registered" % sid).is_true()
	var layers: Array = SoundCues.id_layers(sid)
	assert_bool(layers.size() > 0).override_failure_message("%s has no layers" % sid).is_true()
	for layer_var: Variant in layers:
		var files: Array = (layer_var as Dictionary).get("files", [])
		assert_bool(files.size() >= 2).override_failure_message("%s: a pool of %d file(s) cannot round robin" % [sid, files.size()]).is_true()
		for fv: Variant in files:
			assert_str(MoveRunner.sfx_path(StringName(String(fv)))).override_failure_message("%s: %s has no stream" % [sid, fv]).is_not_empty()


func test_the_footsteps_cloth_and_projectile_ids_have_streams_and_the_flight_ids_loop() -> void:
	for id: StringName in [&"foot_stone", &"cloth_jump", &"cloth_land", &"proj_impact_bolt", &"proj_impact_missile", &"proj_impact_chain", &"proj_impact_arrow", &"proj_impact_plasma"]:
		_assert_pools(id)
	for kind: String in SoundCues.PROJ_KINDS:
		var fid: StringName = StringName("proj_flight_" + kind)
		var layers: Array = SoundCues.id_layers(fid)
		assert_bool(layers.size() > 0 and bool((layers[0] as Dictionary).get("loop", false))).override_failure_message("%s is not a loop layer" % fid).is_true()
		# the loop file is long enough to loop (a seamless loop is at least 0.3 s) and has a stream
		var f0: String = String(((layers[0] as Dictionary)["files"] as Array)[0])
		var pcm: Dictionary = _read_pcm(MoveRunner.sfx_path(StringName(f0)))
		assert_bool(not pcm.is_empty() and (pcm["mono"] as PackedFloat32Array).size() >= int(float(pcm["rate"]) * 0.3)).override_failure_message("%s: %s is not a usable loop" % [fid, f0]).is_true()
		# the end meets the start: the last sample and the first sample are close (a crossfaded loop has no click)
		var mono: PackedFloat32Array = pcm["mono"]
		assert_float(absf(mono[mono.size() - 1] - mono[0])).override_failure_message("%s: the loop joins with a jump of %.3f" % [fid, absf(mono[mono.size() - 1] - mono[0])]).is_less(0.12)
	# lane C asks through the cue API (has_event / layers_for / volume / play): the registry answers for the ten ids without an F2 row of their own
	for id2: StringName in [&"proj_flight_bolt", &"proj_impact_chain"]:
		assert_bool(SoundCues.has_event(id2)).is_true()
		assert_float(SoundCues.volume(id2)).is_greater(0.5)
		var lf: Array = SoundCues.layers_for(id2)
		assert_bool(lf.size() > 0 and MoveRunner.sfx_path((lf[0] as Dictionary)["id"] as StringName) != "").override_failure_message("%s: layers_for gave no stream" % id2).is_true()
		assert_float(float((lf[0] as Dictionary)["pitch"])).is_between(0.95, 1.05)
	SoundCues.play(null, &"proj_impact_bolt")
	assert_bool(SoundCues.log.has(&"proj_impact_bolt")).is_true()
	assert_bool(SoundCues.has_event(&"proj_flight_nonsense")).is_false()
	# the SOUND tab stays small (main's limit 24)
	SoundCues.register_f2()
	assert_int(F2Tunables.rows("SOUND").size()).is_less_equal(24)


func test_footsteps_cloth_and_the_dagger_whoosh_all_come_out_of_the_hero_events() -> void:
	var hero: Hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await get_tree().physics_frame
	await get_tree().physics_frame
	SoundCues.id_log.clear()
	Events.hero_footstep.emit(hero.global_position, 0, &"run")
	Events.hero_footstep.emit(hero.global_position, 1, &"run")  # inside 5 ticks of the first: dropped
	Events.hero_jumped.emit(hero.global_position, &"full")
	Events.hero_landed.emit(hero.global_position, 300.0)
	Events.hero_landed.emit(hero.global_position, 40.0)  # a soft land: no cloth
	var ids: Array[String] = []
	for e: Dictionary in SoundCues.id_log:
		ids.append(String(e["id"]))
	MoveKit.drop(hero)
	assert_array(ids).override_failure_message("sounds out of the hero events: %s" % str(ids)).is_equal(["foot_stone", "cloth_jump", "cloth_land"])
