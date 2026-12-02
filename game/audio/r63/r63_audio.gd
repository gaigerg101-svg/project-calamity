class_name R63Audio
extends RefCounted
## Run 63 lane S (GG live 1 Dec 23:33, docs/kickoff/V3_RUN_63_SOUND_MUSIC.md): where the sound and music add-on acts. The rows live in R63Scope
## (game/world/r63/r63_scope.gd, the lead's one scope; R63_*_DEFAULT in f2_tunables.gd), OFF by default:
##   * smooth(): MUSIC > R63 SMOOTH: the music director's switches made slower and rarer (4 s area crossfades, an area tune only after 8 s in
##     the area and 10 s in one room, no switch within 20 s of the last one except a boss start / a death / a cutscene, the danger song in
##     1.5 s / out 5 s / hold 8 s and only for an enemy on screen, no fade under 1.5 s but a death's and a boss start's, a tune always resumed)
##   * songs(): MUSIC > R63 SONGS: GG's new songs (the aurora sky in the Snow, the climb out of the Forest, home, evening)
##   * sfx(): SOUND > R63 SFX: GG's el63 set (boss hit / hurt / stagger, the silent boss attacks, the weapon tiers, small UI, the snow step)
##   * steps_all(): SOUND > R63 STEPS ALL (with R63 SFX): the other surfaces' steps and landings: OFF until GG hears them
##   * ambience(): SOUND > R63 AMBIENCE (with R63 SFX): the four amb_* beds under the music at -18 dB: OFF until GG hears them
## Rows OFF = the game exactly as before. Every R63S hunk asks one of these functions, never a row.


## At setup (Music's _ready through MusicOst.register_f2, besides Loadout's): R63Scope's rows, idempotent.
static func register_f2() -> void:
	R63Scope.register_f2()


static func smooth() -> bool:
	return R63Scope.smooth()


static func songs() -> bool:
	return R63Scope.songs()


static func sfx() -> bool:
	return R63Scope.sfx()


static func steps_all() -> bool:
	return R63Scope.sfx() and R63Scope.steps_all()


static func ambience() -> bool:
	return R63Scope.sfx() and R63Scope.ambience()
