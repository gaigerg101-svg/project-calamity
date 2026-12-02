extends "res://tools/r22/a_live_trials.gd"
## Run 24 lane A (item 4): LIVE stills of the bow's new big hit (the charged shot), a copy of tools/r23/a_live_big.gd triggered on hit_r24a_* in a real Trials room: every tick for 10 ticks after
## HitVariety picks a hit_r23a_*_big sheet, the first 2 times.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r24/a_live_bowbig.tscn -- --out=<dir> --room=0 --ticks=900


var _charge: bool = false  ## --weapon: the bot holds the right click (the charged / heavy shot) on a cycle


func _bot(t: int) -> void:
	super._bot(t)
	if _charge:
		Input.action_release(&"attack_a")
		if t % 80 < 55:
			Input.action_press(&"attack_b")
		else:
			Input.action_release(&"attack_b")


func _fight() -> void:
	for a: String in OS.get_cmdline_user_args():  # iteration 23: --weapon=sagitta|arcanum (the bow's and the magic's big hit, live)
		if a.begins_with("--weapon="):
			hero.combat.set_slot(&"a", StringName(a.substr(9)))
			_charge = true
	var seen: int = 0
	var n: int = HitVariety.picks.size()
	var burst: int = 0
	var k: int = 0
	for t: int in n_ticks:
		_bot(t)
		await _phys(1)
		if burst > 0:
			await _shot("big%d_%02d" % [seen, k])
			if OS.get_cmdline_user_args().has("--names"):  # iteration 23: which sheets are on screen
				var names: Array[String] = []
				for nd: Node in FxSpawner.fx_root(get_tree()).get_children():
					if nd is AnimatedSprite2D and (nd as AnimatedSprite2D).visible:
						var sf: SpriteFrames = (nd as AnimatedSprite2D).sprite_frames
						names.append("%s:%s@%s" % [String(nd.name).get_slice("@", 0), sf.resource_path.get_file() if sf != null else "-", str(Vector2i((nd as Node2D).global_position))])
					elif nd is Node2D:
						names.append(String(nd.name).get_slice("@", 0))
				print("R23A FX big%d_%02d %s" % [seen, k, names])
			k += 1
			burst -= 1
			continue
		if HitVariety.picks.size() != n and not HitVariety.picks.is_empty() and String(HitVariety.picks.back()).begins_with("hit_r24a_") and String(HitVariety.picks.back()).ends_with("_big") and seen < 2:
			seen += 1
			k = 0
			burst = 9
			print("R23A LIVE big ", HitVariety.picks.back(), " at ", t)
			await _shot("big%d_%02d" % [seen, k])
			k += 1
		n = HitVariety.picks.size()
		if seen >= 2 and burst == 0:
			break
	print("R23A LIVE big seen ", seen)
