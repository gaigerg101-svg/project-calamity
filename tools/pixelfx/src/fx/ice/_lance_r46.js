// Run 46 lane A: Rimefang's ICE LANCE (lance-r46-a|b|c), the projectile the roar throws. Origin = the POINT, flying right (the game bakes
// it at angles: a rotated VFX is allowed, a rotated body is not). Ice body, danger ramp on its core and wake (the brightest thing).
// Solid: the wake is a tapering streak, never dots.
import { fit, clamp, TAU } from "../../core/index.js";

export function drawLance(p, t, o, D) {
  const C = fit(o.palette, 8), I = fit(o.ice, 6), mode = o.mode, ph = t / D;
  const L = o.length, wob = Math.sin(ph * TAU);
  if (mode === "a") {
    // a faceted crystal spear: upper facet light, lower facet dark, a crimson core line, a white-hot point, a short solid wake
    for (let x = 0; x < L; x++) {
      const u = x / L, half = Math.round(1 + 2.6 * Math.sin(Math.PI * Math.min(1, u * 1.35 + 0.05)) ** 0.7);
      for (let y = -half; y <= half; y++) p.px(-x, y, y < 0 ? (y === -half ? I[5] : I[4]) : y === half ? I[1] : I[2]);
      if (u > 0.08) p.px(-x, 0, u < 0.5 ? C[6] : C[5]);
    }
    for (let x = 0; x < 3; x++) p.px(-x, 0, C[7]);
    const wl = Math.round(22 + 4 * wob);
    for (let x = 0; x < wl; x++) {
      const u = x / wl, th = u < 0.5 ? 1 : 0;
      for (let y = -th; y <= th; y++) p.px(-L - x, y, u < 0.3 ? C[5] : u < 0.7 ? C[4] : C[3]);
    }
  } else if (mode === "b") {
    // an icicle, thick at the back: a crimson rim light along its top edge, frost clumps shed behind it (solid, shrinking)
    for (let x = 0; x < L; x++) {
      const u = x / L, half = Math.max(0, Math.round(u * 4.2));
      for (let y = -half; y <= half; y++) p.px(-x, y, y === -half ? C[6] : y < 0 ? I[4] : y === half ? I[1] : I[3]);
    }
    p.px(0, 0, C[7]); p.px(-1, 0, C[7]);
    for (let i = 0; i < 5; i++) {
      const age = ((ph + i / 5) % 1), x = -L - 4 - age * 34, y = Math.round(Math.sin(i * 2.3) * 3), sz = age < 0.35 ? 3 : age < 0.7 ? 2 : 1;
      for (let a = 0; a < sz; a++) for (let b = 0; b < sz; b++) p.px(Math.round(x) + a, y + b, age < 0.4 ? I[5] : I[3]);
    }
  } else {
    // a long crimson needle with a white point and two solid speed lines riding beside it
    for (let x = 0; x < L + 8; x++) {
      const u = x / (L + 8);
      p.px(-x, 0, u < 0.08 ? C[7] : u < 0.5 ? C[6] : C[5]);
      if (u > 0.15 && u < 0.85) { p.px(-x, -1, I[5]); p.px(-x, 1, C[3]); }
    }
    for (const yy of [-4, 4]) {
      const l = Math.round(18 + 6 * (yy < 0 ? wob : -wob)), x0 = Math.round(L * 0.45);
      for (let x = 0; x < l; x++) p.px(-x0 - x, yy, x < l * 0.5 ? C[4] : C[3]);
    }
  }
}
