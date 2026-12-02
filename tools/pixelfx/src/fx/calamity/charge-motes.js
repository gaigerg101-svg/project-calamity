// CALAMITY ADDITION. A small charge for the bow hand while the string is drawn: motes spiral in to a point, rings of light collapse onto a
// small orb that swells and settles, and a short spark crackles off it now and then. Loops. About 28 px across. Origin = the orb centre.
// The gathering motes and the swelling orb follow pixelfx arcane/spell-charge (same repo, same licence), shrunk from a 90 px mage to a 48 px
// hero. Palette = the school ramp (dark to bright, then white); the bow uses the Sagitta ramp.
import { fit, rand, ease, WHITE, TAU } from "../../core/index.js";

export const meta = {
  name: "Charge motes",
  desc: "Motes spiral in to a small orb that swells and settles, rings collapsing onto it, a spark crackling off now and then.",
  tags: ["charge", "bow", "cast", "orb", "loop", "calamity"],
  size: [40, 40],
  origin: [20, 20],
  duration: 0.8,
  loop: true,
  fps: 30,
  bg: "ground",
  options: { palette: ["#0c3f4c", "#14808a", "#2ed0be", "#9af5dc", "#f8f2e0"], r: 3, seed: 8 },
};

export function draw(p, t, o) {
  const C = fit(o.palette, 5), D = meta.duration, ph = t / D, S = o.seed, fr = Math.floor(t * 30 + 1e-6);
  // five motes, each on its own spiral from the rim to the orb, staggered so the loop never empties
  for (let i = 0; i < 5; i++) {
    const age = (((ph + i / 5) % 1) + 1) % 1, d = 15 * (1 - ease.inQuad(age)) + 2, a = i * 1.7 + age * 4.5;
    p.px(Math.cos(a) * d, Math.sin(a) * d * 0.9, age < 0.5 ? C[3] : C[2]);
    if (age < 0.6) p.px(Math.cos(a - 0.5) * (d + 1.5), Math.sin(a - 0.5) * (d + 1.5) * 0.9, C[1]);
  }
  // a ring collapses onto the orb twice a loop
  const k = (ph * 2) % 1;
  if (k < 0.7) p.ring(0, 0, 11 * (1 - k / 0.7) + 3, 1, k < 0.35 ? C[2] : C[1], 1);
  // the orb swells as the ring lands
  const swell = (ph * 2) % 1 > 0.7 ? 1 : 0, r = o.r + swell;
  p.circle(0, 0, r + 0.6, C[1]);
  p.circle(0, 0, r, C[2]);
  p.circle(-0.4, -0.4, r * 0.62, C[3]);
  p.circle(0, 0, r * 0.32, WHITE);
  // a short spark crackles off now and then
  if (fr % 7 < 2) {
    const a = rand(Math.floor(fr / 7), S) * TAU;
    p.line(Math.cos(a) * (r + 1), Math.sin(a) * (r + 1), Math.cos(a) * (r + 5), Math.sin(a) * (r + 5), C[4]);
  }
}
