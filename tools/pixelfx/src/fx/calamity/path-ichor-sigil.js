// CALAMITY ADDITION (Run 12 lane D): the Ichor extra of every tier 8 path finisher (data/upgrade_paths.json "ichor_extra"), pick 49 B. It replaces path_smite, the
// thin gold column to the sky (GG, 10 Nov). Critic b3: a triangle and runes turning inside a ring read as a tangled scribble at game scale. So: one clean
// closed ring (a midpoint circle, no gaps, nothing turning), eight evenly spaced rune ticks that light up one after another, and nothing in the middle where the
// target is. Violet with a pale core: gold only ever means parry.
import { fit, WHITE } from "../../core/index.js";
import { fitDraw } from "./_fit.js";

export const meta = {
  name: "path-ichor-sigil",
  desc: "Ichor extra (pick 49 B): a clean violet ring with eight rune ticks closes round the target and dithers away",
  tags: ["calamity", "finisher", "ichor", "one-shot", "path"],
  size: [60, 60],
  origin: [30, 30],
  duration: 0.6,
  loop: false,
  fps: 30,
  bg: "dark",
  options: { palette: ["#2e2273", "#2e2273", "#5b47c9", "#5b47c9", "#8f80f0", "#8f80f0", "#d0c8ff", "#f8f2e0"] },
};

const R = 22;
const FIT = { dur: 0.6, sx: 1, sy: 1, t0: 0, speed: 1, grow: 0, out: 0.2 };
// the eight ticks, as whole-pixel strokes from the ring outward: straight on the axes, true diagonals between
const DIRS = [[1, 0], [1, 1], [0, 1], [-1, 1], [-1, 0], [-1, -1], [0, -1], [1, -1]];

function circle(p, r, c) {
  let x = r, y = 0, e = 1 - r;
  while (x >= y) {
    for (const [a, b] of [[x, y], [y, x], [-x, y], [-y, x], [x, -y], [y, -x], [-x, -y], [-y, -x]]) p.px(a, b, c);
    y++;
    if (e < 0) e += 2 * y + 1;
    else { x--; e += 2 * (y - x) + 1; }
  }
}

function body(p, t, o) {
  const C = fit(o.palette, 8);
  const open = Math.min(1, t / 0.1), r = Math.max(2, Math.round(R * (1 - (1 - open) * (1 - open))));
  circle(p, r, t < 0.1 ? WHITE : C[6]);
  if (r > 3) circle(p, r - 1, t < 0.1 ? C[6] : C[4]);
  if (t < 0.1) return;
  const lit = Math.floor((t - 0.1) / 0.03);  // the ticks light up in turn, then all stay
  for (let k = 0; k < 8; k++) {
    if (k > lit) continue;
    const [dx, dy] = DIRS[k], diag = dx !== 0 && dy !== 0;
    const s = diag ? Math.round(R * 0.7071) : R;  // where the ring crosses this direction
    const hot = k === lit % 8 && lit < 10;
    for (let i = 1; i <= (diag ? 3 : 4); i++) p.px(dx * (s + i), dy * (s + i), hot ? WHITE : i === 1 ? C[6] : C[4]);
  }
}

export function draw(p, t, o) {
  fitDraw((q, tt, oo) => body(q, tt, oo), p, t, o, FIT);
}
