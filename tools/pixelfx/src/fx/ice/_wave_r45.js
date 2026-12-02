// The blade helper and the particle recipe (chips thrown up and left behind) are the library's own (ice/ice-spikes.js, ice/_lib.js): MIT, adapted from Sprite Fusion's open-source effects, Copyright (c) 2026 Hugo Duprez.
// Run 45 lane B (GG asked twice for pixelfx-made projectiles): Rimefang's GROUND WAVE, drafts of one idea: a crest of snow and ice running along the floor to the right (the crest at x = 0, the body
// trailing behind it), ice blades along its front edge, chips thrown up and left behind it, a crimson line on the floor ahead of it (the danger: it hurts where it stands).
import { fit, cycle, fly, clamp, TAU, WHITE } from "../../core/index.js";
import { blade } from "./_lib.js";

const HOT = fit(["#5a1e2e", "#9a1d3c", "#e0314a", "#ff7a66", "#fff0e8"], 5);
const hash = (x, y, s) => { const v = Math.sin(x * 12.9898 + y * 78.233 + s * 37.719) * 43758.5453; return v - Math.floor(v); };

export function drawWave(p, t, o, D) {
  const C = fit(o.palette, 8), S = o.seed, H = o.height, W = o.width, ph = t / D;
  // the crest's height along its length: u = 0 at the front, 1 at the tail: a steep face up to the peak, then a long slope down into the floor
  const prof = (u) => (u < 0.16 ? Math.pow(u / 0.16, 0.55) : Math.pow(1 - (u - 0.16) / 0.84, 1.35) * 0.92 + 0.08);
  if (o.mode === "breaker") {
    p.shade(-W - 2, -H - 8, 3, 2, (x, y, c) => {
      const u = -x / W;
      if (u < 0 || u > 1) return;
      const h = H * prof(u) * (1 + 0.05 * Math.sin(ph * TAU * 2 + u * 9));
      const v = -y / Math.max(h, 0.5);
      if (y > 0.5 || v > 1.04) return;
      if (v > 0.93) return (c.c = u < 0.3 ? WHITE : C[7]);               // the lit lip
      if (u < 0.035) return (c.c = C[0]);                                 // the dark front rim
      const g = hash(Math.floor(x / 2), Math.floor(y / 2), S);
      let tone = 1.2 + v * 3.2 + (1 - u) * 1.1 + (g - 0.5) * 1.2;       // lighter toward the top and the front, snow-grained
      if (y > -1.5) tone = 1;                                             // the frost line at the foot
      c.c = C[clamp(Math.round(tone), 0, 6)];
    });
    // ice blades along the front edge, leaning forward, one taller than the rest
    for (const [bx, l, w2] of [[-4, 0.95, 5], [-11, 0.7, 4], [-18, 0.55, 4], [-26, 0.4, 3]]) {
      const hh = H * l * (1 + 0.08 * Math.sin(ph * TAU * 2 + bx));
      blade(p, bx, -1, bx + hh * 0.3 + 2, -hh - 2, w2, C);
    }
  } else {
    // a row of blades rising one after another behind a cracked front: the tallest at the front
    for (let i = 0; i < 7; i++) {
      const bx = -i * (W / 7), hh = H * Math.pow(1 - i / 8, 1.3) * (1 + 0.06 * Math.sin(ph * TAU * 2 + i * 1.7)), w2 = 3 + 4 * (1 - i / 7);
      blade(p, bx, 0, bx + hh * 0.34, -hh, w2, C, { jag: 0.55 });
      if (i < 5) blade(p, bx - 3, 0, bx - 3 - hh * 0.12, -hh * 0.62, Math.max(2, w2 - 1.5), C, { dim: 1 });
    }
    p.line(-W, 0, 2, 0, (u) => C[clamp(Math.round(1 + u * 3), 0, 6)]);
  }
  // the danger: a crimson hot line on the floor just ahead of the crest and a crimson seam at its foot
  for (let x = 2; x < 18; x++) {  // one solid hot segment, brightest at the crest, burning out ahead of it (never dotted)
    const a = 1 - (x - 2) / 16;
    p.px(x, 0, a > 0.7 ? HOT[3] : a > 0.35 ? HOT[2] : HOT[1]);
  }
  for (let x = -W * 0.6; x < -2; x += 2) if (hash(x, 3, S + 1) > 0.55) p.px(Math.floor(x), 0, HOT[1]);
  // chips thrown up and left behind
  cycle(t, D, o.chips, S, (g) => g.range(0.3, 0.5), (age, life, r) => {
    const [x, y] = fly(-r.range(2, W * 0.45), -r.range(H * 0.3, H * 0.8), -r.range(40, 120), -r.range(30, 110), age, 340, 0.6);
    const k = age / life;
    if (k > 0.85 && (age * 30) % 2 < 1) return;
    const big = r.range(0, 1) > 0.6;
    p.px(x, y, k < 0.5 ? C[7] : C[5]);
    if (big) p.px(x + 1, y, k < 0.5 ? C[6] : C[4]);
  });
}
