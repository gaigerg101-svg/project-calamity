class_name DesireAirVisual
extends Node2D
## What Desire gains for phase 2 (Run 03 B2): small gold wings (pixelfx holy/resurrection's wings, recoloured and cut small: world_desire_wings_open
## unfolds, world_desire_wings_flap beats slowly) behind her body, and the halo made whole (holy/halo, world_desire_halo) over the broken one
## for a moment. Positions follow her drawing's sockets each tick (whole pixels). No scale, no rotation, no translucency.

const WINGS_OPEN: StringName = &"world_desire_wings_open"
const WINGS_FLAP: StringName = &"world_desire_wings_flap"
const HALO: StringName = &"world_desire_halo"
const WING_OFFSET: Vector2 = Vector2(0.0, 2.0)  ## from the chest socket to the wings' origin (between the shoulder blades)
const HALO_OFFSET: Vector2 = Vector2(1.0, 51.0)  ## from the halo socket to the halo effect's origin (the ring sits 51 px above it)

var visual: DesireVisual = null
var wings: AnimatedSprite2D = AnimatedSprite2D.new()
var halo: AnimatedSprite2D = AnimatedSprite2D.new()
var wings_on: bool = false
var _stage: StringName = &"none"  ## open, flap
var halo_f: int = 0  ## frames the whole halo still shows


func _init() -> void:
	name = "AirVisual"


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	wings.name = "Wings"
	wings.show_behind_parent = true
	wings.visible = false
	wings.add_to_group(LightRoom.EMISSIVE_GROUP)
	wings.animation_finished.connect(_on_wings_finished)
	add_child(wings)
	halo.name = "FullHalo"
	halo.visible = false
	halo.add_to_group(LightRoom.EMISSIVE_GROUP)
	add_child(halo)
	z_index = 0


## The wings unfold (then beat for ever): call at the moment she rises.
func open_wings() -> void:
	wings_on = true
	_stage = &"open"
	var anim: StringName = FxSpawner.configure(wings, WINGS_OPEN, 1, 0.0)
	wings.visible = not DesireVisual.is_r15()  # Run 15 C: the new body has its own rag-wings; the Run 03 gold wings stay hidden on it
	if anim != &"":
		wings.play(anim)
	_follow()


func close_wings() -> void:
	wings_on = false
	_stage = &"none"
	wings.visible = false


func show_halo(frames: int) -> void:
	halo_f = frames
	var anim: StringName = FxSpawner.configure(halo, HALO, 1, 0.0)
	halo.visible = not DesireVisual.is_r15()  # Run 15 C: her halo is a broken arc now; the whole-ring effect would undo that
	if anim != &"":
		halo.play(anim)
	_follow()


func tick() -> void:
	if halo_f > 0:
		halo_f -= 1
		if halo_f == 0:
			halo.visible = false
	_follow()


func _on_wings_finished() -> void:
	if wings_on and _stage == &"open":
		_stage = &"flap"
		var anim: StringName = FxSpawner.configure(wings, WINGS_FLAP, 1, 0.0)
		if anim != &"":
			wings.play(anim)


func _follow() -> void:
	if visual == null or not is_instance_valid(visual):
		return
	if wings.visible:
		wings.global_position = (visual.socket(&"chest") + WING_OFFSET).round()
	if halo.visible:
		halo.global_position = (visual.socket(&"halo") + HALO_OFFSET).round()
