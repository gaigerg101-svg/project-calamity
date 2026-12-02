// Motion numbers for the hero's locomotion animations (Night 02 A1), the checks of tools/motion_check.py that apply to a rig sheet:
//   pops    silhouette IoU >= 0.6 and centre shift <= 6 px between consecutive drawings (loops include the wrap) -> GREEN / RED
//   bob     highest and lowest head-top over the animation (the body bob in px)
//   foot    run / run_jog: the planted heel moves back exactly 8 px a drawing (slide in px, must be <= 1)
//   pixels  every colour in the master palette, alpha 255
//   secondary: hair / coat values of the table, and how many drawings they change on (they must move: a frozen coat is RED)
// node tools/hero_art/anim_numbers.mjs [--md proofs/n2/a1/motion_numbers.md]
import { readFileSync, writeFileSync, mkdirSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { loadHero } from "./hero_anims.mjs";

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const { ANIMS, table } = await loadHero();
const pal = new Set(JSON.parse(readFileSync(`${ROOT}/art/palette.json`, "utf8")).master.map((c) => c.hex.toLowerCase()));
const hexOf = (c) => "#" + [c & 255, (c >>> 8) & 255, (c >>> 16) & 255].map((v) => v.toString(16).padStart(2, "0")).join("");

/** The composite silhouette of drawing k: Set of "x,y" with the upper layer moved by the hip offset (as the game does). */
function silhouette(a, k) {
  const L = a.legs[k], U = a.upper[k], set = new Set();
  const dx = a.full || !L.r ? 0 : Math.round(L.hip[0] - U.hip[0]), dy = a.full || !L.r ? 0 : Math.round(L.hip[1] - U.hip[1]);
  // smear pixels are streaks, not the body: leave them out of the pops check
  const add = (r, ox, oy) => { if (r) for (let i = 0; i < r.n; i++) if (r.part[i] !== 0) set.add(`${r.xs[i] + ox},${r.ys[i] + oy}`); };
  add(L.r, 0, 0);
  add(U.r, dx, dy);
  return set;
}
const centre = (s) => { let x = 0, y = 0; for (const p of s) { const [a, b] = p.split(",").map(Number); x += a; y += b; } return [x / s.size, y / s.size]; };
const headTop = (s) => Math.min(...[...s].map((p) => Number(p.split(",")[1])));
const iou = (a, b) => { let i = 0; for (const p of a) if (b.has(p)) i++; return i / (a.size + b.size - i); };

const rows = [];
let red = 0;
for (const a of ANIMS) {
  if (a.upperOnly) continue;
  const sil = a.poses.map((_, k) => silhouette(a, k));
  const n = sil.length, pairs = a.loop ? n : n - 1;
  let minIou = 1, maxShift = 0;
  for (let k = 0; k < pairs; k++) {
    const A = sil[k], B = sil[(k + 1) % n];
    minIou = Math.min(minIou, iou(A, B));
    const ca = centre(A), cb = centre(B);
    maxShift = Math.max(maxShift, Math.hypot(ca[0] - cb[0], ca[1] - cb[1]));
  }
  const tops = sil.map(headTop);
  // Run 03 A1: a table row may carry "pop_ok": "reason" (a deliberate 1-frame squash or stretch jumps more than the smooth-motion limit)
  const popOk = table.anims[a.name]?.pop_ok;
  const pops = minIou >= 0.6 && maxShift <= 6 ? "GREEN" : popOk ? "GREEN*" : "RED";
  const smear = a.poses.some((_, k) => (table.anims[a.name].poses?.[k] ?? {}).smear);
  const sec = (key) => new Set(a.poses.map((p) => Math.round((p[key] ?? 0) * 100))).size;
  const moves = a.poses.length < 2 ? "n/a" : sec("hair") > 1 || sec("coat") > 1 || sec("sy") > 1 || sec("hairX") > 1 ? "GREEN" : "RED";
  let foot = "n/a";
  if (a.name === "run" || a.name === "run_jog") {
    const run = a.legs.map((d) => d.r), heel = (r, part) => { let m = 1e9; for (let i = 0; i < r.n; i++) if (r.part[i] === part) m = Math.min(m, r.xs[i]); return m; };
    const slides = [];
    for (const [part, ks] of [[18, [0, 1, 2]], [22, [4, 5, 6]]]) { const xs = ks.map((k) => heel(run[k], part)); for (let i = 1; i < xs.length; i++) slides.push(xs[i] - xs[i - 1] + 8); }
    foot = slides.every((v) => Math.abs(v) <= 1) ? `GREEN (${slides.join(",")})` : `RED (${slides.join(",")})`;
  }
  const bad = [];
  for (const d of [...a.legs, ...a.upper]) if (d.r) for (let i = 0; i < d.r.n; i++) { if (!pal.has(hexOf(d.r.color[i]))) bad.push(hexOf(d.r.color[i])); if (d.r.color[i] >>> 24 !== 255) bad.push("alpha"); }
  const pixels = bad.length ? `RED (${[...new Set(bad)].join(" ")})` : "GREEN";
  const row = { name: a.name, drawings: n, ticks: a.holds.reduce((x, y) => x + y, 0), pops: `${pops} (IoU ${minIou.toFixed(2)}, shift ${maxShift.toFixed(1)} px${smear ? ", smear left out" : ""}${pops === "GREEN*" ? ", intended: " + popOk : ""})`, bob: `${-Math.max(...tops)}..${-Math.min(...tops)} px head`, foot, "secondary moves": moves, pixels };
  rows.push(row);
  red += Object.values(row).filter((v) => String(v).startsWith("RED")).length;
}
const cols = ["name", "drawings", "ticks", "pops", "bob", "foot", "secondary moves", "pixels"];
const md = ["| " + cols.join(" | ") + " |", "|" + cols.map(() => "---").join("|") + "|", ...rows.map((r) => "| " + cols.map((c) => r[c]).join(" | ") + " |")].join("\n");
console.log(md);
console.log(red ? `${red} RED` : "no RED");
const mi = process.argv.indexOf("--md");
if (mi >= 0) {
  const out = process.argv[mi + 1];
  mkdirSync(dirname(out), { recursive: true });
  writeFileSync(out, `# Hero locomotion motion numbers (Night 02 A1)\n\nFrom tools/hero_art/anim_numbers.mjs (data/anim/hero_locomotion.json). Vision cannot judge motion: these are the numbers; GG judges the feel.\n\n${md}\n\n${red ? red + " RED" : "no RED"}\n`);
}
process.exit(red ? 1 : 0);
