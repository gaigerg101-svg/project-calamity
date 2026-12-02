// Turns the pose table data/anim/hero_locomotion.json into Morcant's locomotion drawings (Night 02 A1). Node only.
//   import { loadHero } from "./hero_anims.mjs";  const { rig, H, ANIMS } = await loadHero();
// Each ANIMS entry: { name, loop, full, upperOnly, holds, t2f, poses (rig poses), legs[], upper[] } where legs[k] / upper[k] are
// { r (the rendered layer, or null), hip } for drawing k. Smears are added to r here, so the exporter and the sheet tool agree.
// Secondary motion (hair, coat, satchel lag 1-2 frames behind the body and overshoot) is a small spring run over the loop when the
// table gives "sec" for an animation: the follower chases the body's bob, hair = base + gain * (follower - body).
import { readFileSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const imp = (p) => import(pathToFileURL(p).href);
export const TABLE_PATH = `${ROOT}/data/anim/hero_locomotion.json`;
/** Run 03 A1: more tables merged into the first one (their "anims" are added; the first table's "defaults" win). */
export const EXTRA_TABLES = [`${ROOT}/data/anim/hero_air.json`, `${ROOT}/data/anim/hero_grapple.json`];

/** Spring-lagged follower of `bob` over a loop: returns x - bob per drawing (what the hair / coat do relative to the body). */
export function lagged(bob, { w = 0.8, z = 0.35 } = {}, loop = true) {
  const n = bob.length;
  let x = bob[0], v = 0, out = [];
  for (let c = 0; c < (loop ? 8 : 1); c++) {
    out = [];
    for (let i = 0; i < n; i++) {
      v += w * w * (bob[i] - x) - 2 * z * w * v;
      x += v;
      out.push(x - bob[i]);
    }
  }
  return out;
}

const BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];
const hexC = (h) => { const v = parseInt(h.slice(1), 16); return (0xff000000 | ((v & 255) << 16) | (v & 0xff00) | (v >> 16)) >>> 0; }; // #rrggbb -> ABGR
const SMEAR_C = [hexC("#f8f2e0"), hexC("#b5b4d0"), hexC("#766c98")];

/** A motion smear: horizontal speed streaks trailing behind the layer (toward -x), ordered-dither taper, palette colours only. */
export function addSmear(r, { rows, len }) {
  if (!r) return r;
  const lo = new Map(); // y -> leftmost x
  for (let i = 0; i < r.n; i++) { const y = r.ys[i]; if (y >= rows[0] && y <= rows[1] && (!lo.has(y) || r.xs[i] < lo.get(y))) lo.set(y, r.xs[i]); }
  const add = [];
  for (const [y, x0] of lo) {
    if ((y & 1) !== 0) continue; // every other row: streaks, not a block
    const L = Math.max(3, Math.round(len * (0.55 + 0.45 * (((y * 7) & 7) / 7))));
    for (let d = 1; d <= L; d++) {
      const keep = BAYER[((y & 3) << 2) | ((x0 - d) & 3)] / 16 < 1 - d / L;
      if (!keep && d > 1) continue;
      add.push([x0 - d, y, SMEAR_C[d <= 2 ? 0 : d <= L * 0.5 ? 1 : 2]]);
    }
  }
  const n = r.n + add.length;
  const out = { ...r, n, xs: new Int16Array(n), ys: new Int16Array(n), color: new Uint32Array(n), src: new Int16Array(n).fill(-1), ink: new Uint8Array(n), part: new Uint8Array(n) };
  out.xs.set(r.xs); out.ys.set(r.ys); out.color.set(r.color); out.src.set(r.src); out.ink.set(r.ink); out.part.set(r.part);
  let x0 = r.x0;
  add.forEach(([x, y, c], k) => { const i = r.n + k; out.xs[i] = x; out.ys[i] = y; out.color[i] = c; x0 = Math.min(x0, x); });
  out.x0 = x0;
  return out;
}

export async function loadHero(opts = {}) {
  const PFX = `${ROOT}/tools/pixelfx`;
  const rig = await imp(`${PFX}/src/fx/calamity/hero_rig.js`);
  const H = await imp(`${PFX}/src/fx/calamity/hero_poses.js`);
  rig.setScale(H.SCALE);
  const S = H.SCALE;
  const table = JSON.parse(readFileSync(TABLE_PATH, "utf8"));
  // Run 03 A1: the air legs and the new dash live in data/anim/hero_air.json. Each extra table brings its own defaults (per table, applied to its poses).
  const tableOf = {};
  for (const name of Object.keys(table.anims)) tableOf[name] = table.defaults ?? {};
  for (const path of EXTRA_TABLES) {
    const extra = JSON.parse(readFileSync(path, "utf8"));
    for (const [name, spec] of Object.entries(extra.anims)) { table.anims[name] = spec; tableOf[name] = extra.defaults ?? {}; }
  }
  // lean variants: "variants": {"f": {lean, foot_dx, hairX, coatX}} makes "<name>_f" from the base drawings (DRAWN lean, no runtime rotation)
  for (const name of Object.keys(table.anims)) {
    const base = table.anims[name];
    for (const [suffix, t] of Object.entries(base.variants ?? {})) {
      const poses = base.poses.map((p) => {
        const o = { ...p };
        o.lean = (p.lean ?? 0) + (t.lean ?? 0);
        for (const k of ["foot_n", "foot_f"]) if (p[k]) o[k] = [p[k][0] + (t.foot_dx ?? 0), p[k][1]];
        for (const k of ["hairX", "coatX"]) if (t[k] !== undefined) o[k] = (p[k] ?? base.stream?.[k] ?? 0) + t[k];
        return o;
      });
      table.anims[`${name}_${suffix}`] = { ...base, variants: undefined, poses, label: undefined, note: `${base.note ?? ""} (lean variant ${suffix})` };
      tableOf[`${name}_${suffix}`] = tableOf[name];
    }
  }
  const defaultsOf = (name) => tableOf[name] ?? {};
  const J = (pose) => rig.skeleton(pose).joints;
  const pt = (v) => [Math.round(v[0] * 10) / 10, Math.round(v[1] * 10) / 10];

  /** One table row -> a rig pose (stock units). */
  const toPose = (p, stream, sec, i, defaults) => {
    const q = { lean: 0, crouch: 0, yaw: 0, fx: H.IDLE.fx, fy: H.IDLE.fy, bx: H.IDLE.bx, by: H.IDLE.by };
    for (const k of ["lean", "fx", "fy", "bx", "by", "hy", "hx", "hair", "coat", "hairX", "coatX", "sx", "sy", "weapon", "sa", "two", "twist", "turn"]) if (p[k] !== undefined) q[k] = p[k];
    if (p.crouch_px !== undefined) q.crouch = p.crouch_px / S;
    const fn = p.foot_n ?? [-3, 0], ff = p.foot_f ?? [5, 0];
    q.ffx = fn[0] / S; q.ffy = -4 - fn[1] / S; q.fbx = ff[0] / S; q.fby = -4 - ff[1] / S;
    if (p.toe_n) q.toeF = true;
    if (p.toe_f) q.toeB = true;
    if (p.air ?? defaults.air) q.y = -1;
    // Night 02 A4: opts.stow overrides which weapon rides on him in the natural pose ("sword" the table's, "bow", "daggers", null = empty hands)
    const stow = opts.stow !== undefined ? opts.stow : "stow" in p ? p.stow : defaults.stow;
    if (stow) q.stow = stow;
    for (const k of ["hairX", "coatX", "sx", "sy"]) if (q[k] === undefined && stream?.[k] !== undefined) q[k] = stream[k];
    if (sec) for (const k of ["hair", "coat"]) if (q[k] === undefined && sec[k]) q[k] = sec[k][i];
    if (sec?.satch && q.sy === undefined) q.sy = sec.satch[i];
    return q;
  };

  const ANIMS = [];
  const specOf = (name) => {
    const s = table.anims[name];
    if (!s.copy) return s;
    const base = specOf(s.copy);
    const k = s.arm_scale ?? 1;
    const poses = base.poses.map((p) => {
      const o = { ...p, ...(s.set ?? {}) };
      if (k !== 1) { o.fx = H.IDLE.fx + (p.fx - H.IDLE.fx) * k; o.fy = H.IDLE.fy + (p.fy - H.IDLE.fy) * k; o.bx = H.IDLE.bx + (p.bx - H.IDLE.bx) * k; o.by = H.IDLE.by + (p.by - H.IDLE.by) * k; }
      return o;
    });
    return { ...base, ...s, poses, copy: undefined };
  };
  for (const name of Object.keys(table.anims)) {
    const s = specOf(name);
    const loop = !!s.loop;
    let sec = null;
    if (s.sec) {
      sec = {};
      const bob = s.poses.map((p) => p.bob ?? -(p.crouch_px ?? 0));
      for (const k of ["hair", "coat", "satch"]) if (s.sec[k]) {
        const rel = lagged(bob, s.sec[k], loop);
        sec[k] = rel.map((v) => Math.round(((s.sec[k].base ?? 0) + s.sec[k].gain * v) * 100) / 100);
      }
    }
    const poses = s.poses.map((p, i) => toPose(p, s.stream, sec, i, defaultsOf(name)));
    const holds = s.hold;
    const t2f = holds.flatMap((n, i) => Array(n).fill(i));
    const a = { name, loop, full: !!s.full, upperOnly: !!s.upper_only, holds, t2f, poses, labels: s.poses.map((p) => p.label), note: s.note, legs: [], upper: [] };
    s.poses.forEach((p, i) => {
      const pose = poses[i], hip = pt(J(pose).pelvis);
      let L = a.full || a.upperOnly ? null : rig.posedLayer(pose, rig.LEGS);
      let U = a.full ? rig.posed(pose) : rig.posedLayer(pose, rig.UPPER);
      if (p.smear) { if (L) L = addSmear(L, p.smear); else U = addSmear(U, p.smear); }
      a.legs.push({ r: L, hip });
      a.upper.push({ r: U, hip });
    });
    ANIMS.push(a);
  }
  return { rig, H, ANIMS, table };
}
