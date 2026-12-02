#!/usr/bin/env python3
"""proof_media: GIFs (1x and 3x), a labelled filmstrip with the timing table, and an MP4 WITH SOUND for one assembled clip.

    python -I tools/pixellab/proof_media.py <clip name> --out proofs/r5/sword1 [--whoosh-frame N --hit-frame N] [--label NAME]

Reads data/anim/hero_pl/<clip>.json (holds in 60 Hz frames) and assets/wip/hero_pixellab/clips/<clip>/d*.png. Every drawing is drawn over a
faint onion skin: the idle guard key (the form every clip must keep). GIF delays are in 1/100 s so a hold of 3 frames shows 5 cs, 2 shows 3.
The MP4 is rendered at 60 fps, one picture per physics frame, x3 nearest (offline: nothing here runs in the game) and the sound is mixed
with ffmpeg: the whoosh (sfx_swing_light_01, -8 dB) at the smear frame and the hit (sfx_hit_light_01) at the contact frame, the two sounds
ferrum_slash_1 uses today. This is a mix at the event frames, not an engine capture.
"""
from __future__ import annotations

import argparse
import json
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import pl_common as pc  # noqa: E402

BG = (42, 40, 56)
FLOOR = (66, 62, 86)
HP = pc.ROOT / "assets" / "wip" / "hero_pixellab"
AUDIO = {"whoosh": pc.ROOT / "audio/sfx/combat/sfx_swing_light_01.wav", "hit": pc.ROOT / "audio/sfx/combat/sfx_hit_light_01.wav"}


GHOST = HP / "keys" / "k_guard.png"
BASELINE = pc.BASELINE_Y


def ghost() -> Image.Image:
    g = Image.open(GHOST).convert("RGBA")
    a = np.array(g)
    a[..., 3] = np.where(a[..., 3] > 0, 70, 0)
    return Image.fromarray(a, "RGBA")


def compose(drawing: Image.Image, onion: bool, crop: tuple[int, int, int, int]) -> Image.Image:
    cw, ch = drawing.size
    bg = Image.new("RGBA", (cw, ch), BG + (255,))
    d = ImageDraw.Draw(bg)
    d.line([(0, BASELINE + 1), (cw, BASELINE + 1)], fill=FLOOR + (255,))
    if onion:
        bg.alpha_composite(ghost())
    bg.alpha_composite(drawing)
    return bg.crop(crop)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("clip")
    ap.add_argument("--out", required=True)
    ap.add_argument("--whoosh-frame", type=int, default=-1, help="60 Hz frame of the clip the whoosh plays on (default: start of the smear drawing)")
    ap.add_argument("--hit-frame", type=int, default=-1, help="60 Hz frame of the contact (default: start of the contact drawing)")
    ap.add_argument("--reps", type=int, default=3)
    ap.add_argument("--no-sound", action="store_true", help="no MP4 (the engine capture carries the real sounds)")
    ap.add_argument("--crop", default="8,20,124,96")
    ap.add_argument("--baseline", type=int, default=pc.BASELINE_Y)
    ap.add_argument("--ghost", default="", help="onion-skin png (default: the guard key); a 64x64 clip uses the idle drawing")
    a = ap.parse_args()
    global GHOST, BASELINE
    BASELINE = a.baseline
    if a.ghost:
        GHOST = Path(a.ghost)
    info = json.loads((pc.ROOT / "data/anim/hero_pl" / f"{a.clip}.json").read_text(encoding="utf-8"))
    names = [d["name"] for d in info["drawings"]]
    holds = info["holds"]
    frames = [Image.open(p).convert("RGBA") for p in sorted((HP / "clips" / a.clip).glob("d*.png"))]
    starts = np.concatenate([[0], np.cumsum(holds)[:-1]]).tolist()
    wf = a.whoosh_frame if a.whoosh_frame >= 0 else starts[names.index("smear")] if "smear" in names else 0
    hf = a.hit_frame if a.hit_frame >= 0 else starts[names.index("contact")] if "contact" in names else 0
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    crop = tuple(int(v) for v in a.crop.split(","))  # the hero and the reach, a bit of floor
    comp = [compose(f, True, crop) for f in frames]
    guard = compose(Image.open(GHOST).convert("RGBA"), True, crop)

    def save_gif(path: Path, scale: int) -> None:
        seq = comp + [guard]
        durs = [max(2, round(h * 100 / 60)) * 10 for h in holds] + [400]
        big = [im.resize((im.width * scale, im.height * scale), Image.NEAREST).convert("RGB") for im in seq]
        big[0].save(path, save_all=True, append_images=big[1:], duration=durs, loop=0, disposal=2, optimize=False)

    save_gif(out / f"{a.clip}_1x.gif", 1)
    save_gif(out / f"{a.clip}_3x.gif", 3)
    # filmstrip: every drawing at 3x with its frame number, hold and ms
    sw, sh = comp[0].size
    k = 3
    strip = Image.new("RGB", (len(comp) * (sw * k + 4), sh * k + 34), BG)
    d = ImageDraw.Draw(strip)
    for i, im in enumerate(comp):
        x = i * (sw * k + 4)
        strip.paste(im.resize((sw * k, sh * k), Image.NEAREST).convert("RGB"), (x, 34))
        d.text((x + 4, 4), f"{i} {names[i]}", fill=(255, 235, 120))
        d.text((x + 4, 18), f"{holds[i]} f = {holds[i] * 1000 / 60:.0f} ms (f{starts[i]}..)", fill=(200, 200, 220))
    strip.save(out / f"{a.clip}_filmstrip.png")
    # ticks at 60 fps, x3: idle guard, the swing, the guard again, repeated
    tick_dir = out / "_ticks"
    tick_dir.mkdir(exist_ok=True)
    for p in tick_dir.glob("*.png"):
        p.unlink()
    pre, post = 24, 30
    one: list[Image.Image] = [guard] * pre
    for im, h in zip(comp, holds):
        one += [im] * h
    one += [guard] * post
    per = len(one)
    seq: list[Image.Image] = one * a.reps
    for n, im in enumerate(seq):
        im.resize((im.width * 3, im.height * 3), Image.NEAREST).convert("RGB").save(tick_dir / f"{n:04d}.png")
    if a.no_sound:
        for p in tick_dir.glob("*.png"):
            p.unlink()
        tick_dir.rmdir()
        (out / f"{a.clip}_events.json").write_text(json.dumps({"holds": holds, "names": names}, indent=1), encoding="utf-8")
        print("wrote", [p.name for p in sorted(out.iterdir())])
        return 0
    # sound: the whoosh (-8 dB) and the hit on their frames in every repetition
    ff = "ffmpeg"
    ins, filt, labels = [], [], []
    j = 0
    for r in range(a.reps):
        for kind, fr, db in (("whoosh", wf, -8.0), ("hit", hf, 0.0)):
            ms = int(round((r * per + pre + fr) * 1000 / 60))
            ins += ["-i", str(AUDIO[kind])]
            filt.append(f"[{j + 1}:a]volume={db}dB,adelay={ms}|{ms}[a{j}]")
            labels.append(f"[a{j}]")
            j += 1
    total = per * a.reps / 60.0
    fc = ";".join(filt) + ";" + "".join(labels) + f"amix=inputs={len(labels)}:normalize=0,apad=whole_dur={total:.3f}[mix]"
    mp4 = out / f"{a.clip}_sound.mp4"
    cmd = [ff, "-y", "-loglevel", "error", "-framerate", "60", "-i", str(tick_dir / "%04d.png")] + ins + \
          ["-filter_complex", fc, "-map", "0:v", "-map", "[mix]", "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "16",
           "-c:a", "aac", "-b:a", "160k", "-t", f"{total:.3f}", "-movflags", "+faststart", str(mp4)]
    subprocess.run(cmd, check=True)
    for p in tick_dir.glob("*.png"):
        p.unlink()
    tick_dir.rmdir()
    (out / f"{a.clip}_events.json").write_text(json.dumps({"whoosh_frame": wf, "hit_frame": hf, "holds": holds, "names": names,
                                                           "sounds": {"whoosh": "sfx_swing_light_01 -8 dB", "hit": "sfx_hit_light_01"}}, indent=1), encoding="utf-8")
    print("wrote", [p.name for p in sorted(out.iterdir())])
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
