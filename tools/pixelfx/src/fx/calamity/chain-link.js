import { fit, rand, WHITE } from "../../core/index.js";

// CALAMITY ADDITION (Run 05 lane C, C2): one 32 px link of chain lightning, drawn to be pre-rendered at the 16 aim angles and laid end to end by the game
// between two bodies. Written from the idea of pixelfx lightning/chain-lightning (jagged links that re-strike every other frame, a white-hot core inside
// a coloured glow). The origin is the link's start; it runs 32 px along +x. The ends meet at y = 0.5 so the links join up.
export const meta = {
  name: "Chain link",
  desc: "A jagged 32 px lightning link: a white-hot core in a violet sheath, re-struck every other frame, with a short fork now and then.",
  tags: ["lightning", "chain", "link", "arcane", "directional", "one-shot"],
  size: [40, 16],
  origin: [4, 8],
  duration: 0.2,
  loop: false,
  fps: 30,
  bg: "sky",
  options: { palette: ["#2e2273", "#2e2273", "#5b47c9", "#5b47c9", "#8f80f0", "#8f80f0", "#d0c8ff", "#f8f2e0"], length: 32, jag: 3.2, seed: 5 },
};

// the path of the link on re-strike number `k`: a zigzag from (0, 0.5) to (L, 0.5), the same at both ends
function path(L, jag, k, seed) {
  const pts = [[0, 0.5]];
  const n = 7;
  for (let i = 1; i < n; i++) {
    const x = (L * i) / n + (rand(seed + k * 13, i) - 0.5) * 3.2, y = 0.5 + (rand(seed + k * 31, i + 40) - 0.5) * 2 * jag;
    pts.push([x, Math.round(y)]);
  }
  pts.push([L, 0.5]);
  return pts;
}

export function draw(p, t, o) {
  const C = fit(o.palette, 8), L = o.length, fr = Math.floor(t * 30 + 1e-6), k = Math.floor(fr / 2);
  const fade = fr >= 5 ? 0 : 1; // a short strike: 5 frames, then gone (the game re-spawns a link while the chain lives)
  if (!fade) return;
  const pts = path(L, o.jag, k, o.seed);
  // the sheath, then the core
  for (let i = 0; i < pts.length - 1; i++) {
    const [x0, y0] = pts[i], [x1, y1] = pts[i + 1];
    p.line(x0, y0 - 1, x1, y1 - 1, C[3]);
    p.line(x0, y0 + 1, x1, y1 + 1, C[3]);
    p.line(x0, y0, x1, y1, C[5]);
  }
  for (let i = 0; i < pts.length - 1; i++) p.line(pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1], fr % 2 === 0 ? WHITE : C[6]);
  // a short fork on one frame in two
  if (fr % 2 === 0) {
    const [fx, fy] = pts[3], dir = rand(o.seed, k) < 0.5 ? -1 : 1;
    p.line(fx, fy, fx + 4, fy + dir * 4, C[5]);
    p.dot(fx + 4, fy + dir * 4, WHITE);
  }
  p.glowLine(0, 0.5, L, 0.5, 6, C[3], 0.4 * (1 - fr / 7));
}
