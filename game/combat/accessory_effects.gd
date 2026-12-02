class_name AccessoryEffects
extends Node
## Run 06 C1: what the loadout accessories do when something happens (the ones that are not a number in the hero's code):
##   Storm Choker (storm_choker)   a PERFECT parry releases a violet thunderclap around him: bodies near him take CLAP_DAMAGE
##   Grave Lantern (grave_lantern) a hard landing (fall speed from LANTERN_FALL_PX_S) is a ground-slam shock around his feet
##   Seraph Wings (seraph_wings)   the double jump leaves a burst of feathers (the double jump itself and the glide are in RelicSet.has)
## The rest is where it belongs: Ember Greaves in Hero's run speed (AccessorySet.speed_mult), Veil of the Hollow in Loadout.dash_mode,
## Thorn Sigil in HeroCombat._on_finisher. Effects are the old ones until lane B's sheets land (path_storm for the clap, relic_ram_shock for the
## shock, holy/feather-burst for the wings when the sheet exists). Loadout.apply_to() adds one of these under every hero.

const CLAP_RADIUS: float = 88.0
const CLAP_DAMAGE: int = 4
const LANTERN_FALL_PX_S: float = 480.0
const LANTERN_RADIUS: float = 64.0
const LANTERN_DAMAGE: int = 3
const BODY_GROUPS: Array[StringName] = [&"enemies", &"enemy", &"dummies", &"dummy"]
const FX_CLAP: Array[StringName] = [&"lightning_thunderclap", &"path_storm", &"hit_impact"]  ## the first one that exists
const FX_QUAKE: Array[StringName] = [&"impacts_ground_slam", &"relic_ram_shock", &"dust_land"]
const FX_FEATHERS: Array[StringName] = [&"holy_feather_burst"]

var hero: Hero
var claps: int = 0
var quakes: int = 0
var flaps: int = 0
var last_hits: int = 0  ## bodies the last clap or quake damaged (tests)


func setup(h: Hero) -> void:
	hero = h
	name = "AccessoryEffects"
	Events.parried.connect(_on_parried)
	Events.hero_landed.connect(_on_landed)
	Events.hero_jumped.connect(_on_jumped)


func _exit_tree() -> void:
	for pair: Array in [[Events.parried, _on_parried], [Events.hero_landed, _on_landed], [Events.hero_jumped, _on_jumped]]:
		var s: Signal = pair[0]
		if s.is_connected(pair[1]):
			s.disconnect(pair[1])


func worn(id: StringName) -> bool:
	return hero != null and hero.combat != null and hero.combat.accessories != null and hero.combat.accessories.has_accessory(id)


func _on_parried(_victim: Node, _hit: HitInfo, perfect: bool) -> void:
	if perfect and worn(&"storm_choker"):
		clap()


func _on_landed(pos: Vector2, fall_speed: float) -> void:
	if worn(&"grave_lantern") and fall_speed >= LANTERN_FALL_PX_S and hero.global_position.distance_to(pos) < 64.0:
		quake()


func _on_jumped(pos: Vector2, kind: StringName) -> void:
	if kind == &"double" and worn(&"seraph_wings") and hero.global_position.distance_to(pos) < 64.0:
		flaps += 1
		var pd: PaperDoll = (hero.visual as HeroPLVisual).paper_doll if hero.visual is HeroPLVisual else null
		if pd != null and is_instance_valid(pd) and pd.has_layer("seraph_wings"):
			return  # Run 09 B2 (GG: too many feathers): the doll's wing sheds at most 2 feathers per beat (WingFeather), no burst
		_fx(FX_FEATHERS, hero.global_position + Vector2(0.0, -24.0))


func clap() -> int:
	claps += 1
	_fx(FX_CLAP, hero.global_position + Vector2(0.0, -28.0))
	Events.camera_shake.emit(3, 8)
	last_hits = _blast(hero.global_position + Vector2(0.0, -28.0), CLAP_RADIUS, CLAP_DAMAGE)
	return last_hits


func quake() -> int:
	quakes += 1
	_fx(FX_QUAKE, hero.global_position)
	Events.camera_shake.emit(4, 10)
	last_hits = _blast(hero.global_position + Vector2(0.0, -12.0), LANTERN_RADIUS, LANTERN_DAMAGE)
	return last_hits


func _blast(centre: Vector2, radius: float, damage: int) -> int:
	var n: int = 0
	var seen: Dictionary[int, bool] = {}
	for g: StringName in BODY_GROUPS:
		for b: Node in hero.get_tree().get_nodes_in_group(g):
			var b2: Node2D = b as Node2D
			if b2 == null or b == hero or seen.has(b.get_instance_id()) or not b2.is_inside_tree():
				continue
			seen[b.get_instance_id()] = true
			if b2.global_position.distance_to(centre) > radius + 12.0:
				continue
			var h: Health = StatusEffects.health_of(b)
			if h != null and not h.is_dead():
				h.take(damage)
				n += 1
	return n


func _fx(ids: Array[StringName], at: Vector2) -> void:
	for id: StringName in ids:
		if FxSpawner.has_fx(id):
			FxSpawner.spawn_in(hero.get_tree(), id, at, hero.facing, 0.0)
			return
