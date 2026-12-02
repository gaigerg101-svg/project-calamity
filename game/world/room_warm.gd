class_name RoomWarm
extends RefCounted
## Run 52 W (docs/goal52/ROOM_AUDIT.md J-06, J-07; F2 WORLD > R52 SNOW ROOMS / R52 FOREST ROOMS): the first instance of an enemy KIND builds its drawings on the main thread
## (`EnemyArt.get_for` -> `_load`): a streamed chunk that brought a new kind cost the trail 178 ms (Cairn Warden), 347 ms (Votive Ram), 271 ms (Rime Wisp) while the hero was running,
## and the Forest's first 20 ticks cost 90-365 ms a frame (`ForestRoom._warm_enemies`) while the awakening's iris was opening.
## `EnemyArt.warm_async` builds a sheet on a worker thread (Run 28; Chain.warm_route_art does it for four Forest kinds and the Yard's). This asks for every kind a place
## can make, once, when its first room (or the awakening's warm-up) starts, so a chunk or `_warm_enemies` finds the sheet in the cache.
## OFF (both rows): Run 51 exactly (nothing is asked).

const SNOW_SCENES: Array[String] = ["res://game/enemies/snow/frozen_pilgrim.tscn", "res://game/enemies/snow/cairn_warden.tscn", "res://game/enemies/snow/prayer_bell.tscn",
	"res://game/enemies/snow/rime_wisp.tscn", "res://game/enemies/snow/ichor_cub.tscn", "res://game/enemies/snow/votive_ram.tscn", "res://game/enemies/snow/rime_stump.tscn",
	"res://game/enemies/snow/glacier_tortoise.tscn"]
const FOREST_EXTRA: Array[String] = ["res://game/enemies/forest/lantern_bloom.tscn"]  ## the chunks' kinds ForestRoom.ENEMY_SCENES does not list

const SNOW_IDS: Array[StringName] = [&"snow_pilgrim", &"snow_warden", &"snow_bell", &"snow_wisp", &"snow_cub", &"snow_ram", &"snow_stump", &"snow_tortoise"]
const FOREST_IDS: Array[StringName] = [&"forest_mawroot", &"forest_logroller", &"forest_rot_crow", &"forest_hanging_husk", &"forest_sporemoth", &"forest_root_thrall", &"forest_burrow_maw",
	&"forest_sap_lurker", &"forest_gold_bloom", &"forest_lantern_bloom", &"mote_moth"]

static var log: Array[String] = []  ## tests: the art ids asked for
static var _ids: Dictionary[String, StringName] = {}


## The `enemy_id` an enemy scene's root carries (read from the scene's own state: no instance is made).
static func id_of(scene_path: String) -> StringName:
	if _ids.has(scene_path):
		return _ids[scene_path]
	var id: StringName = &""
	var ps: PackedScene = load(scene_path) as PackedScene if ResourceLoader.exists(scene_path) else null
	if ps != null:
		var st: SceneState = ps.get_state()
		for i: int in st.get_node_property_count(0):
			if st.get_node_property_name(0, i) == &"enemy_id":
				id = st.get_node_property_value(0, i) as StringName
				break
	_ids[scene_path] = id
	return id


## The art ids of an area (the list is a constant so that asking at BEGIN's start loads no enemy scene; tests/r52_w_warm_test.gd pins it to the scenes' own `enemy_id`s).
static func ids(area: String) -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in (SNOW_IDS if area == "snow" else FOREST_IDS):
		out.append(R43Soldiers.art_id(id))
	return out


## Ask for every kind of `area` ("snow" | "forest") on worker threads when its row is ON; returns how many were asked (a cached or running one is skipped by EnemyArt).
static func warm(area: String) -> int:
	if not JoinInk.row_on(area):
		return 0
	var n: int = 0
	for id: StringName in ids(area):
		log.append(String(id))
		EnemyArt.warm_async(id)
		n += 1
	return n
