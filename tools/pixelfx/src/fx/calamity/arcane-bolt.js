// CALAMITY ADDITION. The Arcanum bolt, drawn for a 48 px hero: a small bright orb with a white heart and three motes turning round it, a
// comet tail of shrinking beads that wriggles and dithers away, and a few sparks shed behind. Flies nose right; loops. Origin = the orb centre.
// Original design; shape language (orb, turning motes, twisting ribbon) follows pixelfx projectiles/magic-missile. Palette = the Arcanum ramp.
import { fit, rand, WHITE, TAU } from "../../core/index.js";

export const meta = {
  name: "Arcane bolt",
  desc: "A small arcane orb with a white heart, motes turning round it and a wriggling comet tail of shrinking beads.",
  tags: ["projectile", "magic", "arcane", "bolt", "directional", "loop", "calamity"],
  size: [48, 24],
  origin: [36, 12],
  duration: 0.4,
  loop: true,
  fps: 30,
  bg: "sky",
  options: { palette: ["#2e2273", "#5b47c9", "#8f80f0", "#d0c8ff", "#f8f2e0"], r: 3, tail: 8, seed: 5 },
};

export function draw(p, t, o) {
  const C = fit(o.palette, 5), S = o.seed, fr = Math.floor(t * 30 + 1e-6), ph = t / meta.duration, R = o.r;
  // the tail: beads that shrink and cool, swaying on a sine that travels back with the orb
  for (let i = o.tail; i >= 1; i--) {
    const k = i / o.tail, x = -i * 2.2, y = Math.sin(ph * TAU * 2 - i * 0.9) * 1.6 * k, rr = Math.max(0.6, (R - 0.5) * (1 - k * 0.85));
    const c = k < 0.34 ? C[2] : k < 0.67 ? C[1] : C[0];
    if (k > 0.75 && (i + fr) % 2) continue; // the far end dithers away
    p.circle(x, y, rr, c);
  }
  // sparks shed behind: positions come from a hash of the drawing so each frame differs
  for (let j = 0; j < 3; j++) {
    const a = rand(fr * 3 + j, S), b = rand(fr * 5 + j, S + 1);
    p.px(-6 - a * 12, (b - 0.5) * 9, j ? C[2] : C[3]);
  }
  // the orb: rim, body lit from the top left, a white heart
  p.circle(0, 0, R + 0.6, C[1]);
  p.circle(0, 0, R, C[2]);
  p.circle(-0.5, -0.5, R * 0.62, C[3]);
  p.circle(-0.4, -0.4, R * 0.32, WHITE);
  // three motes turning round it
  for (let i = 0; i < 3; i++) {
    const a = ph * TAU * 2 + (i * TAU) / 3;
    p.px(Math.cos(a) * (R + 3), Math.sin(a) * (R + 3) * 0.7, i ? C[3] : WHITE);
  }
}
