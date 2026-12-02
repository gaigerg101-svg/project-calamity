// CALAMITY ADDITION (Run 03 A1). The dash's thin trail: one tapered line, 2 px tall near the head and 1 px behind it, 48 px long, laid to
// the LEFT of its head for a hero who dashes to the RIGHT. A white head, steel body, lavender tail. It is born at full length, then the tail
// is eaten away by ordered dither and the head slides back along the line until nothing is left. Made to be respawned every few ticks along the
// dash (each copy is one segment of a continuous thin trail) or spawned once at the start.
// Origin = the head of the line (the hero's body centre). Solid pixels only, no light buffer. Original design; core helpers only.
import { fit, clamp, ease } from "../../core/index.js";

export const meta = {
  name: "Dash thin trail",
  desc: "A thin tapered speed line behind a dashing hero: white head, steel body, a tail that dithers away while the head recedes.",
  tags: ["dash", "trail", "streak", "movement", "one-shot", "calamity"],
  size: [60, 8],
  origin: [56, 4],
  duration: 0.3,
  loop: false,
  fps: 30,
  bg: "dark",
  // palette: the steel ramp of art/palette.json, dark to bright
  options: { palette: ["#4a4166", "#766c98", "#b5b4d0", "#f8f2e0"], length: 48 },
};

const BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5].map((v) => (v + 0.5) / 16);
const FPS = 30;

export function draw(p, t, o) {
  const C = fit(o.palette, 4), L = o.length;
  const f = Math.floor(t * FPS + 1e-6), u = f / 8;
  // the head slides back along the line while the line shortens from the front too
  const headX = -ease.inQuad(clamp((u - 0.15) / 0.85)) * L * 0.7;
  const tailX = -L + ease.inQuad(clamp((u - 0.35) / 0.65)) * L * 0.5;
  for (let x = Math.ceil(tailX); x <= Math.floor(headX); x++) {
    const dh = headX - x, along = clamp(dh / L);
    // solid at the head, the tail dithers; the whole line thins in its last third
    const keep = 1 - clamp((along - 0.4) / 0.6) * 0.97 - clamp((u - 0.5) / 0.5) * 0.45;
    if (keep < BAYER[((0 & 3) << 2) | (x & 3)] && dh > 3.5) continue;
    const col = dh < 3.5 && u < 0.75 ? C[3] : dh < 12 ? C[2] : dh < L * 0.55 ? C[1] : C[0];
    p.px(x, 0, col);
    // the second pixel row: a taper, 2 px tall for the first stretch behind the head
    if (dh < 14 * (1 - u * 0.6) && dh >= 0) p.px(x, 1, dh < 4 ? C[2] : C[1]);
  }
  // the head pixel stays ahead of the line for the first frames
  if (f < 2) p.px(1, 0, C[3]);
}
