class_name R55Scope
extends RefCounted
## Run 55 lead: where each R55 row acts. EVERY R55 hunk in a shared file asks one of the row functions below, never the row itself.
##
## Places are R54Scope's (ONE map of the game, tested per real scene path): 1 = the Snow, 2 = the Wasteland, 3 = the BEGIN story route (the
## opening's story scenes, the Forest, the Deep, the forest boss: the SHOWCASE, frozen this run), 4 = the finale (the Hall / the Cloister / the
## Fall / Desire), 0 = anywhere else (the Enemy Hall, the Trials, labs, tools/r38/e_room, a test's bare room).
##
## The rules (the brief's switch table + ANSWERS 7-8):
## - the finale (4): NO R55 row acts there (Desire, the Hall, the hero: untouched). The OFF proof checks it.
## - the BEGIN route (3): attack_sets() and enemy_anim() act there only with R55 BEGIN PARTS (OFF: the showcase); new_enemies() and world_art()
##   never act there.
## - the Snow, the Wasteland and "elsewhere": each row alone (world_art() only in the Snow and the Wasteland).

static var force: int = -1  ## tests: -1 = R54Scope.where(); 0 elsewhere; 1 Snow; 2 Wasteland; 3 BEGIN; 4 the finale


static func where() -> int:
	return force if force >= 0 else R54Scope.where()


static func snow() -> bool:
	return where() == 1


static func wasteland() -> bool:
	return where() == 2


static func begin() -> bool:
	return where() == 3


static func hall() -> bool:
	return where() == 4


## The showcase route's parts: true off the BEGIN route; on it only with R55 BEGIN PARTS (OFF: the showcase).
static func begin_ok() -> bool:
	return where() != 3 or F2Tunables.r55_row(F2Tunables.R55_BEGIN)


## Lane D: an enemy's learnable attack set (strings, gold by design, the edge-stop knock, tells). Never the finale; BEGIN only with BEGIN PARTS.
static func attack_sets() -> bool:
	return where() != 4 and F2Tunables.r55_row(F2Tunables.R55_ATTACK_SETS) and begin_ok()


## Lane A: the redrawn attack clips (the draw-time clip choice in EnemyArt / IchorEnemy._show). Never the finale; BEGIN only with BEGIN PARTS.
static func enemy_anim() -> bool:
	return where() != 4 and F2Tunables.r55_row(F2Tunables.R55_ENEMY_ANIM) and begin_ok()


## Lane N: the new enemy types exist (the Enemy Hall's entries; a room's placement through R55Overlay). Never the showcase route, never the finale.
static func new_enemies() -> bool:
	return where() != 4 and where() != 3 and F2Tunables.r55_row(F2Tunables.R55_NEW_ENEMIES)


## Lane D (second half): repainted bands and props. The Snow and the Wasteland only (OFF by default: painted scenery waits for GG's word).
static func world_art() -> bool:
	return (where() == 1 or where() == 2) and F2Tunables.r55_row(F2Tunables.R55_WORLD_ART)
