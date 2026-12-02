import { fit } from "../../core/index.js";
import { clip } from "../weather/_lib.js";

// CALAMITY ORIGINAL (Night 02 B3, lane B), in the manner of arcane/time-stop's clock: a sigil flat on the floor (a ring seen edge-on,
// an inner ring, twelve ticks and a hand that sweeps once round) that Desire's time stop leaves where you stood. 12 frames at 12 fps,
// a seamless 1 s loop (the hand turns once, one tick lights per frame). Violet. The origin is the floor point, centre.
export const meta = {
  name: "World sigil",
  desc: "A violet clock drawn flat on the floor: two rings, twelve ticks, a sweeping hand.",
  tags: ["arcane", "sigil", "clock", "time", "floor", "loop"],
  size: [64, 24],
  origin: [32, 14],
  duration: 1,
  loop: true,
  fps: 12,
  bg: "ground",
  options: { palette: ["#2e2273", "#5b47c9", "#8f80f0", "#d0c8ff", "#f8f2e0"], seed: 1 },
};

export function draw(p, t, o) {
  const q = clip(p, meta), C = fit(o.palette, 5), RX = 27, RY = 7.5, ph = t / meta.duration;
  const at = (a, rx, ry) => [Math.cos(a) * rx, Math.sin(a) * ry];
  // the floor inside the outer ring: a checkerboard of the darkest violet (an ordered dither, never a translucent fill)
  for (let y = -RY; y <= RY; y++) for (let x = -RX; x <= RX; x++) if ((x / RX) ** 2 + (y / RY) ** 2 <= 0.9 && ((Math.round(x) + Math.round(y)) & 1) === 0) q.px(x, y, C[0]);
  // the two rings, as outlines
  const rim = (rx, ry, c) => { for (let a = 0; a < Math.PI * 2; a += 0.025) q.px(Math.cos(a) * rx, Math.sin(a) * ry, c); };
  rim(RX, RY, C[2]);
  rim(RX - 0.9, RY - 0.4, C[1]);
  rim(RX - 8, RY - 2.4, C[1]);
  // twelve ticks between the rings, one of them lit per frame as it goes round
  for (let k = 0; k < 12; k++) {
    const a = (k / 12) * Math.PI * 2, [x0, y0] = at(a, RX - 2, RY - 0.6), [x1, y1] = at(a, RX - 7, RY - 2);
    q.line(x0, y0, x1, y1, k === Math.floor(ph * 12) % 12 ? C[4] : C[2]);
  }
  // the hand: from the centre to the inner ring, once round
  const a = ph * Math.PI * 2 - Math.PI / 2, [hx, hy] = at(a, RX - 9, RY - 2.6);
  q.line(0, 0, hx, hy, C[4]);
  q.px(0, 0, C[4]);
  q.px(hx, hy, C[4]);
}
