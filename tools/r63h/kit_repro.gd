extends Node
## Run 63 H (B4's first half, the brief's "What the code says today"): THE KIT BUG's one-command repro. After the Cairnspire card's
## Kit.unlock_rest() (and JUMP TO's _full_kit, a SKIP ROOM from past the card, CONTINUE past the card) Kit.active() is false, so the
## story's own upgrades fall back to the LAB's files: SkillNodes.is_owned reads user://skill_nodes.cfg (a lab-bought TRIPLE SHOT returns),
## R38Nodes.is_owned reads user://r38_nodes.cfg (a lab HEART), and hero._story_sigh() is false (a clean profile loses the double jump).
## Each case prints one line "R63H KIT <case> air=<n> triple=<b> heart=<b> tier=<n> -> GREEN|RED"; the last line "R63H KIT RESULT GREEN|RED".
## The lab files are read the way live play reads them (headless never does): from THIS run's own user:// (tools/r63h/kit_repro.py puts a
## fresh folder or a COPY of the copy of his folder there). Nothing is saved: persist stays false.
## Run: python tools/r63h/kit_repro.py   (both profiles; exit 1 on any RED)

const CARD: String = "res://rooms/forest/cairnspire_card.tscn"
const HERO: String = "res://game/actors/hero.tscn"
var lines: Array[String] = []
var red: int = 0
var scenes: Array[String] = []


func _ready() -> void:
	await get_tree().process_frame
	_handlers()
	_case_card()
	await _settle()
	_case_hall()
	await _settle()
	_case_skip()
	await _settle()
	_case_continue()
	await _settle()
	for l: String in lines:
		print(l)
	print("R63H KIT RESULT %s (%d red)" % ["GREEN" if red == 0 else "RED", red])
	get_tree().quit(0 if red == 0 else 1)


func _settle() -> void:
	for i: int in 3:
		await get_tree().process_frame


func _handlers() -> void:
	var catch: Callable = func(p: Variant) -> void: scenes.append(str(p))
	JumpTo.scene_handler = catch
	ForestRoute.scene_handler = catch
	Chain.scene_handler = catch
	R59Route.scene_handler = catch
	R61Skip.jump_handler = func(id: String) -> void: JumpTo.go(get_tree(), id)


## The profile as live play reads it: F2 defaults, the lab's two node files from this run's user://, nothing written.
func _pins() -> void:
	GameState.reset()
	F2Tunables.clear_for_test()
	Story.headless_on = true  # the story runs as in live play (Story.on() is false headless otherwise)
	Kit.reset_for_test()
	SkillNodes.reset_for_test()
	SkillNodes.save_path = SkillNodes.SAVE_PATH
	SkillNodes._load_saved()
	R38Nodes.reset_for_test()
	R38Nodes.save_path = R38Nodes.SAVE_PATH
	R38Nodes._load_saved()


## The beat before the card: the story run with the Sapheart's kit (JUMP TO > CAIRNSPIRE CARD), then the card's own _ready (unlock_rest).
func _to_card() -> void:
	_pins()
	JumpTo.go(get_tree(), "cairnspire")
	var c: Node = (load(CARD) as PackedScene).instantiate()
	add_child(c)  # its _ready: Kit.unlock_rest()
	remove_child(c)
	c.free()


func _case_card() -> void:
	_pins()
	JumpTo.go(get_tree(), "cairnspire")
	_check("before_card")  # the control: inside the gated story the story kit holds today
	var c: Node = (load(CARD) as PackedScene).instantiate()
	add_child(c)
	remove_child(c)
	c.free()
	_check("card")


func _case_hall() -> void:
	_pins()
	JumpTo.go(get_tree(), "hall")  # _full_kit: Kit.unlock_rest() (jump_to.gd)
	_check("jump_to_hall")


func _case_skip() -> void:
	_to_card()
	R61Skip._jump(get_tree(), "cairnspire_r59")  # a SKIP ROOM from past the card: restore() -> Kit.unlock_rest() (r61_skip.gd)
	_check("skip")


func _case_continue() -> void:
	_to_card()
	var cp: Dictionary = Kit.to_checkpoint()
	Kit.from_checkpoint(cp)  # CONTINUE from a checkpoint saved past the card (the Cairnspire arena's)
	_check("continue")


func _check(case: String) -> void:
	var h: Node = (load(HERO) as PackedScene).instantiate()
	var holder: Node2D = Node2D.new()
	add_child(holder)
	holder.add_child(h)
	var air: int = int(h.call(&"air_jump_max"))
	holder.remove_child(h)
	h.free()
	remove_child(holder)
	holder.free()
	var triple: bool = SkillNodes.is_owned(&"bow_triple")
	var heart: bool = R38Nodes.is_owned(&"heart")
	var tier: int = WeaponTiers.tier_of(&"sagitta")
	var ok: bool = air >= 1 and not triple and not heart and tier == 1
	if not ok:
		red += 1
	lines.append("R63H KIT %s air=%d triple=%s heart=%s tier=%d lab_nodes=%d lab_r38=%d kit_active=%s -> %s" % [
		case, air, str(triple), str(heart), tier, SkillNodes._owned.size(), R38Nodes._owned.size(), str(Kit.active()), "GREEN" if ok else "RED"])
