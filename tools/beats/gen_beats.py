"""Run 13 lane C: writes data/beats/*.json, one per beat. Edit the list here, run it, commit the JSON.
Run 18 B: several finale beats' JSON were edited by hand after this list (Runs 16-17): regenerating overwrites them. Check git diff and keep only your beat."""
import json, os
from pathlib import Path
OUT = str(Path(__file__).resolve().parent.parent.parent / "data" / "beats")
os.makedirs(OUT, exist_ok=True)

def op(op_name, **kw):
    d = {"op": op_name}
    d.update(kw)
    return d

def wait(f): return op("wait", f=f)
def freeze(f): return op("freeze", f=f)
def slow(scale, f): return op("slow", scale=scale, f=f)
def letterbox(px, in_f=0): return op("letterbox", px=px, in_f=in_f)
def pan(target, f, **kw): return op("pan", target=target, f=f, **kw)
def smash(target, dy=0, **kw): return op("smash", target=target, dy=dy, **kw)
UNSMASH = op("unsmash")
def shake(px, f): return op("shake", px=px, f=f)
def flash(c, f): return op("flash", colour=c, f=f)
# b2 critic: a full-screen flash hid him. The flash is now the silhouette frame: the world one colour, the fighters solid in the other, so he stays readable.
def sil(f, inverse=False): return op("silhouette", f=f, inverse=True) if inverse else op("silhouette", f=f)
def dip(db, f): return op("dip", db=db, f=f)
def cue(i): return op("cue", id=i)
def panel(i, f): return op("panel", id=i, f=f)
def card(t, f=150): return op("card", text=t, f=f)
def rings(t, dy=-24, fx="beat_rings"): return op("rings", target=t, dy=dy, fx=fx)
def sound(i): return op("sound", id=i)
def mark(n): return op("mark", name=n)
def control(on): return op("control", on=on)
def weather(to, f): return op("weather", to=to, f=f)
def follow(t, f): return op("follow", target=t, f=f)
def edge(f): return op("edge", f=f)
AURA = op("aura", on=True)

B = {}
def beat(id, kind, label, desc, cooldown, steps, **kw):
    d = {"id": id, "kind": kind, "label": label, "desc": desc, "cooldown": cooldown}
    d.update(kw)
    d["steps"] = steps
    B[id] = d

# ---- the finale (contract section 3; FINALE.md 5, 7, 9) ----
beat("finale_intro", "scene", "FINALE INTRO", "Desire's chamber: she is shown close, then the fight starts", 600, [
    control(False), letterbox(28, 10), wait(30),
    smash("boss", 0, alone_ok=True), dip(-18, 70), wait(50),
    UNSMASH, wait(16), letterbox(0, 8), wait(8), control(True),
], later="none")
beat("finale_t1", "scene", "FINALE: THROUGH THE WALL", "the last parry: freeze, her face, white, she goes through the wall", 600, [
    control(False), letterbox(28, 6), freeze(8), cue("cut"), wait(8),
    smash("boss", 0, with_hero=True), wait(40),
    UNSMASH, sil(3), wait(3),
    mark("thrown"), shake(4, 16), wait(60),
    letterbox(0, 10), wait(10), control(True), card("DESIRE", 180),
], ends_fight=True)
beat("finale_t2", "scene", "FINALE: OVER THE EDGE", "the hook bites: her hand on the line, she breaks, the ledge goes, black, the sky", 600, [
    control(False), letterbox(32, 6), freeze(6), wait(6),
    smash("boss", 0, with_hero=True), cue("cut"), wait(44),
    UNSMASH, mark("break"), shake(3, 20), wait(70),
    mark("drop"), shake(5, 24), wait(36),
    sil(30, True), mark("black"), wait(30),
    cue("fall_theme"), letterbox(0, 8), wait(8), control(True),
], ends_fight=True)
beat("finale_clash", "stinger", "FINALE: CLASH", "her grab parried: freeze, both faces, sparks. Gold: it is a parry", 240, [
    freeze(10), smash("boss", 0, with_hero=True), rings("hero", 0), wait(12), UNSMASH,
])
beat("finale_lightning", "stinger", "FINALE: LIGHTNING", "at half health: 3 frames of the two of you in black on white", 600, [
    op("silhouette", f=3), wait(3),
])
beat("finale_freeze", "scene", "FINALE: THE FREEZE", "the dive connects: everything stops, her eye, his hand", 600, [
    control(False), letterbox(40, 4), freeze(12), cue("cut"), dip(-60, 240), wait(12),
    panel("her_eye", 56), wait(56),
    panel("his_hand", 56), wait(56),
    smash("hero", 18), control(True),
], ends_fight=True, keep=["letterbox", "smash"], leads_into=["finale_kill", "finale_spare"])  # lane A (b3 critic): the choice held at 2x on the two of them
beat("finale_kill", "scene", "FINALE: KILL", "time slows, the last blow, silence, white", 600, [
    control(False), UNSMASH, letterbox(40, 0), slow(0.25, 40), dip(-60, 200), wait(40),
    mark("blow"), freeze(12), sil(6), shake(5, 20), weather(0.0, 240), wait(30),
    letterbox(0, 16), wait(16), control(True),
], ends_fight=True, leads_into=["finale_landing"])
beat("finale_spare", "scene", "FINALE: SPARE", "the line goes out and his hand closes on hers (the same framing as the opening's catch)", 600, [
    control(False), UNSMASH, letterbox(40, 0), mark("reach"), weather(0.0, 300), wait(30),
    panel("both_hands", 90), mark("catch"), wait(90),
    letterbox(0, 16), wait(16), control(True),
], ends_fight=True, leads_into=["finale_landing"])
beat("finale_landing", "scene", "FINALE: THE LANDING", "the last image: he lands (alone, or with her), held close at 2x", 600, [
    smash("hero", -28), wait(300), UNSMASH,
], ends_fight=True)
beat("opening_push", "scene", "OPENING: THE PUSH", "the sister's push: a held breath, and he goes over", 600, [
    control(False), letterbox(32, 8), wait(40), mark("push"), smash("hero", -24), shake(3, 14), wait(24), UNSMASH, wait(10),
    letterbox(0, 8), wait(8), control(True),
], later="none")
# Run 16 D (GG's addendum, section 4): the awakening in the opening fall. Small, mainly the eye: bars, the rain freezes (mark hush), the instant 2x
# on his head, the eye lights with one small sharp pulse and its trail streams (mark ignite), back to 1x, the rain falls again (mark release).
# No radial burst, no rays, no flash. 3.0 s; skippable like every scene. Session 3 (the Build 2 critic: "no punch": one frozen drawing for 105
# ticks): he is in his looping fall pose all through (coat and hair move), the close-up holds 20 ticks dark and 64 lit, the eye lights in
# three steps (dark, a spark, the full opal core with the pulse: EyeTrail.ignite).
beat("opening_awaken", "scene", "OPENING: THE AWAKENING", "the rain stops in the air, his eye lights, the trail streams from it", 600, [
    control(False), letterbox(28, 10), dip(-14, 170), mark("hush"), wait(44),
    smash("hero", -26), wait(20),
    mark("ignite"), wait(64),
    UNSMASH, wait(40),
    mark("release"), letterbox(0, 14), wait(14), control(True),
])
beat("opening_catch", "scene", "OPENING: THE CATCH", "a cut to a drawn close-up: Desire's huge hand rises out of the storm, he falls into it, the fingers close over him; then cut back (Run 18 B, GG: never a black screen, a flash or a comic panel)", 600, [
    control(False), letterbox(40, 0), op("closeup", id="hand_catch", f=96), mark("catch"), wait(96),
    letterbox(0, 16), wait(16), control(True),
], ends_fight=True)


# ---- the catalogue ----
def intro(id, label, name):
    beat(id, "scene", label, "the camera travels to it, it roars, the name card, then back and the fight starts", 900, [
        control(False), letterbox(28, 10), wait(20),
        pan("boss", 90), wait(102),
        smash("boss", 0, alone_ok=True), sound("boss_stagger_sting"), shake(4, 30), mark("roar"), wait(44),
        UNSMASH, wait(30),
        pan("home", 0), letterbox(0, 8), wait(8), control(True),
    ], later="none")
intro("worm_intro", "WORM INTRO", "THE VEINWYRM")
intro("golem_intro", "GOLEM INTRO", "THE CASTOFF")
beat("boss_phase", "scene", "BOSS PHASE CHANGE", "freeze, a 2x smash on the face or core, white, back", 900, [
    control(False), freeze(12), wait(12), smash("boss", 0, with_hero=True), wait(22), UNSMASH, sil(3), wait(3), control(True),
], ends_fight=False)
beat("poise_break", "stinger", "POISE BREAK", "slow motion and a white flash when a boss's poise breaks", 480, [
    slow(0.5, 10), sil(2), op("fx", id="beat_implosion", target="boss", dy=0), wait(10),
])
beat("big_skill", "stinger", "BIG SKILL", "an aura burst, 2x on him, a dip in the sound", 480, [
    AURA, smash("hero", -24), dip(-8, 30), wait(10), UNSMASH,
])
beat("awakening", "stinger", "AWAKENING", "the hair whitens a stage: a burst, 2x on him, a dip", 480, [
    AURA, smash("hero", -24), dip(-12, 40), wait(12), UNSMASH,
])
beat("parry_boss", "stinger", "PERFECT PARRY ON A BOSS", "freeze 3 and gold rings", 300, [
    freeze(3), rings("hero", 0), wait(3),
], leads_into=["finale_t1", "finale_clash"])
beat("low_health", "stinger", "LOW HEALTH", "crossing to the last point: a grey edge and the sound falls back; never loops", 1800, [
    edge(150), dip(-6, 90),
])
beat("boss_final_blow", "scene", "BOSS FINAL BLOW", "time slows, the last hit lands, silence", 600, [
    control(False), slow(0.3, 24), dip(-48, 90), wait(24), freeze(12), sil(3), weather(0.0, 240), wait(12), control(True),
], ends_fight=True)
beat("death", "scene", "DEATH", "2x on him, then the picture fades to ink", 300, [
    control(False), smash("hero", -24), dip(-24, 70), wait(40), UNSMASH, sil(16, True), wait(16), control(True),
], ends_fight=True, leads_into=["respawn"])
beat("respawn", "scene", "RESPAWN", "the camera rises from the ground to him (first time only)", 300, [
    pan("hero", 0, dy=40), pan("home", 30), wait(30),
], later="none")
beat("room_entry_rain", "scene", "RAIN ROOM ENTRY", "the camera starts high and tilts down as the rain falls (first time only; a room needs headroom above the view)", 600, [
    control(False), pan("hero", 0, dy=-480), wait(40), pan("home", 150), wait(150), control(True),
], later="none")
beat("area_arrival", "scene", "ARRIVAL IN A NEW AREA", "a wide pan across the place first (not wired to a room yet)", 900, [
    control(False), letterbox(24, 10), pan("boss", 80, dy=-40), wait(100), pan("home", 50), wait(50), letterbox(0, 8), wait(8), control(True),
], later="none")
beat("first_weapon", "scene", "FIRST WEAPON PICKUP", "a hold, a flash, the weapon's name (no pickup event in the game yet)", 900, [
    control(False), letterbox(24, 8), wait(20), sil(2), sound("name_card"), card("$text", 150), wait(90), letterbox(0, 8), wait(8), control(True),
], later="none")
beat("the_breath", "stinger", "THE BREATH", "the sound falls away for a second as you reach a boss door", 900, [
    dip(-14, 70),
])
beat("last_enemy", "stinger", "LAST ENEMY", "6 ticks of slow when the room is clear", 300, [
    slow(0.5, 6),
])
beat("first_latch", "stinger", "FIRST GRAPPLE LATCH", "once ever: freeze 4 on the latch", 300, [
    freeze(4), wait(4),  # Run 18 B (brief, Step 0): the round implosion on the first grapple is gone
], later="none")
beat("idle_look", "scene", "IDLE LOOK", "stand still 20 s: the camera drifts to the horizon; any input brings it back", 1800, [
    pan("hero", 240, dy=-70), wait(1200), pan("home", 40), wait(40),
], soft=True)
beat("name_of_place", "stinger", "NAME OF THE PLACE", "a small card as the iris opens", 600, [
    card("$text", 120),
])
beat("whip_to_objective", "scene", "WHIP TO THE OBJECTIVE", "a quick pan to a door that opened, and back (no event in the game yet)", 900, [
    control(False), pan("objective", 24, dy=-30), wait(54), pan("home", 18), wait(18), control(True),
])
beat("boss_half", "stinger", "BOSS HURT AT HALF", "the light gutters for a moment", 900, [
    sil(2, True), wait(2), dip(-8, 40),
])
beat("reflected_kill", "scene", "FOLLOW THE REFLECTED SHOT", "a parried shot is the killing blow: time slows and the camera rides it in", 600, [
    slow(0.5, 36), follow("shot", 36), wait(36), wait(18), pan("home", 16), wait(16),
], ends_fight=True, soft=True)
beat("fall_ground_close", "stinger", "THE GROUND IS CLOSE", "the wind cuts out in the last 300 m (lane A plays it)", 900, [
    dip(-30, 300),
])

for id, d in B.items():
    with open(os.path.join(OUT, id + ".json"), "w", encoding="utf-8", newline="\n") as f:
        json.dump(d, f, indent=1)
        f.write("\n")
print(len(B), "beats")
