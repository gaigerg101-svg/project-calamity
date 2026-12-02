extends Node
## GameState: what the story remembers between rooms (Night 02). Lane B (bosses) owns this file.
## Run 28 B: the Castoff (Ichor Golem) is gone (GG 16 Nov); the Forest boss (the Sapheart) ends in &"killed" or &"spared".

signal awakening_changed(value: int)
signal music_cue(cue: StringName)  ## the story asks the music for a mood: &"golem_fight" (the boss-fight track cue; the name is kept for the Music rows), &"drop" (the plea: the music falls away), &"killed", &"spared", &"desire_fight", &"desire_withdraw". The Music autoload listens (Night 02 S1).

const AWAKEN_DAMAGE_PER_STEP: float = 0.10  ## +10% hero damage per awakening step (lane A reads damage_mult())
const AWAKEN_MAX_VISIBLE: int = 3           ## the hair is fully white at this many steps

var sapheart_result: StringName = &""  ## Run 28 B: the Forest boss: &"" (not met), &"killed" or &"spared" (purified)
var worm_result: StringName = &""  ## the Veinwyrm's plea (Run 03 B4): &"" (not met), &"killed" or &"spared"
var desire_result: StringName = &""  ## &"" (not met) or &"defeated" (she withdrew: no kill or spare tonight)
var awakening: int = 0  ## how far the hero has turned (each kill adds one: whiter hair, more damage)
var door_arrival: StringName = &""  ## the door the hero came through (the next room puts him there); &"" = the room's start
var last_room: String = ""  ## the scene the hero left by a door
var last_door: StringName = &""  ## the id of the door he left by (in last_room)
# R59F begin
## Run 59 F (N17; GG 30 Nov 18:20: "it shouws what path youir going on or if you are sparing killing and what ending you may end up at"):
## every route boss's Kill / Spare end, by boss id (forest = the Sapheart / the Rot Serpent, rimefang, machine = the Wasteland's walking
## machine, eye = the Warden's Eye, r59_boss = lane H's Cairnspire boss), last write wins. Recorded always (a plain record: no node, no file);
## saved in the chain's checkpoint and shown in Tab only with UI > R59 PATH ON (Chain.save_checkpoint, SimpleTab).
var boss_results: Dictionary = {}
const R59_SCRIPTS: Dictionary = {"sapheart.gd": &"forest", "rot_serpent.gd": &"forest", "rimefang.gd": &"rimefang", "rimefang_r45.gd": &"rimefang", "r57_boss.gd": &"machine", "warden_eye.gd": &"eye"}


# R59F end
func reset() -> void:
	sapheart_result = &""
	desire_result = &""
	worm_result = &""
	awakening = 0
	door_arrival = &""
	last_room = ""
	last_door = &""
	# R59F begin
	boss_results = {}
	# R59F end


## The Sapheart's end (Run 28 B): store the result; a kill turns the hero one step further.
func record_sapheart(result: StringName) -> void:
	sapheart_result = result
	# Run 28 (the lead, GG's no body aura / no bubble): no awaken() here this run: its step-further halo (a white ring round him) read as a
	# bubble and as letters in the kill strip. On the APPROVE page: keep that halo for the Desire-era bosses, or retire it.


## The Veinwyrm's plea, finished (Run 03 B4): store the result; a kill turns the hero one step further.
func record_worm(result: StringName) -> void:
	worm_result = result
	if result == &"killed":
		awaken(1)


func awaken(steps: int = 1) -> void:
	awakening += steps
	awakening_changed.emit(awakening)


## Hero damage multiplier from the awakening (lane A multiplies its attack damage by this; 1.0 until a kill).
func damage_mult() -> float:
	return 1.0 + AWAKEN_DAMAGE_PER_STEP * float(awakening)


## 0..1: how white the hero's hair is (lane A tints the hair ramp with this).
func hair_whiteness() -> float:
	return clampf(float(awakening) / float(AWAKEN_MAX_VISIBLE), 0.0, 1.0)


## Desire's fight, finished: she withdrew (no kill or spare for her tonight).
func record_desire(result: StringName) -> void:
	desire_result = result
# R59F begin


func _ready() -> void:
	Events.boss_defeated.connect(_r59_on_boss_defeated)


## Run 59 F (N17): a boss's Kill / Spare end (&"killed" / &"spared"; anything else is ignored: Desire's "defeated", a death without a choice).
func record_boss(id: StringName, result: StringName) -> void:
	if id == &"" or (result != &"killed" and result != &"spared"):
		return
	boss_results[id] = result


## "sparing" (every boss met was spared), "killing" (every one killed), "mixed", or "" with none met.
func path_lean() -> String:
	var k: int = 0
	var sp: int = 0
	for v: Variant in boss_results.values():
		if StringName(v) == &"killed":
			k += 1
		elif StringName(v) == &"spared":
			sp += 1
	if k + sp == 0:
		return ""
	if k == 0:
		return "sparing"
	return "killing" if sp == 0 else "mixed"


func _r59_on_boss_defeated(boss: Node, result: StringName) -> void:
	if boss == null or boss.get_script() == null:
		return
	var file: String = String((boss.get_script() as Script).resource_path).get_file()
	record_boss(StringName(R59_SCRIPTS.get(file, &"")), result)
# R59F end
