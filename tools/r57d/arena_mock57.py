"""Run 57 lane D: the new arena composed offline exactly as R57ArenaArt dresses it (the bands through WastelandRoom's parallax: holder at
round(cam * (1 - scroll)), the play pictures, the tower and the seals world-locked, the kept EyePile drawings at W's pile places), the machine and the
hero at 1x, the camera scrolled across the trench (one 640x360 frame per --step px). Until W's arena is on main this is the look's stand-in;
the in-game capture replaces it. python tools/r57d/arena_mock57.py [--step=160] -> proofs/r57/d/arena/scroll_1x.png (+ frames)"""
import json
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/r57d"))
import compose57 as C  # noqa: E402

D = json.loads((ROOT / "data/bosses/r57_boss_rig_bands.json").read_text(encoding="utf-8"))
ARENA = {"piles": [420, 860, 1260], "boss_x": 960, "hero_x": 700}


def res(p: str) -> Path:
    return ROOT / p.replace("res://", "")


def frame(cam: int) -> Image.Image:
    v = Image.new("RGBA", (640, 360), (56, 51, 69, 255))  # WastelandRoom.AIR
    for ld in sorted(D["layers"], key=lambda l: l["scroll"]):
        im = Image.open(res(ld["path"])).convert("RGBA")
        hx = round(cam * (1.0 - ld["scroll"]))
        v.alpha_composite(im, (int(ld["x"]) + hx - cam, int(ld["y"])))
    pile = Image.open(ROOT / "art/arenas/wasteland/eye42/pile_0.png").convert("RGBA")
    for p in D.get("play", []):
        v.alpha_composite(Image.open(res(p["path"])).convert("RGBA"), (int(p["x"]) - cam, int(p["y"])))
    t = D["tower"]
    v.alpha_composite(Image.open(res(t["path"])).convert("RGBA"), (int(t["x"]) - cam, int(t["y"])))
    for x in ARENA["piles"]:
        v.alpha_composite(pile, (x - cam, 296 - pile.height))
    seal = Image.open(res(D["seals"]["west"])).convert("RGBA")
    for k in ("west_at", "east_at"):
        sx, sy = D["seals"][k]
        v.alpha_composite(seal, (sx - cam, sy))
    boss = C.draw("walk", 2, aim_deg=-15).transpose(Image.FLIP_LEFT_RIGHT)
    v.alpha_composite(boss, (ARENA["boss_x"] - 120 - cam, 296 - 172))
    hero = Image.open(ROOT / "assets/approved/hero_pl/idle.png").convert("RGBA").crop((0, 0, 64, 64))
    v.alpha_composite(hero, (ARENA["hero_x"] - 32 - cam, 296 - 60))
    return v


def main() -> None:
    opt = {a[2:].split("=")[0]: a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--") and "=" in a}
    step = int(opt.get("step", "160"))
    out = ROOT / "proofs/r57/d/arena"
    out.mkdir(parents=True, exist_ok=True)
    cams = list(range(0, 1920 - 640 + 1, step))
    frames = [frame(c) for c in cams]
    cols = 3
    rows = (len(frames) + cols - 1) // cols
    g = Image.new("RGBA", (cols * 648, rows * 368), (255, 0, 255, 255))
    for i, f in enumerate(frames):
        g.alpha_composite(f, ((i % cols) * 648, (i // cols) * 368))
    g.save(out / "scroll_1x.png")
    print("scroll", len(frames), "frames ->", out / "scroll_1x.png")


if __name__ == "__main__":
    main()
