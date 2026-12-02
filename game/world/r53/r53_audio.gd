class_name R53Audio
extends RefCounted
## Run 53 lane A (owner; the lead wrote the stub): what a room adds when its R53 rows act here. R53Overlay.apply calls apply() once at the end of
## the room's _ready (SnowRoom "snow", WastelandRoom "wasteland", ...) when R53Scope.audio() OR R53Scope.world_anim() is true; each part below
## asks its own row again. overlay = data/audio_r53/<area>/<id>.json ({} when missing), merged over the bank's "areas"[area] defaults.
##   R53 AUDIO (MUSIC tab)       the bed / gust / spots / music of the place (R53Ambience on the root), the footstep surfaces (R53Surfaces),
##                               the hazards' and braziers' sounds (R53Hazards); the enemies' silent tells (IchorEnemy hunk -> R53Sound.enemy_sound)
##   R53 WORLD ANIM (WORLD tab)  the living world (R53Life: snow puffs where he runs and lands, a lantern that swings when struck, ...)
## Rows OFF = nothing is read, nothing is added (R53Overlay never calls in): Run 52 exactly.

static var log: Array[String] = []  ## tests: "<part>:<area>/<id>"


static func config(area: String, overlay: Dictionary) -> Dictionary:
	var base: Dictionary = ((R53Sound.bank().get("areas", {}) as Dictionary).get(area, {}) as Dictionary).duplicate(true)
	for k: Variant in overlay.keys():
		if String(k).begins_with("_"):
			continue
		base[k] = overlay[k]
	return base


static func apply(room: Node2D, area: String, id: String, overlay: Dictionary) -> void:
	if room == null:
		return
	var cfg: Dictionary = config(area, overlay)
	if R53Scope.audio():
		R53Ambience.ensure(room.get_tree()).enter(room, area, id, cfg)
		R53Surfaces.attach(room, cfg.get("surfaces", {}) as Dictionary)
		R53Hazards.attach(room)
		log.append("audio:%s/%s" % [area, id])
		if log.size() > 100:
			log.pop_front()
	if R53Scope.world_anim():
		R53Life.attach(room, area, cfg)
		log.append("life:%s/%s" % [area, id])
		if log.size() > 100:
			log.pop_front()
