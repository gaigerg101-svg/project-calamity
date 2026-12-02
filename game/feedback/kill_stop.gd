class_name KillStop
extends RefCounted
## Run 23 lane A (item 2, "kills that land", the hero's side): the killing blow freezes a little longer. When a hero blow kills an
## IchorEnemy (Impact.land, after hb.receive), both sides that froze on the blow freeze EXTRA_F ticks more: the victim on its death
## drawing's first tick (lane C's drawing and Ichor burst then play out), the hero only when the blow froze him too (a melee hit: Impact's
## self_freeze; a shot that left long ago never stops him). Per entity (Actor.add_hitstop), never Engine.time_scale.
## A fix, not a look: no F2 row (it adds to no feel number GG set; the IMPACT tier freezes are unchanged on every other hit).

const EXTRA_F: int = 3  ## the brief's 2-4 ticks
const CAP_F: int = 30  ## Impact.HITSTOP_CAP

static var log: Array[Dictionary] = []  ## {victim, hero_f, victim_f, tick}: tests and probes
const LOG_MAX: int = 60


## True when `victim` is an enemy this blow just killed (not the hero, not a boss: their deaths are authored beats).
static func is_kill(victim: Node) -> bool:
	return victim is IchorEnemy and (victim as IchorEnemy).dead


## Called by Impact.land after both sides took the blow's own freeze.
static func land(info: HitInfo, hb: Hurtbox, attacker: Actor, self_freeze: bool) -> void:
	if hb == null or not is_kill(hb.actor):
		return
	var v: Actor = hb.actor as Actor
	var base: int = maxi(info.hitstop_f, 0)
	var vf: int = mini(maxi(v.hitstop_f, base) + EXTRA_F, CAP_F)
	v.add_hitstop(vf)
	var hf: int = 0
	if self_freeze and attacker != null and base > 0:
		hf = mini(base + EXTRA_F, CAP_F)  # never stacked: a swing that kills two still freezes him base + EXTRA once (the Gallery probe: 7 then 10 before)
		attacker.add_hitstop(hf)
	log.append({"victim": v.name, "hero_f": hf, "victim_f": vf, "base": base, "tick": Engine.get_physics_frames()})
	if log.size() > LOG_MAX:
		log.pop_front()
