#!/usr/bin/env python3
"""make_pages: write proofs/r5/sword_combo.html and proofs/r5/loco.html from the clip JSONs, the form check and the capture logs (Run 05 lane A, A-s2).

    python -I tools/pixellab/make_pages.py
"""
from __future__ import annotations

import glob
import html
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import form_check as fc  # noqa: E402
import pl_common as pc  # noqa: E402

ROOT = pc.ROOT
HP = ROOT / "assets" / "wip" / "hero_pixellab" / "clips"
STYLE = (ROOT / "proofs" / "r5" / "sword1.html").read_text(encoding="utf-8").split("<style>")[1].split("</style>")[0]


def clip_info(clip: str) -> dict:
    return json.loads((ROOT / "data/anim/hero_pl" / f"{clip}.json").read_text(encoding="utf-8"))


def table(clip: str) -> str:
    info = clip_info(clip)
    rows = ["<table><tr><th>drawing</th><th>hold (60 Hz f)</th><th>ms</th><th>starts at f</th></tr>"]
    t = 0
    for d, h in zip(info["drawings"], info["holds"]):
        rows.append("<tr><td>%s</td><td>%d</td><td>%.0f</td><td>%d</td></tr>" % (html.escape(d["name"]), h, h * 1000 / 60, t))
        t += h
    rows.append("<tr><td><b>total</b></td><td><b>%d</b></td><td><b>%.0f</b></td><td></td></tr></table>" % (t, t * 1000 / 60))
    return "".join(rows)


def form(clip: str, kind: str, loop: bool = False) -> str:
    fr = pc.load_frames(sorted(glob.glob(str(HP / clip / "d*.png"))))
    r = fc.check_frames(fr, kind, loop=loop)
    s = r["summary"]
    verdict = "PASS" if r["pass"] else "REJECT: " + "; ".join(r["fails"])
    return ('<p class="small">Form check (tools/pixellab/form_check.py, kind %s): <b>%s</b>. Body height per drawing %s px (idle 49), feet baseline spread %s px, '
            'colour histogram against the idle key (snapped the same way) %s, largest pixel-count jump %.0f%%, largest centre jump %s px. '
            'Every pixel is in the 48-colour master palette, alpha 0 or 255.</p>' % (kind, verdict, s["heights"], s["baseline_spread_px"], s["hist_intersection"], 100 * s["max_count_jump"], s["max_centre_jump_px"]))


def clip_block(title: str, clip: str, kind: str, folder: str, note: str, loop: bool = False) -> str:
    return ('<section><h2>%s</h2><p>%s</p><div class="row">'
            '<figure><img src="%s/%s_3x.gif" alt="%s 3x"><figcaption>%s, 3x (animated, over a faint idle ghost)</figcaption></figure>'
            '<figure><img src="%s/%s_1x.gif" alt="%s 1x"><figcaption>%s, 1x (game size)</figcaption></figure></div>'
            '<img src="%s/%s_filmstrip.png" class="strip" alt="filmstrip">%s%s</section>'
            % (html.escape(title), note, folder, clip, clip, clip, folder, clip, clip, clip, folder, clip, table(clip), form(clip, kind, loop)))


def page(title: str, body: str) -> str:
    return ('<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>%s</title>'
            "<style>%s</style></head><body><main>%s</main></body></html>" % (title, STYLE, body))


def events_table(log_path: Path) -> str:
    d = json.loads(log_path.read_text(encoding="utf-8"))
    rows = ["<table><tr><th>tick</th><th>sound id</th><th>files picked</th><th>event dB</th></tr>"]
    for i, r in enumerate(d["rows"]):
        for s in r.get("Visual", {}).get("sound", []):
            rows.append("<tr><td>%s</td><td>%s</td><td>%s</td><td>%s</td></tr>" % (r.get("f", i), html.escape(s["id"]), html.escape(", ".join(s["files"]) or "(no stream yet)"), s["db"]))
    rows.append("</table>")
    return "".join(rows)


COMBO_HEAD = """<h1>Sword combo with the PixelLab body (hits 1, 2, 3)</h1>
<p>Run 05, lane A, session 2, 8 Nov. The three ground hits of Ferrum with the NEW body (F2 BODY &gt; HERO BODY NEW), each a <code>*_pl.tres</code> twin of the old move, with lane B's arcs, hit boxes, thorns finisher and sounds.
Hit 1 is take A (Snap, GG to confirm): see <a href="sword1.html">sword1.html</a>. Nobody has judged the motion: <b>GG judges the video.</b></p>
<div class="card"><h2 style="margin-top:0">Engine capture: the full 3-hit combo, held button, twice</h2>
<video controls loop preload="metadata" src="sword_combo/new_pl_combo_sound.mp4" width="960"></video>
<p class="small">Godot Movie Maker capture in the combat lab (straw dummy), 60 fps, 3x, with the real arc sheets (<code>arc_sword_slash</code>, <code>arc_sword_double</code>), the thorns finisher and the dummy flashes.
<b>The sound is rebuilt, not recorded</b>: Godot's own audio track is saturated (lane B measured it), so <code>tools/pixellab/mix_engine_audio.py</code> mixes the files the engine itself picked
(the <code>SoundCues.id_log</code> rows of the capture log, table below) at the tick each call was made, with the layer gains of <code>data/attack_sounds.json</code>. Pitch variation is not applied.</p>
<div class="row"><figure><img src="sword_combo/new_pl_combo.gif" alt="combo gif" style="width:640px"><figcaption>the same capture as a GIF (2x, 30 fps)</figcaption></figure></div>
<img src="sword_combo/new_pl_combo_filmstrip.png" class="strip" alt="combo filmstrip"></div>
<section><h2>What the engine log says</h2><p>Drawings shown per tick (Bridge log, <code>new_pl_combo_log.json</code>): hit 1 f20-44 (26 ticks), hit 2 f45-70 (26 ticks), hit 3 f71-117 (37 ticks plus the hit-stop on contact).
Each sound is called on the frame its event table says: the whoosh on the smear drawing (-8 dB), the hit on the contact drawing.</p>"""

COMBO_TAIL = """<section><h2>Rejected takes</h2><table><tr><th>take</th><th>what</th><th>why</th></tr>
<tr><td>H2a</td><td>v3 guard to raised, 8 f</td><td>triple blade ghost, the blade held vertical with two hands (odd bracket)</td></tr>
<tr><td>H2b</td><td>pmm guard to raised</td><td>giant baked arcs on 2 drawings, then the pose held</td></tr>
<tr><td>H2c</td><td>v3 guard, no end key</td><td>clean but jumps from low to straight up with no cut; used as the source of the end key</td></tr>
<tr><td>H2d</td><td>v3 prestrike to raised</td><td>fragments, blade lost</td></tr>
<tr><td>H2f</td><td>pmm low to high</td><td>giant baked smear on 3 drawings</td></tr>
<tr><td>H3a, H3b, H3d</td><td>windup to guard / follow</td><td>huge baked arcs (cream, orange) touching the body on 2-3 drawings; their crouch drawings are the same pose H3e gives with one smear only</td></tr>
<tr><td>H3c</td><td>v3 windup, no end key</td><td>no smear but no cut either (raised, then a squat); one drawing used as a source for the key</td></tr>
<tr><td>H3f</td><td>pmm raise to crouch</td><td>giant baked arc over the whole body</td></tr>
<tr><td>R2h, R3i</td><td>recoveries</td><td>baked smear (R2h), blade swung overhead (R3i)</td></tr></table>
<p class="small">Every take starts from a snapped key (colours already in the hero palette). Takes that started from keys that were already lifted come back a step lighter, so their recipes say <code>lift: auto</code>
(one number per clip, chosen by the histogram match). Prompts and settings: <code>docs/pixellab_log.md</code>.</p></section>
<section><h2>Not verified</h2><ul><li>Motion and feel: only stills and numbers were looked at.</li>
<li>The arc against the body: in the stills the arcs look right on hit 1 and hit 3; on hit 2 <code>arc_sword_double</code> is a small piece next to the raised blade (it was drawn for the old rig's rising cut).</li>
<li>The sound mix is a rebuild from the engine log (see above), not a recording. The streams are lane B's, picked by name and level, not heard by anyone.</li>
<li>The hit rects of the twins come from lane B's arc pixels at runtime; not measured against the new body.</li></ul></section>"""

LOCO_HEAD = """<h1>Locomotion with the PixelLab body: jump, land, dash, hurt, death</h1>
<p>Run 05, lane A, session 2, 8 Nov. Every clip is built from snapped keys with the same method as sword hit 1: key poses first, takes from them, the clean drawings chosen, hand fixes listed in the recipe,
the form check on every drawing, timing ours. <b>GG judges the motion.</b> The cloth is lifted one step (default YES from main) so the jacket reads on the dark wall; one value (<code>CLOTH_LIFT</code>) flips it back.</p>
<div class="card"><h2 style="margin-top:0">Engine capture: four jumps (one a double jump), a dash</h2>
<video controls loop muted preload="metadata" src="loco/new_pl_loco.mp4" width="960"></video>
<p class="small">Godot Movie Maker, combat lab, F2 HERO BODY NEW on. Jumps at f40, f100, f160 + f176 (double jump), f280 and f340, a dash at f400.
<b>The run is not in this capture</b>: in a windowed Movie Maker run the tape's <code>move_right</code> hold is dropped after one tick, with the OLD rig too (checked: <code>proofs/r5/loco/old_rig_loco_log.json</code>, the hero stops at x 72).
Headless runs of the same tape run fine, so the numbers for the run below come from a headless log. No sound track: cloth_jump and cloth_land have no stream yet (lane B), the calls are in the log.</p>
<div class="row"><figure><img src="loco/new_pl_loco.gif" alt="loco gif" style="width:640px"><figcaption>the same capture as a GIF (2x, 30 fps)</figcaption></figure></div>
<img src="loco/new_pl_loco_filmstrip.png" class="strip" alt="loco filmstrip"></div>
<section><h2>Sound calls (engine log)</h2>"""

LOCO_MID = """<p class="small"><code>cloth_jump</code> on <code>Events.hero_jumped</code>, <code>cloth_land</code> on <code>Events.hero_landed</code> (only above 140 px/s).
<code>Events.hero_footstep(pos, foot, kind)</code> fires on run drawings 3 and 7 (the boot that comes down after a flight drawing; foot 0 then 1) and on landing (kind land).
The footstep signal has no listener yet: lane B / main plays <code>foot_&lt;surface&gt;</code> from it.</p></section>"""

LOCO_TAIL = """<section><h2>Foot slide of the run, measured in the engine (headless log)</h2>
<p>At the Crisp run speed (240 px/s = 4 px per tick) the planted boot, measured from the drawings' lowest row: <b>inside one drawing it moves with the hero, 4.0 px per tick</b> (a 3-tick drawing slides 8 px),
and at each drawing change it jumps back 3.0 to 5.4 px. Over a whole cycle the net drift is about zero (the drawings step back 9.5 px, the hero moves 9.6 px per drawing),
but it is a stepping slide, not a locked foot. <b>Not fixed</b>: the fix is a visual-only counter-offset while a drawing is held (the sprite moves back by the ground speed, snapped to whole pixels): one more step for session 3.</p></section>
<section><h2>Not verified</h2><ul><li>Motion and feel of every clip: stills and numbers only.</li>
<li>The run in a windowed capture (see above); the run drawings were seen only in the compositor GIF.</li>
<li>A real double jump (a somersault) take, DJ_double, exists (<code>takes/DJ_double</code>) but its drawings are jumbled and were not used: a double jump restarts the rise clip from the launch drawing.</li>
<li>Landing from a run keeps the run (no squash), by design; a hard landing uses the same clip as a soft one.</li></ul></section>"""


def main() -> int:
    combo = (COMBO_HEAD + events_table(ROOT / "proofs/r5/sword_combo/new_pl_combo_log.json") + "</section>"
             + clip_block("Hit 2: the rising cut", "sword_hit2", "attack", "sword_combo/sword_hit2",
                          "Low blade (6 f anticipation), smear drawing with the blade straight forward (2 f, arc <code>arc_sword_double</code> + whoosh), contact with the blade up (3 f + 6 f follow-through), recovery lowering the blade (9 f). "
                          "26 f = 433 ms. Drawings from take H2e (guard key to raised-blade key, v3), recovery from take R2i; the baked crescents on the smear and contact drawings were erased by hand rectangles (listed in the recipe).")
             + clip_block("Hit 3: the rooted finisher", "sword_hit3", "attack", "sword_combo/sword_hit3",
                          "The blade raised behind the head and held (13 f anticipation, heavy), a smear drawing with the blade out front (2 f, arc <code>arc_sword_slash</code> + whoosh), contact in a deep crouch "
                          "(4 f; <code>fin_thorns</code> fires here, only when he stands on the floor), 8 f follow-through, 10 f recovery rising. 37 f = 617 ms. Drawings from take H3e (raised key to crouch key, v3), recovery from take R3h (pmm). "
                          "The smear drawing's baked orange crescent was erased and its blade redrawn by hand (two 1 px lines).")
             + clip_block("Air hit", "sword_air", "air", "sword_combo/sword_air",
                          "Ferrum's air slash (5/3/12 = 20 f, the old move's totals). <b>Stand-in clip</b>: hit 1's drawings (take V1 and R2) floating 6 to 3 px above the feet line, the recovery easing down. New PixelLab art for an air pose with the sword (tucked legs) is not made yet. In the engine (<a href='sword_combo/new_pl_moves_sound.mp4'>new_pl_moves_sound.mp4</a>, f234 and f314) the air slash plays with the arc and the sounds; the up slash and the down-air were NOT captured in the engine (attacks aim at the mouse now and a tape cannot aim), they are only covered by the r5_a3 test, which makes them play.")
             + clip_block("Up slash", "sword_up", "attack", "sword_combo/sword_up",
                          "Ferrum's up + attack (6/4/14 = 24 f). Hit 2's rising-cut drawings (take H2e and R2i, same hand erases) with their own holds: 5 f low, 1 f smear, blade up 2 + 2 f, 14 f recovery.")
             + clip_block("Down-air (pogo)", "sword_down", "air", "sword_combo/sword_down",
                          "Ferrum's down + attack in the air (3/8/6 = 17 f). <b>Stand-in clip</b>: hit 3's crouch drawings (blade pointing down and forward, take H3e and R3h) floating 8 to 2 px above the feet line. A straight-down stab drawing is not made yet.")
             + COMBO_TAIL)
    (ROOT / "proofs/r5/sword_combo.html").write_text(page("Sword combo, PixelLab body", combo), encoding="utf-8")
    loco = (LOCO_HEAD + events_table(ROOT / "proofs/r5/loco/new_pl_loco_log.json") + LOCO_MID
            + clip_block("Jump: take-off and rise", "jump_rise", "air", "loco/jump_rise",
                         "Squash (2 f, 1-2 px lower than idle), launch (3 f), two tucked drawings, then the apex drawing (16 f in all; the last drawing holds while he rises). Drawings from take jump_pmm. "
                         "A double jump restarts the rise from the launch drawing (no second squash). Flight drawings float 3-6 px above the feet line, so the sprite stays close to the collider.")
            + clip_block("Jump: fall", "jump_fall", "air", "loco/jump_fall",
                         "Legs stretching down (7 f, the last drawing holds). Take J_fall (pmm from the tuck key). The hair came back darker in this take; the clip-wide auto lift keeps it inside the palette and the form check passes, but it is a little darker than the other drawings.")
            + clip_block("Jump: land", "jump_land", "air", "loco/jump_land",
                         "Touch, two squash drawings (the lowest is 10 px lower than standing), then rising and standing: 14 f, cut short when he runs on. Take J_land (pmm from the tuck key to the idle key).")
            + clip_block("Dash (ground and air, one clip)", "dash", "air", "loco/dash",
                         "The low lunge with the coat streaming (18 f, the last drawing holds). Take D_dash drawings 3-8 (drawings 0-2 had baked speed lines). Six drawings that differ only in the coat.")
            + clip_block("Hurt", "hurt", "air", "loco/hurt", "The flinch: head and chest back, arm out (12 f, holds while he is staggered). Take Hu_hurt drawings 4-7 (drawings 1-3 had red sparks baked in).")
            + clip_block("Death", "death", "down", "loco/death",
                         "Staggers, falls back, lies still (30 f, then holds the last drawing, lying, until the respawn). Take De_death (pmm from the idle key); a baked white spark on drawing 3 was erased by a hand rectangle. "
                         "Lying drawings are 12-13 px tall: kind <code>down</code> in the form check.")
            + clip_block("Run (v2, fixed)", "run", "run", "loco/run",
                         "GG's run v2 loop. Drawing 2 (a flight drawing) is nudged 1 px down in the recipe: the largest centre jump between drawings is now 1.97 px (limit 2, was 2.02). 20 f per loop, 3 + 2 ticks per drawing.", loop=True)
            + LOCO_TAIL)
    (ROOT / "proofs/r5/loco.html").write_text(page("Locomotion, PixelLab body", loco), encoding="utf-8")
    print("wrote proofs/r5/sword_combo.html and proofs/r5/loco.html")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
