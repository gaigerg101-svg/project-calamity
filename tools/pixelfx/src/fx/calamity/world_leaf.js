import { fit, rand, TAU } from "../../core/index.js";
import { clip } from "../weather/_lib.js";

// CALAMITY ORIGINAL (Night 02 B1b, lane B), drawn in the manner of weather/falling-leaves: one leaf tumbling as it is carried, a
// flat oval that turns edge-on and back (width = |cos|), a lit upper rim, a dark vein, a stem. 12 frames at 12 fps (a 1 s
// loop). The room moves it with the wind (a Godot sprite, never rotated or scaled); three palettes: rust, straw, wine.
export const meta = {
  name: "World leaf",
  desc: "One autumn leaf tumbling end over end: a lit oval that turns edge-on and back.",
  tags: ["weather", "leaf", "autumn", "wind", "loop", "particle"],
  size: [11, 11],
  origin: [5, 5],
  duration: 1,
  loop: true,
  fps: 12,
  bg: "ground",
  options: { palette: ["#3b221f", "#8a4410", "#bf5700", "#e8823a", "#ffc890"], seed: 2 },
};

export function draw(p, t, o) {
  const q = clip(p, meta), C = fit(o.palette, 5);
  const ph = t * TAU, turn = Math.cos(ph), tilt = Math.sin(ph * 0.5) * 0.7;  // how open the leaf is, and its lean
  const w = Math.max(0.5, Math.abs(turn) * 4.2), len = 4.4;
  for (let y = -6; y <= 6; y++) {
    for (let x = -6; x <= 6; x++) {
      // leaf space: along the leaf (a) and across it (b), the lean turns the axis
      const a = x * Math.cos(tilt) + y * Math.sin(tilt), b = -x * Math.sin(tilt) + y * Math.cos(tilt);
      const shape = (a / len) ** 2 + (b / w) ** 2;
      if (shape > 1) continue;
      const edge = shape > 0.62, lit = b < -w * 0.25 && turn > 0, vein = Math.abs(b) < 0.45 && Math.abs(a) < len - 0.5;
      let c = C[2];
      if (edge) c = lit ? C[3] : C[1];
      else if (vein) c = C[1];
      else if (lit) c = C[3];
      else if (turn < 0) c = C[1] === c ? C[2] : C[1];
      if (edge && lit && a < -len * 0.3) c = C[4];
      q.px(x, y, c);
    }
  }
  q.px(Math.round(len * Math.cos(tilt) + 0.5), Math.round(len * Math.sin(tilt)), C[1]); // the stem
}
