@tool
class_name AttackValidator
extends RefCounted
## Checks one AttackData against everything that must agree with it: its own numbers, the pixelfx effect
## (catalog entry and act timing), the SFX files, the next move and, when the strip exists, the sprite JSON
## (ticks, phases, sockets). Returns human-readable problems; [] = fine. Run headless by
## tests/move_runner_test.gd (every shipped attack), usable from the editor or `godot --script`.
## tools/motion_check.py measures the same moves from the sprite side (arcs, grips, hitbox truth).

const ATTACK_DIR: String = "res://data/attacks/"
const TYPES: Array[StringName] = [&"ferrum", &"sagitta", &"arcanum", &"umbra", &"unarmed"]  ## Run 28 F: + the empty-handed kit
const KINDS: Array[StringName] = [&"attack", &"up_attack", &"down_attack", &"dash_attack", &"parry", &"parry_catch", &"hold", &"shot", &"fizzle", &"special"]
const SITUATIONS: Array[StringName] = [&"ground", &"air", &"dash", &"any"]
const SWINGS: Array[StringName] = [&"slash", &"thrust", &"shoot", &"cast", &"none"]
const MOVES: Array[StringName] = [&"free", &"none", &"lunge", &"keep", &"hang", &"stop"]
const SOCKETS: Array[StringName] = [
	&"weapon_tip", &"weapon_base", &"weapon_base_l", &"grip", &"hand_r", &"hand_l", &"chest", &"feet", &"head",
	&"bow_string", &"bow_grip", &"cast_l", &"cast_r", &"foot_l", &"foot_r", &"shoulder_r", &"dagger_l", &"dagger_r", &"ward",
]
const SPRITE_JSONS: Array[String] = ["res://assets/approved/hero/hero_v2.json", "res://assets/approved/hero/hero_v1.json"]


static func validate(d: AttackData, check_strip: bool = true) -> Array[String]:
	var p: Array[String] = []
	var tag: String = String(d.id)
	if d.id == &"":
		p.append("id is empty")
	if not TYPES.has(d.type):
		p.append("type '%s' is not one of ferrum, sagitta, arcanum, umbra" % d.type)
	if not KINDS.has(d.input_kind):
		p.append("input_kind '%s' unknown" % d.input_kind)
	if not SITUATIONS.has(d.situation):
		p.append("situation '%s' unknown" % d.situation)
	if not SWINGS.has(d.swing_kind):
		p.append("swing_kind '%s' unknown" % d.swing_kind)
	if not MOVES.has(d.move_mode):
		p.append("move_mode '%s' unknown" % d.move_mode)
	if d.startup_f < 0 or d.recovery_f < 0 or d.active_f < 1:
		p.append("startup_f/active_f/recovery_f must be >= 0 / >= 1 / >= 0 (%d/%d/%d)" % [d.startup_f, d.active_f, d.recovery_f])
	var total: int = d.total_f()
	# hitboxes
	if d.hit_rects.size() > d.active_f:
		p.append("hit_rects has %d rects for %d active frames" % [d.hit_rects.size(), d.active_f])
	for i: int in d.hit_rects.size():
		if not d.hit_rects[i].has_area():
			p.append("hit_rects[%d] has no area" % i)
	if d.damage > 0 and d.hit_rects.is_empty() and not d.is_projectile():
		p.append("damage %d but no hit_rects" % d.damage)
	if d.pogo and d.situation != &"air":
		p.append("pogo attacks are air attacks")
	# cancel windows
	if d.cancel_from_f >= 0 and (d.cancel_from_f < d.startup_f or d.cancel_from_f >= total):
		p.append("cancel_from_f %d is outside the move (%d..%d)" % [d.cancel_from_f, d.startup_f, total - 1])
	if d.dash_cancel_from_f >= 0 and ((d.dash_cancel_from_f < d.startup_f and not d.is_hold()) or d.dash_cancel_from_f >= total):
		p.append("dash_cancel_from_f %d is outside the move (%d..%d)" % [d.dash_cancel_from_f, d.startup_f, total - 1])
	if d.next_id != &"" and not ResourceLoader.exists(ATTACK_DIR + String(d.next_id) + ".tres"):
		p.append("next_id '%s' has no file in data/attacks" % d.next_id)
	if d.next_id != &"" and d.cancel_from_f < 0:
		p.append("next_id set but cancel_from_f is -1 (the chain could never fire)")
	if d.repeat_from_f >= 0 and (d.repeat_from_f < d.startup_f or d.repeat_from_f >= total):
		p.append("repeat_from_f %d is outside the move (%d..%d)" % [d.repeat_from_f, d.startup_f, total - 1])
	# movement
	if d.move_mode == &"lunge" and (d.move_to_f <= d.move_from_f or d.move_to_f > total):
		p.append("lunge window %d..%d is empty or past the end" % [d.move_from_f, d.move_to_f])
	if d.move_mode == &"lunge":
		var per_frame: float = d.move_speed_px_s / 60.0
		if not is_equal_approx(per_frame, roundf(per_frame)):
			p.append("lunge speed %.1f px/s = %.2f px/f is not a whole number of pixels per frame (judder)" % [d.move_speed_px_s, per_frame])
	if d.drawing_map.size() > total:
		p.append("drawing_map has %d entries for %d frames" % [d.drawing_map.size(), total])
	# effects
	p.append_array(_fx(d))
	if d.fx_event_ids.size() != d.fx_event_frames.size() or d.fx_event_ids.size() != d.fx_event_sockets.size():
		p.append("fx_event_ids / sockets / frames must have the same length")
	for sock: StringName in [d.fx_socket, d.projectile_socket, d.tip_socket]:
		if sock != &"" and not SOCKETS.has(sock):
			p.append("socket '%s' is not a known socket name" % sock)
	for s: String in d.fx_event_sockets:
		if not SOCKETS.has(StringName(s)):
			p.append("fx event socket '%s' is not a known socket name" % s)
	for e: String in d.fx_event_ids:
		if not FxSpawner.has_fx(StringName(e)):
			p.append("fx event '%s' is not in data/fx_catalog.json" % e)
	p.append_array(_colours(d))
	# parry and chain data (MoveRunner / HeroCombat read these, nothing is hard-coded there)
	if d.is_parry():
		if d.parry_fx_id == &"" or not FxSpawner.has_fx(d.parry_fx_id):
			p.append("parry_fx_id '%s' is not in data/fx_catalog.json" % d.parry_fx_id)
		if d.parry_sfx != &"" and MoveRunner.sfx_path(d.parry_sfx) == "":
			p.append("parry_sfx '%s' not found under audio/sfx" % d.parry_sfx)
		if d.parry_hitstop_f < 0 or d.parry_hitstop_f > 12:
			p.append("parry_hitstop_f %d outside 0..12" % d.parry_hitstop_f)
		if d.parry_perfect_f < 1 or d.parry_perfect_f > d.active_f:
			p.append("parry_perfect_f %d must be 1..active_f (%d): the perfect window is the first frames of the guard" % [d.parry_perfect_f, d.active_f])
		if d.parry_catch_id == &"" or not ResourceLoader.exists(ATTACK_DIR + String(d.parry_catch_id) + ".tres"):
			p.append("parry_catch_id '%s' has no file in data/attacks" % d.parry_catch_id)
	if d.combo_grace_f < 0 or d.combo_grace_f > 60:
		p.append("combo_grace_f %d outside 0..60" % d.combo_grace_f)
	if d.move_mode == &"keep" and (d.move_to_f < d.move_from_f or d.move_blend_f < 0):
		p.append("keep window %d..%d (+%d blend) is wrong" % [d.move_from_f, d.move_to_f, d.move_blend_f])
	if d.fx_offset.length() > 2.0 and d.fx_offset_note == "":
		p.append("fx_offset %s is over 2 px and fx_offset_note does not say why" % str(d.fx_offset))
	if d.fx_offset.length() > 16.0:
		p.append("fx_offset %s is over 16 px: re-pivot the sheet or pick another socket" % str(d.fx_offset))
	if d.fx_lead_f > 0 and d.move_mode != &"keep" and d.move_mode != &"lunge":
		p.append("fx_lead_f %d needs a moving move (keep or lunge), this one is '%s'" % [d.fx_lead_f, d.move_mode])
	p.append_array(_projectile(d, total))
	p.append_array(_hold(d, total))
	if d.air_gravity_mult < 1.0 and d.move_mode != &"hang":
		p.append("air_gravity_mult %.2f only means something with move_mode hang (this is '%s')" % [d.air_gravity_mult, d.move_mode])
	if d.recoil_px_s > 0.0 and d.situation != &"air":
		p.append("recoil_px_s is for air moves (the down-air shot), this one is '%s'" % d.situation)
	if d.hop_px_s > 0.0 and d.situation != &"ground":
		p.append("hop_px_s is for ground moves (the backstep), this one is '%s'" % d.situation)
	if d.mana_cost < 0 or (d.mana_cost > 0 and d.fizzle_id != &"" and not ResourceLoader.exists(ATTACK_DIR + String(d.fizzle_id) + ".tres")):
		p.append("mana_cost %d / fizzle_id '%s' do not work (no negative cost; the fizzle needs a file in data/attacks)" % [d.mana_cost, d.fizzle_id])
	# audio
	for s: StringName in [d.sfx, d.sfx_hit]:
		if s != &"" and MoveRunner.sfx_path(s) == "":
			p.append("sfx '%s' not found under audio/sfx" % s)
	if check_strip:
		p.append_array(_strip(d))
	for i: int in p.size():
		p[i] = "%s: %s" % [tag, p[i]]
	return p


## The shot: sprite in the catalog (a looping sheet with an angle row near the shot's direction), speed, life, release inside the move.
static func _projectile(d: AttackData, total: int) -> Array[String]:
	var p: Array[String] = []
	if d.release_f < 0 and d.projectile_id == &"":
		return p
	if d.release_f < 0 or d.projectile_id == &"":
		p.append("release_f %d and projectile_id '%s' go together" % [d.release_f, d.projectile_id])
		return p
	if d.release_f >= total:
		p.append("release_f %d is past the end of the move (%d frames)" % [d.release_f, total])
	if d.projectile_speed_px_f <= 0.0 or d.projectile_life_f <= 0:
		p.append("a shot needs projectile_speed_px_f > 0 (%.1f) and projectile_life_f > 0 (%d)" % [d.projectile_speed_px_f, d.projectile_life_f])
	if d.projectile_gravity == 0.0:  # night doc 4.4: a straight shot steps whole pixels on both axes (an arc is exempt)
		var step: Vector2 = d.projectile_dir() * d.projectile_speed_px_f
		if absf(step.x - roundf(step.x)) > 0.02 or absf(step.y - roundf(step.y)) > 0.02:
			p.append("a straight shot (projectile_gravity 0) must move whole pixels per frame on both axes, not (%.3f, %.3f)" % [step.x, step.y])
	if d.projectile_pierce < 0 or d.projectile_half < 1.0:
		p.append("projectile_pierce %d / projectile_half %.1f out of range" % [d.projectile_pierce, d.projectile_half])
	if d.close_mult < 1.0 and d.close_range_px <= 0.0:
		p.append("close_mult %.2f needs close_range_px > 0" % d.close_mult)
	var e: Dictionary = FxSpawner.fx_entry(d.projectile_id)
	if e.is_empty():
		p.append("projectile_id '%s' is not in data/fx_catalog.json" % d.projectile_id)
		return p
	if not bool(e.get("loop", false)) and d.beam_len_px <= 0.0:  # Night 02 A4: a beam is laid out of one-shot ray segments, it does not fly
		p.append("projectile '%s' must be a looping sheet (the shot flies for many frames)" % d.projectile_id)
	var best: float = INF
	for v_var: Variant in e.get("angles", [0]):
		var v: float = float(v_var)
		best = minf(best, absf(angle_difference(deg_to_rad(v), deg_to_rad(d.projectile_angle_deg))))
		best = minf(best, absf(angle_difference(deg_to_rad(180.0 - v), deg_to_rad(d.projectile_angle_deg))))
	if rad_to_deg(best) > 23.0:
		p.append("projectile '%s' has no angle row within 22.5 deg of projectile_angle_deg %.0f (rows %s)" % [d.projectile_id, d.projectile_angle_deg, str(e.get("angles", [0]))])
	return p


## Draw moves: the wait frame is inside the move, the release moves exist and are shots.
static func _hold(d: AttackData, total: int) -> Array[String]:
	var p: Array[String] = []
	if not d.is_hold():
		if d.hold_quick_id != &"" or d.hold_full_id != &"":
			p.append("hold_quick_id / hold_full_id are set but hold_f is -1")
		return p
	if d.hold_f >= total:
		p.append("hold_f %d is past the end of the move (%d frames)" % [d.hold_f, total])
	if d.hold_min_f < 0 or d.hold_min_f > d.hold_f:
		p.append("hold_min_f %d must be in 0..hold_f (%d)" % [d.hold_min_f, d.hold_f])
	for rid: StringName in [d.hold_quick_id, d.hold_full_id]:
		if rid == &"" or not ResourceLoader.exists(ATTACK_DIR + String(rid) + ".tres"):
			p.append("hold release move '%s' has no file in data/attacks" % rid)
		else:
			var r: AttackData = load(ATTACK_DIR + String(rid) + ".tres") as AttackData
			if r != null and (not r.is_projectile() or r.type != d.type):
				p.append("hold release move '%s' must be a %s shot" % [rid, d.type])
	return p


## Colour meaning (night doc 4.2): a school's ramp appears only on that school's moves.
static func _colours(d: AttackData) -> Array[String]:
	var p: Array[String] = []
	var ids: Array[StringName] = [d.fx_id, d.impact_id(), d.spark_fx_id, d.parry_fx_id if d.is_parry() else &"", d.projectile_id]
	for e: String in d.fx_event_ids:
		ids.append(StringName(e))
	for id: StringName in ids:
		if id == &"":
			continue
		var ramp: StringName = StringName(String(FxSpawner.fx_entry(id).get("palette_ramp", "")))
		if TYPES.has(ramp) and ramp != d.type:
			p.append("effect '%s' is %s-coloured but this is a %s move (a colour means one thing)" % [id, ramp, d.type])
	return p


static func validate_all(check_strip: bool = true) -> Array[String]:
	var out: Array[String] = []
	for f: String in DirAccess.get_files_at(ATTACK_DIR):
		if f.get_extension() == "tres":
			var d: AttackData = load(ATTACK_DIR + f) as AttackData
			if d == null:
				out.append("%s: cannot load" % f)
			else:
				out.append_array(validate(d, check_strip))
	return out


static func _fx(d: AttackData) -> Array[String]:
	var p: Array[String] = []
	if d.fx_id == &"":
		return p
	var e: Dictionary = FxSpawner.fx_entry(d.fx_id)
	if e.is_empty():
		p.append("fx_id '%s' is not in data/fx_catalog.json" % d.fx_id)
		return p
	var angles: Array = e.get("angles", [0])
	var best: float = INF
	for v_var: Variant in angles:
		var v: float = float(v_var)
		best = minf(best, absf(angle_difference(deg_to_rad(v), deg_to_rad(d.fx_angle_deg))))
		best = minf(best, absf(angle_difference(deg_to_rad(180.0 - v), deg_to_rad(d.fx_angle_deg))))
	if rad_to_deg(best) > 23.0:
		p.append("fx '%s' has no angle row within 22.5 deg of fx_angle_deg %.0f (rows %s)" % [d.fx_id, d.fx_angle_deg, str(angles)])
	var act: Variant = e.get("act")
	if act is Dictionary:
		var a: Dictionary = act
		var pairs: Array = [["windup", d.fx_windup_f], ["freeze", d.fx_freeze_f], ["recovery", d.fx_recovery_f]]
		for pr: Array in pairs:
			var key: String = pr[0]
			var got: int = pr[1]
			if a.has(key) and got >= 0 and absi(roundi(float(a[key]) * 60.0) - got) > 1:
				p.append("fx_%s_f %d disagrees with the pixelfx act (%s s = %d f)" % [key, got, str(a[key]), roundi(float(a[key]) * 60.0)])
		var hits: Array = a.get("hits", [])
		if hits.size() > 0 and d.fx_hit_f.size() > 0 and absi(roundi(float(hits[0]) * 60.0) - d.fx_hit_f[0]) > 1:
			p.append("fx_hit_f %d disagrees with the pixelfx act hit %s s" % [d.fx_hit_f[0], str(hits[0])])
		# Day 01: an arc fitted to the blade spawns one sheet frame before the strike drawing, so sheet frame 1 lands on it
		var fitted: bool = d.fx_spawn_f >= 0 and d.fx_spawn_f + roundi(60.0 / float(e.get("fps", 30))) == d.startup_f
		if hits.size() > 0 and d.fx_hit_f.size() > 0 and d.input_kind != &"parry" and not fitted:
			var best_land: int = 9999
			for h: int in d.fx_hit_f:
				var lands: int = d.fx_spawn_frame() + h
				if absi(lands - d.startup_f) < absi(best_land - d.startup_f):
					best_land = lands
			if absi(best_land - d.startup_f) > 1:
				p.append("none of the effect's contacts (frames %s) lands on the first active frame %d" % [str(d.fx_hit_f), d.startup_f])
	return p


## Strip checks need the sprite JSON; they only run for animations that exist in it (art may still be on its way).
static func _strip(d: AttackData) -> Array[String]:
	var p: Array[String] = []
	if d.sprite_anim == &"":
		return p
	for path: String in SPRITE_JSONS:
		if not FileAccess.file_exists(path):
			continue
		var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not (meta is Dictionary):
			continue
		var anims: Variant = (meta as Dictionary).get("animations", {})
		if not (anims is Dictionary) or not (anims as Dictionary).has(String(d.sprite_anim)):
			continue
		var a: Variant = (anims as Dictionary)[String(d.sprite_anim)]
		if not (a is Dictionary):
			continue  # the old flat format has no ticks to compare
		var ad: Dictionary = a
		if ad.has("ticks") and int(ad["ticks"]) != d.total_f():
			p.append("strip '%s' is %d ticks but the AttackData total is %d" % [d.sprite_anim, int(ad["ticks"]), d.total_f()])
		if ad.has("tick_to_frame") and (ad["tick_to_frame"] as Array).size() != d.total_f():
			p.append("strip '%s' tick_to_frame has %d entries, expected %d" % [d.sprite_anim, (ad["tick_to_frame"] as Array).size(), d.total_f()])
		var ph: Variant = ad.get("phases")
		if ph is Dictionary:
			var want: Dictionary = {"startup": [0, d.startup_f - 1], "active": [d.startup_f, d.startup_f + d.active_f - 1],
					"recovery": [d.startup_f + d.active_f, d.total_f() - 1]}
			for k: String in want:
				if (ph as Dictionary).has(k) and (ph as Dictionary)[k] != want[k]:
					p.append("strip phase %s is %s, the AttackData says %s" % [k, str((ph as Dictionary)[k]), str(want[k])])
		var drawings: Variant = ad.get("drawings")
		if drawings is Array:
			for s: StringName in [d.fx_socket, d.tip_socket]:
				if s == &"":
					continue
				for dr: Variant in drawings as Array:
					if dr is Dictionary and not ((dr as Dictionary).get("sockets", {}) as Dictionary).has(String(s)):
						p.append("drawing %s of '%s' has no %s socket" % [str((dr as Dictionary).get("i", "?")), d.sprite_anim, s])
						break
		break
	return p
