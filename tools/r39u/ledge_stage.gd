extends "res://rooms/combat/combat_lab.gd"
## Run 39 lane U (item 2): the REPLAY clips' stage, a LAB COPY (never a shipped room): the combat lab's floor and blocks, cut down to ONE screen (640 x 360, so the camera never scrolls and a fixed
## crop shows the same wall in every frame), ONE ledge and ONE grapple ring. LEDGE runs off the ledge's right edge and jumps late; PULL hooks the ring on the ledge's left corner and is reeled up
## to it; the HUD clips (WELL, HEART, MAGNET) stand on its floor. Nothing here is an enemy. Used only by tools/r39u/u_clip.gd (tools/r39u/ledge_stage.tscn).
const STAGE: Rect2 = Rect2(0, 0, 640, 360)
const LEDGE: Rect2 = Rect2(300, 232, 180, 88)  ## the one ledge: its top is 88 px above the floor
const RING_AT: Vector2 = Vector2(302, 200)  ## the one grapple ring: just off the ledge's left corner, chest height for a body standing on its top


func _ready() -> void:
	super._ready()
	cam.room_rect = STAGE
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = int(STAGE.end.x)
	cam.limit_bottom = int(STAGE.end.y)
	hero.kill_y = STAGE.end.y + 64.0
	cam.reset()
	for cl: Node in find_children("*", "CanvasLayer", true, false):  # no lab legend, tuning panel or menu in a clip; the hero's own HUD stays (the HUD clips record it)
		if cl.get_parent() == hero or cl is HeroHud:
			continue
		(cl as CanvasLayer).visible = false


func _build_room() -> void:
	_block(Rect2(0, FLOOR_Y, STAGE.size.x, STAGE.size.y - FLOOR_Y), false)
	_block(Rect2(-32, 0, 32, STAGE.size.y), false)
	_block(Rect2(STAGE.size.x, 0, 32, STAGE.size.y), false)
	_block(LEDGE, false)
	var ring: GrappleRing = GrappleRing.new()
	ring.name = "Ring"
	ring.position = RING_AT
	add_child(ring)


func _build_targets() -> void:  # no dummies, no turret: the clips show the power and nothing else
	pass
