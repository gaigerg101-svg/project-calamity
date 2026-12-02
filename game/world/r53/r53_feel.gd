class_name R53Feel
extends RefCounted
## Run 53 lane F (owner; the lead wrote the stub): the hit-feel numbers inside R53Scope.flow() (REDTEAM 1, 6), ANSWERS 2's table, per the
## VICTIM's weight (data/enemies/*.json "weight": the Snow's cub and wisp light, pilgrim and stump medium, warden, ram, bell and tortoise heavy).
## Run 52 (measured, snow_s1 at real damage): the victim froze light 5 / medium 5 / finisher 8 / kill 10 (the crunch's numbers, the hero froze
## the same standing), was pushed light 10 / heavy 24 / kill 40 (a heavy-weight enemy HALF: 5 / 12 / 20) over 6 ticks, and the screen shook 1 px x 4 on
## a heavy blow and 2 px x 6 on a kill, whatever it hit.
## ON (Snow and Wasteland scope only; Desire, the Hall, the Forest and every other room keep Run 52 exactly), after the S2 balance (02:20):
##   * what a LIVE enemy feels stays Run 52 (its freeze 5 / 8, its push 10 / 24, a heavy one's 5 / 12): every variant that pushed or froze live
##     enemies differently raised the real-damage bot's hits in the S2 back half (8 runs: OFF 1.50, the full table 2.38 with a death, the Warden's
##     hurts 4 -> 12; the same rows with this table neutral 1.25). The freeze() and push() hooks stay, with Run 52's numbers, for GG to tune;
##   * a KILL reads by weight: the body flies 48 px (light-weight), 40 (medium, Run 52), 32 (heavy; Run 52 halved it to 20);
##   * shake (Crunch.land, after its own): a heavy blow on a heavy enemy 2 px x 4, a heavy enemy's kill 3 px x 8 (ANSWERS: <= 4 px, <= 8 ticks);
##     light hits never shake; the player's SCREEN SHAKE setting scales it. Cosmetic: the fight is unchanged.
## Never the hero's own hit stop, i-frames, knockback or attack timings (REJECT list).

const FREEZE_MEDIUM: Dictionary[StringName, int] = {&"light": 5, &"medium": 5, &"heavy": 5}  ## = Run 52 (the balance, 02:20): measured, not raised
const FREEZE_HEAVY: Dictionary[StringName, int] = {&"light": 8, &"medium": 8, &"heavy": 8}
const PUSH: Dictionary[StringName, Array] = {  # weight -> [light blow, heavy blow, kill] whole px
	&"light": [10, 24, 48], &"medium": [10, 24, 40], &"heavy": [5, 12, 32],
}
const SHAKE_HEAVY_ON_HEAVY: Vector2i = Vector2i(2, 4)
const SHAKE_KILL_HEAVY: Vector2i = Vector2i(3, 8)
const SHAKE_MAX: Vector2i = Vector2i(4, 8)  ## ANSWERS 2's budget

static var log: Array[Dictionary] = []  ## tests / probes: {what, kind, weight, before, after}
const LOG_MAX: int = 60


static func _note(what: String, kind: String, weight: StringName, before: Variant, after: Variant) -> void:
	log.append({"what": what, "kind": kind, "weight": String(weight), "before": before, "after": after})
	if log.size() > LOG_MAX:
		log.pop_front()


## The blow's kind as the crunch names it (light, medium, finisher, special, kick, punch, air_kick, bolt, parry), "kill" when it killed.
static func kind_of(info: HitInfo, victim: Node) -> String:
	if victim != null and KillStop.is_kill(victim):
		return "kill"
	return Crunch.kind_of(info, info.data if info != null else null)


## HitFeedback.apply (hero blows, R53Scope.flow()): the victim's freeze, raised by weight; f unchanged otherwise.
static func freeze(f: int, _dealt: int, weight: StringName, info: HitInfo, victim: Node) -> int:
	if info == null or weight == &"boss":
		return f
	var k: String = kind_of(info, victim)
	var want: int = f
	if k == "medium":
		want = int(FREEZE_MEDIUM.get(weight, f))
	elif Crunch.heavy(k) and k != "kill":
		want = int(FREEZE_HEAVY.get(weight, f))
	var out: int = clampi(maxi(f, roundi(float(want) * GameSettings.hitstop_strength())), 0, HitFeedback.HITSTOP_CAP)
	if out != f:
		_note("freeze", k, weight, f, out)
	return out


## Crunch.push_px (R53Scope.flow()): whole px by the victim's weight and the blow (kind "kill" / heavy / light); a rooted enemy keeps its multiplier.
static func push(kind: String, victim: Node, weight: StringName, run52_px: int) -> int:
	if weight == &"boss":
		return 0
	var row: Array = PUSH.get(weight, PUSH[&"medium"]) as Array
	var px: int = int(row[2]) if kind == "kill" else (int(row[1]) if Crunch.heavy(kind) else int(row[0]))
	if victim is IchorEnemy:
		px = roundi(float(px) * float((victim as IchorEnemy).data.get("crunch_push_mult", 1.0)))
	_note("push", kind, weight, run52_px, px)
	return px


## Crunch.land (R53Scope.flow()), after its own shake: a heavy enemy's heavy blow or kill shakes more (PixelCamera.shake keeps the larger).
## Returns the px of the shake now asked (the crunch's own when nothing is added).
static func shake_after(tree: SceneTree, run52_px: int, kind: String, victim: Node) -> int:
	var w: StringName = HitFeedback.weight_of(victim)
	if w != &"heavy" or tree == null:
		return run52_px
	var s: Vector2i = SHAKE_KILL_HEAVY if kind == "kill" else (SHAKE_HEAVY_ON_HEAVY if Crunch.heavy(kind) else Vector2i.ZERO)
	var n: int = clampi(floori(float(s.x) * GameSettings.shake_strength() + 0.001), 0, SHAKE_MAX.x)
	var cam: Camera2D = tree.root.get_camera_2d()
	if n <= run52_px or not (cam is PixelCamera):
		return run52_px
	(cam as PixelCamera).shake(n, mini(s.y, SHAKE_MAX.y))
	_note("shake", kind, w, run52_px, n)
	return n
