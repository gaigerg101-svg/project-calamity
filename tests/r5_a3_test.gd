extends GdUnitTestSuite
## Run 05 lane A, GG's rule (8 Nov, "reopen hero and aim"): until a move is done, the hero shows the CLOSEST NEW PixelLab drawing for it, NEVER an old rig frame.
## With the body ON this walks the hero through every state it can reach in the test arena (idle, run, jump, fall, land, double jump, dash, hurt, death, respawn, parry)
## and through every weapon's attacks (Ferrum, Sagitta, Arcanum, Umbra: ground, air, up, down, parry), and on EVERY physics tick asserts that
##  - the sprite's drawing comes from a strip under assets/approved/hero_pl/ (an AtlasTexture whose atlas is one of the PixelLab strips)
##  - no other sprite under the hero shows a texture from anywhere else (no rig layer, no glow overlay, no weapon layer)
##  - the animation name is one the PixelLab visual owns (its clips and the apex hold)
## Also: every Ferrum attack the game knows has a PixelLab twin (the sword is done), and the weapons without a body (bow, magic, daggers) are listed here so
## the report can say exactly which moves still hold a stand-in drawing.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const STRIP_DIR: String = "res://assets/approved/hero_pl/"
const OWN_ANIMS: Array[String] = ["idle", "run", "sword_hit1", "sword_hit2", "sword_hit3", "sword_air", "sword_up", "sword_down", "jump_rise", "jump_fall", "jump_land", "apex", "skid", "run_start", "land_hard", "double_jump", "hurt_air", "jump_fall_old", "dash", "hurt", "death", "hold_apex", "sword_hit1_upfwd", "sword_hit2_upfwd", "sword_air_upfwd", "sword_air_downfwd", "sword_down_down", "parry_ferrum", "parry_ferrum_r11", "parry_arcanum", "dash_slash", "dash_air", "sword_hit1_run", "sword_air_air"]  # Run 07 A1: the running and air versions of hit 1
const WEAPONS: Array[StringName] = [&"ferrum", &"sagitta", &"arcanum", &"umbra"]

var _hero: Hero
var _bad: Array[String] = []
var _seen: Dictionary = {}
var _ticks: int = 0


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	_bad.clear()
	_seen.clear()
	_ticks = 0


func after_test() -> void:
	for a: StringName in [&"jump", &"move_right", &"move_left", &"move_up", &"move_down", &"attack_a", &"dash", &"parry"]:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _new_body(weapon: StringName) -> void:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y - 30.0), "crisp")
	_hero.combat.set_slot(&"a", weapon)


func _pl() -> HeroPLVisual:
	return _hero.visual as HeroPLVisual


## One physics tick, then the check.
func _tick(what: String) -> void:
	await get_tree().physics_frame
	_ticks += 1
	var pl: HeroPLVisual = _pl()
	if pl == null:
		_bad.append("%s: the hero is not wearing HeroPLVisual" % what)
		return
	var sp: AnimatedSprite2D = pl.sprite
	var anim: String = String(sp.animation)
	_seen[anim.trim_prefix("U_")] = true
	var bow_clip: bool = anim.begins_with("bow_") and pl._clips.has(sp.animation)  # Run 09 A1: the PixelLab bow clips (bow_draw*, bow_loose*) the visual loaded; their strip path is checked just below
	if not OWN_ANIMS.has(anim) and not anim.begins_with("U_") and not anim.begins_with("magic_") and not bow_clip:  # Run 06 A: the upper-layer cuts are U_<clip>; Run 07 A (merge of lane B): lane B's full-body magic clips are discovered, their strip path is checked just below
		_bad.append("%s: animation %s is not a PixelLab one" % [what, anim])
	var tex: Texture2D = sp.sprite_frames.get_frame_texture(sp.animation, sp.frame)
	var path: String = ""
	if tex is AtlasTexture:
		path = ((tex as AtlasTexture).atlas.resource_path) if (tex as AtlasTexture).atlas != null else ""
	if not path.begins_with(STRIP_DIR):
		_bad.append("%s: %s frame %d comes from '%s'" % [what, anim, sp.frame, path])
	for n: Node in _hero.find_children("*", "AnimatedSprite2D", true, false):
		var o: AnimatedSprite2D = n as AnimatedSprite2D
		if o != sp and o.visible and o.sprite_frames != null:
			var t2: Texture2D = o.sprite_frames.get_frame_texture(o.animation, o.frame)
			var p2: String = ((t2 as AtlasTexture).atlas.resource_path) if (t2 is AtlasTexture and (t2 as AtlasTexture).atlas != null) else (t2.resource_path if t2 != null else "")
			if not p2.begins_with(STRIP_DIR):
				_bad.append("%s: a second visible sprite %s shows '%s'" % [what, o.name, p2])
	for n: Node in _hero.find_children("*", "Sprite2D", true, false):
		var s2: Sprite2D = n as Sprite2D
		if s2.name.begins_with("ReadRim_") and String(s2.get_meta(&"rim_source", "")).begins_with(STRIP_DIR):
			continue  # Run 21 A (F2 FEEL > R21 READABLE RIM): his lit-side rim, baked from the PixelLab drawing it sits on (RETIRE_LIST R21-A1)
		if s2.visible and s2.texture != null and not s2.texture.resource_path.begins_with(STRIP_DIR) and not (s2.texture is AtlasTexture and (s2.texture as AtlasTexture).atlas != null and (s2.texture as AtlasTexture).atlas.resource_path.begins_with(STRIP_DIR)):
			_bad.append("%s: a visible Sprite2D %s shows '%s'" % [what, s2.name, s2.texture.resource_path])


func _wait(n: int, what: String) -> void:
	for i: int in n:
		await _tick(what)


func _assert_clean(what: String) -> void:
	assert_int(_bad.size()).override_failure_message("%s: %d non-PixelLab ticks, first: %s" % [what, _bad.size(), str(_bad.slice(0, 4))]).is_equal(0)


func test_every_state_shows_only_pixellab_drawings() -> void:
	_new_body(&"ferrum")
	await _wait(40, "settle")
	Input.action_press(&"move_right")
	await _wait(40, "run")
	Input.action_release(&"move_right")
	await _wait(20, "stop")
	Input.action_press(&"jump")
	await _wait(3, "jump")
	Input.action_release(&"jump")
	await _wait(10, "rise")
	Input.action_press(&"jump")  # a double jump
	await _wait(3, "double jump")
	Input.action_release(&"jump")
	await _wait(60, "fall and land")
	Input.action_press(&"dash")
	await _wait(2, "dash")
	Input.action_release(&"dash")
	await _wait(30, "after the dash")
	Input.action_press(&"parry")
	await _wait(25, "parry")
	Input.action_release(&"parry")
	await _wait(25, "after the parry")
	_hero.take_hit(1, _hero.global_position + Vector2(-20, 0))
	await _wait(40, "hurt")
	Events.hero_died.emit(_hero.global_position)
	await _wait(30, "death")
	Events.hero_respawned.emit(_hero.global_position)
	await _wait(30, "respawn")
	for want: String in ["idle", "run", "jump_rise", "jump_fall", "jump_land", "dash", "hurt", "death"]:  # (the new Run 06 A s2 clips are checked in r6_a3_test)
		assert_bool(_seen.has(want)).override_failure_message("the walk never showed %s (saw %s)" % [want, str(_seen.keys())]).is_true()
	_assert_clean("states")


func _weapon_walk(weapon: StringName) -> void:
	_new_body(weapon)
	await _wait(40, "%s settle" % weapon)
	Input.action_press(&"attack_a")
	await _wait(70, "%s ground attack" % weapon)
	Input.action_release(&"attack_a")
	await _wait(30, "%s rest" % weapon)
	Input.action_press(&"move_up")
	Input.action_press(&"attack_a")
	await _wait(45, "%s up attack" % weapon)
	Input.action_release(&"attack_a")
	Input.action_release(&"move_up")
	await _wait(30, "%s rest" % weapon)
	Input.action_press(&"jump")
	await _wait(4, "%s jump" % weapon)
	Input.action_release(&"jump")
	await _wait(8, "%s rise" % weapon)
	Input.action_press(&"attack_a")
	await _wait(30, "%s air attack" % weapon)
	Input.action_release(&"attack_a")
	await _wait(50, "%s land" % weapon)
	Input.action_press(&"jump")
	await _wait(4, "%s jump 2" % weapon)
	Input.action_release(&"jump")
	await _wait(8, "%s rise 2" % weapon)
	Input.action_press(&"move_down")
	Input.action_press(&"attack_a")
	await _wait(40, "%s down attack" % weapon)
	Input.action_release(&"attack_a")
	Input.action_release(&"move_down")
	await _wait(60, "%s land 2" % weapon)
	Input.action_press(&"parry")
	await _wait(25, "%s parry" % weapon)
	Input.action_release(&"parry")
	await _wait(20, "%s after parry" % weapon)


func test_ferrum_attacks_show_only_pixellab_drawings() -> void:
	await _weapon_walk(&"ferrum")
	for want: String in ["sword_hit1", "sword_hit2", "sword_hit3", "sword_up"]:
		assert_bool(_seen.has(want)).override_failure_message("Ferrum never showed %s (saw %s)" % [want, str(_seen.keys())]).is_true()
	_assert_clean("ferrum")


func test_sagitta_attacks_show_only_pixellab_drawings() -> void:
	await _weapon_walk(&"sagitta")
	_assert_clean("sagitta")


func test_arcanum_attacks_show_only_pixellab_drawings() -> void:
	await _weapon_walk(&"arcanum")
	_assert_clean("arcanum")


func test_umbra_attacks_show_only_pixellab_drawings() -> void:
	await _weapon_walk(&"umbra")
	_assert_clean("umbra")


func test_every_ferrum_attack_has_a_pixellab_twin_with_its_own_clip() -> void:
	for base: String in ["ferrum_slash_1", "ferrum_slash_2", "ferrum_slash_3", "ferrum_air_slash", "ferrum_up_slash", "ferrum_pogo"]:
		var twin: AttackData = load("res://data/attacks/%s_pl.tres" % base) as AttackData
		assert_object(twin).override_failure_message("no twin for %s" % base).is_not_null()
		assert_bool(String(twin.body_clip) != "").is_true()
		var sum: int = 0
		for h: int in twin.body_holds:
			sum += h
		assert_int(sum).is_equal(twin.startup_f + twin.active_f + twin.recovery_f)
		var b: AttackData = load("res://data/attacks/%s.tres" % base) as AttackData
		if base in ["ferrum_pogo"]:  # the pogo keeps the old move's frame totals; hits 1-3, the air hit and the up slash are retimed on purpose (Run 07 A rule 3)
			assert_int(twin.startup_f + twin.active_f + twin.recovery_f).override_failure_message("%s: the twin's frame total differs from the base move" % base).is_equal(b.startup_f + b.active_f + b.recovery_f)
