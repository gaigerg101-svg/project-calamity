// CALAMITY DAY 01: the Umbra twin-dagger cut. One small crescent of melee/dagger-flurry (the flurry's cuts are 12-15 px
// crescents with a flick of sparks), drawn with the arc options of calamity/ferrum-slash (a0 / a1 / radius / width / sy / rot,
// the smear follows the blade) so each Umbra move gets one cut fitted to the dagger. Burnt-orange Umbra ramp by default.
// The act is the dagger-flurry act cut to its first stab (poses up to the second stab, the first hit): the fastest school.
// The crescent recipe is adapted from Sprite Fusion's open-source slash (https://www.spritefusion.com/pixel-art-vfx/slash),
// MIT License, Copyright (c) 2026 Hugo Duprez (through ferrum-slash.js and dagger-flurry.js).
import { create as slashCreate } from "./ferrum-slash.js";
import { act as flurry } from "../melee/dagger-flurry.js";

export const meta = {
  name: "Umbra dagger cut",
  desc: "One quick burnt-orange dagger crescent with a flick of sparks: a single cut of the dagger flurry, fitted to the move.",
  tags: ["melee", "slash", "dagger", "umbra", "directional", "one-shot", "calamity"],
  size: [96, 80],
  origin: [36, 46],
  duration: 0.4,
  loop: false,
  fps: 30,
  bg: "ground",
  actor: 2,
  options: {
    // Umbra ramp (art/palette.json ramps.umbra) + white heart; sparks stay umbra/white so the orange reads as one school
    palette: ["#8a4410", "#bf5700", "#e8823a", "#ffc890", "#f8f2e0"],
    sparks: ["#f8f2e0", "#ffc890", "#e8823a", "#bf5700"],
    radius: 20,
    spark: 0.3,
    seed: 5,
    a0: -70,
    a1: 40,
    sy: 0.7,
    rot: 0,
    width: 6,
    delay: 0,
    sweep: 0.04,
    lag: 0.02,
    glow: 14,
    ground: 30,
    clip: 999,
  },
};

// the first stab of the flurry: the wind-up, the stab, the other hand coming through (dagger-flurry poses 0-4), its first hit
export const act = { ...flurry, poses: flurry.poses.slice(0, 5), hits: flurry.hits.slice(0, 1), dust: [] };

export function create(o) {
  return slashCreate(o);
}
