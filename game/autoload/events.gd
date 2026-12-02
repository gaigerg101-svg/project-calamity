extends Node
## Events: the game-wide signal bus. Emitters never need to know listeners.

@warning_ignore_start("unused_signal")
signal hero_jumped(pos: Vector2, kind: StringName)  ## kind: full, short, coyote, double, wall
signal hero_landed(pos: Vector2, fall_speed: float)
signal hero_rolled(pos: Vector2, facing: int)
signal hero_mantled(pos: Vector2)
signal hero_pogo(pos: Vector2)
signal hero_hazard(pos: Vector2, damage: int)
signal hero_respawned(pos: Vector2)
signal hero_hurt(pos: Vector2, damage: int)
signal hero_died(pos: Vector2)
signal hero_skid(pos: Vector2, facing: int)
signal hit_landed(attacker: Node, victim: Node, pos: Vector2, damage: int)
signal camera_shake(pixels: int, frames: int)
signal tuning_changed()
signal parried(victim: Node, hit: HitInfo, perfect: bool)  ## the hero parried a blow (Night 02 contract: bosses listen)
signal boss_phase(boss: Node, phase: int)
signal boss_defeated(boss: Node, result: StringName)  ## result: killed, spared, defeated
signal time_stop(active: bool)  ## Desire's time stop: everything but the hero is frozen while active
signal mana_refused(pos: Vector2)  ## a held repeat was refused for mana (the HUD flashes the bar)
signal hero_footstep(pos: Vector2, foot: int, kind: StringName)  ## Run 04 contract: a foot touches the ground on a drawn contact frame (kind: run, land, skid); signal only
# Run 10 contracts (docs/design/R10_CONTRACTS.md). Emitters: the lane named; anyone may listen.
signal beam_fired(beam: Node2D)  ## lane C: a Beam started (magic beam or bow laser); beam.origin / beam.end_point / beam.look_id
signal beam_ended(beam: Node2D)  ## lane C: that Beam is gone
signal special_changed(weapon: StringName, special: StringName)  ## lane C: the right-click special of `weapon` is now `special` (wheel / LB / RB / the Grimoire)
signal skill_changed(node_id: StringName, state: StringName)  ## lane C: a skill node became owned / equipped / unequipped (state)
signal greaves_top_speed(on: bool)  ## lane B: the Ember Greaves reached (true) or left (false) their top speed
signal warp_out(pos: Vector2, dir: Vector2)  ## lane B: the warp / Veil dash vanished him at pos
signal warp_in(pos: Vector2)  ## lane B: the warp / Veil dash put him back at pos
signal hud_toast(text: String, kind: StringName)  ## anyone: a short line the HUD shows in the toast style (lane D draws it); kind: info, gain, warn
# Run 11 contracts (docs/design/R11_CONTRACTS.md section 6).
signal enemy_spawned(enemy: Node2D)  ## lane B: an IchorEnemy entered the world
signal enemy_died(enemy: Node2D, pos: Vector2, ichor: int)  ## lane B: an IchorEnemy died at pos and dropped `ichor`
signal hit_feedback(victim: Node, pos: Vector2, damage: int, weight: StringName)  ## lane C: HitFeedback.apply ran for a landed hit
signal poise_broken(victim: Node)  ## lane C: a victim's poise broke (stagger moment)
signal boss_punish(boss: Node, open: bool)  ## lane C: a boss's punish window opened (true) or closed (false)
signal aim_fired(weapon: StringName, origin: Vector2, dir: Vector2)  ## lane A: a shot or beam left `origin` along `dir` (exact aim)
# Run 12 contracts (docs/design/R12_CONTRACTS.md).
signal impact_frame(ticks: int, power: float)  ## lane C: Juice.impact_frame ran (2-3 ticks on a big release / big hit; never on spam)
signal skill_used(weapon: StringName, skill: StringName, airborne: bool)  ## lane C: the skill key fired a class skill
signal hero_move_state(state: StringName)  ## lane A: wall_slide, wall_cling, wall_jump, grapple_hang_wall, grapple_hang_ledge, sprint, float, bhop (lane B / D listen)
signal gear_changed(slot: StringName, id: StringName)  ## lane D: a weapon variant, cloak tier or mana item changed (stats re-read)
# Run 16 contracts (docs/goal16/LANE_RULES.md, "Contracts"). Emitters: the lane named; anyone may listen.
signal boss_stage_changed(boss: Node, phase: StringName, stage: int)  ## lane A: Desire's health crossed a stage line in `phase` (chamber, ledge, fall); stage 0 = 100%, 1 = about 66%, 2 = about 33%, 3 = the phase is won (lane C changes the arena, lane D marks the bar)
signal boss_intro(boss: Node, display_name: String)  ## lane A: a boss fight begins (lane D shows the name card)
signal boss_move_started(boss: Node, move_id: StringName)  ## lane A: a move from data/bosses/desire_moves.json began its tell (camera, sound hooks, the bots' logs)
signal finale_retry(phase: StringName, ready: bool)  ## lane A: the hero died in `phase` (ready = false, lane D plays the short death beat), then the phase has restarted (ready = true)
signal hook_fired(pos: Vector2, dir: Vector2)  ## lane B: the grapple hook left his hand (the throw pose starts)
# R61F begin
signal tab_screen(open: bool)  ## Run 61 F (N18): the Tab book opened (true) / closed (false) (SkillTreeScreen.open / close); lane O's yard Tab step listens
# R61F end
signal step_granted(key: StringName)  ## Run 24 (B <-> A seam): Progression.grant() gave the player a step (grapple, arcanum, sagitta, ...); lane A's weapon moment plays on it
@warning_ignore_restore("unused_signal")

## Run 24: the step keys whose grant card a listener draws itself (lane A's weapon moments): Progression.grant() skips its own "X UNLOCKED" toast for these.
var grant_card_claimed: Dictionary = {}
