class_name SkillTreeScreen
extends CanvasLayer
## Run 06 C2: the grimoire skill screen (Tab). It replaces the Night 02 look and keeps its data: SkillTree (data/skills.json, the movement
## relics, each weapon's right-click move and passive) and adds the weapon tiers (WeaponTiers), the upgrade paths (UpgradePaths), the
## right-click alternates, the dash modes and the accessories (Loadout). One page per weapon, then MOVE and GEAR. What each node is, its
## state and what a click does all live in TreePages; this file draws it and routes mouse, keys and pad.
##   Weapon page: the 8 tiers as a vertical line, tier 4 forks into the two paths, the right-click moves at the side, a preview window
##   that plays the hovered node's real effect sheet on a loop (scale 1), its name, one line and its cost.
## Run 09 C3, the one-screen Grimoire: the skill pages keep the left ~55 % (to x 344); the right ~45 % is the equipment panel
## (GearPanel: the live paper-doll portrait at 2x, slots round him, the owned grid, the weapon upgrade, an info box that explains
## the tree node or the item under the cursor, the effect preview inside it). Gear cells are nodes in the same cursor list.
## The game is paused while it is open and the hero's input is locked under the reason "skills". Native size, whole pixels, no scaling.
##   Mouse: hover a node to read it, left click takes / equips / switches it, a tab or the wheel changes the page.
##   Keys: arrows or WASD move, ENTER or SPACE takes, Q / E (or PAGE UP / DOWN) change the page, TAB or ESC close.
##   Pad: d-pad moves, A takes, shoulders change the page, B or START close.
##   Test mode (Loadout.test_mode): every node is free and a tier arrow at the bottom sets the tier straight (keys , and .).

const LAYER_NUMBER: int = 60  ## over the lab's own UI layer (50): it covers the screen while it is open
const LOCK_REASON: StringName = &"skills"
const PANEL: Rect2 = Rect2(0, 0, 640, 360)
const TAB_Y: float = 14.0
const TAB_H: float = 16.0
const INFO: Rect2 = Rect2(388, 44, 236, 296)
const PREVIEW: Rect2 = Rect2(540, 244, 80, 88)  ## Run 09 C3: inside the info box, right side
const PREVIEW_PIVOT: Vector2 = Vector2(36.0, 54.0)  ## where the effect's pivot sits inside the preview window
const LOOP_GAP_F: int = 14  ## ticks of rest between two plays of a one-shot effect
const TIER_BTN: Vector2 = Vector2(14.0, 14.0)

var hero: Hero
var is_open: bool = false
static var books_open: int = 0  ## Run 22 B: how many Grimoires are open (TierUpMoment waits for the book to close; a plain pause is not the book)
var page: StringName = &"ferrum"
var cur: StringName = &""  ## the node under the cursor (keys, pad or the pointer)
var last_result: StringName = &""  ## what the last click did (tests, and the line under the info)
var _was_paused: bool = false
var _face: _Face
var _preview: Control
var _sprite: AnimatedSprite2D
var _shown_fx: StringName = &""
var _shown_tier: int = -1
var _rest_f: int = -1
var _note: String = ""
var _note_f: int = 0
var hover_tab: int = -1  ## the pointer is on this page's tab (lights it)
var hover_unlock: bool = false  ## Run 11 D: the pointer is on the UNLOCK ALL button (test mode)
var hover_toggle: StringName = &""  ## Run 12 D: the pointer is on a test switch (&"allow_all" / &"limited")
var _cache: Dictionary = {}  ## page -> its nodes (names, texts and places never change while the screen is open; states are asked each time)
var _gear_cache: Array[Dictionary] = []  ## the equipment panel's nodes (rebuilt after any gear change: the grid order follows ownership)
var portrait_turned: bool = false  ## the TURN button: the portrait shows his other side
var last_gear_node: Dictionary = {}  ## the last slot / item the cursor was on (the upgrade button works on its weapon)
var _clip: Control
var _portrait: GearPanel.Portrait
var _demo: UpgradeDemo
var _guide: _Guide
var guide_step: int = -1  ## Run 13 E: the first-time guide's card, -1 = not showing
# Run 14 C (GG: help without going overboard; left click or hover only): the "i" explainer and the per-upgrade tooltip (GrimoireTips)
var explainer_step: int = -1  ## the explainer's panel, -1 = closed
var levels_open: bool = false  ## Run 22 B: the per-level table (L, or a click on the LV tag in the header)
var hover_explainer: bool = false
var tip_id: StringName = &""  ## the node whose tooltip shows, &"" = none
var _tips: GrimoireTips
var _rest_id: StringName = &""  ## the node the pointer rests on
var _rest_frames: int = 0
## Run 34 U (F2 FEEL > R34 SIMPLE TAB): the simple face (SimpleTab) draws and takes the keys instead of the pages below while it is on and this book is open
var simple_on: bool = false
var _simple: SimpleTab = null
## Run 45 W: the one tree's face (R38TreeFace) draws and takes the keys while this book is open in a windowed game (R38Tree.active()); the pages below are what headless suites use. Test mode: the strip inside the face
var tree_on: bool = false
var _tree: R38TreeFace = null


signal closed  ## Run 22 B: a shrine (lane C's Trials) waits on this after open_for()
# R61F begin
static var r61_opens: int = 0  ## Run 61 F (N18): times the book was opened / closed since the start (lane O's yard step and tests read them; Events.tab_screen says it as it happens)
static var r61_closes: int = 0
# R61F end


## Run 22 B (lane C's shrine): the hero's own Grimoire (the one his HUD made, else a new one), opened. `await screen.closed` for the shrine to go on.
static func open_for(h: Hero) -> SkillTreeScreen:
	var s: SkillTreeScreen = null
	for c: Node in h.get_children():
		if c is SkillTreeScreen:
			s = c as SkillTreeScreen
			break
	if s == null:
		s = attach(h)
	if not s.is_open:
		s.open()
	return s


static func attach(h: Hero) -> SkillTreeScreen:
	var s: SkillTreeScreen = SkillTreeScreen.new()
	s.name = "SkillTreeScreen"
	h.add_child(s)
	s.setup(h)
	return s


func setup(h: Hero) -> void:
	hero = h
	layer = LAYER_NUMBER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_face = _Face.new()
	_face.name = "Face"
	_face.screen = self
	_face.size = Vector2(640.0, 360.0)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_face.visible = false
	add_child(_face)
	_preview = Control.new()  # clips the effect to the window
	_preview.name = "Preview"
	_preview.position = PREVIEW.position
	_preview.size = PREVIEW.size - Vector2(0.0, 12.0)  # Run 12 D: the info box is 12 px shorter
	_preview.clip_contents = true
	_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview.visible = false
	add_child(_preview)
	_sprite = AnimatedSprite2D.new()
	_sprite.name = "Effect"
	_sprite.process_mode = Node.PROCESS_MODE_ALWAYS
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.centered = false
	_sprite.visible = false
	_preview.add_child(_sprite)
	_sprite.animation_finished.connect(_on_effect_finished)
	_demo = UpgradeDemo.new()  # Run 13 E: the before/after loop
	_demo.name = "Demo"
	_demo.process_mode = Node.PROCESS_MODE_ALWAYS
	_demo.size = _preview.size
	_demo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_demo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_demo.visible = false
	_preview.add_child(_demo)
	_guide = _Guide.new()  # Run 13 E: the first-time guide, over everything else on this layer
	_guide.name = "Guide"
	_guide.screen = self
	_guide.size = Vector2(640.0, 360.0)
	_guide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_guide.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_guide.visible = false
	_clip = Control.new()  # the portrait, clipped to the inside of its frame
	_clip.name = "PortraitClip"
	_clip.position = GearPanel.FRAME.position + Vector2(5, 5)
	_clip.size = GearPanel.FRAME.size - Vector2(10, 10)
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.visible = false
	add_child(_clip)
	_portrait = GearPanel.Portrait.new()
	_portrait.name = "Portrait"
	_portrait.hero = h
	_clip.add_child(_portrait)
	add_child(_guide)  # last: it draws over the portrait and the preview
	_tips = GrimoireTips.new()
	_tips.name = "Tips"
	_tips.screen = self
	_tips.size = Vector2(640.0, 360.0)
	_tips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tips.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_tips.process_mode = Node.PROCESS_MODE_ALWAYS
	_tips.visible = false
	add_child(_tips)
	if not Inventory.gear_changed.is_connected(_on_gear_changed):
		Inventory.gear_changed.connect(_on_gear_changed)
		Inventory.ichor_changed.connect(func(_b: int) -> void: _on_gear_changed())


# ------------------------------------------------------------------ pages and nodes
func page_ids() -> Array[StringName]:
	return TreePages.pages()


func nodes() -> Array[Dictionary]:
	var out: Array[Dictionary] = tree_nodes().duplicate()
	out.append_array(form_nodes())
	out.append_array(gear_nodes())
	return out


## Run 12 D: the arms row of this page (a weapon page only).
func form_nodes() -> Array[Dictionary]:
	if page != TreePages.ARMS_PAGE:
		return []
	return GearPanel.form_nodes()


## The skill page's own nodes (left half).
func tree_nodes() -> Array[Dictionary]:
	if not _cache.has(page):
		_cache[page] = TreePages.nodes(page)
	return _cache[page] as Array[Dictionary]


## The equipment panel's nodes (right half).
func gear_nodes() -> Array[Dictionary]:
	if _gear_cache.is_empty():
		_gear_cache = GearPanel.nodes()
	return _gear_cache


func _on_gear_changed() -> void:
	_gear_cache.clear()
	if is_open:
		_refresh()


func node_of(id: StringName) -> Dictionary:
	for n: Dictionary in nodes():
		if n["id"] == id:
			return n
	return {}


func current_node() -> Dictionary:
	return node_of(cur) if cur != &"" else {}


func set_page(p: StringName) -> void:
	if not page_ids().has(p):
		return
	page = p
	GearPanel.page_weapon = p if p in TreePages.WEAPON_PAGES else &""  # Run 13 E: the upgrade button follows the page until a gear item is picked
	last_gear_node = {}
	var ns: Array[Dictionary] = tree_nodes()
	cur = ns[0]["id"] if not ns.is_empty() else &""
	if p in TreePages.WEAPON_PAGES:  # open on the next tier to take, or the weapon's own spine
		cur = _first_interesting(ns)
	_refresh()


func _first_interesting(ns: Array[Dictionary]) -> StringName:
	for n: Dictionary in ns:
		var st: StringName = TreePages.state(n, hero)
		if n["kind"] == &"tier" and (st == &"ready" or st == &"short"):
			return n["id"]
	return ns[0]["id"] if not ns.is_empty() else &""


func select(id: StringName) -> void:
	if cur != id and not node_of(id).is_empty():
		cur = id
		var gn: Dictionary = node_of(id)
		if gn.get("kind", &"") == &"gitem" or gn.get("kind", &"") == &"gslot":
			last_gear_node = gn
		_note_f = 0  # the line about the last click belongs to that click
		_refresh()


## Moves the cursor to the page `step` further along (wraps).
func turn_page(step: int) -> void:
	var ids: Array[StringName] = page_ids()
	var at: int = maxi(0, ids.find(page))
	set_page(ids[posmod(at + step, ids.size())])


func _exit_tree() -> void:
	if is_open:  # the scene changed with the book open: it is not open any more
		is_open = false
		books_open = maxi(0, books_open - 1)


func open() -> void:
	if is_open or hero == null:
		return
	is_open = true
	books_open += 1
	# R61F begin
	r61_opens += 1
	Events.tab_screen.emit(true)  # Run 61 F (N18, lane O's yard Tab step): the book opened
	# R61F end
	_cache.clear()
	_was_paused = get_tree().paused
	get_tree().paused = true
	hero.input.set_lock(LOCK_REASON, true)
	var w: StringName = Loadout.weapon
	page = TreePages.page_of_weapon(w)
	set_page(page)
	_gear_cache.clear()
	last_gear_node = {}
	_face.visible = true
	_preview.visible = true
	_clip.visible = true
	_tips.visible = true
	explainer_step = -1
	levels_open = false
	tip_id = &""
	_rest_id = &""
	_portrait.refresh()
	_face.queue_redraw()
	tree_on = R38Tree.active()  # Run 45 W: the one tree (R38) in every windowed entry path; headless suites without headless_on keep the old pages
	simple_on = SimpleTab.active() and not tree_on
	if tree_on:
		_show_tree()
	elif simple_on:  # Run 34 U: one screen of what he has; no guide, no pages
		_show_simple()
	elif GrimoireHelp.first_time() and intro_allowed():
		show_intro()  # Run 30 S: in BEGIN's story the shrine and Desire's line teach it, the cursor sits on the one thing to buy (no 4-card guide)
	# R59F begin
	if R61TabWhy.path_shown() and tree_on:  # Run 59 F (N17): the PATH panel (its key at the top left; P opens it) over the tree (after the tree's face exists: drawn over it)
		if r59_path == null or not is_instance_valid(r59_path):
			r59_path = PathPanel.new()
			add_child(r59_path)
		r59_path.open = false
		r59_path.visible = true
		move_child(r59_path, -1)
		r59_path.queue_redraw()
	# R61F begin
	elif r59_path != null and is_instance_valid(r59_path):  # Run 61 F (N22): no Kill / Spare, no PATH panel (nor its key): R61TabWhy.path_shown()
		r59_path.open = false
		r59_path.visible = false
	# R61F end
	# R59F end


## Run 45 W: the one tree's face (R38TreeFace) in place of the old screen's nodes. There is no Run 35 / Run 36 face and no hop to an older Grimoire any more: test mode has its own strip inside the book.
func _show_tree() -> void:
	if _tree == null:
		_tree = R38TreeFace.new()
		add_child(_tree)
		_tree.attach(self)
	_face.visible = false
	_preview.visible = false
	_clip.visible = false
	_tips.visible = false
	if _simple != null:
		_simple.hide_now()
	_tree.show_now()

## Run 34 U: the simple face in place of the old screen's nodes.
func _show_simple() -> void:
	if _simple == null:
		_simple = SimpleTab.new()
		add_child(_simple)
		_simple.attach(self)
	_face.visible = false
	_preview.visible = false
	_clip.visible = false
	_tips.visible = false
	_simple.show_now()


## Run 30 S: the 4-card guide waits outside BEGIN's story (there the shrine, Desire's line and the cursor on the one thing to buy teach it).
static func intro_allowed() -> bool:
	return not Kit.active()


## Run 13 E: the guide, card by card. It opens by itself the first time; H brings it back. Any time: Esc or Tab skips it.
const GUIDE: Array[Array] = [
	[Rect2(148, 12, 340, 20), "THE TABS", "SWORD, MAGIC AND BOW HOLD EACH WEAPON'S UPGRADES. SHAPES + G: OTHER SHAPES FOR EACH WEAPON, AND WHAT THE G KEY DOES. MOVE: HOW YOU GET AROUND. GEAR: QUICK WEAR.", Vector2(150, 90)],
	[Rect2(14, 36, 332, 296), "UPGRADES", "ENEMIES DROP ICHOR: SPEND IT HERE. GOLD EDGE = YOURS. BRIGHT WITH A PRICE = YOU CAN BUY IT (YELLOW PRICE: YOU CAN PAY, RED: NOT YET). PADLOCK = BUY THE ONE IT HANGS FROM FIRST. OFF = YOURS, CLICK TO SWITCH ON.", Vector2(352, 90)],
	[Rect2(352, 40, 278, 198), "YOUR GEAR", "WHAT HE WEARS SITS ROUND HIM. UNDERNEATH IS EVERYTHING, SORTED BY KIND. GOLD FRAME = WORN. CHECKERED = FOR SALE: A YELLOW DOT, YOU CAN AFFORD IT; RED, NOT YET. CLICK ONE TO WEAR OR BUY IT.", Vector2(44, 110)],
	[Rect2(356, 238, 270, 88), "POINT AT ANYTHING", "THIS BOX SAYS WHAT IT DOES, AND WHY YOU WOULD WANT IT. THE LOOP PLAYS IT WITHOUT, THEN WITH THE UPGRADE (BEFORE, AFTER). H: THIS GUIDE AGAIN. I: THE TIP OF THE ONE UNDER THE CURSOR. L: YOUR LEVELS.", Vector2(44, 150)],
]
const GUIDE_CARD: Vector2 = Vector2(244, 118)


func show_intro() -> void:
	guide_step = 0
	_guide.visible = true
	_guide.queue_redraw()


func intro_next() -> void:
	if guide_step < 0:
		return
	guide_step += 1
	if guide_step >= GUIDE.size():
		intro_skip()
		return
	_guide.queue_redraw()


func intro_skip() -> void:
	guide_step = -1
	_guide.visible = false
	GrimoireHelp.mark_seen()


# ------------------------------------------------------------------ Run 14 C: the "i" explainer and the tooltips
func explainer_rect() -> Rect2:
	return Rect2(106.0, 15.0, 13.0, 13.0)  # beside the title, clear of the tabs and the purse


func open_explainer() -> void:
	hide_tip()
	explainer_step = 0
	_tips.queue_redraw()


func explainer_next() -> void:
	if explainer_step < 0:
		return
	explainer_step += 1
	if explainer_step >= GrimoireTips.PANELS.size():
		explainer_step = -1
	_tips.queue_redraw()


func close_explainer() -> void:
	explainer_step = -1
	_tips.queue_redraw()


## Run 22 B (lead): the "LV n" tag in the header, beside the tabs; a click (or L) opens the table of what each level gave.
func levels_rect() -> Rect2:
	return Rect2(tab_rect(TreePages.pages().size() - 1).end.x + 22.0, 15.0, 26.0, 13.0)


func open_levels() -> void:
	if not Loadout.levels_on():
		return
	hide_tip()
	explainer_step = -1
	levels_open = true
	_tips.queue_redraw()


func close_levels() -> void:
	levels_open = false
	_tips.queue_redraw()


## Run 22 B: the node under the cursor shows its tip, or puts it away (the keyboard and the pad's way to the small i on a node).
func toggle_tip_at_cursor() -> void:
	var cn: Dictionary = current_node()
	if not tip_able(cn):
		return
	if tip_id == cn["id"]:
		hide_tip()
	else:
		show_tip(cn["id"])


## An upgrade or an item has a tooltip; a slot, a button or a tier arrow does not.
func tip_able(n: Dictionary) -> bool:
	return not n.is_empty() and n.get("kind", &"") in [&"snode", &"skill", &"dash", &"acc", &"gitem", &"tier"]  # Run 22 B: a tier pip is an upgrade too


## The small "i" on the corner of the node under the cursor.
func tip_i_rect(n: Dictionary) -> Rect2:
	var r: Rect2 = n["rect"]
	return Rect2(Vector2(r.end.x - 5.0, r.position.y - 4.0), GrimoireTips.I_SIZE)


func show_tip(id: StringName) -> void:
	var n: Dictionary = node_of(id)
	if not tip_able(n):
		return
	tip_id = id
	_tips.queue_redraw()


func hide_tip() -> void:
	if tip_id != &"":
		tip_id = &""
		_tips.queue_redraw()


func _explainer_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k != null and k.pressed and not k.echo:
		match k.physical_keycode:
			KEY_ESCAPE, KEY_TAB:
				close_explainer()
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_RIGHT, KEY_D:
				explainer_next()
		get_viewport().set_input_as_handled()
		return
	var m: InputEventMouseButton = event as InputEventMouseButton
	if m != null and m.pressed and m.button_index == MOUSE_BUTTON_LEFT:
		explainer_next()
		get_viewport().set_input_as_handled()
		return
	var j: InputEventJoypadButton = event as InputEventJoypadButton
	if j != null and j.pressed:
		if j.button_index == JOY_BUTTON_A:
			explainer_next()
		else:
			close_explainer()
		get_viewport().set_input_as_handled()


## The level table: any key, click or pad button puts it away (Esc and L only that: they do not close the book).
func _levels_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	var m: InputEventMouseButton = event as InputEventMouseButton
	var j: InputEventJoypadButton = event as InputEventJoypadButton
	if (k != null and k.pressed and not k.echo) or (m != null and m.pressed) or (j != null and j.pressed):
		close_levels()
		get_viewport().set_input_as_handled()


func guide_skip_rect() -> Rect2:
	var at: Vector2 = GUIDE[maxi(guide_step, 0)][3] as Vector2
	return Rect2(at + Vector2(GUIDE_CARD.x - 66.0, GUIDE_CARD.y - 20.0), Vector2(58.0, 14.0))


func _guide_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k != null and k.pressed and not k.echo:
		match k.physical_keycode:
			KEY_ESCAPE, KEY_TAB:
				intro_skip()
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_RIGHT, KEY_D, KEY_H:
				intro_next()
		get_viewport().set_input_as_handled()
		return
	var m: InputEventMouseButton = event as InputEventMouseButton
	if m != null and m.pressed and m.button_index == MOUSE_BUTTON_LEFT:
		if guide_skip_rect().has_point(m.position):
			intro_skip()
		else:
			intro_next()
		get_viewport().set_input_as_handled()
		return
	var j: InputEventJoypadButton = event as InputEventJoypadButton
	if j != null and j.pressed:
		if j.button_index == JOY_BUTTON_A:
			intro_next()
		elif j.button_index in [JOY_BUTTON_B, JOY_BUTTON_START, JOY_BUTTON_BACK]:
			intro_skip()
		get_viewport().set_input_as_handled()


func close() -> void:
	if not is_open:
		return
	is_open = false
	# R59F begin
	if r59_path != null and is_instance_valid(r59_path):
		r59_path.open = false
		r59_path.visible = false
	# R59F end
	books_open = maxi(0, books_open - 1)
	# R61F begin
	r61_closes += 1
	Events.tab_screen.emit(false)  # Run 61 F (N18): the book closed (Tab, Esc, the pad's B)
	# R61F end
	if guide_step >= 0:
		intro_skip()
	_face.visible = false
	_preview.visible = false
	_clip.visible = false
	_tips.visible = false
	if _simple != null:
		_simple.hide_now()
	if _tree != null:
		_tree.hide_now()
	simple_on = false
	tree_on = false
	explainer_step = -1
	levels_open = false
	tip_id = &""
	_rest_id = &""
	_sprite.visible = false
	_sprite.stop()
	_demo.stop()
	_shown_fx = &""
	get_tree().paused = _was_paused
	if hero != null and is_instance_valid(hero):
		hero.input.set_lock(LOCK_REASON, false)
	closed.emit()
	TierUpMoment.flush(get_tree())  # Run 22 B: a tier bought while the book was open plays its moment now (and replaces the gold beam)
	if IchorDrop.beam_pending:  # Run 09 C4: a buy / upgrade while the book was open: the gold beam behind him now that he is seen
		IchorDrop.unlock_beam(get_tree())


func toggle() -> void:
	if is_open:
		close()
	else:
		open()


## What a click / ENTER on the node does (TreePages.activate), then the screen redraws and says what happened.
func take(id: StringName = &"") -> StringName:
	var n: Dictionary = node_of(id if id != &"" else cur)
	if n.is_empty():
		return &"none"
	var purse0: int = Inventory.ichor()
	if GearPanel.is_gear(n):
		var before: String = _portrait.last_sig
		var f: int = Engine.get_process_frames()
		last_result = GearPanel.activate(n, self)
		_spent(purse0)
		_gear_cache.clear()
		_portrait.refresh()
		if last_result in [&"equipped", &"unequipped", &"bought", &"upgraded"]:
			print("[grimoire] %s %s on process frame %d: portrait %s on frame %d" % [last_result, n["id"], f,
				"CHANGED" if _portrait.last_sig != before else "same drawings", Engine.get_process_frames()])
		match last_result:
			&"equipped": _say("EQUIPPED")
			&"unequipped": _say("TAKEN OFF")
			&"bought": _say("BOUGHT")
			&"unlocked": _say("SLOT UNLOCKED")
			&"upgraded": _say("UPGRADED")
			&"short": _say("NOT ENOUGH ICHOR")
			&"max": _say("AT THE TOP TIER")
		_refresh()
		return last_result
	last_result = TreePages.activate(n, hero)
	_spent(purse0)
	match last_result:  # Run 09 C5: the tree's own clicks get the new UI sounds (the gear panel plays its own)
		&"bought", &"set":
			SoundCues.play_id(get_tree(), SoundCues.tier_up_event(int(n.get("tier", 2))) if n.get("kind", &"") == &"tier" else &"buy_unlock")
		&"equipped", &"switched":
			SoundCues.play_id(get_tree(), &"equip")
		&"unequipped":
			SoundCues.play_id(get_tree(), &"menu_confirm")
		&"short", &"locked":
			SoundCues.play_id(get_tree(), &"cant_afford")
	match last_result:
		&"bought":
			_say("TAKEN")
		&"set":
			_say("TIER SET (TEST MODE)")
		&"switched":
			_say("PATH SWITCHED")
		&"equipped":
			_say("EQUIPPED")
		&"unequipped":
			_say("TAKEN OFF")
		&"short":
			_say("NOT ENOUGH %s" % TreePages.currency())
		&"locked":
			_say(TreePages.needs_text(n, hero))
	_shown_tier = -1  # a tier changed: the preview takes the new colours
	_refresh()
	return last_result


## Run 09 C4: a click that spent Ichor (a buy, an unlock, an upgrade, a tier) logs it and queues the beam behind him.
func _spent(purse0: int) -> void:
	var now: int = Inventory.ichor()
	if now < purse0 or last_result in [&"bought", &"unlocked", &"upgraded"]:
		# Run 12 D (the equip diff, ITERATIONS-D 4b): what appears on him after buying an accessory is this gold beam. An item with an aura gets no
		# beam: its aura is the effect now
		IchorDrop.beam_pending = true  # Run 16 D: the body aura is gone, so every buy shows the beam again
		var line: String = "%s %s: %d -> %d" % [last_result, cur, purse0, now]
		IchorDrop.log_lines.append(line)
		print("[ichor] " + line)


func _say(s: String) -> void:
	_note = s
	_note_f = 150


func _refresh() -> void:
	_show_preview()
	if _face != null:
		_face.queue_redraw()


# ------------------------------------------------------------------ the preview window
func _show_preview() -> void:
	if _sprite == null:
		return
	var n: Dictionary = current_node()
	var real: String = GrimoireHelp.real_strip(n)
	if real != "":  # Run 13 E (critic b3): the upgrade recorded in the game, without it then with it; the BEFORE / AFTER words over it
		if _shown_fx != StringName(real):
			_shown_fx = StringName(real)
			_shown_tier = -1
			_sprite.sprite_frames = _strip_frames(real)
			_sprite.flip_h = false
			_sprite.offset = Vector2.ZERO
			_sprite.position = Vector2.ZERO  # the top 13 px (above his head) sit under the words, the floor stays in the window
			_sprite.visible = true
			_sprite.play(&"loop")
			_rest_f = -1
		_demo.play_tag(_sprite)
		return
	var demo: Dictionary = GrimoireHelp.demo(n)
	if not demo.is_empty():  # Run 13 E: a before/after loop of what this item changes
		_sprite.visible = false
		_sprite.stop()
		_shown_fx = &""
		_shown_tier = -1
		_demo.play(demo)
		return
	_demo.stop()
	if GearPanel.is_gear(n):
		n = {}
	var strip: String = String(n.get("strip", "")) if not n.is_empty() else ""
	if strip.ends_with("/.png"):
		strip = ""
	if strip != "" and ResourceLoader.exists(strip):  # Run 10 C3: a loop of the move itself (tools/r10c_preview_strips.tscn)
		if _shown_fx != StringName(strip):
			_shown_fx = StringName(strip)
			_shown_tier = -1
			_sprite.sprite_frames = _strip_frames(strip)
			_sprite.flip_h = false
			_sprite.offset = Vector2.ZERO
			_sprite.position = Vector2(0.0, -12.0)  # Run 12 D: the strips are 88 tall, the window 76: the top goes, the floor stays
			_sprite.visible = true
			_sprite.play(&"loop")
			_rest_f = -1
		return
	var id: StringName = TreePages.fx_for(n) if not n.is_empty() else &""
	var t: int = int(n.get("tier", 0)) if not n.is_empty() else 0
	if id == _shown_fx and t == _shown_tier:
		return
	_shown_fx = id
	_shown_tier = t
	if id == &"":
		_sprite.visible = false
		_sprite.stop()
		return
	var w: StringName = n.get("weapon", &"")
	var had: bool = WeaponTiers.forced.has(w)
	var old: int = WeaponTiers.forced.get(w, 1)
	if t > 0 and w != &"":
		WeaponTiers.forced[w] = t  # the sheet and the colours of THAT tier, whatever tier the hero has
	var anim: StringName = FxSpawner.configure(_sprite, id, 1, 0.0)
	if t > 0 and w != &"":
		if had:
			WeaponTiers.forced[w] = old
		else:
			WeaponTiers.forced.erase(w)
	if anim == &"":
		_sprite.visible = false
		return
	_sprite.position = PREVIEW_PIVOT
	_sprite.visible = true
	_sprite.play(anim)
	_rest_f = -1


var _strips: Dictionary = {}  ## strip path -> SpriteFrames (16 frames of PREVIEW's size, 30 fps, looping)


func _strip_frames(path: String) -> SpriteFrames:
	if _strips.has(path):
		return _strips[path] as SpriteFrames
	var tex: Texture2D = load(path) as Texture2D
	var sf: SpriteFrames = SpriteFrames.new()
	sf.add_animation(&"loop")
	sf.set_animation_loop(&"loop", true)
	sf.set_animation_speed(&"loop", 30.0)  # captured every 2nd physics tick: real speed
	var fw: int = int(PREVIEW.size.x)
	if tex != null:
		for i: int in tex.get_width() / fw:
			var a: AtlasTexture = AtlasTexture.new()
			a.atlas = tex
			a.region = Rect2(float(i * fw), 0.0, float(fw), float(tex.get_height()))
			sf.add_frame(&"loop", a)
	_strips[path] = sf
	return sf


func _on_effect_finished() -> void:
	_rest_f = LOOP_GAP_F


func _process(_delta: float) -> void:
	if not is_open or simple_on or tree_on:
		return
	_portrait.turned = portrait_turned
	_portrait.refresh()
	if _rest_f > 0:
		_rest_f -= 1
		if _rest_f == 0:
			_rest_f = -1
			_sprite.frame = 0
			_sprite.play(_sprite.animation)
	if _note_f > 0:
		_note_f -= 1
		if _note_f == 0:
			_face.queue_redraw()
	if Engine.get_process_frames() % 15 == 0:
		_face.queue_redraw()  # the candle: the ready nodes pulse
	if _rest_id != &"" and tip_id == &"" and explainer_step < 0 and guide_step < 0:  # Run 14 C: the pointer rests on an upgrade: its tooltip after about a second
		_rest_frames += 1
		if _rest_frames >= GrimoireTips.HOVER_F:
			show_tip(_rest_id)


# ------------------------------------------------------------------ input
## While the screen is open it takes every key before the F2 menu or anything else sees it (Esc must close the screen, not open the menu).
func _input(event: InputEvent) -> void:
	if is_open:
		_unhandled_input(event)


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	# R59F begin
	if R61TabWhy.path_shown() and r59_path != null and is_instance_valid(r59_path) and r59_path.handle(event):  # Run 59 F (N17): P shows the PATH panel over the tree
		get_viewport().set_input_as_handled()
		return
	# R59F end
	if tree_on and _tree != null:  # Run 35 U: the tree takes every key (Tab and Esc close it)
		if _tree.handle(event):
			get_viewport().set_input_as_handled()
		return
	if simple_on and _simple != null:  # Run 34 U: the simple Tab takes every key (Tab and Esc close it)
		if _simple.handle(event):
			get_viewport().set_input_as_handled()
		return
	if guide_step >= 0:
		_guide_input(event)
		return
	if levels_open:
		_levels_input(event)
		return
	if explainer_step >= 0:
		_explainer_input(event)
		return
	var k: InputEventKey = event as InputEventKey
	if k != null and k.pressed and not k.echo:
		if tip_id != &"":  # any key puts the tooltip away; Esc and I do only that
			hide_tip()
			_rest_id = &""
			if k.physical_keycode in [KEY_ESCAPE, KEY_I]:
				get_viewport().set_input_as_handled()
				return
		match k.physical_keycode:
			KEY_H:
				show_intro()
			KEY_I:  # Run 22 B: the tip of the node under the cursor (a click on its small i, by keyboard)
				toggle_tip_at_cursor()
			KEY_SLASH:  # ? : the picture panels of the small i at the top
				open_explainer()
			KEY_L:  # the table of what each level gave
				open_levels()
			KEY_TAB, KEY_ESCAPE:
				close()
			KEY_LEFT, KEY_A:
				move_cursor(-1, 0)
			KEY_RIGHT, KEY_D:
				move_cursor(1, 0)
			KEY_UP, KEY_W:
				move_cursor(0, -1)
			KEY_DOWN, KEY_S:
				move_cursor(0, 1)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				take()
			KEY_Q, KEY_PAGEUP:
				turn_page(-1)
			KEY_E, KEY_PAGEDOWN:
				turn_page(1)
			KEY_COMMA:
				test_tier(-1)
			KEY_PERIOD:
				test_tier(1)
		get_viewport().set_input_as_handled()
		return
	var mm: InputEventMouseMotion = event as InputEventMouseMotion
	if mm != null:
		var ht: int = tab_at(mm.position)
		var hu: bool = Loadout.test_mode and unlock_all_rect().has_point(mm.position)
		var hs: StringName = toggle_at(mm.position)
		if ht != hover_tab or hu != hover_unlock or hs != hover_toggle:
			hover_tab = ht
			hover_unlock = hu
			hover_toggle = hs
			_face.queue_redraw()
		var he: bool = explainer_rect().has_point(mm.position)
		if he != hover_explainer:
			hover_explainer = he
			_tips.queue_redraw()
		var hit: StringName = node_at(mm.position)
		if hit == &"" and cur != &"" and tip_able(current_node()) and tip_i_rect(current_node()).has_point(mm.position):
			hit = cur  # the small i pokes out of its plate: it still belongs to it
		if hit != &"":
			select(hit)
		if hit != _rest_id:  # Run 14 C: the rest timer starts again on another node; leaving puts the tooltip away
			_rest_id = hit if tip_able(node_of(hit)) else &""
			_rest_frames = 0
			if tip_id != hit:
				hide_tip()
		_tips.queue_redraw()
		return
	var m: InputEventMouseButton = event as InputEventMouseButton
	if m != null and m.pressed:
		match m.button_index:
			MOUSE_BUTTON_LEFT:
				press(m.position)
			MOUSE_BUTTON_WHEEL_UP:
				turn_page(-1)
			MOUSE_BUTTON_WHEEL_DOWN:
				turn_page(1)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed:
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_A:
				take()
			JOY_BUTTON_B, JOY_BUTTON_START, JOY_BUTTON_BACK:  # Run 11 D: Back opens the Grimoire on a pad, so it closes it too
				close()
			JOY_BUTTON_DPAD_LEFT:
				move_cursor(-1, 0)
			JOY_BUTTON_DPAD_RIGHT:
				move_cursor(1, 0)
			JOY_BUTTON_DPAD_UP:
				move_cursor(0, -1)
			JOY_BUTTON_DPAD_DOWN:
				move_cursor(0, 1)
			JOY_BUTTON_LEFT_SHOULDER:
				turn_page(-1)
			JOY_BUTTON_RIGHT_SHOULDER:
				turn_page(1)
			JOY_BUTTON_Y:  # Run 22 B: the tip of the node under the cursor
				toggle_tip_at_cursor()
			JOY_BUTTON_X:  # the picture panels of the small i
				open_explainer()
		get_viewport().set_input_as_handled()


## A left click at `pos` (screen pixels): a tab, a tier arrow (test mode) or a node.
func press(pos: Vector2) -> void:
	if levels_rect().has_point(pos) and Loadout.levels_on():  # Run 22 B: the LV tag opens the table of what each level gave
		open_levels()
		return
	if explainer_rect().has_point(pos):  # Run 14 C: the two "i"s come first: a click on one never buys anything
		open_explainer()
		return
	var cn: Dictionary = current_node()
	if tip_able(cn) and tip_i_rect(cn).has_point(pos):
		if tip_id == cn["id"]:
			hide_tip()
		else:
			show_tip(cn["id"])
		return
	hide_tip()
	_rest_frames = 0
	var tab: int = tab_at(pos)
	if tab >= 0:
		set_page(page_ids()[tab])
		return
	if Loadout.test_mode and unlock_all_rect().has_point(pos):
		unlock_all()
		return
	var sw: StringName = toggle_at(pos)
	if sw != &"":
		flip_toggle(sw)
		return
	if Loadout.test_mode and page in TreePages.WEAPON_PAGES:
		if tier_button_rect(-1).has_point(pos):
			test_tier(-1)
			return
		if tier_button_rect(1).has_point(pos):
			test_tier(1)
			return
	var hit: StringName = node_at(pos)
	if hit != &"":
		select(hit)
		take(hit)


## Run 11 D (GG: "unlock all skills must not be a key: a small button at the bottom right of the Grimoire"). Test mode only: every skill node
## owned (Progression.own_all_skills; each weapon keeps its equipped special). Returns how many nodes were new.
func unlock_all() -> int:
	if not Loadout.test_mode:
		return 0
	var n: int = Progression.own_all_skills()
	_cache.clear()
	last_result = &"unlocked_all"
	_say("%d SKILLS UNLOCKED" % n if n > 0 else "ALL SKILLS ARE YOURS")
	if is_inside_tree():
		SoundCues.play_id(get_tree(), &"buy_unlock" if n > 0 else &"menu_confirm")
	_refresh()
	return n


## The UNLOCK ALL button, bottom right, under the info box (test mode only).
func unlock_all_rect() -> Rect2:
	return Rect2(544.0, 337.0, 80.0, 13.0)  # Run 12 D: below the panel's frame, apart from the two switches


## Run 12 D: the two test switches (GrimoireToggles), bottom right, left of UNLOCK ALL: LIMITED ICHOR nearest it, ALLOW ALL UPGRADES
## left of that. Each is a plate with a check box and its words.
const TOGGLES: Array[StringName] = [&"allow_all", &"limited"]
const TOGGLE_LABEL: Dictionary = {&"allow_all": "ALLOW ALL UPGRADES", &"limited": "LIMITED ICHOR"}


func toggle_rect(which: StringName) -> Rect2:
	var right: float = unlock_all_rect().position.x - 12.0  # a clear gap: the button is an action, these two are switches
	for i: int in range(TOGGLES.size() - 1, -1, -1):
		var w: float = float(UiStyle.width(String(TOGGLE_LABEL[TOGGLES[i]]))) + 19.0
		var r: Rect2 = Rect2(right - w, 337.0, w, 13.0)
		if TOGGLES[i] == which:
			return r
		right = r.position.x - 4.0
	return Rect2()


func toggle_at(p: Vector2) -> StringName:
	for t: StringName in TOGGLES:
		if toggle_rect(t).has_point(p):
			return t
	return &""


func toggle_on(which: StringName) -> bool:
	return GrimoireToggles.allow_all() if which == &"allow_all" else GrimoireToggles.limited()


## A click on a test switch: flips it (the other one follows, see GrimoireToggles), and the pages redraw with the new prices.
func flip_toggle(which: StringName) -> void:
	GrimoireToggles.toggle(which)
	_cache.clear()
	_gear_cache.clear()
	_shown_tier = -1
	last_result = StringName("toggle_" + String(which))
	if GrimoireToggles.allow_all():
		_say("ALL UPGRADES FREE (TEST)")
	elif GrimoireToggles.limited():
		_say("LIMITED ICHOR: %d" % Inventory.ichor())
	else:
		_say("REAL PRICES, ICHOR NEVER RUNS OUT")
	if is_inside_tree():
		SoundCues.play_id(get_tree(), &"menu_confirm")
	_refresh()


## Test mode: the tier of this page's weapon, one step (the "tier slider").
func test_tier(step: int) -> void:
	if not Loadout.test_mode or not page in TreePages.WEAPON_PAGES:
		return
	TreePages.set_tier(page, TreePages.tier(page) + step)
	_say("TIER %d" % TreePages.tier(page))
	_shown_tier = -1
	_refresh()


## The nearest node in a direction (dx, dy are -1, 0 or 1); up and down wrap round.
func move_cursor(dx: int, dy: int) -> void:
	var ns: Array[Dictionary] = nodes()
	if ns.is_empty():
		return
	var here: Dictionary = current_node()
	if here.is_empty():
		cur = ns[0]["id"]
		_refresh()
		return
	var c0: Vector2 = (here["rect"] as Rect2).get_center()
	var dir: Vector2 = Vector2(float(dx), float(dy))
	var best: float = INF
	var pick: StringName = &""
	for n: Dictionary in ns:
		if n["id"] == here["id"]:
			continue
		var d: Vector2 = (n["rect"] as Rect2).get_center() - c0
		var along: float = d.dot(dir)
		if along < 2.0:
			continue
		var side: float = absf(d.x) if dy != 0 else absf(d.y)
		var score: float = along + side * 2.5
		if score < best:
			best = score
			pick = n["id"]
	if pick == &"" and dy != 0:  # wrap: the node furthest the other way, in the same column
		var far: float = -INF
		for n2: Dictionary in ns:
			var d2: Vector2 = (n2["rect"] as Rect2).get_center() - c0
			var s2: float = -d2.dot(dir) - absf(d2.x) * 2.5
			if n2["id"] != here["id"] and s2 > far:
				far = s2
				pick = n2["id"]
	if pick != &"":
		select(pick)  # (select keeps the panel's last item for the upgrade button)
		SoundCues.play_id(get_tree(), &"menu_move")  # Run 09 C5: keys and pad only (a hover does not tick)
		_refresh()


# ------------------------------------------------------------------ layout (for the click tests too)
func tab_rect(i: int) -> Rect2:
	var ids: Array[StringName] = page_ids()
	var x: float = 150.0
	for j: int in ids.size():
		var w: float = TreeLook.text_width(TreeLook.body(), TreePages.tab_label(ids[j]), TreeLook.BODY_SIZE) + 16.0
		if j == i:
			return Rect2(x, TAB_Y, w, TAB_H)
		x += w + 4.0
	return Rect2()


func tab_at(p: Vector2) -> int:
	for i: int in page_ids().size():
		if tab_rect(i).has_point(p):
			return i
	return -1


## The id of the node whose plate holds `p` (a little slack round it), &"" when none.
func node_at(p: Vector2) -> StringName:
	for n: Dictionary in nodes():
		if (n["rect"] as Rect2).grow(2.0).has_point(p):
			return n["id"]
	return &""


func tier_button_rect(dir: int) -> Rect2:
	return Rect2(Vector2(304.0 + (22.0 if dir > 0 else 0.0), 58.0), TIER_BTN)  # Run 10 C3 (lead b3): in the tier strip, right of the path names, only in test mode


## The status line of a skill tree node (the info box shows it under the node's words).
func status_text(n: Dictionary, st: StringName) -> String:
	if n.get("kind", &"") == &"snode":  # Run 10 C3: the skill nodes say what one click does
		var sid: StringName = n["sid"]
		match SkillNodes.state(sid):
			&"equipped":
				return "EQUIPPED: SKILL KEY" if n.get("snode_kind", &"") == &"skill" else "EQUIPPED: RIGHT CLICK  (WHEEL CYCLES)"
			&"owned":
				return "YOURS: CLICK TO EQUIP" if n.get("snode_kind", &"") in [&"special", &"skill"] else "YOURS: ALWAYS ON"
			&"can_buy":
				return "CLICK TO BUY  " + TreePages.cost_text(n, hero)
		return SkillNodes.why_locked(sid)
	match st:
		&"owned":
			return "WORN" if TreePages.is_worn(n) else ("SWITCHED ON" if n["kind"] == &"skill" else "YOURS")
		&"ready":
			match n["kind"]:
				&"tier":
					return "COST  " + TreePages.cost_text(n, hero)
				&"skill":
					return "SWITCHED OFF  (CLICK TO SWITCH ON)"
				_:
					return "CLICK TO EQUIP"
		&"short":
			return "COST  " + TreePages.cost_text(n, hero) + "   (YOU HAVE %d)" % Loadout.ichor
		&"other":
			return "THE OTHER PATH  (CLICK TO SWITCH, FREE)"
		&"locked":
			return TreePages.needs_text(n, hero)
	return ""


func status_colour(n: Dictionary, st: StringName) -> Color:
	match st:
		&"owned":
			return TreeLook.CANDLE
		&"ready":
			return TreeLook.SOFT if n["kind"] == &"skill" else TreeLook.GOLD
		&"short":
			return TreeLook.WARN.lightened(0.25)
		&"other":
			return TreeLook.BROWN.lightened(0.45)
	return TreeLook.DIM


## Run 13 E: the first-time guide: the screen dimmed by an ordered dither (no translucency), the part being explained left clear in a ring, one card of plain words.
class _Guide extends Control:
	var screen: SkillTreeScreen

	func _draw() -> void:
		if screen == null or screen.guide_step < 0:
			return
		var row: Array = SkillTreeScreen.GUIDE[screen.guide_step]
		var clear: Rect2 = row[0] as Rect2
		for y: int in 360:
			var x0: int = y % 2
			var x: int = x0
			while x < 640:
				if not clear.has_point(Vector2(x, y)):
					draw_rect(Rect2(x, y, 1, 1), UiStyle.INK)
				x += 2
		UiStyle.select_ring(self, clear, UiStyle.GOLD_HI)
		var at: Vector2 = row[3] as Vector2
		var card: Rect2 = Rect2(at, SkillTreeScreen.GUIDE_CARD)
		GearPanel.nine(self, GearPanel.kit("panel_dark_9s"), card, 8)
		UiStyle.text(self, at + Vector2(10.0, 9.0), String(row[1]), UiStyle.GOLD)
		UiStyle.text(self, at + Vector2(card.size.x - 34.0, 9.0), "%d / %d" % [screen.guide_step + 1, SkillTreeScreen.GUIDE.size()], TreeLook.DIM, false)
		var y2: float = at.y + 22.0
		for part: String in UiStyle.wrap(String(row[2]), card.size.x - 20.0):
			UiStyle.text(self, Vector2(at.x + 10.0, y2), part, UiStyle.CREAM, false)
			y2 += float(UiStyle.LINE)
		UiStyle.text(self, at + Vector2(10.0, card.size.y - 17.0), "ENTER OR CLICK: NEXT", TreeLook.SOFT, false)
		UiStyle.button(self, screen.guide_skip_rect(), "ESC SKIP", false)


class _Face extends Control:
	var screen: SkillTreeScreen

	func _draw() -> void:
		if screen == null or not screen.is_open:
			return
		var body: Font = TreeLook.body()
		var bs: int = TreeLook.BODY_SIZE
		var pulse: bool = (Engine.get_process_frames() / 30) % 2 == 0
		draw_texture(TreeLook.parchment(), Vector2.ZERO)
		TreeLook.page_frame(self)
		_header(body, bs)
		var ns: Array[Dictionary] = screen.tree_nodes()
		_links(ns)
		_r10_links(ns)
		for n: Dictionary in ns:
			if n["kind"] == &"snode" or bool(n.get("r10_plate", false)):
				_snode_plate(n, body, bs, pulse)
				continue
			if bool(n.get("pip", false)):
				_pip(n, body, bs, pulse)
				continue
			var st: StringName = TreePages.state(n, screen.hero)
			var r: Rect2 = n["rect"]
			var worn: bool = TreePages.is_worn(n)
			TreeLook.plate(self, r, st, n["id"] == screen.cur, worn, pulse)
			var label: String = String(n["plate"])
			var tx: float = r.position.x + (13.0 if st == &"owned" else 8.0)
			var room: float = r.size.x - (tx - r.position.x) - (14.0 if worn else 5.0)
			while label.length() > 3 and TreeLook.text_width(body, label, bs) > room:
				label = label.substr(0, label.length() - 1)
			var col: Color = TreeLook.CREAM
			match st:
				&"locked":
					col = TreeLook.DIM
				&"other":
					col = TreeLook.BROWN.lightened(0.35)
				&"short":
					col = TreeLook.SOFT
			if n["id"] == screen.cur:
				col = TreeLook.INK  # Run 09 C3: the cursor plate is the bright hover face
			var base_y: float = r.position.y + (16.0 if r.size.y >= 24.0 else r.size.y - 5.0)
			draw_string(body, Vector2(tx, base_y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, bs, col)
		_captions(body, bs)
		_forms(pulse)
		_info(body, bs)
		_footer(body, bs)

	## Run 10 C3 (lead, b2 critic): a skill node at a glance. Its plate says the state (gold = yours, plain = you can buy it, dark = locked),
	## its 12 px icon says what it is, its right end says what a click does: the price (gold when you can pay, red when you cannot), a
	## padlock (buy the one it hangs from first), or the EQUIPPED badge (the one equipped mark of the whole Grimoire).
	func _snode_plate(n: Dictionary, _body: Font, _bs: int, pulse: bool) -> void:
		var st: StringName = TreePages.state(n, screen.hero)
		var r: Rect2 = n["rect"]
		var sel: bool = n["id"] == screen.cur
		var chip: String = ""
		if n["kind"] == &"dash" and st == &"ready":  # Run 13 E (critic b1: Keen Edge, Blink, Hook were bright with no price, so their state was unknown)
			st = &"owned"  # a dash mode you have: yours (gold edge); the one in use carries the badge
		elif n["kind"] == &"skill" and st == &"ready":
			chip = "OFF"  # a passive or relic you can switch on for free
		_calm_plate(r, st, sel, pulse, 4)
		var ic: Texture2D = n["icon_tex"] as Texture2D if n.get("icon_tex") is Texture2D else UiStyle.tex(String(n.get("icon", "")))  # Run 13 E: a gear plate brings its item icon
		if ic != null:
			draw_texture(ic, Vector2(r.position.x + 3.0, r.position.y + floorf((r.size.y - float(ic.get_height())) * 0.5)))
		var right: float = r.end.x - 4.0
		var ty: float = r.position.y + floorf((r.size.y - float(UiStyle.BODY_CAP)) * 0.5)
		if TreePages.is_worn(n):
			UiStyle.badge_equipped(self, Vector2(r.end.x - 2.0, r.position.y + 2.0))
			right -= 9.0
		elif chip != "":
			var cw: float = float(UiStyle.width(chip))
			draw_rect(Rect2(right - cw - 2.0, r.position.y + 3.0, cw + 4.0, r.size.y - 6.0), TreeLook.INK)
			UiStyle.text(self, Vector2(right - cw, ty), chip, TreeLook.SOFT, false)
			right -= cw + 5.0
		elif (st == &"ready" or st == &"short") and n["kind"] in [&"snode", &"gitem"]:
			var price: String = "FREE" if Loadout.test_mode else str(int(n["cost"]))
			var ic2: Texture2D = GearPanel.kit("ichor_icon")
			var pw: float = float(UiStyle.width(price)) + (float(ic2.get_width()) + 1.0 if ic2 != null and not Loadout.test_mode else 0.0)
			var at: Vector2 = Vector2(right - pw, ty)
			draw_rect(Rect2(at.x - 2.0, r.position.y + 3.0, pw + 4.0, r.size.y - 6.0), TreeLook.INK)  # lead b3: an ink chip, so the price reads on any plate (the pale cursor plate too)
			if Loadout.test_mode:
				UiStyle.text(self, at, price, UiStyle.GOLD_HI)
			else:
				UiStyle.price(self, at, int(n["cost"]), st == &"ready")
			right -= pw + 3.0
		elif st == &"locked":
			var pl: Texture2D = UiStyle.hud("padlock")
			var px: float = right - 7.0
			var py: float = r.position.y + floorf((r.size.y - 8.0) * 0.5)
			if pl != null:
				draw_texture(pl, Vector2(px, py))
			else:
				draw_rect(Rect2(px + 1.0, py, 5.0, 1.0), TreeLook.DIM)
				draw_rect(Rect2(px + 1.0, py, 1.0, 3.0), TreeLook.DIM)
				draw_rect(Rect2(px + 5.0, py, 1.0, 3.0), TreeLook.DIM)
				draw_rect(Rect2(px, py + 3.0, 7.0, 5.0), TreeLook.DIM)
			right -= 10.0
		var tx: float = r.position.x + (float(ic.get_width()) + 6.0 if ic != null else 6.0)
		var el: StringName = n.get("element", &"")
		if el != &"":  # Run 12 D: the element's colour on its row
			var ramp: Array[Color] = PaperDoll.ramp(String(Aura.ELEMENT_RAMP.get(el, "ichor")))
			var sw: Rect2 = Rect2(r.position.x + 3.0, r.position.y + floorf((r.size.y - 7.0) * 0.5), 7.0, 7.0)
			draw_rect(sw, TreeLook.INK)
			draw_rect(sw.grow(-1.0), ramp[ramp.size() - 2])
			tx = r.position.x + 12.0
		var label: String = String(n["plate"])
		while label.length() > 3 and float(UiStyle.width(label)) > right - tx:
			label = label.substr(0, label.length() - 1)
		var col: Color = TreeLook.CREAM
		if st == &"locked":
			col = TreeLook.DIM
		elif st == &"short":
			col = TreeLook.SOFT
		if sel:
			col = TreeLook.INK
		UiStyle.text(self, Vector2(tx, ty), label, col, not sel)

	## Lead b4: owned is CALM (the dark plate with a gold edge), can-buy is the bright one, the cursor the brightest; locked is the dark
	## plate with no edge (and a padlock / dim text).
	func _calm_plate(r: Rect2, st: StringName, sel: bool, pulse: bool, m: int) -> void:
		var part: String = "button_disabled_9s"
		if st == &"ready" or st == &"short":
			part = "button_normal_9s"
		if sel:
			part = "button_hover_9s"
		GearPanel.nine(self, GearPanel.kit(part), r, m)
		if st == &"owned" and not sel:
			var g: Color = TreeLook.GOLD
			draw_rect(Rect2(r.position.x + 1.0, r.position.y + 1.0, r.size.x - 2.0, 1.0), g)
			draw_rect(Rect2(r.position.x + 1.0, r.end.y - 2.0, r.size.x - 2.0, 1.0), g)
			draw_rect(Rect2(r.position.x + 1.0, r.position.y + 1.0, 1.0, r.size.y - 2.0), g)
			draw_rect(Rect2(r.end.x - 2.0, r.position.y + 1.0, 1.0, r.size.y - 2.0), g)
		if st == &"ready" and pulse and not sel:  # Run 13 E (critic b1): cream, so a gold edge stays the one mark of "yours"
			draw_rect(Rect2(r.position.x + 2.0, r.position.y + 2.0, r.size.x - 4.0, 1.0), TreeLook.CREAM)

	## A tier pip: its number on a small plate in the tier strip (gold = taken, plain = next to take, dark = later / the other path).
	func _pip(n: Dictionary, _body: Font, _bs: int, pulse: bool) -> void:
		var st: StringName = TreePages.state(n, screen.hero)
		var r: Rect2 = n["rect"]
		var sel: bool = n["id"] == screen.cur
		_calm_plate(r, st, sel, pulse, 3)
		var s: String = String(n["plate"])
		var col: Color = TreeLook.INK if sel else (TreeLook.DIM if st == &"locked" or st == &"other" else TreeLook.CREAM)
		UiStyle.text(self, Vector2(r.position.x + floorf((r.size.x - float(UiStyle.width(s))) * 0.5), r.position.y + floorf((r.size.y - float(UiStyle.BODY_CAP)) * 0.5)), s, col, false)

	## The prerequisite lines of the Run 10 layout: a skill that needs a special hangs off it (a line from the special's right edge into
	## the skill's left edge; several skills of one special share a spine), gold once the skill is yours. And the tier strip's thread.
	func _r10_links(ns: Array[Dictionary]) -> void:
		var by_id: Dictionary = {}
		for n: Dictionary in ns:
			by_id[n["id"]] = n
		for n: Dictionary in ns:
			var par: StringName = n.get("parent", &"")
			if par == &"" or not by_id.has(par):
				continue
			var a: Rect2 = (by_id[par] as Dictionary)["rect"]
			var b: Rect2 = n["rect"]
			var col: Color = TreeLook.GOLD if (SkillNodes.is_owned(n["sid"]) and TreePages.state(by_id[par] as Dictionary, screen.hero) == &"owned") else TreeLook.IRON_LIGHT
			var spine: float = b.position.x - 9.0
			var ay: float = floorf(a.get_center().y)
			var by: float = floorf(b.get_center().y)
			draw_rect(Rect2(a.end.x, ay - 1.0, spine - a.end.x + 1.0, 3.0), TreeLook.INK)
			draw_rect(Rect2(spine - 1.0, minf(ay, by) - 1.0, 3.0, absf(by - ay) + 3.0), TreeLook.INK)
			draw_rect(Rect2(spine, by - 1.0, b.position.x - spine, 3.0), TreeLook.INK)
			draw_rect(Rect2(a.end.x, ay, spine - a.end.x + 1.0, 1.0), col)
			draw_rect(Rect2(spine, minf(ay, by), 1.0, absf(by - ay) + 1.0), col)
			draw_rect(Rect2(spine, by, b.position.x - spine, 1.0), col)
		var pips: Array[Rect2] = []
		for n2: Dictionary in ns:
			if bool(n2.get("pip", false)):
				pips.append(n2["rect"] as Rect2)
		for ra: Rect2 in pips:
			for rb: Rect2 in pips:
				if absf(rb.position.x - ra.end.x - (TreePages.PIP_DX - TreePages.PIP.x)) < 0.5 and absf(rb.get_center().y - ra.get_center().y) <= 8.5:
					var y0: float = floorf(ra.get_center().y)
					var y1: float = floorf(rb.get_center().y)
					draw_rect(Rect2(ra.end.x, y0, 2.0, 1.0), TreeLook.IRON_LIGHT)
					draw_rect(Rect2(ra.end.x + 1.0, minf(y0, y1), 1.0, absf(y1 - y0) + 1.0), TreeLook.IRON_LIGHT)
					draw_rect(Rect2(ra.end.x + 1.0, y1, 2.0, 1.0), TreeLook.IRON_LIGHT)

	func _header(body: Font, bs: int) -> void:
		var title: Font = TreeLook.title()
		draw_string(title, Vector2(18.0, 29.0), "Grimoire", HORIZONTAL_ALIGNMENT_LEFT, -1, TreeLook.TITLE_SIZE, TreeLook.GOLD)
		draw_string(body, Vector2(132.0, 26.0), "Q", HORIZONTAL_ALIGNMENT_LEFT, -1, bs, TreeLook.DIM)
		var ids: Array[StringName] = screen.page_ids()
		for i: int in ids.size():
			var r: Rect2 = screen.tab_rect(i)
			var on: bool = ids[i] == screen.page
			GearPanel.nine(self, GearPanel.kit("tab_open" if on else "tab_closed"), r, 4)  # Run 09 C2: book tabs
			draw_string(body, Vector2(r.position.x + 8.0, r.position.y + (13.0 if on else 14.0)), TreePages.tab_label(ids[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, bs,
				TreeLook.INK if on else (TreeLook.CREAM if i == screen.hover_tab else TreeLook.SOFT))
		var last: Rect2 = screen.tab_rect(ids.size() - 1)
		draw_string(body, Vector2(last.end.x + 8.0, 26.0), "E", HORIZONTAL_ALIGNMENT_LEFT, -1, bs, TreeLook.DIM)
		# the purse, top right
		var purse: String = GrimoireToggles.purse_text()  # Run 12 D: TEST MODE / UNLIMITED ICHOR / n ICHOR
		var pw: float = TreeLook.text_width(body, purse, bs)
		var px: float = 622.0 - pw
		draw_texture(GearPanel.kit("ichor_icon"), Vector2(px - 11.0, 18.0))  # Run 09 C2: the Ichor drop
		draw_string(body, Vector2(px, 26.0), purse, HORIZONTAL_ALIGNMENT_LEFT, -1, bs, TreeLook.WARN.lightened(0.2) if Loadout.test_mode else TreeLook.CANDLE)

	func _links(ns: Array[Dictionary]) -> void:
		var by_id: Dictionary = {}
		for n: Dictionary in ns:
			by_id[n["id"]] = n
		for n: Dictionary in ns:
			var link: StringName = n["link"]
			if link == &"" or not by_id.has(link):
				continue
			var a: Rect2 = (by_id[link] as Dictionary)["rect"]
			var b: Rect2 = n["rect"]
			var lit: bool = TreePages.state(n, screen.hero) == &"owned"
			var col: Color = TreeLook.GOLD if lit else TreeLook.IRON_LIGHT
			var ax: float = a.get_center().x
			var bx: float = b.get_center().x
			var y0: float = a.end.y + 1.0
			var y1: float = b.position.y - 1.0
			var ym: float = floorf((y0 + y1) * 0.5)
			draw_rect(Rect2(ax - 1.0, y0, 2.0, ym - y0 + 1.0), TreeLook.INK)
			draw_rect(Rect2(minf(ax, bx) - 1.0, ym, absf(bx - ax) + 2.0, 2.0), TreeLook.INK)
			draw_rect(Rect2(bx - 1.0, ym, 2.0, y1 - ym + 1.0), TreeLook.INK)
			draw_rect(Rect2(ax - 0.0, y0, 1.0, ym - y0 + 1.0), col)
			draw_rect(Rect2(minf(ax, bx), ym, absf(bx - ax) + 1.0, 1.0), col)
			draw_rect(Rect2(bx, ym, 1.0, y1 - ym + 1.0), col)

	func _captions(body: Font, bs: int) -> void:
		var small: Font = TreeLook.small()
		if screen.page == TreePages.ARMS_PAGE:  # Run 12 D
			var names: Array[String] = ["Sword", "Magic", "Bow"]
			for c: int in 3:
				draw_string(small, Vector2(GearPanel.ARMS_X0 + float(c) * GearPanel.ARMS_DX, 50.0), names[c], HORIZONTAL_ALIGNMENT_LEFT, -1, TreeLook.SMALL_SIZE, TreeLook.GOLD)
			draw_string(small, Vector2(18.0, TreePages.ARMS_SKILL_Y - 5.0), "Skill key", HORIZONTAL_ALIGNMENT_LEFT, -1, TreeLook.SMALL_SIZE, TreeLook.SOFT)
			UiStyle.text(self, Vector2(18.0, 134.0), "ABOVE: A SHAPE FOR EACH WEAPON. IT CHANGES HOW IT FEELS", TreeLook.CANDLE, false)  # Run 13 E: what each block is for, in words
			UiStyle.text(self, Vector2(112.0, TreePages.ARMS_SKILL_Y - 13.0), "PRESS G. PICK ONE PER WEAPON", TreeLook.CANDLE, false)
			return
		if screen.page != TreePages.GEAR_PAGE:
			_captions_r10(small)
			return
		draw_string(small, Vector2(18.0, 52.0), "Trinkets", HORIZONTAL_ALIGNMENT_LEFT, -1, TreeLook.SMALL_SIZE, TreeLook.SOFT)  # Run 13 E: one list, the same slots as the panel on the right
		UiStyle.text(self, Vector2(98.0, 42.0), "UP TO THREE: THEY FILL TRINKET 1-3", TreeLook.CANDLE, false)
		var by: float = TreePages.boots_caption_y(screen.tree_nodes())
		if by > 0.0:
			draw_string(small, Vector2(18.0, by), "Boots", HORIZONTAL_ALIGNMENT_LEFT, -1, TreeLook.SMALL_SIZE, TreeLook.SOFT)
		UiStyle.text(self, Vector2(230.0, 70.0), "GOLD EDGE = YOURS", TreeLook.SOFT, false)
		UiStyle.text(self, Vector2(230.0, 82.0), "BADGE = WORN NOW", TreeLook.SOFT, false)
		UiStyle.text(self, Vector2(230.0, 94.0), "PRICE = FOR SALE", TreeLook.SOFT, false)
		UiStyle.text(self, Vector2(230.0, 112.0), "CLICK: WEAR,", TreeLook.SOFT, false)
		UiStyle.text(self, Vector2(230.0, 124.0), "TAKE OFF OR BUY", TreeLook.SOFT, false)

	## Run 10 C3: the captions of the compact layout (tier strip, then the two skill columns; MOVE: relics, dash, skills).
	func _captions_r10(small: Font) -> void:
		var ss: int = TreeLook.SMALL_SIZE
		if screen.page == TreePages.MOVE_PAGE:
			draw_string(small, Vector2(18.0, 47.0), "Relics", HORIZONTAL_ALIGNMENT_LEFT, -1, ss, TreeLook.SOFT)
			draw_string(small, Vector2(18.0, 52.0 + 4.0 * TreePages.R10_DY + 17.0), "Dash", HORIZONTAL_ALIGNMENT_LEFT, -1, ss, TreeLook.SOFT)
			draw_string(small, Vector2(TreePages.R10_RIGHT.position.x, 47.0), "Skills", HORIZONTAL_ALIGNMENT_LEFT, -1, ss, TreeLook.SOFT)
			return
		var w: StringName = screen.page
		var tr: int = TreePages.tier(w)
		draw_string(small, Vector2(18.0, 46.0), "Tiers", HORIZONTAL_ALIGNMENT_LEFT, -1, ss, TreeLook.SOFT)
		UiStyle.text(self, Vector2(74.0, 38.0), "%d OF 8   %s" % [tr, WeaponTiers.tier_name(w, tr).to_upper()], TreeLook.CANDLE)
		var chosen: StringName = TreePages.chosen_path(w)
		for p: StringName in [&"a", &"b"]:
			var pr: Rect2 = TreePages.pip_rect(TreePages.MAX_TIER, p)
			UiStyle.text(self, Vector2(pr.end.x + 5.0, pr.position.y + 3.0), TreePages.path_name(w, p).to_upper(), TreeLook.GOLD if chosen == p else TreeLook.DIM)
		draw_string(small, Vector2(18.0, TreePages.R10_TOP - 5.0), "Right click", HORIZONTAL_ALIGNMENT_LEFT, -1, ss, TreeLook.SOFT)
		draw_string(small, Vector2(TreePages.R10_RIGHT.position.x, TreePages.R10_TOP - 5.0), "Skills", HORIZONTAL_ALIGNMENT_LEFT, -1, ss, TreeLook.SOFT)
		for n: Dictionary in screen.tree_nodes():
			if n["kind"] == &"skill":
				draw_string(small, Vector2(18.0, (n["rect"] as Rect2).position.y - 5.0), "Passive", HORIZONTAL_ALIGNMENT_LEFT, -1, ss, TreeLook.SOFT)

	func _info(body: Font, bs: int) -> void:  # Run 09 C3: the equipment panel and the shared info box (GearPanel)
		GearPanel.draw(self, screen, body, bs)
		GearPanel.draw_info(self, screen, screen.current_node(), body, bs)
		if screen._note_f > 0:
			var nw: float = TreeLook.text_width(body, screen._note, bs)
			draw_string(body, Vector2(GearPanel.INFO.end.x - 8.0 - nw, GearPanel.INFO.end.y - 7.0), screen._note, HORIZONTAL_ALIGNMENT_LEFT, -1, bs, TreeLook.CANDLE)

	## Run 12 D: the arms row: each form a plate with its icon and name; gold edge = in hand, a price while it is for sale.
	func _forms(pulse: bool) -> void:
		var ns: Array[Dictionary] = screen.form_nodes()
		if ns.is_empty():
			return
		for n: Dictionary in ns:
			var r: Rect2 = n["rect"]
			var sel: bool = n["id"] == screen.cur
			var base: bool = n["kind"] == &"gform_base"
			var id: StringName = n.get("item", &"")
			var owned: bool = base or Inventory.owns(id)
			var worn: bool = (Inventory.form_of(n["weapon"]) == &"") if base else Inventory.wears(id)
			var st: StringName = &"owned" if worn else (&"ready" if owned or Inventory.can_afford(int(Inventory.item(id).get("ichor_cost", 0))) else &"short")
			_calm_plate(r, st, sel, pulse, 3)
			var x: float = r.position.x + 3.0
			var ty: float = r.position.y + floorf((r.size.y - float(UiStyle.BODY_CAP)) * 0.5)
			var right: float = r.end.x - 3.0
			if not owned:
				var price: String = "FREE" if Loadout.test_mode else str(int(Inventory.item(id).get("ichor_cost", 0)))
				var pw: float = float(UiStyle.width(price))
				draw_rect(Rect2(right - pw - 2.0, r.position.y + 2.0, pw + 4.0, r.size.y - 4.0), TreeLook.INK)
				UiStyle.text(self, Vector2(right - pw, ty), price, UiStyle.GOLD_HI if st == &"ready" else TreeLook.WARN, false)
				right -= pw + 5.0
			var label: String = String(n["plate"])
			while label.length() > 3 and float(UiStyle.width(label)) > right - x:
				label = label.substr(0, label.length() - 1)
			UiStyle.text(self, Vector2(x + 1.0, ty), label, TreeLook.INK if sel else (TreeLook.DIM if st == &"locked" else TreeLook.CREAM), not sel)

	## Run 12 D: a test switch: the iron plate (hover: the bright one), a 7 px check box (gold and filled when ON), its words.
	func _toggle(r: Rect2, label: String, on: bool, hot: bool) -> void:
		GearPanel.nine(self, GearPanel.kit("button_hover_9s" if hot else "button_normal_9s"), r, 4)
		var b: Rect2 = Rect2(r.position.x + 4.0, r.position.y + 3.0, 7.0, 7.0)
		draw_rect(b, TreeLook.INK)
		draw_rect(b.grow(-1.0), TreeLook.GOLD if on else TreeLook.PLATE_LOCKED)
		if on:
			draw_rect(Rect2(b.position.x + 2.0, b.position.y + 2.0, 3.0, 3.0), TreeLook.CREAM)
		var col: Color = TreeLook.INK if hot else (TreeLook.CREAM if on else TreeLook.SOFT)
		UiStyle.text(self, Vector2(r.position.x + 15.0, r.position.y + 3.0), label, col, false)

	func _footer(body: Font, bs: int) -> void:
		# Run 10 lane D (lead, critic b2): the footer in the one body font, inside the frame (the note used to sit on the frame line)
		var x: float = 18.0  # Run 13 E (critic b1: "red and yellow prices are never explained"): the legend, then the keys
		for part: Array in [["YELLOW", UiStyle.GOLD_HI], [": CAN BUY  ", TreeLook.DIM], ["RED", UiStyle.WARN], [": NEED MORE ICHOR  H HELP", TreeLook.DIM]]:
			UiStyle.text(self, Vector2(x, 343.0), String(part[0]), part[1] as Color, false)
			x += float(UiStyle.width(String(part[0])))
		if Loadout.test_mode:  # Run 11 D: the UNLOCK ALL button replaces the old "UNLOCK ALL ON (F2 SKILLS)" note
			var done: bool = Progression.all_skills_owned()
			UiStyle.button(self, screen.unlock_all_rect(), "ALL OWNED" if done else "OWN ALL SKILLS", screen.hover_unlock and not done, false, not done)
		for t: StringName in SkillTreeScreen.TOGGLES:  # Run 12 D: the two test switches
			_toggle(screen.toggle_rect(t), String(SkillTreeScreen.TOGGLE_LABEL[t]), screen.toggle_on(t), screen.hover_toggle == t)
		if Loadout.test_mode and screen.page in TreePages.WEAPON_PAGES:  # the tier slider
			UiStyle.text(self, Vector2(300.0, 46.0), "TEST", TreeLook.WARN.lightened(0.2))
			for d: int in [-1, 1]:
				var r: Rect2 = screen.tier_button_rect(d)
				TreeLook.frame(self, r)
				draw_rect(r.grow(-3.0), TreeLook.PLATE_READY)
				draw_string(body, Vector2(r.position.x + 4.0, r.position.y + 11.0), "<" if d < 0 else ">", HORIZONTAL_ALIGNMENT_LEFT, -1, bs, TreeLook.CREAM)


# R59F begin
var r59_path: PathPanel = null  ## Run 59 F (N17): the PATH panel over the tree (made at the first open with UI > R59 PATH ON)
# R59F end
