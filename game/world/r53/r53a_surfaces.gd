class_name R53Surfaces
extends Node
## Run 53 lane A (REDTEAM 2: footstep surface meta on the Snow colliders is lane A's; F2 MUSIC > R53 AUDIO, R53Scope.audio()): the floor each body
## of a streamed Snow chunk is made of, as the meta "surface" HeroCombat._surface_under already reads (foot_<surface>; no meta = the locked
## stone step). One node under the room; every 10 ticks it tags the chunks AreaStream has added since (a chunk is tagged once, meta r53_surf).
##   ground polygons / walls  the room's "ground" (snow on the trail, the falls, the ridge, the Rib Gate; stone in the Hollow Mountain)
##   ice walls (snow_ice)      ice         thin ice (SnowThinIce)  ice         planks (oneway)  wood       crumbling ledges  the room's "crumble"
## "stone" is never written (that floor keeps the locked foot_stone exactly). A body that already has a surface keeps it.

const EVERY_F: int = 10

var room: Node2D = null
var surfaces: Dictionary = {}
var tagged_chunks: int = 0
var tagged_bodies: Dictionary[String, int] = {}  ## surface -> bodies tagged (tests, the sound map)
var _t: int = 0


static func attach(r: Node2D, s: Dictionary) -> R53Surfaces:
	if r == null or s.is_empty():
		return null
	var n: R53Surfaces = R53Surfaces.new()
	n.name = "R53Surfaces"
	n.room = r
	n.surfaces = s
	r.add_child(n)
	return n


func _physics_process(_d: float) -> void:
	_t += 1
	if _t % EVERY_F != 1:
		return
	scan()


## Tags every chunk that is ready and not tagged yet.
func scan() -> void:
	var host: Node = null
	if room != null and "chunks_host" in room:
		host = room.get("chunks_host") as Node
	if host == null:
		return
	for c: Node in host.get_children():
		if c.has_meta(&"r53_surf") or not c.is_node_ready():
			continue
		c.set_meta(&"r53_surf", true)
		tagged_chunks += 1
		_tag(c, 0)


func _tag(n: Node, depth: int) -> void:
	for ch: Node in n.get_children():
		if ch is StaticBody2D:
			var b: StaticBody2D = ch as StaticBody2D
			if not b.has_meta(&"surface"):
				var s: String = surface_for(b)
				if s != "" and s != "stone":
					b.set_meta(&"surface", s)
					tagged_bodies[s] = int(tagged_bodies.get(s, 0)) + 1
		elif depth < 3:
			_tag(ch, depth + 1)


func surface_for(b: StaticBody2D) -> String:
	var p: Node = b.get_parent()
	if b.is_in_group(&"snow_ice"):
		return String(surfaces.get("ice", "ice"))
	if p is SnowThinIce:
		return String(surfaces.get("thin_ice", "ice"))
	if p is SnowCrumble:
		return String(surfaces.get("crumble", surfaces.get("ground", "")))
	if b.is_in_group(&"oneway"):
		return String(surfaces.get("oneway", "wood"))
	return String(surfaces.get("ground", ""))
