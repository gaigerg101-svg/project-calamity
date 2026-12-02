class_name DamageNumbers
extends Node2D
## Run 10 lane D (contract 3): pooled damage numbers in the one UI style. One node under /World/Effects draws every live number in
## its _draw (no Label per number, nothing scaled, no tween): three DRAWN sizes picked by the hit, never a scale.
##   small  (the 8 px body font)       status ticks, 1-damage chip hits
##   medium (Alkhemikal 16)             a normal hit
##   big    (Alkhemikal 16, gold + a 2-step outline)  a heavy hit (>= BIG_AT) or a crit
## A number pops up 6 px in 6 ticks, drifts up 1 px every 3 ticks, then blinks out (alpha stays 0 / 255). Numbers that land on the
## same spot stack upward instead of overprinting (Minos Damage Numbers' spread idea, MIT, ported as an idea only).
## DamageNumber.spawn (game/enemies) forwards here while F2 MENU > R10 DAMAGE NUMBERS is ON.

const POOL: int = 32
const LIFE_F: int = 42
const BLINK_F: int = 8
const BIG_AT: int = 6
const STACK_DY: float = 11.0
const ROW: StringName = &"r10d_dmg"

var _live: Array[Dictionary] = []  ## {pos, text, col, kind, age}
var spawned: int = 0  ## tests
var merged_count: int = 0  ## tests: hits that counted up an existing number


static func on() -> bool:
	return true


static func of_tree(tree: SceneTree) -> DamageNumbers:
	var root: Node = FxSpawner.fx_root(tree)
	var n: DamageNumbers = root.get_node_or_null(^"DamageNumbers") as DamageNumbers
	if n == null:
		n = DamageNumbers.new()
		n.name = "DamageNumbers"
		n.z_index = 50
		n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var unlit: CanvasItemMaterial = CanvasItemMaterial.new()  # Run 11 lane C: a dark room never dims the numbers (Desire's hall)
		unlit.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		n.material = unlit
		root.add_child(n)
	return n


static func spawn(tree: SceneTree, at: Vector2, amount: int, color: Color = Color("fff08a"), crit: bool = false, follow: Node2D = null) -> void:
	if DamageNumber.no_digits_scene(tree):
		return  # Run 20 A (lead: an "8" still showed in the landing room): the story rule holds for every caller, HitFeedback's included
	shown_total += 1
	of_tree(tree).add(at, amount, color, crit, follow)


static var shown_total: int = 0  ## Run 22: numbers shown since launch (the walkthrough fails the Trials on any)


## Run 11 lane C (critic b1): hits on the same target closer than MERGE_F ticks apart (a beam's ticks, a multi-hit) add up in ONE number
## that counts up and pops again, instead of a pile; a number stacks at most one half row (6 px) up and steps a glyph sideways, so with its rise it
## stays within 24 px of where it started; a number given a `follow` node moves with it (Desire falling in her stagger).
const MERGE_F: int = 10
const STACK_MAX: int = 1
const STACK_DY_R11: float = 6.0  ## with the 18 px rise: never more than 24 px over the spot it started


## Run 11 lane C (FEEL_SPECS C11: "numbers never cover him"): the hero's box (feet origin, 24 x 52) grown by SAFE_PAD_PX.
const SAFE_PAD_PX: float = 10.0
const HERO_BOX: Rect2 = Rect2(-12.0, -52.0, 24.0, 52.0)
const NUM_BOX_H: float = 30.0  ## a number's glyphs (12 px) plus the most it rises (18 px)
const NUM_BOX_W: float = 24.0


## Where a number spawned at `at` may sit: the same point unless its box (glyphs + rise) would touch the hero's box (+10 px); then it
## steps sideways, away from him, until it clears his box. Whole pixels.
static func safe_point(tree: SceneTree, at: Vector2) -> Vector2:
	if tree == null:
		return at
	var hero: Node2D = tree.get_first_node_in_group(&"hero") as Node2D
	if hero == null:
		return at
	var hb: Rect2 = Rect2(hero.global_position + HERO_BOX.position, HERO_BOX.size).grow(SAFE_PAD_PX)
	var nb: Rect2 = Rect2(at.x - NUM_BOX_W * 0.5, at.y - NUM_BOX_H, NUM_BOX_W, NUM_BOX_H)
	if not hb.intersects(nb):
		return at.round()
	var side: float = 1.0 if at.x >= hero.global_position.x else -1.0
	var x: float = (hb.end.x + NUM_BOX_W * 0.5 + 1.0) if side > 0.0 else (hb.position.x - NUM_BOX_W * 0.5 - 1.0)
	return Vector2(x, at.y).round()


func add(at: Vector2, amount: int, color: Color, crit: bool = false, follow: Node2D = null) -> void:
	var r11: bool = is_inside_tree() and HitFeedback.on()
	if r11 and follow != null:
		for d: Dictionary in _live:  # the same target hit again within MERGE_F ticks: count up in place
			var w: WeakRef = d.get("follow", null) as WeakRef
			if w != null and w.get_ref() == follow and int(d["last"]) < MERGE_F and int(d["age"]) < LIFE_F - BLINK_F:
				var total: int = int(d["amount"]) + amount
				d["amount"] = total
				d["text"] = str(total)
				d["last"] = 0
				d["age"] = mini(int(d["age"]), 6)  # it pops again and lives on
				d["merged"] = int(d.get("merged", 1)) + 1
				if crit or total >= BIG_AT:
					d["kind"] = &"big"
					d["col"] = UiStyle.CREAM  # Run 13 (gold audit): gold means parry only
				elif d["kind"] == &"small" and total > 1:
					d["kind"] = &"medium"
					d["col"] = color
				merged_count += 1
				queue_redraw()
				return
	var kind: StringName = &"medium"
	if crit or amount >= BIG_AT:
		kind = &"big"
	elif amount <= 1:
		kind = &"small"
	var p: Vector2 = at.round()
	var stacked: int = 0
	for d: Dictionary in _live:  # land on a live number: go above it
		var q: Vector2 = d["pos"]
		if absf(q.x - p.x) < 14.0 and absf(q.y - (p.y - float(stacked) * STACK_DY)) < STACK_DY and int(d["age"]) < LIFE_F - BLINK_F:
			stacked += 1
	if r11:  # Run 11 (critic b1: rise at most 24 px): one half row up (6 px) and a full glyph sideways, then only sideways
		p.y -= float(mini(stacked, STACK_MAX)) * STACK_DY_R11
		if stacked > 0:
			p.x += (12.0 if stacked % 2 == 1 else -12.0) * float((stacked + 1) / 2)
	else:
		p.y -= float(mini(stacked, 4)) * STACK_DY
		if stacked > 0:  # Run 10 (critic b2): stacked numbers step sideways too, so two 3s never sit 3 px apart in one column
			p.x += (6.0 if stacked % 2 == 1 else -6.0) * float((stacked + 1) / 2)
	if r11:  # Run 11 lane C: after stacking too, never over the hero
		p = safe_point(get_tree(), p)
	if _live.size() >= POOL:
		_live.pop_front()
	# one colour per size (critic b2): small = cream, normal = yellow (the caller's colour: statuses keep theirs), big = gold, red edge
	var default_col: bool = color.is_equal_approx(Color("fff08a")) or color.is_equal_approx(Color("ffc934"))  # Run 13 (gold audit): gold callers get the default
	var col: Color = color
	if kind == &"small" and default_col:
		col = Color("b5b4d0")  # Run 13 lane D (gold audit: gold means parry only): small = steel, normal = ivory, big = ivory
	elif kind == &"big":
		col = UiStyle.CREAM
	elif default_col:
		col = UiStyle.CREAM
	var e: Dictionary = {"pos": p, "text": str(amount), "amount": amount, "col": col, "kind": kind, "age": 0, "last": 0}
	if r11 and follow != null:
		e["follow"] = weakref(follow)
		e["off"] = p - follow.global_position
	_live.append(e)
	spawned += 1
	queue_redraw()


func live_count() -> int:
	return _live.size()


func _physics_process(_delta: float) -> void:
	if _live.is_empty():
		return
	var keep: Array[Dictionary] = []
	for d: Dictionary in _live:
		d["age"] = int(d["age"]) + 1
		d["last"] = int(d.get("last", 0)) + 1
		var w: WeakRef = d.get("follow", null) as WeakRef
		if w != null:  # it rides with its target
			var n: Node2D = w.get_ref() as Node2D
			if n != null and n.is_inside_tree():
				d["pos"] = (n.global_position + (d["off"] as Vector2)).round()
		if int(d["age"]) < LIFE_F:
			keep.append(d)
	_live = keep
	queue_redraw()


## The rise for an age, in whole pixels: 1 px a tick for 6 ticks (the pop), then 1 px every 3 ticks.
static func rise(age: int) -> int:
	return mini(age, 6) + maxi(0, age - 6) / 3


func _draw() -> void:
	for d: Dictionary in _live:
		var age: int = int(d["age"])
		if age >= LIFE_F - BLINK_F and age % 4 >= 2:
			continue  # blinks out
		var s: String = String(d["text"])
		var kind: StringName = d["kind"]
		var font: Font = UiStyle.body() if kind == &"small" else UiStyle.num()
		var size: int = UiStyle.BODY_SIZE if kind == &"small" else UiStyle.NUM_SIZE
		var w: float = float(UiStyle.width(s, font, size))
		var base: Vector2 = (d["pos"] as Vector2) - global_position + Vector2(-floorf(w * 0.5), -float(rise(age)))
		if kind == &"big":  # bold (the glyphs twice, 1 px apart) inside a 1 px RED edge: the same outline weight as the others
			for o: Vector2 in [Vector2(-1, 0), Vector2(2, 0), Vector2(0, -1), Vector2(1, -1), Vector2(0, 1), Vector2(1, 1), Vector2(-1, -1), Vector2(2, -1), Vector2(-1, 1), Vector2(2, 1)]:
				draw_string(font, base + o, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, UiStyle.WARN_DARK)
			draw_string(font, base + Vector2(1, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, d["col"] as Color)
			draw_string(font, base, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, d["col"] as Color)
			continue
		UiStyle.text_outline(self, base, s, d["col"] as Color, font, size)
