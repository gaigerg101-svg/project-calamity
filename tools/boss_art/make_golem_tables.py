#!/usr/bin/env python3
"""Writes the Golem's pose tables: data/anim/boss_golem_<move>.json (Night 02, lane B).

A pose table is the source of the drawings: tools/boss_art/export_golem.mjs reads these files, renders every pose with
tools/boss_art/golem_rig.mjs and writes the sheets. Each file: the pixelfx move it starts from (`source`), the poses (only
the fields that differ from the rig's REST pose), and the `timeline`: [pose, 60 Hz ticks to hold]. For attacks, `attack`
names the entry of data/bosses/golem.json and the exporter checks that startup + active + recovery equals the timeline's length.
Edit this script (or the JSON) and run: python tools/boss_art/make_golem_tables.py && node tools/boss_art/export_golem.mjs
"""
import json
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent.parent / "data" / "anim"


def w(move, source, poses, timeline, loop=False, attack=None, note=None):
    d = {"move": move, "source": source, "loop": loop}
    if attack:
        d["attack"] = attack
    if note:
        d["note"] = note
    d["poses"] = poses
    d["timeline"] = timeline
    (OUT / f"boss_golem_{move}.json").write_text(json.dumps(d, indent=1) + "\n", encoding="utf-8", newline="\n")


def R(**k):
    return k


w("idle", "own: a breath like the hero's idle, 4 drawings so the head and hands lag the chest by one drawing",
  {"a": R(), "b": R(rise=1, head=[0, -1], hand_r=[46, -47], hand_l=[-46, -47]),
   "c": R(rise=2, head=[0, -1], hand_r=[46, -48], hand_l=[-46, -48]), "d": R(rise=1, head=[0, 0], hand_r=[46, -47], hand_l=[-46, -47])},
  [["a", 16], ["b", 14], ["c", 16], ["d", 14]], loop=True)

w("walk", "own: a slow stone shuffle (the foot that swings lifts 4 px and steps 5 px, the body dips 1 px on each footfall, the arms counter-swing)",
  {"s0": R(crouch=1, lean=1),
   "s1": R(lift_r=4, step_r=5, rise=1, lean=1, hand_l=[-47, -44], hand_r=[45, -48]),
   "s2": R(step_r=5, crouch=1, lean=2, hand_l=[-48, -42], hand_r=[44, -50]),
   "s3": R(crouch=1, lean=1),
   "s4": R(lift_l=4, step_l=5, rise=1, lean=1, hand_r=[47, -44], hand_l=[-45, -48]),
   "s5": R(step_l=5, crouch=1, lean=2, hand_r=[48, -42], hand_l=[-44, -50])},
  [["s0", 6], ["s1", 10], ["s2", 8], ["s3", 6], ["s4", 10], ["s5", 8]], loop=True)

w("slam", "pixelfx moves/earth-stomp: knee up (lead 0.36 s), freeze on contact (0.1 s), recover 1.1 s. Here about 1.5x slower so it reads: both knees bend "
  "(12 f), rise on the toes with both arms high (22 f), slam both fists into the floor (contact f34), stay down, get up. Pairs with impacts/ground-slam.",
  {"crouch": R(crouch=16, lean=-4, hand_r=[40, -40], hand_l=[-40, -40], fd_r="f", fd_l="f", eye=2),
   "open": R(crouch=8, lean=-5, hand_r=[70, -92], hand_l=[-70, -92], fd_r="u", fd_l="u", bend_r=-1, bend_l=-1, eye=2),
   "raised": R(rise=3, lean=-5, hand_r=[42, -120], hand_l=[-42, -120], fd_r="u", fd_l="u", bend_r=-1, bend_l=-1, look=1, eye=3, shake=1),
   "slam": R(crouch=10, lean=4, hand_r=[44, -14], hand_l=[-44, -14], eye=3, shake=1, look=-1),
   "pressed": R(crouch=8, lean=3, hand_r=[44, -14], hand_l=[-44, -14], eye=2, look=-1),
   "rise": R(crouch=4, lean=1, hand_r=[44, -30], hand_l=[-44, -30], eye=2),
   "rest": R(eye=1)},
  [["crouch", 12], ["open", 8], ["raised", 14], ["slam", 10], ["pressed", 14], ["rise", 14], ["rest", 10]],
  attack="slam", note="startup 34 (f0-33), active 6 (f34-39), recovery 42")

w("fist", "pixelfx melee/thrust: stance, BACK (lead 0.46 s), crouch, LUNGE snap at contact, hold 0.3 s, recover 0.7 s. Here: lean back and glow gold "
  "(28 f, the parry tell), launch the right fist (flight 22 f), pull it back on the chain, catch it.",
  {"stance": R(lean=-2, hand_r=[40, -54], hand_l=[-40, -52], fd_r="f", fd_l="f", eye=2),
   "back": R(lean=-11, crouch=5, hand_r=[20, -62], hand_l=[-42, -56], fd_r="f", fd_l="f", tell_r=1, eye=3, look=1),
   "coil": R(lean=-14, crouch=7, hand_r=[10, -60], hand_l=[-42, -56], fd_r="f", fd_l="f", tell_r=1, eye=3, shake=1),
   "launch": R(lean=6, crouch=3, hand_r=[83, -52], hand_l=[-40, -52], fist_r="gone", fd_l="f", eye=3),
   "pull": R(lean=-2, crouch=1, hand_r=[64, -62], hand_l=[-40, -52], fist_r="gone", fd_l="f", eye=2, shake=1),
   "catch": R(lean=-1, hand_r=[56, -62], hand_l=[-40, -52], fd_r="f", fd_l="f", eye=2, shake=1),
   "rest": R(eye=1)},
  [["stance", 4], ["back", 16], ["coil", 10], ["launch", 22], ["pull", 10], ["catch", 8], ["rest", 12]],
  attack="fist", note="startup 30 (f0-29), active 22 (f30-51: the fist is out), recovery 30")

w("lob", "pixelfx nature/boulder (a spinning boulder arcs right, smashes into the floor): crouch and tear a rock from the floor (14 f), lift it (14 f), "
  "cock it behind the head (12 f), throw (the boulder leaves on f40), follow through.",
  {"grab": R(crouch=12, lean=3, hand_r=[30, -12], fist_r="open", fd_r="d", bend_r=1, hand_l=[-38, -44], eye=2),
   "lift": R(crouch=4, hand_r=[36, -98], fist_r="rock", fd_r="u", bend_r=-1, hand_l=[-40, -48], eye=2),
   "cock": R(lean=-6, hand_r=[26, -110], fist_r="rock", fd_r="u", bend_r=-1, hand_l=[-40, -50], eye=3, shake=1, look=1),
   "throw": R(lean=6, crouch=2, hand_r=[72, -84], fist_r="open", fd_r="f", bend_r=-1, hand_l=[-42, -52], eye=3),
   "follow": R(lean=4, crouch=1, hand_r=[58, -58], fist_r="open", fd_r="f", hand_l=[-42, -48], eye=2),
   "rest": R(eye=1)},
  [["grab", 14], ["lift", 14], ["cock", 12], ["throw", 6], ["follow", 18], ["rest", 12]],
  attack="lob", note="startup 40, active 6 (the throw; the boulder leaves on f40), recovery 30")

w("claw", "pixelfx melee/claw-swipe (three marks rake, hot to cold): the free hand swings back and low (14 f), cocks (8 f), then rakes UP and forward "
  "(8 f active) to catch whoever is in the air.",
  {"back": R(lean=-4, crouch=4, hand_r=[8, -34], fist_r="claw", fd_r="u", bend_r=1, hand_l=[-40, -50], eye=3, crack=2),
   "cock": R(lean=-7, crouch=6, hand_r=[0, -30], fist_r="claw", fd_r="u", bend_r=1, hand_l=[-40, -50], eye=3, crack=3, shake=1),
   "swipe": R(lean=7, crouch=2, hand_r=[78, -106], fist_r="claw", fd_r="u", bend_r=-1, hand_l=[-40, -50], eye=3, crack=3),
   "follow": R(lean=5, hand_r=[70, -84], fist_r="claw", fd_r="u", bend_r=-1, hand_l=[-40, -50], eye=2, crack=2),
   "rest": R(eye=2, crack=2)},
  [["back", 14], ["cock", 8], ["swipe", 8], ["follow", 14], ["rest", 16]],
  attack="claw", note="startup 22, active 8, recovery 30")

w("meteor", "pixelfx moves/meteor-call (a long chant, he points, a burning rock comes down): both arms up with open hands and the head back, the chest "
  "blazing (50 f, rubble spawns over the arena while he chants), then both arms drop (10 f), recover.",
  {"raise": R(rise=2, lean=-3, hand_r=[40, -118], hand_l=[-40, -118], fist_r="open", fist_l="open", fd_r="u", fd_l="u", bend_r=-1, bend_l=-1, look=1, eye=3, crack=3, shake=1),
   "chant": R(rise=3, lean=-4, hand_r=[44, -122], hand_l=[-44, -122], fist_r="open", fist_l="open", fd_r="u", fd_l="u", bend_r=-1, bend_l=-1, look=1, eye=3, crack=3, shake=1),
   "drop": R(crouch=6, lean=4, hand_r=[44, -34], hand_l=[-44, -34], eye=3, crack=3, look=-1),
   "rest": R(eye=2, crack=2)},
  [["raise", 20], ["chant", 30], ["drop", 10], ["drop", 14], ["rest", 20]],
  attack="meteor", note="startup 50, active 10 (the drop), recovery 34")

w("crack", "own, beats from pixelfx moves/meteor-call's flare: flinch, hunch (clench), roar with the arms flung wide while the chest cracks open with gold "
  "light (calamity/charge-motes and fire/flame-pillar recoloured gold are spawned by the game), settle.",
  {"flinch": R(lean=-6, look=1, eye=2, crack=1, shake=2),
   "hunch": R(crouch=14, lean=2, hand_r=[30, -46], hand_l=[-30, -46], fd_r="f", fd_l="f", eye=2, crack=1, shake=2, look=-1),
   "clench": R(crouch=14, lean=2, hand_r=[30, -46], hand_l=[-30, -46], fd_r="f", fd_l="f", eye=3, crack=2, shake=2, look=-1),
   "roar": R(rise=4, lean=-8, hand_r=[68, -86], hand_l=[-68, -86], fist_r="open", fist_l="open", fd_r="u", fd_l="u", bend_r=-1, bend_l=-1, look=1, eye=3, crack=3, shake=1),
   "settle": R(eye=2, crack=2)},
  [["flinch", 10], ["hunch", 14], ["clench", 14], ["roar", 34], ["settle", 28]],
  note="100 f: the Golem cannot be hurt and does nothing else")

w("stun", "own: the parried fist slams back into the chest: the head snaps back (8 f), then it reels, head down, arms hanging (the game loops drawings 1-2 while stunned)",
  {"snap": R(lean=-9, look=1, hand_r=[40, -50], hand_l=[-40, -50], eye=3, shake=2),
   "dazed_a": R(crouch=5, lean=5, look=-1, head=[-2, 0], hand_r=[38, -28], hand_l=[-38, -28], eye=1),
   "dazed_b": R(crouch=6, lean=6, look=-1, head=[2, 1], hand_r=[40, -26], hand_l=[-40, -26], eye=1)},
  [["snap", 8], ["dazed_a", 18], ["dazed_b", 18], ["dazed_a", 18]])

w("hurt", "own: a 12 f flinch; the game flashes the whole drawing white for 2 f",
  {"a": R(lean=-4, look=1, eye=3), "b": R(lean=-2, eye=2)}, [["a", 6], ["b", 6]])

w("kneel", "own: the plea. Both knees go down (the same knee bend as the slam), the hands come together, open and cupped like a cradle, the head bows.",
  {"bend": R(crouch=10, lean=1, hand_r=[36, -44], hand_l=[-36, -44], fd_r="f", fd_l="f", eye=2),
   "down": R(kneel=0.6, lean=2, hand_r=[24, -38], hand_l=[-24, -38], fist_r="cupped", fist_l="cupped", look=-1, eye=1),
   "cradle": R(kneel=1, lean=2, hand_r=[16, -34], hand_l=[-16, -34], fist_r="cupped", fist_l="cupped", look=-1, eye=1, slump=0.15)},
  [["bend", 12], ["down", 14], ["cradle", 14]], note="40 f")

w("cradle", "own: the held plea: kneeling, head bowed, hands cupped, a slow 2-drawing breath (no glow pulse, the music is gone)",
  {"a": R(kneel=1, lean=2, hand_r=[16, -34], hand_l=[-16, -34], fist_r="cupped", fist_l="cupped", look=-1, eye=1, slump=0.15),
   "b": R(kneel=1, lean=2, rise=1, hand_r=[16, -35], hand_l=[-16, -35], fist_r="cupped", fist_l="cupped", look=-1, eye=1, slump=0.15, head=[0, -1])},
  [["a", 32], ["b", 32]], loop=True)

w("swat", "pixelfx melee/claw-swipe slowed to a third: while kneeling the right hand opens and lifts slowly (60 f), turns, brushes forward in one gentle swat "
  "(8 f active), and goes back to the cradle (42 f). Low and slow, never a strike: the hero can stand clear with a step back or a dash.",
  {"lift": R(kneel=1, lean=1, hand_r=[48, -56], fist_r="open", fd_r="f", bend_r=1, hand_l=[-16, -34], fist_l="cupped", look=-1, eye=1, slump=0.1),
   "high": R(kneel=1, lean=-1, hand_r=[46, -84], fist_r="open", fd_r="f", bend_r=-1, hand_l=[-16, -34], fist_l="cupped", look=0, eye=1, slump=0.1),
   "swat": R(kneel=1, lean=3, hand_r=[78, -60], fist_r="open", fd_r="f", bend_r=-1, hand_l=[-16, -34], fist_l="cupped", look=-1, eye=1, slump=0.1),
   "back": R(kneel=1, lean=2, hand_r=[40, -44], fist_r="open", fd_r="f", hand_l=[-16, -34], fist_l="cupped", look=-1, eye=1, slump=0.15),
   "cradle": R(kneel=1, lean=2, hand_r=[16, -34], hand_l=[-16, -34], fist_r="cupped", fist_l="cupped", look=-1, eye=1, slump=0.15)},
  [["lift", 30], ["high", 30], ["swat", 8], ["back", 20], ["cradle", 22]],
  attack="swat", note="startup 60, active 8, recovery 42")

w("spare", "own: it lowers its hands and powers down: the cradle opens (20 f), the hands sink to the floor (30 f), the eyes go dark (20 f), the glow is gone (20 f)",
  {"open": R(kneel=1, lean=2, hand_r=[26, -34], hand_l=[-26, -34], fist_r="open", fist_l="open", fd_r="f", fd_l="f", look=-1, eye=1, slump=0.15),
   "lower": R(kneel=1, lean=2, hand_r=[40, -14], hand_l=[-40, -14], fist_r="open", fist_l="open", fd_r="d", fd_l="d", look=-1, eye=1, slump=0.3),
   "dim": R(kneel=1, lean=3, hand_r=[40, -12], hand_l=[-40, -12], fist_r="open", fist_l="open", fd_r="d", fd_l="d", look=-1, eye=0, slump=0.6),
   "off": R(kneel=1, lean=3, hand_r=[40, -12], hand_l=[-40, -12], fist_r="open", fist_l="open", fd_r="d", fd_l="d", look=-1, eye=0, slump=1)},
  [["open", 20], ["lower", 30], ["dim", 20], ["off", 20]], note="90 f; the last drawing is the Golem for ever after")

w("kill", "own: the gold bursts out of it: the head snaps back and the hands fly open (10 f), the chest and every crack blaze (14 f, the burst flies into the hero), "
  "the light drains (20 f), it goes dark (26 f).",
  {"brace": R(kneel=1, lean=-2, hand_r=[52, -52], hand_l=[-52, -52], fist_r="open", fist_l="open", fd_r="u", fd_l="u", bend_r=-1, bend_l=-1, look=1, eye=3, crack=3, shake=2),
   "burst": R(kneel=1, lean=-3, hand_r=[64, -70], hand_l=[-64, -70], fist_r="open", fist_l="open", fd_r="u", fd_l="u", bend_r=-1, bend_l=-1, look=1, eye=3, crack=3, shake=2),
   "fade": R(kneel=1, lean=1, hand_r=[48, -40], hand_l=[-48, -40], fist_r="open", fist_l="open", fd_r="d", fd_l="d", look=0, eye=2, crack=2, shake=1, slump=0.3),
   "dark": R(kneel=1, lean=3, hand_r=[40, -12], hand_l=[-40, -12], fist_r="open", fist_l="open", fd_r="d", fd_l="d", look=-1, eye=0, crack=0, slump=1)},
  [["brace", 10], ["burst", 14], ["fade", 20], ["dark", 26]], note="70 f; the last drawing is the dead Golem")

print(sorted(p.name for p in OUT.glob("boss_golem_*.json")))
