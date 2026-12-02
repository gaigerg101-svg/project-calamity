extends Node
## Run 51 lead (from tools/r50r/gait_log.gd; the texture is logged by its FULL resource_path, so a twin is read from its own folder and an R51 bridge is never skipped). Run 50 lane R: a per-tick log of what Rimefang DRAWS in the den fight (the runner tools/r46f/r46f_fight.tscn as a child, every flag passed through):
## tick, clip id, drawing, facing, body x, body y, the texture file. tools/r50r/ingame_strip.py turns it into a per-tick strip at game speed.
##   python tools/godot_slot.py --timeout 300 -- --headless --fixed-fps 60 --path . res://tools/r51/gait_log.tscn -- --jump=1 --bot=person --fights=1 --max_s=40 --log=<abs file>

var log_path: String = ""
var _lines: PackedStringArray = PackedStringArray()
var _boss: RimefangR46 = null
var _seek: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--log="):
			log_path = a.substr(6)
	var runner: Node = (load("res://tools/r46f/r46f_fight.tscn") as PackedScene).instantiate()
	add_child(runner)


func _find(n: Node) -> RimefangR46:
	if n is RimefangR46:
		return n as RimefangR46
	for c: Node in n.get_children():
		var r: RimefangR46 = _find(c)
		if r != null:
			return r
	return null


func _physics_process(_d: float) -> void:
	if _boss == null or not is_instance_valid(_boss):
		_seek += 1
		if _seek % 10 != 0:
			return
		_boss = _find(get_tree().root)
		if _boss == null:
			return
	var tex: String = _boss.body.texture.resource_path if _boss.body.texture != null else "-"
	var bp: Vector2 = _boss.body.global_position  # the sprite's own top-left (centered = false): where the drawing really is, offsets included
	_lines.append("%d %s %d %d %.1f %.1f %s %s %.1f %.1f" % [_boss.tick, String(_boss.a_cur.get("id", "-")), _boss._cur_frame, _boss.facing_f, _boss.global_position.x,
		_boss.global_position.y, tex, "1" if _boss.body.flip_h else "0", bp.x, bp.y])
	if _lines.size() % 120 == 0:
		_flush()


func _flush() -> void:
	if log_path == "":
		return
	var f: FileAccess = FileAccess.open(log_path, FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(_lines) + "\n")
		f.close()


func _exit_tree() -> void:
	_flush()
