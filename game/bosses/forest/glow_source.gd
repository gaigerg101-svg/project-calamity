extends Node2D
## Run 28 B: a light source the room's LightRig reads (group light_sources: light_color, light_energy, light_radius_px). Energy 0 = no light.
## The Sapheart's slit and its sap lance carry these, so their crimson lands on the trunk, the floor and the hero (every glow has a source).

var light_color: Color = Color(1.0, 0.25, 0.5)
var light_energy: float = 0.0
var light_radius_px: int = 48


func _ready() -> void:
	add_to_group(&"light_sources")
