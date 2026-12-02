import * as spikes from "./ice-spikes.js";

// Run 45 lane B: candidate A of Rimefang's ground wave = the library's own ice-spikes (a frost line races along the floor, jagged blades burst up behind it in a rising wave, then shatter), dusk-blue, reach 230.
export const meta = {
  ...spikes.meta,
  name: "Wave r45 A",
  desc: "The library's ice spikes as a ground wave: a frost line races along the floor and ice blades burst up behind it, then shatter.",
  options: { ...spikes.meta.options, palette: ["#10132b", "#1c2a5e", "#2c4a8a", "#3a6aaa", "#5f8fc4", "#8fb6e0", "#b4cce8", "#e4eefc"], reach: 215, height: 38, seed: 3 },
};

export function draw(p, t, o) {
  return spikes.draw(p, t, o);
}

export const create = spikes.create;
