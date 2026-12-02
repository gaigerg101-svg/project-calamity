class_name R30BridgeSwap
extends Node
## Run 30 lane A (GG note 17): in rooms/story/spaces/road.tscn, points the bridge's DeckArt at the hand-redrawn deck
## (art/arenas/road/deck_r30.png: anchor posts only, one sagging hand rope, single boards, the rotten span at the break, a rock face under
## the near anchor, the gorge's mist bands) when F2 WORLD > R30 BRIDGE is ON. OFF = Run 29 (deck.png / its R29 twin).
## Runs after R29ArtSwap (deferred twice), so it wins over the R29 swap.

const ROW: StringName = &"r30_bridge"
const ART: String = "res://art/arenas/road/deck_r30.png"

var swapped: bool = false


static func register_f2() -> void:
	F2Tunables.add_toggle("WORLD", ROW, "R30 BRIDGE", "ON (Run 30 A, GG note 17): the old rope bridge redrawn (anchor posts, a sagging rope, single boards, the rotten span at the break, the gorge's mist under it). OFF = Run 29's deck", true)


func _ready() -> void:
	_later.call_deferred()


func _later() -> void:
	_swap.call_deferred()


func _swap() -> void:
	if not F2Tunables.get_b(ROW, true) or not ResourceLoader.exists(ART):
		return
	var deck: Sprite2D = get_parent().find_child("DeckArt", true, false) as Sprite2D if get_parent() != null else null
	if deck == null:
		return
	deck.texture = load(ART) as Texture2D
	swapped = true
