extends Node2D
## Run 27 T: a stand-in for lane S's spar room (rooms/story/street.tscn) until it lands, with its interface: signal spar_done(class_key) and
## signal awaken_mark(name). A dark street, the hero, Seren's two lines, then the awakening's marks and the pick: Bridge.tape["class_pick"]
## (sword | magic | bow), keys 1 / 2 / 3, or the sword after 4 s. Never shipped as the look: lane S's room replaces it by path.

signal spar_done(class_key: StringName)
signal awaken_mark(mark: StringName)

var f: int = 0
var sent: bool = false
var hero: Hero = null
var seren: Node2D = null
var _scene: StoryScene = null


func _ready() -> void:
	_scene = StoryScene.new()
	_scene.name = "Stage"
	add_child(_scene)
	_scene.build_space("street")
	hero = _scene.build_hero(_scene.spot("HeroSpot", Vector2(260.0, _scene.floor_y)), 1)
	seren = _scene.build_npc("seren", _scene.spot("SerenSpot", Vector2(380.0, _scene.floor_y)), -1)
	_scene.build_camera(Vector2(320.0, 180.0))


func _physics_process(_d: float) -> void:
	f += 1
	if f == 30:
		StoryLines.say("spar_start", seren)
	if f == 150:
		StoryLines.say("spar_stop", seren)
	if f == 260:
		awaken_mark.emit(&"hush")
	if f == 324:
		awaken_mark.emit(&"ignite")
		var e: EyeTrail = EyeTrail.of(hero)
		if e != null:
			e.ignite()
	if f == 340:
		StoryLines.say("awaken_1", hero)
	if f == 430:
		StoryLines.say("awaken_pick", hero)
		awaken_mark.emit(&"pick_open")
	if sent or f < 430:
		return
	var k: StringName = &""
	if Story.bot_class != &"":
		k = Story.bot_class
	elif Bridge.playing and Bridge.tape.has("class_pick"):
		k = StringName(str(Bridge.tape["class_pick"]))
	elif Input.is_key_pressed(KEY_1):
		k = &"sword"
	elif Input.is_key_pressed(KEY_2):
		k = &"magic"
	elif Input.is_key_pressed(KEY_3):
		k = &"bow"
	elif f >= 670:
		k = &"sword"
	if k != &"":
		sent = true
		awaken_mark.emit(&"picked")
		spar_done.emit(k)
