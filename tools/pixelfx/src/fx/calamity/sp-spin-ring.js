// CALAMITY ADDITION (Run 10 C2, lane C): Spin Slash (pick 23, water/whirlpool), redone after the lead's b3 note (the fitted whirlpool read as
// two blobs of gravel): the whirlpool's foam ring on its own, flat round his feet, a 2 px crimson ring with a bright arc racing round it
// (the "spin"), sparks thrown off the arc's head; an 18 px gap where he stands, so nothing is drawn over his legs. Same palette idea and the
// whirlpool's ring-of-foam motif; drawn fresh at native size.
import { fit, TAU, WHITE } from "../../core/index.js";

export const meta = {
  name: "sp-spin-ring",
  desc: "Spin Slash: a flat crimson ring round his feet with a bright arc racing once round it, sparks off its head, a gap where he stands.",
  tags: ["calamity", "special", "spin", "ring", "one-shot"],
  size: [112, 30],
  origin: [56, 17],
  duration: 0.42,
  loop: false,
  fps: 30,
  bg: "dark",
  options: { palette: ["#4e1030", "#9a1d3c", "#e0314a", "#ff7a66", "#f8f2e0"], rx: 34, ry: 7, hole: 9, seed: 5 },
};

export function draw(p, t, o) {
  const C = fit(o.palette, 5), D = meta.duration, ph = t / D;
  const grow = Math.min(1, ph / 0.18), fade = ph > 0.7 ? (1 - ph) / 0.3 : 1;
  const RX = o.rx * (0.7 + 0.3 * grow), RY = o.ry * (0.7 + 0.3 * grow);
  const head = -Math.PI / 2 + ph * TAU * 1.15;  // the bright arc goes once round (a little more), starting behind him
  p.fade = fade;
  for (let k = 0; k < 360; k++) {
    const a = (k / 360) * TAU, x = Math.cos(a) * RX, y = Math.sin(a) * RY;
    if (Math.abs(x) < o.hole) continue;
    // how far behind the racing head this point is (0 = at the head)
    const back = ((head - a) % TAU + TAU) % TAU;
    let c = C[2];
    if (back < 0.3) c = WHITE;
    else if (back < 0.9) c = C[4];
    else if (back < 1.8) c = C[3];
    p.px(x, y, c);
    p.px(x, y + 1, back < 0.9 ? C[3] : C[2]);  // the ring is 3 px thick, bright at the racing end
    p.px(x, y - 1, back < 1.8 ? C[3] : C[1]);
  }
  // the short arc on the turn: a bright sweep standing off the ring just behind the head
  for (let k = 0; k < 40; k++) {
    const a = head - k * 0.02, x = Math.cos(a) * (RX + 3), y = Math.sin(a) * (RY + 2) - 2;
    if (Math.abs(x) < o.hole) continue;
    p.px(x, y, k < 8 ? WHITE : C[4]);
  }
  // sparks thrown off the head, outward
  for (let i = 0; i < 5; i++) {
    const a = head - i * 0.18, r = 1 + i * 0.12 + ph * 0.5, x = Math.cos(a) * RX * r, y = Math.sin(a) * RY * r - i * 0.6;
    if (Math.abs(x) < o.hole + 2) continue;
    p.px(x, y, i < 2 ? WHITE : C[3]);
  }
}
