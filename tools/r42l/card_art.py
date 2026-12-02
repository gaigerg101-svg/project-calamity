"""Run 42 L: the Cairnspire card's picture (the lead's polish item: the card after the Rib Gate reads as an ARRIVAL, not a title on black).
  python tools/r42l/card_art.py
Our own kept art only (Run 27's PixelLab generation of the academy on its crag, `art/wip/r27w/gen/cliff_cairnspire.png`, the same one the Cairnspire's Edge uses; never a mock-up):
keyed off its flat background, dimmed like the cliff's (night), the lamp post on the crag's lip painted out, gold pushed to ember (gold is parry only), alpha 0 / 255.
Writes art/story/cairnspire_card.png (320 x 320, native size, shown at 1x)."""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r27"))
from w_kit import GEN, as_array, key_corner, no_gold, save  # noqa: E402

cs = key_corner(Image.open(GEN / "cliff_cairnspire.png"), 14)
ca = as_array(cs)
ca[..., :3] *= np.array([0.9, 0.9, 1.0], dtype=np.float32)
ca[:188, :48, 3] = 0  # the lamp post on the crag's lip: it lit nothing
no_gold(ca)
# the moon's rim (palette #4a4878, the cliff's own): one pixel on every top and right face, so the building reads against the sky
op = ca[..., 3] > 0
up_empty = np.zeros_like(op)
up_empty[1:, :] = ~op[:-1, :]
up_empty[0, :] = True
right_empty = np.zeros_like(op)
right_empty[:, :-1] = ~op[:, 1:]
right_empty[:, -1] = True
rim = op & (up_empty | right_empty)
ca[rim, :3] = np.array([0x4a, 0x48, 0x78], dtype=np.float32) * np.where(ca[rim, :3].max(axis=1) > 150, 1.6, 1.0)[:, None].clip(0, 1.6)
ca[rim, :3] = np.minimum(ca[rim, :3], 255)
save(ca, ROOT / "art" / "story" / "cairnspire_card.png")
a = np.asarray(Image.open(ROOT / "art" / "story" / "cairnspire_card.png"))
print("wrote", a.shape, "opaque px", int((a[..., 3] == 255).sum()), "alpha values", sorted(set(np.unique(a[..., 3]).tolist())))
