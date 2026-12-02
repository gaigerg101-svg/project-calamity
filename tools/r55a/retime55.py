"""Run 55 lane A: three Trials kinds whose attack is ONE shipped clip run across tell, strike and recovery at a flat fps (data/enemies/<id>.json
"clip_tell" / "clip_attack" / "clip_recover"), so the drawings land in the wrong state. No new art: the kind's OWN shipped drawings, re-cut into an
<attack>_<tell|attack|recover>_r55 twin each and timed by holds that sum to the data's ticks (a rigid 1-2 px slide where noted).
  lens_warden beam (40 / 6 / 44): today the aim plays evenly (5 ticks a drawing) and the gun then FREEZES 50 ticks and snaps to the cloak.
      tell: the 8 aim drawings eased, the full aim held 11; strike: the aim kicks back 2 px and settles (the shot); recover: the aim held 10
      (the punish window), then the rifle lowers through its own aim drawings in reverse back to the cloak.
  hollow_acolyte censer (18 / 8 / 30): today the swing runs at 14 fps and the recovery cuts to the idle at the swing's 6th drawing, so the
      censer's full reach (drawings 6-7) never shows. tell: drawings 0-4 (the censer swung back, held 7); strike: 5 (the swing passes down), 6, the full reach 7;
      recover: the reach held, 8, the idle.
  warded_pilgrim shove (20 / 8 / 30): today the shove runs at 12 fps, so its two strongest drawings (6-7: the low drive) play in the
      RECOVERY, after the hitbox. tell: 0-4 (the hands drawn back, the arms spread, held 7); strike: 5, 6, 7 (the drive); recover: 7 held, 8, 0.
  mote_moth dart (12 / 22 / 30-ish: 12 / 22 / 16): today its four wing drawings flutter at 16 fps through the tell, the dart and the recovery alike
      (only the red streak tells). tell: one beat down, then the wings open to the full spread and HOLD (the cocking); strike: the wings fold flat for the
      dive, one flick; recover: the beat starts again.
python tools/r55a/retime55.py [--write]"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
for d in ("tools/r45m", "tools/r52e"):
    sys.path.insert(0, str(ROOT / d))
sys.path.insert(0, str(HERE))
import clipkit as ck  # noqa: E402
import trooper55 as t  # noqa: E402

PROOF = ROOT / "proofs/r55/a/trials"
PAD = 4
# kind: attack, {state: [(clip, drawing, hold, dx), ...]}
SPECS: dict[str, tuple[str, dict[str, list[tuple[str, int, int, int]]]]] = {
    "lens_warden": ("beam", {
        "tell": [("aim", 0, 4, 0), ("aim", 1, 4, 0), ("aim", 2, 4, 0), ("aim", 3, 5, 0), ("aim", 4, 5, 0), ("aim", 5, 4, 0), ("aim", 6, 3, 0), ("aim", 7, 11, 0)],
        "attack": [("aim", 7, 3, -2), ("aim", 7, 3, -1)],
        "recover": [("aim", 7, 10, 0), ("aim", 5, 5, 0), ("aim", 4, 5, 0), ("aim", 3, 6, 0), ("aim", 2, 6, 0), ("aim", 1, 6, 0), ("aim", 0, 6, 0)]}),
    "hollow_acolyte": ("censer", {
        "tell": [("swing", 0, 3, 0), ("swing", 1, 3, 0), ("swing", 2, 2, 0), ("swing", 3, 3, 0), ("swing", 4, 7, 0)],
        "attack": [("swing", 5, 3, 0), ("swing", 6, 2, 0), ("swing", 7, 3, 0)],
        "recover": [("swing", 7, 9, 0), ("swing", 8, 10, 0), ("idle", 0, 11, 0)]}),
    "mote_moth": ("dart", {
        "tell": [("idle", 3, 3, 0), ("idle", 2, 2, 0), ("idle", 1, 2, 0), ("idle", 0, 5, 0)],  # a wind-up of 4 drawings (the contract): one beat down, then up to the spread, held
        "attack": [("idle", 2, 11, 0), ("idle", 3, 2, 0), ("idle", 2, 9, 0)],
        "recover": [("idle", 3, 3, 0), ("idle", 0, 3, 0), ("idle", 1, 3, 0), ("idle", 2, 3, 0), ("idle", 3, 4, 0)]}),
    "warded_pilgrim": ("shove", {
        "tell": [("shove", 0, 3, 0), ("shove", 1, 3, 0), ("shove", 2, 3, 0), ("shove", 3, 4, 0), ("shove", 4, 7, 0)],
        "attack": [("shove", 5, 3, 0), ("shove", 6, 3, 0), ("shove", 7, 2, 0)],
        "recover": [("shove", 7, 9, 0), ("shove", 8, 11, 0), ("shove", 0, 10, 0)]}),
}


def build(kind: str) -> tuple[dict, dict, tuple[int, int]]:
    base = ROOT / "assets/enemies" / kind / kind
    j = json.loads(base.with_suffix(".json").read_text(encoding="utf-8"))
    data = json.loads((ROOT / f"data/enemies/{kind}.json").read_text(encoding="utf-8"))
    sheet = Image.open(base.with_suffix(".png")).convert("RGBA")
    cw, chh = j["cell"]
    attack, spec = SPECS[kind]
    a = data["attacks"][attack]
    want = {"tell": int(a["tell_f"]), "attack": int(a["active_f"]), "recover": int(a["recover_f"])}
    clips: dict[str, list[Image.Image]] = {}
    meta: dict[str, dict] = {}
    for st, rows in spec.items():
        assert sum(r[2] for r in rows) == want[st], (kind, st, sum(r[2] for r in rows), want[st])
        assert rows[0][2] >= 3 and rows[-1][2] <= 11, (kind, st)
        ims = []
        for clip, i, _h, dx in rows:
            row = j["clips"][clip]["row"]
            cell = sheet.crop((i * cw, row * chh, (i + 1) * cw, (row + 1) * chh))
            can = Image.new("RGBA", (cw + 2 * PAD, chh), (0, 0, 0, 0))
            can.alpha_composite(cell, (PAD + dx, 0))
            ims.append(can)
        name = f"{attack}_{st}_r55"
        clips[name] = ims
        meta[name] = {"holds": [r[2] for r in rows], "fps": 10, "loop": False, "raw": True}
    meta[f"{attack}_tell_r55"]["loop_from"] = len(spec["tell"]) - 1  # a first tell that runs longer holds the full read
    return clips, meta, (j["anchor"][0] + PAD, j["anchor"][1])


# Shipped: the Acolyte only. The Lens Warden's and the Warded Pilgrim's subclasses already time their one clip per state (LensWarden._frame_index:
# the rise over the tell, the shot, the recoil, the drawings backward; WardedPilgrim._frame_index: 0-3 / 4-6 / 7-8): the re-cuts above are not
# better than today (worse-or-equal does not merge); their contact sheets stay as the record.
SHIP_KINDS = ["hollow_acolyte", "mote_moth"]


def main() -> None:
    for kind in SPECS:
        clips, meta, anchor = build(kind)
        ck.contact_sheet(clips, PROOF / f"{kind}_r55_3x.png", None, scale=3, holds={k: v["holds"] for k, v in meta.items()})
        if "--write" in sys.argv and kind in SHIP_KINDS:
            from trim import trim_sheet
            ship = ROOT / "assets/enemies" / kind
            xclips, xcell, xanchor = trim_sheet(clips, anchor)
            entry = ck.write_extra_sheet(ship / f"{kind}_r55.png", xclips, xcell, xanchor, meta)
            entry["_about"] = "Run 55 lane A: tools/r55a/retime55.py (its own shipped drawings re-cut into a tell, a strike and a recovery of their own); loaded only while R55Scope.enemy_anim()"
            (ship / f"{kind}_r55.json").write_text(json.dumps(entry, indent=1) + t.NL, encoding="utf-8", newline=t.NL)
            print("wrote", ship / f"{kind}_r55.png", xcell, xanchor)


if __name__ == "__main__":
    main()
