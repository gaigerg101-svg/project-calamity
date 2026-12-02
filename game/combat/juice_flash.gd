class_name JuiceFlash
extends Node2D
## Run 45 W: the light behind Juice.flash(). A node in group light_sources (the room's LightRig reads light_color, light_energy, light_radius_px from it) that draws NOTHING:
## its energy starts at `peak` and eases to 0 over `life_f` physics ticks, then it frees itself. Never a full-screen flash, never sprite alpha (GG: "a light flash").

var light_color: Color = Color("fff1c8")  ## warm white by default; a caller passes a colour for a boss's own flash
var light_energy: float = 1.6
var light_radius_px: int = 96
var radius_px: int = 96
var life_f: int = 8
var peak: float = 1.6
var age: int = 0


func _ready() -> void:
	add_to_group(&"light_sources")
	process_mode = Node.PROCESS_MODE_PAUSABLE
	light_radius_px = radius_px
	light_energy = peak


func _physics_process(_delta: float) -> void:
	age += 1
	var k: float = clampf(float(age) / float(maxi(1, life_f)), 0.0, 1.0)
	light_energy = peak * (1.0 - k) * (1.0 - k)  # eases out: bright on the first tick
	if age >= life_f:
		remove_from_group(&"light_sources")
		queue_free()
