// CALAMITY ADDITION (Night 02 B4, lane B): arcane/time-stop cut into the two halves Desire's stop needs, retimed to her pose table.
// pixelfx by Patch, MIT (the effect itself is untouched: this wraps its create() and only changes how fast its clock runs).
//   part "in":  the clock face springs open, ticks slower and slower and freezes (effect time 0 .. 1.75), played over her `stop_in`
//               (30 ticks) so the freeze lands on the tick the world stops;
//   part "out": the frozen face cracks, bursts into shards and vapour (effect time 1.75 .. 3.6), played when time runs again.
// K = effect seconds per real second (3.2: the 1.75 s of the in half take 33 physics ticks, the out half 35).
import * as TS from "../arcane/time-stop.js";

export const K = 3.2, FREEZE = 1.75;

export function metaFor(part) {
  const secs = part === "in" ? FREEZE / K : (TS.meta.duration - FREEZE) / K;
  return { ...TS.meta, name: `World time stop (${part})`, desc: `arcane/time-stop, the ${part === "in" ? "clock springing open and freezing" : "frozen clock cracking and shattering"}, retimed.`,
    tags: ["arcane", "time", "clock", "boss", part], duration: secs + 0.02, fps: 20 };
}

export function make(o, part) {
  const inner = TS.create(o);
  if (part === "out") for (let s = 0; s < FREEZE + 0.001; s += 1 / 240) inner.update(1 / 240);  // fast-forward to the frozen face (not drawn)
  return {
    update(dt) { const n = Math.max(1, Math.ceil(dt * K / (1 / 120))); for (let i = 0; i < n; i++) inner.update((dt * K) / n); },
    drawBack: inner.drawBack,
    draw: inner.draw,
  };
}
