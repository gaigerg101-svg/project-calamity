import { fit, rand, sparkle, TAU, WHITE } from "../../core/index.js";

// CALAMITY ADDITION (Run 05 lane C, C2): one arcane missile as a flight sprite, drawn to be pre-rendered at the 16 aim angles. Written for the
// game from the idea of pixelfx arcane/arcane-missiles (a violet bolt on twisting ribbons); the pixelfx act itself is a whole scene (hand, targets),
// this is only the missile. The head faces +x with its centre at the origin; the tail trails to -x as two strands twisting round a thin core.
export const meta = {
  name: "Arcane missile",
  desc: "A small violet missile: a rounded head with a white-hot core, two strands twisting round a bright thread behind it, motes shedding off the tail.",
  tags: ["projectile", "arcane", "missile", "magic", "directional", "loop"],
  size: [68, 28],
  origin: [50, 14],
  duration: 0.4,
  loop: true,
  fps: 30,
  bg: "sky",
  options: { palette: ["#2e2273", "#2e2273", "#5b47c9", "#5b47c9", "#8f80f0", "#8f80f0", "#d0c8ff", "#f8f2e0"], length: 20, headr: 3.2, seed: 4 },
};

export function draw(p, t, o) {
  const C = fit(o.palette, 8), L = o.length, ph = t / meta.duration, fr = Math.floor(t * 30 + 1e-6);
  const cy = 0.5;
  // motes shed off the tail: a few dashes that cool as they fall behind
  for (let i = 0; i < 6; i++) {
    const k = ((ph * 1 + i / 6) % 1 + 1) % 1, x = -L * 0.45 - k * 14, y = cy + Math.sin(i * 2.4 + ph * TAU) * (0.6 + k * 1.6);
    if (rand(fr, i * 7) < k * 0.55) continue;
    p.dot(x, y, k < 0.35 ? C[6] : k < 0.7 ? C[5] : C[4]);
  }
  // the thin bright thread, then two strands twisting round it (bright where they pass the front, dim behind), tapering to the tail
  p.line(-2, cy, -L * 0.8, cy, C[4]);
  for (const s of [0, Math.PI]) {
    for (let d = 2; d <= L; d += 0.5) {
      const u = d / L, a = d * 0.62 - ph * TAU * 2 + s, y = cy + Math.sin(a) * (2.3 * (1 - u * 0.85) + 0.3);
      const front = Math.cos(a) > 0;
      p.dot(-d, y, front ? (u < 0.4 ? C[6] : C[5]) : u < 0.6 ? C[3] : C[2]);
    }
  }
  // the head: a disc with a white-hot core, a violet rim and a flickering glint
  const R = o.headr, g = 0.75 + 0.25 * Math.sin(ph * TAU * 2);
  for (let y = -4; y <= 4; y++) {
    for (let x = -4; x <= 4; x++) {
      const d = Math.hypot(x + 0.5 - 1, y + 0.5 - cy - 0.5 + 0.5);
      if (d > R) continue;
      p.dot(x - 0 + 1, y + cy - 0.5 + 0.0, d < R * 0.4 ? WHITE : d < R * 0.72 ? C[6] : C[4]);
    }
  }
  sparkle(p, 2, cy, 2 + Math.round(g * 2), C[6], C[4], 0.5);
  p.glowLine(1, cy, -L * 0.7, cy, 7, C[3], 0.35);
  p.glow(1, cy, 14, C[3], 0.45 * g);
  p.glow(2, cy, 4, WHITE, 0.2);
}
