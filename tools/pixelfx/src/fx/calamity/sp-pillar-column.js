// CALAMITY ADDITION (Run 10 C2, lane C): Rune Pillar (pick 26, holy/holy-pillar), redone after the lead's b4 note (the fitted fan read as
// 1 px wires): holy-pillar's idea in one solid column, its banded edges (white core, pale band, violet bands, a dark rim), bands of light
// running up it, a rune ring on the floor under it. Rises fast from the ring, holds, then thins and dithers away. Violet ramp.
import { fit, TAU, WHITE } from "../../core/index.js";

export const meta = {
  name: "sp-pillar-column",
  desc: "Rune Pillar: a solid violet column of light rising from a rune ring, banded edges, light running up it; it thins and dithers away.",
  tags: ["calamity", "special", "pillar", "holy", "arcane", "one-shot"],
  size: [44, 84],
  origin: [22, 78],
  duration: 0.6,
  loop: false,
  fps: 30,
  bg: "dark",
  options: { palette: ["#2e2273", "#5b47c9", "#8f80f0", "#d0c8ff", "#f8f2e0"], width: 7, height: 66 },
};

export function draw(p, t, o) {
  const C = fit(o.palette, 5), D = meta.duration, ph = t / D;
  const rise = Math.min(1, ph / 0.14), H = o.height * (1 - Math.pow(1 - rise, 3));
  const thin = ph > 0.62 ? 1 - (ph - 0.62) / 0.38 : 1, W = o.width * (0.45 + 0.55 * thin) * (ph < 0.08 ? 0.6 : 1);
  if (ph > 0.75) p.fade = Math.max(0, (1 - ph) / 0.25);
  // the rune ring on the floor: an ellipse with ticks turning
  for (let k = 0; k < 64; k++) {
    const a = (k / 64) * TAU, x = Math.cos(a) * 16, y = Math.sin(a) * 4;
    const tick = ((k + Math.floor(ph * 40)) % 8) < 2;
    p.px(x, y, tick ? C[4] : C[2]);
  }
  // the column: banded across, light bands running up it
  p.shade(-W - 1, -H, W + 1, 1, (x, y) => {
    const q = Math.abs(x + 0.5) / W;
    if (q > 1) return undefined;
    const band = ((-y * 0.25 + ph * 12) % 4) < 1 ? 1 : 0;  // a brighter band climbing every 16 px
    let lv = q < 0.22 ? 0 : q < 0.5 ? 1 : q < 0.8 ? 2 : 3;
    lv = Math.max(0, lv - band);
    if (-y > H - 3 && lv < 2) lv = 2;  // the head of the column is not white
    return [WHITE, C[3], C[2], C[1]][lv];
  });
}
