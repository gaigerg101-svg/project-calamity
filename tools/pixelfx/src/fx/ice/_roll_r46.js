// Run 46 lane A: Rimefang's ROLL TRAIL (roll-r46-a|b|c). Origin = the curled ball's centre, rolling right, the floor at y = +R.
// a: a spin smear hugging the back half of the ball (three solid arc bands, crimson rim outside, ice inside) that pulses with the spin;
// b: a rooster tail of snow thrown up and back from the floor contact (solid chunks that shrink, no dots in a line);
// c: a short spin smear + a low snow spray. Never a code ribbon, never dots.
import { fit, clamp, fly, Rng, TAU } from "../../core/index.js";

export function drawRoll(p, t, o, D) {
  const C = fit(o.palette, 8), I = fit(o.ice, 6), mode = o.mode, R = o.radius, ph = t / D;
  const arcs = mode === "a" ? 3 : mode === "c" ? 2 : 0;
  for (let k = 0; k < arcs; k++) {
    const r0 = R + 2 + k * 6, span = (mode === "a" ? 1.25 : 0.9) * Math.PI * (1 - k * 0.12);
    const a0 = Math.PI / 2 + 0.15 + ((ph * 2 + k * 0.33) % 1) * 0.25;   // starts at the floor, runs up round the back
    const steps = Math.round(r0 * span * 1.5);
    for (let i = 0; i <= steps; i++) {
      const u = i / steps, a = a0 + span * u, w = Math.max(2, Math.round((5 - k) * Math.sin(Math.PI * Math.min(1, u * 1.15)) ** 0.8));
      for (let q = 0; q < w; q++) {
        const rr = r0 + q, x = Math.round(Math.cos(a) * rr), y = Math.round(Math.sin(a) * rr);
        const c = q === w - 1 ? (u < 0.35 ? C[6] : u < 0.7 ? C[5] : C[3]) : (u < 0.4 ? I[5] : u < 0.75 ? I[4] : I[2]);
        p.px(x, y, c);
      }
    }
  }
  if (mode !== "a") {
    const n = mode === "b" ? 30 : 16;
    for (let i = 0; i < n; i++) {
      const r = new Rng(o.seed * 977 + i), life = r.range(0.25, 0.4), born = r.range(0, D);
      let age = ((t - born) % D + D) % D;
      if (age > life) continue;
      const k = age / life, sp = mode === "b" ? r.range(1, 1.6) : r.range(0.6, 1.0);
      const [x, y] = fly(-R * 0.3 + r.range(-6, 2), R - 2, -r.range(120, 260) * sp, -r.range(140, 300) * sp, age, 900, 0.6);
      if (y > R) continue;
      const sz = k < 0.3 ? 5 : k < 0.6 ? 4 : k < 0.85 ? 3 : 2, c = k < 0.2 ? C[6] : k < 0.5 ? I[5] : I[3];
      for (let a = 0; a < sz; a++) for (let b = 0; b < sz; b++) p.px(Math.round(x) + a, Math.round(y) + b, c);
    }
    // the floor scuff under the ball, a solid crimson-hot streak
    for (let x = 0; x < (mode === "b" ? 40 : 26); x++) p.px(-Math.round(R * 0.2) - x, R, x < 8 ? C[6] : x < 20 ? C[4] : C[2]);
  }
}
