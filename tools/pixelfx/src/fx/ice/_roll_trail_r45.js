// The projectile recipe (hot head, a wake that thins behind it, motes shed along the way) is adapted from ice/ice-lance.js, itself adapted from Sprite Fusion's open-source energy bolt
// (https://www.spritefusion.com/pixel-art-vfx/energy), MIT License, Copyright (c) 2026 Hugo Duprez.
// Run 45 lane B (GG, 22 Nov: "boss roll animation or trail looks bad"): Rimefang's ROLL TRAIL, three drafts of one idea (roll-trail-r45-a|b|c): what a curled boss kicks up as it rolls right along the floor:
// a snow-and-ember spray thrown up and back from where it touches the floor, a SHORT speed smear behind it in the owner's ramp (crimson; the gold variant is a recolour). No dotted line, no ring of dots.
// Origin = the ball's centre; the floor is at y = +R (R = o.radius); the effect trails off to the left.
import { fit, cycle, fly, clamp, TAU, WHITE } from "../../core/index.js";

export function drawRollTrail(p, t, o, D) {
  const C = fit(o.palette, 8), S = o.seed, R = o.radius, ph = t / D;
  const mode = o.mode;
  // the speed WAKE: a fan of thirteen speed streaks of different lengths, solid, thick in the middle, each fraying at its tip; never dots
  const hash = (n) => { const s = Math.sin(n * 127.1 + S * 31.7) * 43758.5453; return s - Math.floor(s); };
  const B4 = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];
  const sl = mode === "shard" ? 92 : mode === "ember" ? 80 : 66;
  for (let k = 0; k < 13; k++) {
    const yy = Math.round((k / 12 * 2 - 1) * R * 0.8 + (hash(k * 1.7) - 0.5) * 3), mid = 1 - Math.abs(k / 12 * 2 - 1);
    const len = Math.round(sl * (0.35 + 0.65 * mid * (0.6 + 0.4 * hash(k * 3.3))) * (0.88 + 0.12 * Math.sin(ph * TAU * 2 + k * 1.9))), th = mid > 0.55 && k % 2 === 0 ? 2 : 1, x0 = Math.round(-R * 0.5 - hash(k * 5.1) * 14);
    for (let i = 0; i < len; i++) {
      const u = i / len;
      if (u > 0.78 && (i * 3 + k) % 4 === 0) continue;  // the tip frays
      const c = u < 0.14 ? C[5] : u < 0.42 ? C[4] : u < 0.68 ? C[3] : C[2];
      for (let q = 0; q < th; q++) p.px(x0 - i, yy + q, c);
    }
  }  const fx = -R * 0.2, fy = R;  // where the ball meets the floor
  if (mode === "snow") {
    // snow and dust kicked up and back: chips (1-2 px) in two sizes, big soft puffs low, all thrown opposite to the roll
    cycle(t, D, o.chips, S, (g) => g.range(0.26, 0.42), (age, life, r) => {
      const [x, y] = fly(fx + r.range(-8, 4), fy - 2, -r.range(90, 290), -r.range(110, 270), age, 430, 0.5), k = age / life;
      if (k > 0.85 && (age * 30) % 2 < 1) return;
      const big = r.range(0, 1) > 0.45, xi = Math.round(x), yi = Math.round(y), c = k < 0.5 ? C[7] : C[5];
      p.px(xi, yi, c);
      if (big) { p.px(xi + 1, yi, C[6]); p.px(xi, yi + 1, C[6]); p.px(xi + 1, yi + 1, C[4]); }
    });
    cycle(t, D, o.puffs, S + 1, (g) => g.range(0.3, 0.45), (age, life, r) => {
      const [x, y] = fly(fx + r.range(-12, 0), fy - 3, -r.range(30, 90), -r.range(10, 40), age, 60, 1.8), k = age / life;
      const sz = k < 0.35 ? 3 : k < 0.7 ? 2 : 1, c = k < 0.3 ? C[6] : k < 0.65 ? C[4] : C[3];
      for (let i = 0; i < sz; i++) for (let j = 0; j < sz; j++) p.px(Math.round(x) + i, Math.round(y) + j, c);  // a solid clump that shrinks a step at a time (never a dithered disc)
    });
  } else if (mode === "ember") {
    // embers: bright sparks flung up and back, each leaving a 2-3 px streak that cools crimson -> dark
    cycle(t, D, o.chips, S, (g) => g.range(0.28, 0.44), (age, life, r) => {
      const vx = -r.range(100, 300), vy = -r.range(90, 260), [x, y] = fly(fx + r.range(-10, 6), fy - 2, vx, vy, age, 380, 0.4), k = age / life;
      if (k > 0.88 && (age * 30) % 2 < 1) return;
      const c = k < 0.3 ? C[7] : k < 0.6 ? C[5] : k < 0.85 ? C[3] : C[1];
      p.px(Math.round(x), Math.round(y), c);
      p.px(Math.round(x) + 1, Math.round(y), c);
      const [x2, y2] = fly(fx + r.range(-10, 6), fy - 2, vx, vy, Math.max(0, age - 0.04), 380, 0.4);
      p.px(Math.round(x2), Math.round(y2), k < 0.6 ? C[4] : C[2]);
      p.px(Math.round((x + x2) / 2), Math.round((y + y2) / 2), k < 0.6 ? C[5] : C[3]);
    });
  } else {
    // ice shards: angular 2-3 px chips tumbling off, bright edge
    cycle(t, D, o.chips, S, (g) => g.range(0.28, 0.46), (age, life, r) => {
      const [x, y] = fly(fx + r.range(-10, 6), fy - 2, -r.range(100, 300), -r.range(100, 260), age, 420, 0.45), k = age / life;
      if (k > 0.88 && (age * 30) % 2 < 1) return;
      const a = r.range(0, TAU) + age * r.range(8, 16) * r.sign(), l = r.range(2.0, 3.6), ca = Math.cos(a), sa = Math.sin(a);
      p.line(x - ca * l, y - sa * l, x + ca * l, y + sa * l, k < 0.6 ? C[6] : C[4]);
      p.px(x + ca * l, y + sa * l, k < 0.5 ? WHITE : C[7]);
    });
  }
  // a hot streak low along the floor under the smear (one solid segment, never dotted), the contact kick
  for (let i = 0; i < 18; i++) { const u = i / 18; p.px(Math.round(fx - 4 - i), Math.round(fy + 1), u < 0.3 ? C[6] : u < 0.65 ? C[4] : C[2]); }
}
