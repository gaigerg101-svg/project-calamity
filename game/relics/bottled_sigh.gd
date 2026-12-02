class_name BottledSigh
extends RefCounted
## Bottled Sigh (night doc 9.1.2): one extra jump per airtime. The jump itself lives in Hero._try_air_jump
## (hero.air_jumps_left, hero.double_jump_tick, TuningData.double_jump_speed = apex double_jump_frac of a full hop).
## This file holds the feedback: a gold ring puffs out under the feet (pixelfx, Ichor ramp, relic catalog).

const FX_RING: StringName = &"relic_sigh_ring"
const SFX_JUMP: StringName = &"sfx_move_jump_double_01"  ## audio/sfx/move/
static var plays: int = 0  ## sounds asked for (tests read it)


static func burst(hero: Hero) -> void:
	plays += 1
	MoveRunner.play_sfx(hero.get_tree(), SFX_JUMP)
	if F2Tunables.get_b(LocoFx.DJ_BURST_ROW, true):
		return  # Run 18 B (the lead's Run 17 check: "a dotted ring with gold specks"; gold means parry only): the air burst (LocoFx) is the look; the sound stays
	if FxSpawner.has_fx(FX_RING):
		FxSpawner.spawn_in(hero.get_tree(), FX_RING, hero.global_position + Vector2(0.0, 2.0), hero.facing, 0.0)
