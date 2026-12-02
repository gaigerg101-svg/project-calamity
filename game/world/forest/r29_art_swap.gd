class_name R29ArtSwap
extends Node
## Run 29 W (F2 WORLD > R29 FOREST PROPS, OFF until judged): placed in a story space's scene (rooms/story/spaces/road.tscn), it swaps the
## space's pictures for their Run 29 twins (<name>_r29.png: the props recoloured to the painting's light, the bridge's deck redrawn) once
## the space has built its Art_* sprites (deferred: a child's _ready runs before its parent's). Sprites by name: `targets`.

@export var targets: PackedStringArray = PackedStringArray(["Art_play", "DeckArt"])
var swapped: Array[String] = []  ## tests: the sprites it swapped


func _ready() -> void:
	_swap.call_deferred()


func _swap() -> void:
	if not F2Tunables.get_b(ShowcaseRoute.PROPS_ROW, true):
		return
	var root: Node = get_parent()
	if root == null:
		return
	for n: String in targets:
		var sp: Sprite2D = root.find_child(n, true, false) as Sprite2D
		if sp == null or sp.texture == null:
			continue
		var p: String = sp.texture.resource_path
		var alt: String = p.get_basename() + "_r29.png"
		if p != "" and not p.get_basename().ends_with("_r29") and ResourceLoader.exists(alt):
			sp.texture = load(alt) as Texture2D
			swapped.append(n)
