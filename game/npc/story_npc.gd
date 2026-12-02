class_name StoryNpc
extends Node2D
## Run 27 lane S: a story person in a cutscene (Seren at home, on the cliff and in the endings; Corvin at home). Feet at the origin.
## play(clip) shows a clip of its drawings (assets/npc/<npc_id>/); say_at() is where its lines stand (global, over the head); face(dir).
## Until the drawings exist it wears a stand-in (stand_in_id's enemy drawings, darkened) with the same clip names mapped (CLIP_MAP).

signal clip_finished(clip: StringName)

@export var npc_id: StringName = &"seren"
@export var stand_in_id: StringName = &"gilt_duelist"
@export var stand_in_tint: Color = Color(0.42, 0.42, 0.48)
@export var head_px: float = 54.0  ## say_at() stands this far over the feet

## story clip -> the stand-in's clip (and its drawing, -1 = play it)
const CLIP_MAP: Dictionary = {
	&"idle": [&"idle", -1], &"talk": [&"idle", -1], &"walk": [&"walk", -1], &"run": [&"walk", -1], &"stance": [&"thrust", 0],
	&"strike": [&"thrust", -1], &"thrust": [&"thrust", -1], &"block": [&"thrust", 1], &"hurt": [&"hurt", -1], &"kneel": [&"hurt", -1],
	&"offer_hand": [&"idle", 0], &"sit": [&"hurt", -1], &"step_back": [&"walk", -1], &"breathe": [&"idle", -1],
}

var art: EnemyArt = null
var stand_in: bool = false
var sprite: Sprite2D = Sprite2D.new()
var clip: StringName = &"idle"
var clip_t: int = 0
var facing: int = 1
var _src_clip: StringName = &"idle"
var _src_frame: int = -1
var _ended: bool = false
var shown: Dictionary = {}  ## "clip:index" -> true, every drawing shown (tests)


func _ready() -> void:
	art = NpcArt.get_for(npc_id)
	if art == null:
		art = EnemyArt.get_for(stand_in_id, Color.WHITE)
		stand_in = true
		sprite.modulate = stand_in_tint
	sprite.name = "Body"
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)
	play(clip)


func has_clip(c: StringName) -> bool:
	if stand_in:
		return CLIP_MAP.has(c)
	return art != null and art.has_clip(c)


func play(c: StringName) -> void:
	clip = c
	clip_t = 0
	_ended = false
	if stand_in:
		var m: Array = CLIP_MAP.get(c, [&"idle", -1]) as Array
		_src_clip = m[0] as StringName
		_src_frame = int(m[1])
	else:
		_src_clip = c if art != null and art.has_clip(c) else &"idle"
		_src_frame = -1
	_draw_now()


func face(dir: int) -> void:
	facing = 1 if dir >= 0 else -1
	_draw_now()


func say_at() -> Vector2:
	return global_position + Vector2(0.0, -head_px)


func _physics_process(_delta: float) -> void:
	clip_t += 1
	_draw_now()


func frame_index() -> int:
	if art == null or not art.ok:
		return 0
	if _src_frame >= 0:
		return _src_frame
	return NpcArt.index_at(art, _src_clip, clip_t)


func _draw_now() -> void:
	if art == null or not art.ok or not art.has_clip(_src_clip):
		return
	var i: int = frame_index()
	sprite.texture = art.tex(_src_clip, i)
	shown["%s:%d" % [_src_clip, i]] = true
	sprite.flip_h = facing < 0
	var off: Vector2 = -Vector2(art.anchor)
	if facing < 0:
		off.x = -float(art.cell.x - 1 - art.anchor.x)
	sprite.offset = off
	var cd: Dictionary = art.clips.get(_src_clip, {}) as Dictionary
	if not _ended and not bool(cd.get("loop", true)) and i >= art.frame_count(_src_clip) - 1 and _src_frame < 0:
		_ended = true
		clip_finished.emit(clip)
