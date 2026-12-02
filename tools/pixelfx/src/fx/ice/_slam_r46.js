// Run 46 lane A: Rimefang's SLAM SHOCKWAVE (slam-r46-a|b|c): both front paws crash down; the impact runs out BOTH ways along the floor.
// Origin = the impact point on the floor (y = 0 is the floor line). Danger ramp on the leading lips (the brightest thing), ice ramp
// for the shards and snow. Solid shapes only: no dotted rings, no dithered discs.
import { fit, clamp, fly, Rng } from "../../core/index.js";

export function drawSlam(p, t, o, D) {
  const C = fit(o.palette, 8), I = fit(o.ice, 6), mode = o.mode, R = o.reach;
  const k = clamp(t / D), run = 1 - Math.pow(1 - k, 2.2);       // fast out, slowing
  const front = Math.round(R * run);
  const life = 1 - k;
  if (k > 0.9) return;  // a one-shot ends empty
  for (const dir of [-1, 1]) {
    if (mode === "a") {
      // ice shards erupt in a row behind the front, rise and sink back (a crest of blades running out)
      for (let x = 8; x <= front; x += 9) {
        const age = (front - x) / Math.max(1, R * 0.35);           // 0 at the front, grows behind it
        const h = Math.round(Math.max(0, (age < 0.25 ? age / 0.25 : 1 - (age - 0.25) / 0.9)) * (34 - x / R * 14) * (0.55 + 0.45 * life));
        if (h <= 0) continue;
        const xx = dir * x;
        for (let y = 0; y < h; y++) {
          const wdt = Math.max(0, Math.round((1 - y / h) * 3.5));
          for (let q = -wdt; q <= wdt; q++) p.px(xx + q, -y, y > h - 3 ? I[5] : q === -wdt * dir ? I[4] : y < 3 ? I[1] : I[2]);
        }
        if (age < 0.3) for (let q = -2; q <= 2; q++) p.px(xx + q, 0, C[6]);   // the lip glows where the blade breaks out
      }
      for (let x = 0; x <= front; x++) p.px(dir * x, 1, x > front - 10 ? C[6] : C[3]);
    } else if (mode === "b") {
      // a low crest of snow rolling out, its lip in the danger ramp, a hot line on the floor under it
      const hgt = Math.round(26 * (0.45 + 0.55 * life));
      for (let x = Math.max(0, front - 64); x <= front; x++) {
        const u = (x - (front - 64)) / 64;                         // 0 behind, 1 at the lip
        const h = Math.round(hgt * (u < 0.8 ? u / 0.8 : 1 - (u - 0.8) / 0.2 * 0.9) ** 0.7);
        for (let y = 0; y < h; y++) p.px(dir * x, -y, y > h - 2 ? (u > 0.7 ? C[7] : C[5]) : y > h - 5 ? I[4] : I[2]);
      }
      for (let x = 0; x <= front; x++) p.px(dir * x, 1, x > front - 24 ? C[5] : (x % 13 < 9 ? C[2] : C[1]));
    } else {
      // cracks run out along the floor and glow, the floor heaves a little, chips are thrown up
      const segs = 9;
      let y = 0;
      for (let s = 0; s < segs; s++) {
        const x0 = Math.round(front * s / segs), x1 = Math.round(front * (s + 1) / segs);
        const y1 = ((s * 7 + 3) % 5) - 2;
        p.line(dir * x0, y, dir * x1, y1, s > segs - 3 ? C[7] : C[5]);
        p.line(dir * x0, y + 1, dir * x1, y1 + 1, C[4]);
        p.line(dir * x0, y - 1, dir * x1, y1 - 1, C[3]);
        y = y1;
      }
      const heave = Math.round(10 * life);
      for (let x = Math.max(0, front - 18); x <= front; x++) for (let yy = 1; yy <= heave * Math.sin(Math.PI * (x - front + 18) / 18); yy++) p.px(dir * x, -yy, I[3]);
    }
  }
  // chips and snow thrown up from the impact (all modes), solid 1-2 px, falling back
  for (let i = 0; i < o.chips; i++) {
    const r = new Rng(o.seed * 1000 + i), lf = r.range(0.3, 0.5), age = t - r.range(0, 0.06);
    if (age < 0 || age > lf) continue;
    const side = r.range(0, 1) < 0.5 ? -1 : 1;
    const [x, y] = fly(r.range(-10, 10), -2, side * r.range(40, 210), -r.range(120, 300), age, 700, 0.3), kk = age / lf;
    if (y > 1) continue;
    const c = kk < 0.25 ? C[7] : kk < 0.5 ? I[5] : I[3];
    p.px(Math.round(x), Math.round(y), c);
    if (kk < 0.6) p.px(Math.round(x) + 1, Math.round(y), c);
  }
  // the first frames: a flat white-hot bar where the paws hit
  if (t < 0.06) for (let x = -18; x <= 18; x++) for (let y = -2; y <= 0; y++) p.px(x, y, Math.abs(x) < 10 ? C[7] : C[5]);
}
