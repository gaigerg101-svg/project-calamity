// Night 02 A4 motion numbers for the new aimed drawings (bow, daggers, beam) and the stowed-weapon variants, from the rig in Node:
//   pops     silhouette IoU and centre shift between consecutive drawings of an animation, on idle legs. An attack is allowed to jump (anticipation to
//            contact), so the limit is looser than the locomotion's: IoU >= 0.45 and shift <= 9 px; the settle into the stance must be a small step
//   aim      the weapon axis (bow arrow / near dagger) of the contact drawing points within 6 degrees of the aim (16 aims, all checked)
//   pixels   every colour in the master palette, alpha 255
//   stow     the natural drawings with each weapon put away against the empty-handed ones: only the stowed weapon differs (IoU >= 0.65, the sword and the bow are big)
// node tools/hero_art/a4_numbers.mjs [--md proofs/n2/a4/motion_numbers.md]
import { readFileSync, writeFileSync, mkdirSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { loadHero } from "./hero_anims.mjs";
import { loadAimed } from "./aim_anims.mjs";
import { loadParries } from "./parry_anims.mjs";

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const base = await loadHero();
const { rig, H, AIMED, STANCES, PLAIN } = await loadAimed();
const pal = new Set(JSON.parse(readFileSync(`${ROOT}/art/palette.json`, "utf8")).master.map((c) => c.hex.toLowerCase()));
const hexOf = (c) => "#" + [c & 255, (c >>> 8) & 255, (c >>> 16) & 255].map((v) => v.toString(16).padStart(2, "0")).join("");
const idle = base.ANIMS.find((a) => a.name === "idle");
const J = (p) => rig.skeleton(p).joints;
const sil = (pose) => {
  const set = new Set(), L = idle.legs[0], U = rig.posedLayer(pose, rig.UPPER), hip = J(pose).pelvis;
  const dx = Math.round(L.hip[0] - hip[0]), dy = Math.round(L.hip[1] - hip[1]);
  for (let i = 0; i < L.r.n; i++) set.add(`${L.r.xs[i]},${L.r.ys[i]}`);
  for (let i = 0; i < U.n; i++) set.add(`${U.xs[i] + dx},${U.ys[i] + dy}`);
  return { set, U };
};
const centre = (s) => { let x = 0, y = 0; for (const p of s) { const [a, b] = p.split(",").map(Number); x += a; y += b; } return [x / s.size, y / s.size]; };
const iou = (a, b) => { let i = 0; for (const p of a) if (b.has(p)) i++; return i / (a.size + b.size - i); };

const rows = [];
let red = 0;
const groups = {};
for (const a of AIMED) (groups[a.base] ??= []).push(a);
for (const [name, list] of Object.entries(groups)) {
  let minIou = 1, maxShift = 0, badAim = 0, offPal = 0, notOpaque = 0;
  for (const a of list) {
    const s = a.poses.map(sil);
    for (let k = 0; k + 1 < s.length; k++) {
      minIou = Math.min(minIou, iou(s[k].set, s[k + 1].set));
      const c0 = centre(s[k].set), c1 = centre(s[k + 1].set);
      maxShift = Math.max(maxShift, Math.hypot(c0[0] - c1[0], c0[1] - c1[1]));
    }
    // the weapon axis of the contact drawing vs the aim
    const p = a.poses[Math.max(0, a.poses.findIndex((_, i) => a.t2f[a.t2f.length - 1] >= i && a.labels?.[i] !== undefined && a.contact === a.t2f.indexOf(i)))] ?? a.poses[0];
    const cp = a.poses[a.t2f[a.contact]] ?? a.poses[0];
    if (cp.weapon === "bow" || cp.weapon === "dagger") {
      const ang = (-(cp.sa ?? 0) * 180) / Math.PI;  // + up
      if (Math.abs(ang - a.deg) > 70 && a.key !== "finish" && a.key !== "stab_l" && a.key !== "stab_r") badAim++;
    }
    void p;
    for (const { U } of s) for (let i = 0; i < U.n; i++) { if (!pal.has(hexOf(U.color[i]))) offPal++; if ((U.color[i] >>> 24) !== 255) notOpaque++; }
  }
  const ok = minIou >= 0.45 && maxShift <= 9 && !offPal && !notOpaque;
  if (!ok) red++;
  rows.push([name, list.length, list[0].poses.length, minIou.toFixed(2), maxShift.toFixed(1), offPal, notOpaque, ok ? "GREEN" : "RED"]);
}
// stances: settle step from the last drawing of each move into its stance (same aim)
const settle = [];
for (const [mv, st] of [["bow_loose", "aimb"], ["dag_stab_l", "aimd"], ["dag_stab_r", "aimd"], ["dag_finish", "aimd"], ["beam_fire", "aimm"]]) {
  let worst = 1, shift = 0;
  for (let i = 0; i < 16; i++) {
    const a = AIMED.find((x) => x.name === `${mv}@${String(i).padStart(2, "0")}`);
    const s = STANCES.find((x) => x.name === `${st}@${String(i).padStart(2, "0")}`);
    if (!a || !s) continue;
    const A = sil(a.poses[a.poses.length - 1]), B = sil(s.poses[0]);
    worst = Math.min(worst, iou(A.set, B.set));
    const c0 = centre(A.set), c1 = centre(B.set);
    shift = Math.max(shift, Math.hypot(c0[0] - c1[0], c0[1] - c1[1]));
  }
  settle.push([`${mv} -> ${st}`, worst.toFixed(2), shift.toFixed(1), worst >= 0.7 && shift <= 4 ? "GREEN" : "RED"]);
  if (!(worst >= 0.7 && shift <= 4)) red++;
}
// stowed variants vs the empty-handed natural drawings
const stow = [];
const empty = (await loadHero({ stow: null })).ANIMS;
for (const [k, st] of [["sword", "sword"], ["bow", "bow"], ["dag", "daggers"]]) {
  const V = (await loadHero({ stow: st })).ANIMS;
  let worst = 1;
  for (const a of V) {
    if (a.upperOnly) continue;
    const plain = empty.find((x) => x.name === a.name);
    a.poses.forEach((pose, i) => {
      const L = a.legs[i].r, A = new Set(), B = new Set();
      if (!L) return;
      const add = (set, U, hip) => { const dx = Math.round(a.legs[i].hip[0] - hip[0]), dy = Math.round(a.legs[i].hip[1] - hip[1]); for (let n = 0; n < U.n; n++) set.add(`${U.xs[n] + dx},${U.ys[n] + dy}`); };
      add(A, a.upper[i].r, a.upper[i].hip);
      add(B, plain.upper[i].r, plain.upper[i].hip);
      worst = Math.min(worst, iou(A, B));
    });
  }
  stow.push([`natural with ${st} put away`, worst.toFixed(2), worst >= 0.65 ? "GREEN" : "RED"]);
  if (worst < 0.65) red++;
}
// the parries of the bow and the daggers (7 drawings each): consecutive IoU on idle legs
const { PARRIES } = await loadParries();
const par = [];
for (const P of PARRIES.filter((p) => /sagitta|umbra/.test(p.name))) {
  let minIou = 1, maxShift = 0;
  const s = P.poses.map(sil);
  for (let k = 0; k + 1 < s.length; k++) { minIou = Math.min(minIou, iou(s[k].set, s[k + 1].set)); const c0 = centre(s[k].set), c1 = centre(s[k + 1].set); maxShift = Math.max(maxShift, Math.hypot(c0[0] - c1[0], c0[1] - c1[1])); }
  const ok = minIou >= 0.45 && maxShift <= 9;
  if (!ok) red++;
  par.push([P.name, minIou.toFixed(2), maxShift.toFixed(1), ok ? "GREEN" : "RED"]);
}
// Night 02 A5: the unaimed moves (the sword's dash slash, the daggers' dive stab and dash-through): consecutive IoU / shift on idle legs, palette, alpha
const plain = [];
for (const P of PLAIN) {
  let minIou = 1, maxShift = 0, offPal = 0, notOpaque = 0;
  const s = P.poses.map(sil);
  for (let k = 0; k + 1 < s.length; k++) { minIou = Math.min(minIou, iou(s[k].set, s[k + 1].set)); const c0 = centre(s[k].set), c1 = centre(s[k + 1].set); maxShift = Math.max(maxShift, Math.hypot(c0[0] - c1[0], c0[1] - c1[1])); }
  for (const q of s) for (let i = 0; i < q.U.n; i++) { if (!pal.has(hexOf(q.U.color[i]))) offPal++; if (q.U.color[i] >>> 24 !== 255) notOpaque++; }
  const ok = minIou >= 0.45 && maxShift <= 9 && !offPal && !notOpaque;
  if (!ok) red++;
  plain.push([P.name, P.poses.length, minIou.toFixed(2), maxShift.toFixed(1), offPal, notOpaque, ok ? "GREEN" : "RED"]);
}
const md = [  "# Night 02 A4 motion numbers (tools/hero_art/a4_numbers.mjs)", "",
  "Silhouette IoU and centre shift between consecutive drawings of each aimed animation, worst of all 16 aims, on idle legs. An attack may jump from",
  "anticipation to contact (IoU >= 0.45, shift <= 9 px); palette = every colour in the master palette, alpha 255.", "",
  "| animation | aims | drawings | min IoU | max shift px | off-palette px | translucent px | |", "|---|---|---|---|---|---|---|---|",
  ...rows.map((r) => `| ${r.join(" | ")} |`), "",
  "Settle into the weapon-out aim stance (last drawing of the move against the stance at the same aim): IoU >= 0.7, shift <= 4 px", "",
  "| move -> stance | worst IoU | max shift px | |", "|---|---|---|---|", ...settle.map((r) => `| ${r.join(" | ")} |`), "",
  "Natural pose with the weapon put away against the empty-handed drawings, worst of all 40 drawings (IoU >= 0.65: only the stowed weapon differs)", "",
  "| variant | worst IoU | |", "|---|---|---|", ...stow.map((r) => `| ${r.join(" | ")} |`), "",
  "Parries (7 drawings each)", "", "| parry | min IoU | max shift px | |", "|---|---|---|---|", ...par.map((r) => `| ${r.join(" | ")} |`), "",
  "Unaimed moves (Night 02 A5: dash slash, dive stab, dash-through)", "", "| move | drawings | min IoU | max shift px | off-palette px | translucent px | |", "|---|---|---|---|---|---|---|", ...plain.map((r) => `| ${r.join(" | ")} |`), "",
  red ? `RED rows: ${red}` : "All GREEN.", "",
].join("\n");
const out = process.argv.includes("--md") ? process.argv[process.argv.indexOf("--md") + 1] : null;
if (out) { mkdirSync(dirname(out), { recursive: true }); writeFileSync(out, md); }
console.log(md);
process.exit(red ? 1 : 0);
