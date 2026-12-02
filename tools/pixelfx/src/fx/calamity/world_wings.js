import { fit, clamp, lerp, ease, seg, WHITE } from "../../core/index.js";
import { GOLD, feather } from "../holy/_lib.js";
import { clip } from "../weather/_lib.js";

// CALAMITY ORIGINAL (Run 03 B2, lane B), cut from holy/resurrection: the two wings of light (arm, primaries, secondaries, coverts, the
// white leading edge) made SMALL (`k`, default 0.6 = a span of about 46 px) for Desire's second phase. `part: "open"`: the wings
// unfold from her back with an overshoot (12 frames at 30 fps); `part: "flap"`: a slow breathing beat that closes a loop (1 s).
// The origin is the shoulder line, centre (her back between the blades). Gold, ivory, white: the Ichor theme.
export const meta = {
  name: "World wings",
  desc: "Two small wings of light unfold (open) and then beat slowly (flap): gold feathers, a white leading edge.",
  tags: ["holy", "wings", "light", "boss"],
  size: [96, 80],
  origin: [48, 56],
  duration: 0.4,
  loop: false,
  fps: 30,
  bg: "dark",
  options: { palette: GOLD, part: "open", k: 0.6 },
};

const ARM_OPEN = [[0, 0], [7, -9], [15, -19], [20, -27]];
const ARM_FOLD = [[0, 0], [2, -2], [3, -3], [4, -3]];
const QUILLS = [
  [0.14, 1.35, 11, 2.6, 1], [0.26, 1.12, 14, 2.8, 1], [0.38, 0.88, 17, 3, 1], [0.5, 0.62, 19, 3.1, 1], [0.62, 0.35, 21, 3.2, 1], [0.72, 0.08, 23, 3.3, 1],
  [0.8, -0.2, 26, 3.4, 0], [0.85, -0.45, 29, 3.5, 0], [0.9, -0.72, 31, 3.6, 0], [0.95, -1, 30, 3.6, 0], [1, -1.3, 26, 3.4, 0],
  [0.22, 1.2, 7, 2.2, 2], [0.34, 0.98, 8, 2.3, 2], [0.46, 0.75, 9, 2.4, 2], [0.58, 0.5, 10, 2.5, 2], [0.7, 0.22, 10, 2.5, 2], [0.81, -0.1, 11, 2.6, 2], [0.92, -0.5, 11, 2.6, 2],
];
function along(pts, s) {
  let L = 0;
  const seglen = [];
  for (let i = 1; i < pts.length; i++) L += seglen[i - 1] = Math.hypot(pts[i][0] - pts[i - 1][0], pts[i][1] - pts[i - 1][1]);
  let d = s * L;
  for (let i = 0; i < seglen.length; i++) {
    if (d <= seglen[i] || i === seglen.length - 1) {
      const f = seglen[i] ? clamp(d / seglen[i]) : 0;
      return [lerp(pts[i][0], pts[i + 1][0], f), lerp(pts[i][1], pts[i + 1][1], f)];
    }
    d -= seglen[i];
  }
  return pts[pts.length - 1];
}

export function draw(p, t, o) {
  const q = clip(p, meta), C = fit(o.palette, 8), WING = [C[2], C[3], C[4], C[5], C[6], WHITE], K = o.k ?? 0.6;
  const open = o.part !== "flap", D = open ? 0.4 : 1.0;
  const oa = open ? ease.outBack(seg(t, 0, 0.36), 1.6) : 1;
  const rot = open ? 0 : 0.2 * Math.sin((t / D) * Math.PI * 2) - 0.04;
  const om = open ? 0 : (0.2 * Math.cos((t / D) * Math.PI * 2) * Math.PI * 2) / D * 0.03;
  for (const side of [-1, 1]) {
    const arm = ARM_FOLD.map((f, i) => [lerp(f[0], ARM_OPEN[i][0], oa) * K, lerp(f[1], ARM_OPEN[i][1], oa) * K]);
    const cr = Math.cos(rot), sr = Math.sin(rot);
    const place = ([x, y]) => [side * (2 + x * cr - y * sr), -6 + x * sr + y * cr];
    const out = QUILLS.map(([s, ang, len, wid, kind], i) => {
      const of = open ? ease.outBack(seg(t, 0.02 + (i % 11) * 0.012, 0.3 + (i % 11) * 0.012), 2) : 1;
      const [bx, by] = place(along(arm, s));
      const a = lerp(1.9, ang, of) + rot - clamp(om, -0.4, 0.4) * (kind === 0 ? 1 : 0.5);
      return { x: bx, y: by, ang: side > 0 ? a : Math.PI - a, len: len * K * lerp(0.3, 1, of), wid: Math.max(1.4, wid * K * 1.15), kind, hot: open && t < 0.1 ? 1 : 0 };
    }).sort((a, b) => b.ang - a.ang);
    for (const f of out) if (f.kind !== 2) feather(q, f.x, f.y, f.ang, f.len, f.wid, WING, 1, side, f.hot);
    for (const f of out) if (f.kind === 2) feather(q, f.x, f.y, f.ang, f.len, f.wid, WING, 1, side, f.hot);
    q.polyline(arm.map(([x, y]) => place([x, y + 1])), C[5], 1);
    q.polyline(arm.map(([x, y]) => place([x, y])), WHITE, 1);
  }
}
