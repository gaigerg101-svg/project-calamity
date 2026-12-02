// CALAMITY ADDITION (Run 03 A1). The dash's wind: six crisp 1 px streaks of air torn open behind a hero who dashes to the RIGHT.
// Each streak is born at its own beat with a bright white head, stretches out to the left in two frames (out-quart), then the whole
// streak slides back and its head recedes, so the line is eaten from the front while the tail dithers away (ordered dither, no
// translucency). Colour runs white head, steel, lavender, cloth_mid along each streak. One streak is 2 px tall for its first two frames.
// Origin = the hero's body centre at the start of the dash; streaks lie to the LEFT of it (behind a hero moving right), heads at x -1..+7.
// Solid pixels only, no light buffer. Original design; uses only core helpers.
import { Rng, fit, clamp, ease } from "../../core/index.js";

export const meta = {
  name: "Dash wind",
  desc: "Six crisp 1 px wind streaks torn open behind a dashing hero: bright heads, steel bodies, dithered tails that recede and vanish.",
  tags: ["dash", "wind", "streak", "speed", "movement", "one-shot", "calamity"],
  size: [80, 48],
  origin: [68, 24],
  duration: 0.4,
  loop: false,
  fps: 30,
  bg: "dark",
  // palette: the steel ramp of art/palette.json, dark to bright
  options: { palette: ["#4a4166", "#766c98", "#b5b4d0", "#f8f2e0"], seed: 11 },
};

const BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5].map((v) => (v + 0.5) / 16);
const FPS = 30;

// y (up is negative), head x, length, start frame, life frames, thick (2 px head for the first frames)
const STREAKS = [
  { y: -15, hx: 1, L: 30, s: 0, life: 7 },
  { y: -9, hx: 4, L: 54, s: 0, life: 8, thick: true },
  { y: -3, hx: 7, L: 40, s: 0, life: 8, thick: true },
  { y: 3, hx: 1, L: 56, s: 0, life: 9 },
  { y: 9, hx: 5, L: 36, s: 1, life: 7 },
  { y: 15, hx: -1, L: 24, s: 1, life: 6 },
];

export function draw(p, t, o) {
  const C = fit(o.palette, 4), R = new Rng(o.seed);
  const f = Math.floor(t * FPS + 1e-6);
  for (const s of STREAKS) {
    const age = f - s.s;
    const j = R.range(0.9, 1.1); // a little different every streak, fixed by the seed
    if (age < 0 || age >= s.life) continue;
    const u = age / s.life;
    const grow = ease.outQuart(clamp((age + 0.15) / 2.0)); // stretches out in the first frames
    const recede = ease.inQuad(clamp((u - 0.3) / 0.7)); // then the head is eaten back along the streak
    const L = s.L * j;
    const headX = s.hx - recede * L * 0.8;
    const tailX = s.hx - L * grow;
    for (let x = Math.ceil(tailX); x <= Math.floor(headX); x++) {
      const dh = headX - x; // distance behind the (receding) head
      // solid for the first half of the length, then the tail dithers away; the whole streak thins late in its life
      const along = clamp((dh / L - 0.42) / 0.58);
      const keep = 1 - along * 0.97 - clamp((u - 0.55) / 0.45) * 0.5;
      if (keep < BAYER[((s.y & 3) << 2) | (x & 3)] && dh > 3.5) continue;
      const col = dh < 3.5 && u < 0.7 ? C[3] : dh < L * 0.3 ? C[2] : dh < L * 0.62 ? C[1] : C[0];
      p.px(x, s.y, col);
      if (s.thick && age < 3 && dh < L * 0.55 * grow) p.px(x, s.y + 1, dh < 4 ? C[3] : dh < 14 ? C[2] : C[1]);
    }
    // a single bright spark pixel jumps ahead of the head on the first beat
    if (age === 0) p.px(s.hx + 1, s.y, C[3]);
  }
}
