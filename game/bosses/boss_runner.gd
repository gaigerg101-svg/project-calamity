class_name BossRunner
extends MoveRunner
## The MoveRunner for a boss: the same frame counting, hit rects, FX frames, SFX and hit-stop, with one difference. A boss blow
## says what colour it is: HitInfo.kind comes from the attack's metadata "kind" (&"red" = dodge only, a parry never stops it;
## &"gold" = parryable, a perfect parry reflects it). MoveRunner's own _resolve_hits cannot set the kind (AttackData is the
## hero lane's file), so this override is the same body with that one line added and no crit / riposte / radial logic.


const TAB: String = "BOSS FEEL"


static func register_f2() -> void:
	F2Tunables.add_number(TAB, &"boss_hitstop_f", "BOSS HIT STOP (frames)", "how long the hero and the boss freeze when a boss blow lands (a big hit should be felt)", 0.0, 14.0, 1.0, 6.0)
	F2Tunables.add_number(TAB, &"boss_tell_f", "TELL LENGTH (frames)", "how long before a blow the body (Golem) or the halo (Desire) starts to flash red or gold; the wind-up pose is longer still", 12.0, 40.0, 2.0, 24.0)
	F2Tunables.add_number(TAB, &"boss_hit_shake", "BOSS HIT SHAKE (px)", "how far the screen shakes when a boss blow lands on the hero", 0.0, 6.0, 1.0, 2.0)


## The freeze, in frames, of a boss blow that lands (F2 BOSS FEEL).
static func hitstop_frames() -> int:
	return int(F2Tunables.get_f(&"boss_hitstop_f", 6.0))


## The flash before a blow, in frames (F2 BOSS FEEL; Night 02 B5: 24, it was 16 and a blow needs 18 or more of warning).
static func tell_frames() -> int:
	return int(F2Tunables.get_f(&"boss_tell_f", 24.0))


## The screen shake of a boss blow that lands on the hero (F2 BOSS FEEL).
static func hit_shake() -> void:
	var px: int = int(F2Tunables.get_f(&"boss_hit_shake", 2.0))
	if px > 0:
		Events.camera_shake.emit(px, 8)


func _resolve_hits() -> void:
	if hitbox == null or not hitbox.active:
		return
	var kind: StringName = StringName(String(data.get_meta(&"kind", &"melee")))
	for hb: Hurtbox in hitbox.scan(multi_hit):
		var frames: int = BossRunner.hitstop_frames()
		var info: HitInfo = HitInfo.from_attack(data, actor, facing, actor.global_position, frames, team)
		info.damage = maxi(0, roundi(float(data.damage) * damage_mult))
		info.kind = kind
		info.contact = hitbox.contact_point(hb)
		hitbox.mark_hit(hb)
		if info.damage <= 0 or not hb.receive(info):
			continue
		hits += 1
		if self_hitstop:
			actor.add_hitstop(frames)
		if hb.actor is Actor:
			(hb.actor as Actor).add_hitstop(frames)
		_impact(info)
		BossRunner.hit_shake()
		hit_landed.emit(info, hb, info.contact)
		Events.hit_landed.emit(actor, hb.actor, info.contact, info.damage)
