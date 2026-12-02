// Run 03 A1: the AWAKENING MASK of the rig hero (GG: "the awakened look never shows"; the retired bake hero read a material-id sheet,
// the rig hero had nothing). One mask sheet next to upper.png (same cells, same pages): a marked pixel says what the hair, eyes and hands
// do when the hero is awakened. The mask is DATA for game/actors/hero_awaken_rig.gdshader (never drawn as it is), so its sidecars carry
// "exempt: pixel-ok: data mask" for tools/pixel_lint.py. The look itself is made at run time from palette colours in the shader.
//
// Mask pixel (alpha 255, only on marked pixels):
//   hair   R = whitening rank 2..200 (the share of the hair that is white at a stage; low rank turns white first), G = tone (0 lit, 60 mid,
//          120 dark: which white of the ramp it becomes), B = 64 on the hair's outer rim (the gold rim glow of the last stage), else 0
//   eye    R = 0, G = 0, B = 255 (the eye pixels of the face, gold when awakened or when a strong attack flashes)
//   vein   R = 0, G = 0, B = 130 (faint gold lines on the hands and wrists)
// Ranks (0..100): the temple streak = 5, a few strands = 20, then the rest in wedges (locks) around the head from 35 to 100 in a fixed
// shuffled order. A stage turns on every rank up to its limit (STAGE_LIMIT): 0 none, 1 the streak, 2 + strands, 3 a third, 4 mostly, 5 all.
export const STAGE_LIMIT = [0, 10, 25, 50, 78, 100, 100];
export const PART_HAIR = 5, PART_FACE = 6;
export const HAND_PARTS = new Set([9, 10, 13, 14]); // forearms and hands (near and far)
const abgr = (h) => { const v = parseInt(h.slice(1), 16); return (0xff000000 | ((v & 255) << 16) | (v & 0xff00) | (v >> 16)) >>> 0; };
export const HAIR_TONE = new Map([[abgr("#4a4166"), 0], [abgr("#2e2742"), 0], [abgr("#1a1526"), 1], [abgr("#0b0912"), 2]]);
const INK = abgr("#0b0912");
const SHUFFLE = [2, 9, 15, 5, 12, 18, 7, 0, 14, 10, 3, 17, 6, 11, 19, 1, 8, 13, 4, 16]; // order the 20 wedges of the hair go white in
const STRAND_AT = [150, 215, 100, 265]; // degrees (math angle round the head, 0 = forward, 90 = up) of the 4 strands
const STREAK_AT = 50; // the temple streak points front and up (degrees)

/** The mask of one rendered layer r (rig.posedLayer output) given the head's position {x, y} in the same pixel space: Map pixel index -> [R, G, B]. */
export function awakenMask(r, head, rim) {
  const out = new Map();
  const hx = head[0], hy = head[1];
  const hair = [];
  for (let i = 0; i < r.nbody; i++) {
    if (r.part[i] !== PART_HAIR || r.ink[i]) continue;
    // screen y grows down: the math angle uses -(y - hy)
    const ang = (((Math.atan2(-(r.ys[i] - hy), r.xs[i] - hx) * 180) / Math.PI) + 360) % 360;
    hair.push({ i, ang, rad: Math.hypot(r.xs[i] - hx, r.ys[i] - hy) });
  }
  const dAng = (a, b) => Math.abs(((a - b + 540) % 360) - 180);
  // the temple streak: the few hair pixels furthest forward and up (the front of the hairline over the temple), a thin lock 4 to 7 px long
  const nStreak = Math.max(4, Math.round(hair.length * 0.07));
  const byFront = hair.slice().sort((a, b) => (b.rad * Math.cos(((b.ang - STREAK_AT) * Math.PI) / 180)) - (a.rad * Math.cos(((a.ang - STREAK_AT) * Math.PI) / 180)));
  const streak = new Set(byFront.slice(0, nStreak).map((h) => h.i));
  const rest = [];
  for (const h of hair) {
    let rank = -1;
    if (streak.has(h.i)) rank = 5;
    else if (STRAND_AT.some((c) => dAng(h.ang, c) <= 5 && h.rad >= 1.5)) rank = 20;
    if (rank > 0) out.set(h.i, rank);
    else rest.push(h);
  }
  // the rest: 20 wedges (locks) of 18 degrees in a fixed shuffled order, then by distance from the head inside a wedge
  rest.sort((a, b) => SHUFFLE.indexOf(Math.floor(a.ang / 18) % 20) - SHUFFLE.indexOf(Math.floor(b.ang / 18) % 20) || a.rad - b.rad);
  rest.forEach((h, k) => out.set(h.i, 35 + Math.floor((65 * (k + 0.5)) / Math.max(rest.length, 1))));
  const m = new Map();
  for (const [i, rank] of out) {
    const tone = HAIR_TONE.get(r.color[i]) ?? 1;
    m.set(i, [Math.min(250, rank * 2), tone * 60, rim.has(i) ? 64 : 0]);
  }
  // the eyes: the face's INK pixels that sit inside the face (every 4-neighbour is also the face), not a seam against the hair
  const at = new Map();
  for (let i = 0; i < r.n; i++) at.set(r.xs[i] + "," + r.ys[i], i);
  for (let i = 0; i < r.nbody; i++) {
    if (r.part[i] !== PART_FACE || r.color[i] !== INK) continue; // the eye is an INK pixel (its ink flag is set too); ring pixels are past nbody
    const inside = [[1, 0], [-1, 0], [0, 1], [0, -1]].every(([dx, dy]) => { const j = at.get(`${r.xs[i] + dx},${r.ys[i] + dy}`); return j !== undefined && r.part[j] === PART_FACE; });
    if (inside) m.set(i, [0, 0, 255]);
  }
  // faint lines on the hands and wrists: every 4th diagonal, only on the lit tones (never the outline)
  for (let i = 0; i < r.nbody; i++) {
    if (!HAND_PARTS.has(r.part[i]) || r.ink[i] || r.color[i] === INK) continue;
    if ((((r.xs[i] - r.ys[i]) % 4) + 4) % 4 === 0 && !m.has(i)) m.set(i, [0, 0, 130]);
  }
  return m;
}

/** What a stage looks like: the same decision the shader makes, for the contact sheet. Returns "white" | "rim" | null for a mask value. */
export function stageWhite(stage, R) {
  return R > 0 && R / 2 <= STAGE_LIMIT[Math.min(stage, 6)];
}
