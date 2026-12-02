extends GdUnitTestSuite
## Run 09 A4: weapon tiers = recolour + 1 px glow rim (tier 4+) + a particle (tier 6+), never a new drawing, damage from data/gear.json.

const WEAPONS: Array[StringName] = [&"ferrum", &"sagitta", &"arcanum"]


func before_test() -> void:
	F2Tunables.clear_for_test()


func after_test() -> void:
	WeaponTiers.clear_forced()
	F2Tunables.end_test()


func _palette() -> Dictionary:
	var pal: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/palette.json")) as Dictionary
	var out: Dictionary = {}
	var stack: Array = [pal.get("master"), pal.get("extended"), pal.get("ramps")]
	while not stack.is_empty():
		var v: Variant = stack.pop_back()
		if v is String and String(v).begins_with("#") and String(v).length() == 7:
			out[String(v).to_lower()] = true
		elif v is Dictionary:
			stack.append_array((v as Dictionary).values())
		elif v is Array:
			stack.append_array(v as Array)
	return out


func test_every_tier_look_is_palette_colours_with_glow_from_4_and_a_particle_from_6() -> void:
	var pal: Dictionary = _palette()
	var bad: Array[String] = []
	for w: StringName in WEAPONS:
		for t: int in range(1, 9):
			var lk: Dictionary = WeaponLook.look(w, t)
			assert_bool(lk.is_empty()).override_failure_message("%s tier %d has no look" % [w, t]).is_false()
			for c: Variant in (lk["to"] as Array):
				if not pal.has(String(c).to_lower()):
					bad.append("%s t%d %s" % [w, t, c])
			# GG, 9 Nov: "remove glow from sword, it looks bad": the sword has no rim at any tier; bow and magic keep it from tier 4
			assert_bool(String(lk["glow"]) != "").override_failure_message("%s t%d glow" % [w, t]).is_equal(t >= 4 and w != &"ferrum")
			assert_bool(bool(lk["particle"])).is_equal(t >= 6)
		assert_int((WeaponLook.source_colours(w)).size()).is_less_equal(8)
	assert_array(bad).override_failure_message("off-palette tier colours: %s" % str(bad)).is_empty()


func test_the_four_shown_tiers_differ_from_each_other() -> void:
	for w: StringName in WEAPONS:
		var seen: Dictionary = {}
		for t: int in [1, 4, 6, 8]:
			var key: String = str(WeaponLook.look(w, t)["to"]) + String(WeaponLook.look(w, t)["glow"])
			assert_bool(seen.has(key)).override_failure_message("%s tier %d looks like another" % [w, t]).is_false()
			seen[key] = true


func test_apply_puts_the_shader_on_from_tier_2_and_clears_it_at_tier_1() -> void:
	var s: Sprite2D = auto_free(Sprite2D.new()) as Sprite2D
	s.texture = load("res://assets/approved/hero_pl/bow/bow_d16.png") as Texture2D
	s.region_enabled = true
	s.region_rect = Rect2(0, 0, 96, 96)
	WeaponLook.apply(s, &"sagitta", 4)
	var m: ShaderMaterial = s.material as ShaderMaterial
	assert_object(m).is_not_null()
	assert_bool(bool(m.get_shader_parameter(&"glow_on"))).is_true()
	assert_int(int(m.get_shader_parameter(&"n_cols"))).is_equal(7)
	WeaponLook.apply(s, &"sagitta", 1)
	assert_object(s.material).is_null()
	assert_bool(WeaponLook.SHADER.get_shader_uniform_list().size() >= 5).override_failure_message("weapon_tier.gdshader did not compile").is_true()


func test_damage_per_tier_comes_from_gear_json() -> void:
	var gear: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/gear.json")) as Dictionary
	var lines: Array[String] = []
	for r: Variant in gear["items"] as Array:
		var d: Dictionary = r as Dictionary
		if not WEAPONS.has(StringName(String(d["id"]))):
			continue
		var w: StringName = StringName(String(d["id"]))
		var row: Array[String] = []
		for tr: Variant in d["tiers"] as Array:
			var t: int = int((tr as Dictionary)["tier"])
			var want: float = float((tr as Dictionary)["damage_mult"])
			assert_float(WeaponTiers.damage_mult(w, t)).override_failure_message("%s t%d" % [w, t]).is_equal_approx(want, 0.0001)
			row.append("%.2f" % want)
		lines.append("%s %s" % [w, " ".join(row)])
	print("r9_a4 damage: " + " | ".join(lines))


func test_the_sword_keeps_its_tier_1_drawing_at_every_tier() -> void:
	var v: HeroPLVisual = auto_free(HeroPLVisual.new()) as HeroPLVisual
	for t: int in range(1, 9):
		v.weapon_tier = t
		assert_int(v.call(&"_sword_tier_sheet") as int).is_equal(1)


## Lead, 9 Nov: the tier particle is a few small sparks ON the weapon edge: at most 3 alive (5 at tier 8), never more than 8 px from where they were born.
func test_sparks_stay_few_and_close_to_the_weapon() -> void:
	var holder: Node2D = auto_free(Node2D.new()) as Node2D
	add_child(holder)
	var w: Sprite2D = Sprite2D.new()
	w.texture = load("res://assets/approved/hero_pl/bow/bow_d16.png") as Texture2D
	w.region_enabled = true
	w.region_rect = Rect2(0, 0, 96, 96)
	w.centered = false
	holder.add_child(w)
	var sp: WeaponSparks = WeaponSparks.new()
	sp.source = w
	sp.weapon = &"sagitta"
	holder.add_child(sp)
	for t: int in [1, 4, 6, 8]:
		sp.tier = t
		var most: int = 0
		var far: float = 0.0
		for f: int in 200:
			sp.step(f, true)
			most = maxi(most, sp.alive())
			for s: Dictionary in sp.sparks():
				far = maxf(far, ((s["p"] as Vector2) - (s["o"] as Vector2)).length())
		print("r9_a4 sparks tier %d: at most %d alive, drift %.1f px" % [t, most, far])
		assert_int(most).is_less_equal(5 if t >= 8 else (3 if t >= 6 else 0))
		assert_float(far).is_less_equal(8.0)
		if t >= 6:
			assert_int(most).is_greater(0)
		for f: int in 20:
			sp.step(1000 + f, false)


## Lead (s3): the in-game magic bolt takes the new tier colours (weapon_looks.json) and from tier 4 the casting hand gets a 1 px rim.
func test_the_magic_bolt_and_hand_take_the_tier_look() -> void:
	for t: int in [2, 4, 6, 8]:
		var want: Array = WeaponLook.look(&"arcanum", t)["to"] as Array
		var got: Array[Color] = WeaponTiers.fx_colours(&"arcanum", t)
		assert_int(got.size()).is_equal(4)
		for i: int in 4:
			assert_str(got[i].to_html(false)).is_equal(String(want[i]).trim_prefix("#").to_lower())
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	var lab: Node = (load("res://rooms/combat/combat_lab.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(lab)
	var hero: Hero = lab.get_node("Hero") as Hero
	for i: int in 8:
		await get_tree().physics_frame
	var v: HeroPLVisual = hero.visual as HeroPLVisual
	WeaponTiers.forced[&"arcanum"] = 4
	v.show_drawing(&"magic_cast_r", 2)
	var hg: HandGlow = v.get(&"_hand_glow") as HandGlow
	assert_object(hg).is_not_null()
	assert_bool(hg.visible).override_failure_message("no hand glow at magic tier 4").is_true()
	WeaponTiers.forced[&"arcanum"] = 1
	v.show_drawing(&"magic_cast_r", 2)
	assert_bool(hg.visible).override_failure_message("hand glow at tier 1").is_false()
	v.release_drawing()
	lab.queue_free()
