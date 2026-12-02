import { ease, fit, rand, seg, smooth, TAU } from "../../core/index.js";

// CALAMITY ADDITION (Run 05 lane C, C3, session 2): the Ember path's finisher for the sword. A small fork written for a 48 px hero from the idea of
// pixelfx fire/fire-ring (a ring of flame erupting round a point, then sinking to embers) and, with `pillar`, fire/flame-pillar (a column of flame
// standing in the middle). The library ring is 224x128 px and 3.9 s: a finisher is under 0.7 s, so the ring is half as wide, flames shoot up fast
// and sink by 0.6 s. The origin is the hero's feet 8 px ahead of him; the ring is centred 44 px in front of that.
// `grow` (1.0 at tier 4 up to 1.6 at tier 8) widens the ring and lengthens the tongues, adds tongues: baked, never scaled at run time.
export const meta = {
  name: "Path: Ember finisher",
  desc: "A ring of flame erupts on the ground in front of the hero, tongues leap and sink to embers; at tier 8 a pillar stands in the middle.",
  tags: ["finisher", "melee", "fire", "ring", "pillar", "one-shot", "path"],
  size: [170, 120],
  origin: [30, 110],
  duration: 0.7,
  loop: false,
  fps: 30,
  bg: "ground",
  options: { palette: ["#4e1030", "#8a4410", "#bf5700", "#e8823a", "#ffc934", "#fff08a", "#f8f2e0", "#f8f2e0"], grow: 1, pillar: 0, seed: 11 },
};

const RY = 5;

function tongue(p, C, x, y, h, wb, sway, young) {
  // one flame: a teardrop of rows from the ground up (wide at the base, a point at the tip), the core hot, the rim dark, the tip leaning with the sway
  const H = Math.max(1, Math.round(h));
  for (let k = 0; k < H; k++) {
    const f = k / H, hw = Math.round(wb * Math.pow(1 - f, 0.75)), cx = x + Math.round(sway * f * f);
    for (let dx = -hw; dx <= hw; dx++) {
      const edge = Math.abs(dx) === hw && hw > 0;
      let c = edge ? (f < 0.6 ? C[2] : C[1]) : f < 0.18 ? (young ? C[6] : C[5]) : f < 0.5 ? C[4] : C[3];
      if (hw === 0) c = f < 0.7 ? C[4] : C[3];
      p.px(cx + dx, y - k, c);
    }
  }
}

export function draw(p, t, o) {
  const C = fit(o.palette, 8), g = o.grow, sg = Math.sqrt(g), fr = Math.floor(t * 30 + 1e-6);
  const cx = 44, W = 26 * g, rr = ease.outQuart(seg(t, 0.01, 0.17));
  const hEnv = smooth(0.03, 0.17, t) * (1 - smooth(0.34, 0.62, t));
  const N = Math.round(18 * g);

  // the scorched ground under the ring, a dithered ellipse that stays a while after the flames have gone
  const sc = (1 - smooth(0.3, 0.68, t)) * smooth(0, 0.08, t);
  if (sc > 0) {
    for (let x = Math.round(cx - W * rr); x <= Math.round(cx + W * rr); x++) {
      const e = 1 - Math.pow((x - cx) / (W * rr + 0.01), 2);
      if (e <= 0) continue;
      const hh = Math.round(RY * Math.sqrt(e));
      for (let y = -hh; y <= 0; y++) p.dot(x, y, y === -hh ? C[2] : C[0], sc * 0.9);
    }
  }

  // the pillar stands behind the front flames
  if (o.pillar > 0) {
    const ph = 64 * smooth(0.1, 0.26, t) * (1 - 0.7 * smooth(0.4, 0.66, t)), pw = 8 * (1 - smooth(0.38, 0.66, t) * 0.8);
    for (let y = 0; y > -ph; y--) {
      const f = -y / ph, hw = pw * (1 - Math.pow(f, 1.6) * 0.75) + Math.sin(f * 9 - t * 40) * 0.8, off = Math.sin(f * 5 - t * 24) * 1.5 * f;
      for (let dx = -Math.round(hw); dx <= Math.round(hw); dx++) {
        const q = Math.abs(dx) / Math.max(1, hw), jag = rand(fr, y, 3) < 0.12 * f && Math.abs(dx) === Math.round(hw);
        if (jag) continue;
        const c = q > 0.8 ? C[2] : q > 0.5 ? C[3] : q > 0.25 ? C[4] : C[5];
        p.px(cx + off + dx, y, f > 0.85 && c === C[5] ? C[4] : c);
      }
    }
  }

  // the ring of tongues: the ones on the far side first so the near ones cover them
  const order = [];
  for (let i = 0; i < N; i++) order.push([Math.sin((i / N) * TAU + 0.4), i]);
  order.sort((a, b) => a[0] - b[0]);
  for (const [, i] of order) {
    const th = (i / N) * TAU + 0.4, x = cx + W * rr * Math.cos(th), y = RY * rr * Math.sin(th);
    const hi = (10 + 9 * rand(o.seed, i, 1)) * g, late = 0.06 * rand(o.seed, i, 2);
    const env = smooth(0.03 + late, 0.17 + late, t) * (1 - smooth(0.34 + late, 0.62 + late, t)), flick = 0.86 + 0.14 * Math.sin(t * 27 + i * 2.3);
    const h = hi * env * flick;
    if (h < 1) { if (t < 0.64 && rr > 0.3) p.dot(x, y, C[2], 0.9); continue; }
    const sway = Math.sin(t * 22 + i * 1.9) * 2 + (x - cx) * 0.04;
    const wb = h > 16 * g ? 3 : h > 10 ? 2 : 1;
    // a smaller flame beside it, out of step, so the ring reads as fire and not as a comb
    tongue(p, C, Math.round(x) + (i % 2 ? 3 : -3), Math.round(y), h * 0.62, Math.max(1, wb - 1), -sway * 0.7, false);
    tongue(p, C, Math.round(x), Math.round(y), h, wb, sway, t < 0.12);
  }

  // the first flash of the eruption
  if (t < 0.1) {
    const k = 1 - t / 0.1;
    for (let x = Math.round(cx - 8 * k - 3); x <= Math.round(cx + 8 * k + 3); x++) p.px(x, 0, C[6]);
    p.px(cx, -1, C[6]); p.px(cx - 1, -1, C[5]); p.px(cx + 1, -1, C[5]);
  }

  // embers rising off the flames
  for (let i = 0; i < 12; i++) {
    const ts = 0.05 + 0.25 * rand(o.seed, i, 5), age = t - ts, life = 0.3 + 0.2 * rand(o.seed, i, 6);
    if (age < 0 || age > life) continue;
    const x = cx + (rand(o.seed, i, 7) - 0.5) * 2 * W * 0.9 + Math.sin(age * 9 + i) * 2, y = -3 - age * (50 + 40 * rand(o.seed, i, 8)) * sg;
    p.px(x, y, age < life * 0.5 ? C[5] : age < life * 0.8 ? C[3] : C[2]);
  }
}
