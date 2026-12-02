"""Move the free asset packs Claude downloaded (8 Nov 2026) out of Downloads.

Target: C:\\Users\\gaige\\calamity-assets\\<category>\\  (OUTSIDE the repo, so
git never sees the 12+ GB and Godot never imports it).

  python tools/assets/move_downloads.py        # dry run: shows what would move
  python tools/assets/move_downloads.py --go   # actually moves

Only touches files changed in the last 4 days. Anything it does not
recognise is listed as UNSORTED and left where it is.
"""
import fnmatch, re, shutil, sys, time
from pathlib import Path

SRC = Path.home() / "Downloads"
DST = Path.home() / "calamity-assets"
MAX_AGE_DAYS = 4  # downloads from 6-8 Nov 2026

RULES = [  # (category, patterns) - first match wins, case-insensitive
    ("characters", ["*adventurer*", "*2d_sl_knight*", "*hero*knight*", "*heroknight*",
                    "*warrior-v*", "*red*hood*", "*legacy*fantasy*", "*martial*hero*",
                    "*huntress*", "*wizard*pack*", "*loreon*", "sample(idle*walk)*",
                    "*freeknight*", "*gandalf*", "*hand-combat*", "*bow*sprite*",
                    "*run3*"]),
    ("sound/heltonyan", ["*shonen*", "weather elements*", "*surreal drones*"]),
    ("world", ["*grimstone*", "mossy assets*", "plant animations*", "pixelfantasy_caves*",
               "dungeon_prop_assets*", "tileset.png", "free-castle-interior*", "gothicitems*",
               "pixel art lantern pack*", "light source pack*", "dungeon_sidescroller*",
               "*good*old*dungeon*", "demo version*"]),
    ("fx", ["pvfx-foundry*", "starter*vfx*"]),
    ("ui", ["gothic_pixel_ui*", "darkagesui*", "kenney_crosshair*", "crosshairs*", "snoblin*"]),
    ("fonts", ["m5x7*", "m6x11*", "*blackletter*", "monogram*", "*.ttf"]),
    ("shaders", ["sbs - noise*", "fog and noise*", "noise ?.png", "transition.gdshader",
                 "pixellight*", "*gamefeelessentials*", "game-feel-essentials*"]),
    ("sound/sonniss_gdc2026", ["*sonniss*", "*gdc*2026*", "*gdc2026*"]),
    ("sound/pixelcombat", ["*pixelcombat*", "*pixel*combat*"]),
    ("sound/nox", ["*nox*"]),
    ("sound/shapeforms", ["*shapeforms*"]),
    ("sound/filmcow", ["*filmcow*", "license.pdf"]),
    ("sound/kenney", ["kenney*impact*"]),
    ("ui", ["*gamepad*"]),
    ("weapons", ["*swordtember*", "*humble*sword*"]),
    ("fx", ["*gigapack*", "*super*pixel*effects*"]),
    ("tools", ["laigter*"]),
]

def category(name):
    low = name.lower()
    for cat, pats in RULES:
        if any(fnmatch.fnmatch(low, p) for p in pats):
            return cat
    return None

def main():
    go = "--go" in sys.argv
    cutoff = time.time() - MAX_AGE_DAYS * 86400
    moved, unsorted, total = [], [], 0
    for f in sorted(SRC.iterdir()):
        if not f.is_file() or f.stat().st_mtime < cutoff:
            continue
        if f.suffix.lower() in (".crdownload", ".part", ".tmp"):
            print("STILL DOWNLOADING:", f.name); continue
        cat = category(f.name)
        if cat is None:
            unsorted.append(f.name); continue
        size = f.stat().st_size; total += size
        base = re.sub(r" \(\d+\)(?=\.[^.]+$)", "", f.name)
        dest = DST / cat / base
        if (DST / cat / base).exists() or (base != f.name and (SRC / base).exists()):
            print(f"DUPLICATE (left in Downloads, delete it yourself): {f.name}"); continue
        print(f"{'MOVE' if go else 'would move'}  {size/1e6:9.1f} MB  {f.name}  ->  {cat}")
        if go:
            dest.parent.mkdir(parents=True, exist_ok=True)
            if dest.exists():
                print("   skipped, already there"); continue
            shutil.move(str(f), str(dest))
        moved.append(f.name)
    print(f"\n{len(moved)} files, {total/1e9:.2f} GB {'moved to' if go else 'would go to'} {DST}")
    if unsorted:
        print("\nUNSORTED (left in Downloads, check these by hand):")
        for n in unsorted: print("  ", n)
    if not go:
        print("\nDry run only. Add --go to move.")

if __name__ == "__main__":
    main()
