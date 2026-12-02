#!/usr/bin/env python3
"""Port Demo 2's tuned hero movement into Demo 3 (kickoff section 9.2).

Reads Demo 2 (READ ONLY): data/movement.json profiles.sword and data/config.json
(movement, feel, combat, dodge). Body- and frame-based values copy 1:1; m/s values
convert with 26.667 px per m (1.8 m body = 48 px).

Writes:
  data/tuning/hero.tres        TuningData with a `sources` note on every value
  tests/feel_targets.json      fingerprint targets, simulated with Demo 2's own
                               integrators (sim_hop, the legacy dash model)
  docs/kickoff/MOVEMENT_PORT.md  the movement-port table (pasted into TRANSITION_PLAN.md)

Run:  python tools/port_tuning.py [--demo2 C:/Users/gaige/calamity-demo-2]
"""
from __future__ import annotations

import argparse
import json
import math
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DT = 1.0 / 60.0
BODY_M = 1.8
BODY_PX = 48.0
PX_PER_M = BODY_PX / BODY_M  # 26.667


def m(v: float) -> float:
    """metres (or m/s, m/s^2) -> pixels."""
    return v * PX_PER_M


# ---------------------------------------------------------------- Demo 2 sims
def sim_hop(v0: float, g: float, fg: float, cap: float, hang_v: float = 0.0, hang_mult: float = 1.0):
    """Demo 2 Config.sim_hop (+ the optional apex hang, off by default)."""
    y, v, apex = 0.0, v0, 0.0
    for n in range(1, 900):
        if n > 1:
            grav = g if v > 0.0 else fg
            if abs(v) < hang_v:
                grav *= hang_mult
            v = max(v - grav * DT, -cap)
        ny = y + v * DT
        if n > 1 and ny <= 0.0:
            return float(n - 1) + y / max(y - ny, 1e-6), apex
        y = ny
        apex = max(apex, y)
    return 900.0, apex


def demo2_derive(p: dict, body: float) -> dict:
    """Demo 2 Config.derive_profile, verbatim maths (units follow `body`)."""
    h = float(p["fh_height_bodies"]) * body
    fall_mult = float(p["fall_gravity_mult"])
    ftmf = float(p["frames_to_max_fall"])
    target = float(p["fh_airtime_f"]) + 0.5
    lo, hi = 0.05, 3.0
    for _ in range(48):
        t = (lo + hi) * 0.5
        g = 2.0 * h / (t * t)
        v0 = 2.0 * h / t - 0.5 * g * DT
        if sim_hop(v0, g, g * fall_mult, g * fall_mult * ftmf * DT)[0] < target:
            lo = t
        else:
            hi = t
    t_apex = (lo + hi) * 0.5
    g = 2.0 * h / (t_apex * t_apex)
    fg = g * fall_mult
    cap = fg * ftmf * DT
    v_full = 2.0 * h / t_apex - 0.5 * g * DT
    st = float(p["sh_airtime_f"]) + 0.5
    vlo, vhi = 0.5, v_full
    for _ in range(48):
        vm = (vlo + vhi) * 0.5
        if sim_hop(vm, g, fg, cap)[0] < st:
            vlo = vm
        else:
            vhi = vm
    v_short = (vlo + vhi) * 0.5
    full_air, full_apex = sim_hop(v_full, g, fg, cap)
    short_air, short_apex = sim_hop(v_short, g, fg, cap)
    return {
        "gravity": g, "fall_gravity": fg, "max_fall": cap, "jump_speed": v_full,
        "short_hop_speed": v_short, "full_airtime": full_air, "full_apex": full_apex,
        "short_airtime": short_air, "short_apex": short_apex,
    }


def move_toward(a: float, b: float, d: float) -> float:
    if abs(b - a) <= d:
        return b
    return a + d if b > a else a - d


def demo2_run_start(p: dict) -> dict:
    """Demo 2 legacy ground model from rest with the stick held (player.gd
    _start_dash / _ground_move_legacy): frame 0 sets the dash start speed, then
    the dash accelerates toward run x dash_mult for dash_frames, then run."""
    run = float(p["run_speed"])
    dash_v = run * float(p["dash_speed_mult"])
    acc = float(p["ground_accel"]) * DT
    v = run * float(p["dash_speed_mult"]) * float(p["dash_start_frac"])
    x = v * DT
    frames_to_run = None
    dash_dist = None
    state_frame = 0
    state = "dash"
    for k in range(1, 240):
        state_frame += 1
        if state == "dash":
            v = move_toward(v, dash_v, acc)
            if state_frame >= int(p["dash_frames"]):
                state = "run"
                dash_dist = x + v * DT
        else:
            v = move_toward(v, run, acc)
        x += v * DT
        if frames_to_run is None and v >= run - 1e-9:
            frames_to_run = k
        if state == "run" and frames_to_run is not None and dash_dist is not None:
            break
    return {"frames_to_full_run": frames_to_run, "dash_distance_m": dash_dist}


# ---------------------------------------------------------------- tres writer
def tres_value(v) -> str:
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, int):
        return str(v)
    if isinstance(v, float):
        s = repr(round(v, 4))
        return s if ("." in s or "e" in s) else s + ".0"
    if isinstance(v, list):
        return "PackedFloat32Array(" + ", ".join(tres_value(float(x)) for x in v) + ")"
    raise TypeError(v)


def esc(s: str) -> str:
    return s.replace("\\", "\\\\").replace('"', '\\"')


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--demo2", default="C:/Users/gaige/calamity-demo-2")
    args = ap.parse_args()
    d2 = Path(args.demo2)
    mv = json.loads((d2 / "data/movement.json").read_text(encoding="utf-8"))
    cfg = json.loads((d2 / "data/config.json").read_text(encoding="utf-8"))
    p = mv["profiles"]["sword"]
    cm, cf, cd = cfg["movement"], cfg["feel"], cfg["dodge"]
    src_mv = "Demo 2 data/movement.json profiles.sword."
    src_cm = "Demo 2 data/config.json movement."
    src_cf = "Demo 2 data/config.json feel."
    src_cd = "Demo 2 data/config.json dodge."

    # (key, value, source note)
    rows: list[tuple[str, object, str]] = [
        ("body_px", BODY_PX, "kickoff 3: hero standing height 48 px = 1 body (Demo 2 body 1.8 m)"),
        ("fh_airtime_f", int(p["fh_airtime_f"]), src_mv + "fh_airtime_f (1:1, frames)"),
        ("sh_airtime_f", int(p["sh_airtime_f"]), src_mv + "sh_airtime_f (1:1, frames)"),
        ("fh_height_bodies", float(p["fh_height_bodies"]), src_mv + "fh_height_bodies (1:1, bodies)"),
        ("fall_gravity_mult", float(p["fall_gravity_mult"]), src_mv + "fall_gravity_mult (1:1)"),
        ("frames_to_max_fall", int(p["frames_to_max_fall"]), src_mv + "frames_to_max_fall (1:1, frames)"),
        ("fast_fall_mult", float(p["fast_fall_mult"]), src_mv + "fast_fall_mult (1:1, top-speed mult)"),
        ("fast_fall_gravity_mult", float(p["fast_fall_gravity_mult"]), src_mv + "fast_fall_gravity_mult (1:1)"),
        ("fast_fall_grace_f", int(cm["fast_fall_grace_frames"]), src_cm + "fast_fall_grace_frames (1:1, frames)"),
        ("jump_cut_frac", 0.45, "kickoff 5.1: releasing jump cuts upward speed to 45% (new in Demo 3)"),
        ("apex_hang_speed_px_s", round(m(float(cf["apex_speed"])), 2), src_cf + "apex_speed 2.6 m/s x 26.667 (Demo 2 used it for the apex pose; kickoff 5.1 makes it the apex-hang speed band)"),
        ("apex_hang_gravity_mult", float(cf["apex_tuck"]), src_cf + "apex_tuck 0.93 (Demo 2 apex pose scale; kickoff 5.1 makes it the apex gravity multiplier)"),
        ("double_jump_frac", float(p["double_jump_frac"]), src_mv + "double_jump_frac (1:1)"),
        ("jumpsquat_f", int(p["jumpsquat_frames"]), src_mv + "jumpsquat_frames (1:1, frames)"),
        ("short_hop_grace_f", int(cm["short_hop_grace_frames"]), src_cm + "short_hop_grace_frames (1:1, frames)"),
        ("landing_lag_f", int(p["landing_lag_frames"]), src_mv + "landing_lag_frames (1:1, frames)"),
        ("air_to_run_ratio", float(p["air_to_run_ratio"]), src_mv + "air_to_run_ratio (1:1)"),
        ("frames_to_full_drift", int(p["frames_to_full_drift"]), src_mv + "frames_to_full_drift (1:1, frames)"),
        ("air_friction_frac", float(p["air_friction_frac"]), src_mv + "air_friction_frac (1:1)"),
        ("run_speed_px_s", round(m(float(p["run_speed"])), 2), src_mv + "run_speed %.2f m/s x 26.667" % p["run_speed"]),
        ("walk_speed_px_s", round(m(float(p["walk_speed"])), 2), src_mv + "walk_speed %.2f m/s x 26.667" % p["walk_speed"]),
        ("ground_accel_px_s2", round(m(float(p["ground_accel"])), 1), src_mv + "ground_accel %g m/s^2 x 26.667" % p["ground_accel"]),
        ("ground_friction_px_s2", round(m(float(p["ground_friction"])), 1), src_mv + "ground_friction %g m/s^2 x 26.667" % p["ground_friction"]),
        ("dash_speed_mult", float(p["dash_speed_mult"]), src_mv + "dash_speed_mult (1:1; the run-start burst)"),
        ("dash_start_frac", float(p["dash_start_frac"]), src_mv + "dash_start_frac (1:1)"),
        ("dash_f", int(p["dash_frames"]), src_mv + "dash_frames (1:1, frames)"),
        ("skid_f", int(p["skid_frames"]), src_mv + "skid_frames (1:1, frames)"),
        ("run_threshold", float(cfg["input"]["run_threshold"]), "Demo 2 data/config.json input.run_threshold (1:1)"),
        ("coyote_f", int(cm["coyote_frames"]), src_cm + "coyote_frames (1:1, frames)"),
        ("jump_buffer_f", int(cm["jump_buffer_frames"]), src_cm + "jump_buffer_frames (1:1, frames)"),
        ("input_buffer_f", int(cm["input_buffer_frames"]), src_cm + "input_buffer_frames (1:1, frames)"),
        ("corner_head_px", 4, "kickoff 5.1: head bump nudge up to 4 px (new in Demo 3)"),
        ("corner_lip_px", 3, "kickoff 5.1: roll into a ledge lip nudges up to 3 px (new in Demo 3)"),
        ("mantle_reach_px", 6, "kickoff 5.1: auto mantle when the hands are within 6 px of a ledge top (new in Demo 3)"),
        ("mantle_f", 8, "new in Demo 3: mantle duration, starting guess"),
        ("drop_through_f", int(cm["drop_through_frames"]), src_cm + "drop_through_frames (1:1, frames)"),
        ("roll_distance_px", 120.0, "kickoff 5.1: roll about 2.5 bodies (Demo 2 dodge.roll_distance was 3.2 m = 85 px)"),
        ("roll_f", int(cd["roll_frames"]), src_cd + "roll_frames (1:1, frames)"),
        ("roll_invuln_start_f", int(cd["roll_invuln_start"]), src_cd + "roll_invuln_start (1:1, frames)"),
        ("roll_invuln_end_f", int(cd["roll_invuln_end"]), src_cd + "roll_invuln_end (1:1, frames)"),
        ("roll_cooldown_f", int(cd["roll_cooldown_frames"]), src_cd + "roll_cooldown_frames (1:1, frames)"),
        ("pogo_height_bodies", 1.25, "new in Demo 3 (kickoff 5.1 pogo as a base move): bounce apex, starting guess"),
        ("hazard_damage", 1, "kickoff 5.1: spikes and pits cost a little HP, never a full death"),
        ("hazard_freeze_f", 12, "new in Demo 3: freeze before the hazard respawn, starting guess"),
        ("hitstop_base", float(cf["hitstop_base"]), src_cf + "hitstop_base (1:1, frames)"),
        ("hitstop_k", float(cf["hitstop_k"]), src_cf + "hitstop_k (1:1)"),
        ("hitstop_min", int(cf["hitstop_min"]), src_cf + "hitstop_min (1:1, frames)"),
        ("hitstop_cap", int(cf["hitstop_cap"]), src_cf + "hitstop_cap (1:1, frames)"),
        ("hitstop_tier_mult", [float(cf["hitstop_t1"]), float(cf["hitstop_t2"]), float(cf["hitstop_t3"]), float(cf["hitstop_t4"])],
         src_cf + "hitstop_t1..t4 (1:1)"),
    ]

    lines = [
        '[gd_resource type="Resource" script_class="TuningData" load_steps=2 format=3]',
        "",
        '[ext_resource type="Script" path="res://game/actors/tuning_data.gd" id="1_tuning"]',
        "",
        "[resource]",
        'script = ExtResource("1_tuning")',
    ]
    for key, val, _ in rows:
        lines.append(f"{key} = {tres_value(val)}")
    lines.append("sources = Dictionary[StringName, String]({")
    lines.append(",\n".join(f'&"{k}": "{esc(s)}"' for k, _, s in rows))
    lines.append("})")
    out = ROOT / "data/tuning/hero.tres"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")

    # ---- fingerprint targets from Demo 2's own maths (in bodies + frames)
    d2_air = demo2_derive(p, 1.0)  # body units
    run_start = demo2_run_start(p)
    targets = {
        "_about": "Feel-fingerprint targets simulated from Demo 2's own integrators "
                  "(Config.derive_profile + sim_hop, player.gd legacy dash model) by tools/port_tuning.py. "
                  "Demo 2 itself was NOT run: running it would write import caches into the read-only Demo 2.",
        "full_hop_apex_bodies": round(d2_air["full_apex"], 4),
        "full_hop_apex_tol_frac": 0.02,
        "full_hop_airtime_f": math.floor(d2_air["full_airtime"]),
        "short_hop_airtime_f": math.floor(d2_air["short_airtime"]),
        "airtime_tol_f": 1,
        "frames_to_full_run": run_start["frames_to_full_run"],
        "frames_to_full_run_tol": 1,
        "dash_distance_bodies": round(run_start["dash_distance_m"] / BODY_M, 4),
        "dash_distance_tol_frac": 0.05,
        "skid_f": int(p["skid_frames"]),
        "coyote_f": int(cm["coyote_frames"]),
        "jump_buffer_f": int(cm["jump_buffer_frames"]),
    }
    (ROOT / "tests").mkdir(exist_ok=True)
    (ROOT / "tests/feel_targets.json").write_text(json.dumps(targets, indent=2) + "\n", encoding="utf-8", newline="\n")

    # ---- movement port table (markdown)
    md = ["# Movement port table", "",
          "Generated by `tools/port_tuning.py` from Demo 2 (read only). Units in Demo 3: px, px/s, 60 Hz frames. "
          "1 body = 48 px, 1 m = 26.667 px.", "",
          "| Demo 3 key (data/tuning/hero.tres) | Value | Source |", "|---|---|---|"]
    for key, val, s in rows:
        md.append(f"| `{key}` | {tres_value(val) if not isinstance(val, list) else val} | {s} |")
    md += ["", "## Fingerprint targets (tests/feel_targets.json)", "",
           "| Measure | Target | How it was computed |", "|---|---|---|",
           f"| full hop apex | {targets['full_hop_apex_bodies']} bodies ±2% | Demo 2 derive_profile + sim_hop |",
           f"| full hop airtime | {targets['full_hop_airtime_f']} f ±1 | same |",
           f"| short hop airtime | {targets['short_hop_airtime_f']} f ±1 | same |",
           f"| frames from rest to full run | {targets['frames_to_full_run']} ±1 | player.gd legacy dash model |",
           f"| dash (run-start burst) distance | {targets['dash_distance_bodies']} bodies ±5% | same |",
           f"| skid | {targets['skid_f']} f | profiles.sword.skid_frames |",
           "| coyote jump | frame 5 ok, frame 6 fails | config movement.coyote_frames |",
           "| buffered jump | pressed 6 f before landing fires, 7 f does not | config movement.jump_buffer_frames |",
           "", "## Caveats found while porting", "",
           "- Demo 2's Sword actually ran the **meleelight ground model** (`config.melee.sword_move = true`: jumpsquat 4, "
           "dash_init 4.5 m/s, run turn 14 f, instant fast fall) and the meleelight air drift. The kickoff asks for "
           "`profiles.sword`, so Demo 3 ports the profile model; the jump arc (gravity, airtime, apex) is the same in both.",
           "- Demo 2's live hit-stop was `hitfeel.on = true`: min(12, floor(damage x 0.5 + 3)). The kickoff asks for the "
           "v4 numbers (base 5, k 0.3846, min 3, cap 30, tiers), which are what Demo 3 uses.",
           "- `feel.apex_speed` / `apex_tuck` were animation values in Demo 2; Demo 3 turns them into a gentle apex hang "
           "(gravity x0.93 while |vy| < 69 px/s and jump is held). The solver includes the hang, so apex and airtime still match.",
           ]
    (ROOT / "docs/kickoff").mkdir(parents=True, exist_ok=True)
    (ROOT / "docs/kickoff/MOVEMENT_PORT.md").write_text("\n".join(md) + "\n", encoding="utf-8", newline="\n")

    print(f"wrote {out.relative_to(ROOT)} ({len(rows)} values)")
    print("Demo 2 derived (bodies):", {k: round(v, 4) for k, v in d2_air.items()})
    print("Demo 2 run start:", run_start)
    print("targets:", json.dumps(targets))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
