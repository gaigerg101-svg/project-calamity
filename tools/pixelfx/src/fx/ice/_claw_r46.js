// Run 46 lane A (GG 22 Nov: "the trails are awful"): Rimefang's CLAW SMEAR, three drafts of one idea (claw-r46-a|b|c).
// The paw's path on the rake1 drawings (cell 256x176, origin = the body's feet anchor (128, 146), facing right): from the cocked paw over
// the head (P0 -> P1) down to the lunged paw on the floor (P2), a quadratic curve. Danger ramp (crimson-magenta, the brightest thing on
// screen): solid streaks that open fast along the curve and close from their tail, then thin out; never dots, never a fray of pixels.
import { fit, clamp, cycle, fly } from "../../core/index.js";

const P0 = [-30, -112], P1 = [92, -156], P2 = [110, -8];
const bez = (u) => {
  const a = (1 - u) * (1 - u), b = 2 * (1 - u) * u, c = u * u;
  return [a * P0[0] + b * P1[0] + c * P2[0], a * P0[1] + b * P1[1] + c * P2[1]];
};
const tangent = (u) => {
  const x = 2 * (1 - u) * (P1[0] - P0[0]) + 2 * u * (P2[0] - P1[0]), y = 2 * (1 - u) * (P1[1] - P0[1]) + 2 * u * (P2[1] - P1[1]);
  const l = Math.hypot(x, y) || 1;
  return [x / l, y / l];
};
const easeOut = (k) => 1 - Math.pow(1 - clamp(k), 3);

export function drawClaw(p, t, o, D) {
  const C = fit(o.palette, 8), mode = o.mode;
  const OPEN = 0.035, LIFE = D;
  const head = easeOut(t / OPEN);                         // where the leading edge is (0..1 along the path)
  const tail = clamp((t - 0.05) / (LIFE - 0.06)) ** 1.25;   // the tail chases it, then passes it: the smear is gone
  if (tail >= head) return;
  const fade = clamp(1 - (t - OPEN) / (LIFE - OPEN));     // 1 while opening, then thins to 0
  const streaks = mode === "b" ? [0] : [-7, 0, 7];
  const steps = 220;
  for (const off of streaks) {
    let prev = null;
    for (let i = 0; i <= steps; i++) {
      const u = tail + (head - tail) * (i / steps);
      const [x, y] = bez(u), [tx, ty] = tangent(u), nx = -ty, ny = tx;
      const along = (u - tail) / Math.max(1e-6, head - tail);   // 0 at the tail, 1 at the leading edge
      let w;
      if (mode === "b") w = (3 + 10 * Math.sin(Math.PI * along) ** 0.7) * (0.35 + 0.65 * fade);
      else w = (1.5 + 2.6 * Math.sin(Math.PI * Math.min(1, along * 1.1)) ** 0.8) * (0.35 + 0.65 * fade);
      const half = Math.max(0.75, w / 2);
      for (let s = -half; s <= half; s += 0.34) {
        const px = Math.round(x + nx * (off + s)), py = Math.round(y + ny * (off + s));
        const edge = Math.abs(s) / half;                       // 0 at the streak's spine, 1 at its edge
        let c;
        if (along > 0.86 && edge < 0.6) c = C[7];                // the hot leading edge
        else if (edge < 0.35) c = along > 0.5 ? C[6] : C[5];
        else if (edge < 0.75) c = along > 0.4 ? C[5] : C[4];
        else c = C[3];
        if (mode === "b") {
          // the crescent: three dark claw cuts run inside it
          const cut = [-4, 0, 4].some((k) => Math.abs(s - k) < 0.6) && along < 0.9 && along > 0.15;
          if (cut) c = C[2];
        }
        p.px(px, py, c);
      }
    }
  }
  if (mode === "c") {
    // ice and crimson chips flung off the claws along the swing
    cycle(t, D, o.chips || 14, o.seed || 5, (g) => g.range(0.14, 0.24), (age, life, r) => {
      const u = clamp(r.range(0.35, 1.0) * head);
      const [x0, y0] = bez(u), [tx, ty] = tangent(u);
      const sp = r.range(120, 260), [x, y] = fly(x0, y0, tx * sp + r.range(-40, 40), ty * sp - r.range(20, 90), age, 520, 0.6);
      const k = age / life, c = k < 0.3 ? C[7] : k < 0.6 ? C[5] : C[3];
      p.px(Math.round(x), Math.round(y), c);
      if (k < 0.5) p.px(Math.round(x) + 1, Math.round(y), c);
    });
    // a short flash where the claws meet the floor
    if (head > 0.98 && t < OPEN + 0.08) {
      const [x, y] = bez(1), r0 = Math.round(6 * (1 - (t - OPEN) / 0.08)) + 2;
      for (let dy = -r0; dy <= 0; dy++) for (let dx = -r0; dx <= r0; dx++) if (dx * dx + dy * dy * 2 <= r0 * r0) p.px(Math.round(x + dx), Math.round(y + dy), Math.abs(dx) + Math.abs(dy) < r0 * 0.5 ? C[7] : C[5]);
    }
  }
}
