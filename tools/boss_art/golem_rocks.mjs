// The Golem's thrown boulder and the slam's shockwave crest (Night 02, lane B, polish pass). Drawn in Node from pixelfx's
// `nature/boulder` (a tumbling grey rock with a dust trail and chips) and `impacts/ground-slam` (a crescent front that races
// along the floor with dust behind it), recoloured to the golem ramp and snapped to master-palette colours only.
//   boulders(): 8 tumbling drawings of ONE faceted rock (flat facets on a lumpy ball, lit from the upper left, rotated offline so
//               the game never rotates anything), 30 x 30, centre (14.5, 14.5)
//   waves():    4 drawings of the crest (a wedge of floor that breaks forward, strata lines, chips flying off, dust behind), 32 x 24,
//               drawn toward +x, feet on the bottom row, the front peak at x 24
// Both return [{ name, w, h, px: Uint32Array }] with ABGR pixels, alpha 0 or 255.
import { SHELL, SKIN } from "./golem_pal.mjs";
const NEW = SKIN === "new";

const hash = (a, b, c = 0) => {
  let x = (Math.imul(a | 0, 374761393) + Math.imul(b | 0, 668265263) + Math.imul(c | 0, 2147483647)) | 0;
  x = Math.imul(x ^ (x >>> 13), 1274126177);
  return ((x ^ (x >>> 16)) >>> 0) / 4294967295;
};

// ---------------------------------------------------------------------------------------------------------- the boulder
const norm3 = (v) => { const l = Math.hypot(v[0], v[1], v[2]) || 1; return [v[0] / l, v[1] / l, v[2] / l]; };
const LIGHT = norm3([-0.55, -0.72, 0.5]);

// the rock: 15 facet directions with a radius each (so the silhouette is lumpy and chipped), the same on every frame
function rockSeeds(seed) {
  const out = [];
  for (let i = 0; i < 22; i++) {
    const u = hash(seed, i, 1) * 2 - 1, th = hash(seed, i, 2) * Math.PI * 2, r = Math.sqrt(1 - u * u);
    out.push({ d: [r * Math.cos(th), u, r * Math.sin(th)], m: 0.64 + Math.pow(hash(seed, i, 3), 0.7) * 0.36, crack: i % 7 === 3 ? 1 : 0 });
  }
  return out;
}

function rot(v, ay, ax) {
  const c = Math.cos(ay), s = Math.sin(ay);
  let x = v[0] * c + v[2] * s, z = -v[0] * s + v[2] * c, y = v[1];
  const c2 = Math.cos(ax), s2 = Math.sin(ax);
  const y2 = y * c2 - z * s2; z = y * s2 + z * c2;
  return [x, y2, z];
}

export function boulders(count = 8, S = 30, seed = 7, prefix = "boulder") {
  const seeds = rockSeeds(seed), R = S * 0.44, c0 = (S - 1) / 2, out = [];
  const bayer = [[0, 2], [3, 1]];
  for (let f = 0; f < count; f++) {
    const ay = (f / count) * Math.PI * 2, ax = 0.55 + Math.sin(f / count * Math.PI * 2) * 0.12;
    const cells = seeds.map((s) => ({ d: rot(s.d, ay, ax), m: s.m, crack: s.crack }));
    const id = new Int16Array(S * S).fill(-1), lam = new Float32Array(S * S);
    for (let y = 0; y < S; y++) for (let x = 0; x < S; x++) {
      const nx = (x - c0) / R, ny = (y - c0) / R, r2 = nx * nx + ny * ny;
      if (r2 > 1) continue;
      let dir = [nx, ny, Math.sqrt(1 - r2)];
      let best = -1, bd = -2, second = -1, sd = -2;
      for (let i = 0; i < cells.length; i++) {
        const d = cells[i].d[0] * dir[0] + cells[i].d[1] * dir[1] + cells[i].d[2] * dir[2];
        if (d > bd) { sd = bd; second = best; bd = d; best = i; } else if (d > sd) { sd = d; second = i; }
      }
      // the lump radius blends across a facet border, so the outline has no steps or flaps
      const wgt = Math.min(1, (bd - sd) / 0.2), m = cells[best].m * (0.5 + 0.5 * wgt) + cells[second].m * (0.5 - 0.5 * wgt);
      if (r2 > m * m) continue;
      dir = [nx, ny, Math.sqrt(m * m - r2)];
      id[y * S + x] = best;
      // a flat facet (its own direction) with a little of the ball's roundness so the facets are not all one flat tone
      const n = norm3([cells[best].d[0] * 0.78 + dir[0] * 0.3, cells[best].d[1] * 0.78 + dir[1] * 0.3, cells[best].d[2] * 0.78 + dir[2] * 0.3]);
      lam[y * S + x] = n[0] * LIGHT[0] + n[1] * LIGHT[1] + n[2] * LIGHT[2];
    }
    const has = (x, y) => x >= 0 && y >= 0 && x < S && y < S && id[y * S + x] >= 0;
    const px = new Uint32Array(S * S);
    for (let y = 0; y < S; y++) for (let x = 0; x < S; x++) {
      if (has(x, y)) continue;
      if (has(x - 1, y) || has(x + 1, y) || has(x, y - 1) || has(x, y + 1)) px[y * S + x] = SHELL.ink;
    }
    for (let y = 0; y < S; y++) for (let x = 0; x < S; x++) {
      if (!has(x, y)) continue;
      const L = lam[y * S + x];
      // 4 flat tones, a 2x2 ordered dither on the border between two tones
      const th = [0.28, 0.58, 0.9], tone = NEW ? [SHELL.char, SHELL.slate, SHELL.slate, SHELL.slate] : [SHELL.char, SHELL.slate, SHELL.lav, SHELL.ivory];
      let t = 0;
      for (let k = 0; k < 3; k++) if (L > th[k]) t = k + 1;
      for (let k = 0; k < 3; k++) if (t === k + 1 && L - th[k] < 0.05 && bayer[y & 1][x & 1] >= 2) t = k;
      let c = tone[t];
      // the edge between two facets: a dark line on the shaded side, a bright one on the lit side (a chipped, cut stone)
      const here = id[y * S + x];
      const rt = has(x + 1, y) ? id[y * S + x + 1] : here, dn = has(x, y + 1) ? id[(y + 1) * S + x] : here;
      const lf = has(x - 1, y) ? id[y * S + x - 1] : here, up = has(x, y - 1) ? id[(y - 1) * S + x] : here;
      const seamLow = rt !== here || dn !== here, seamHigh = lf !== here || up !== here;
      if (seamLow && t <= 2) c = NEW ? SHELL.night : SHELL.char;
      else if (seamHigh && t === 3) c = NEW ? SHELL.white : SHELL.lav;
      // old Ichor in a few cracks: a solid rust line along the seam of a cracked facet
      if ((seamLow || seamHigh) && (cells[here].crack > 0 || cells[rt].crack > 0 || cells[dn].crack > 0) && t <= 2) c = NEW ? SHELL.ichor2 : SHELL.rust; // a faint gold seam (new skin) / old Ichor rust (old)
      // the outer rim on the lit side catches the light; the far rim sits in shade
      if (!has(x - 1, y - 1) && t >= 1) c = NEW ? (t >= 2 ? (hash(x, y, f) < 0.35 ? SHELL.slate : SHELL.ivory) : SHELL.char) : (t >= 2 ? SHELL.lav : SHELL.slate);
      if (!has(x + 1, y + 1)) c = t === 0 ? SHELL.ink : (NEW ? SHELL.night : SHELL.char);
      px[y * S + x] = c;
    }
    out.push({ name: `${prefix}_${f}`, w: S, h: S, px });
  }
  return out;
}

// ------------------------------------------------------------------------------------------------------- the shockwave
export function waves(count = 4, W = 32, H = 24) {
  const out = [], FRONT = [24, 25, 24, 26], PEAK = [14, 16, 13, 17];
  const bayer = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]];
  for (let f = 0; f < count; f++) {
    const px = new Uint32Array(W * H), xf = FRONT[f % FRONT.length], pk = PEAK[f % PEAK.length], x0 = 3;
    const top = new Int16Array(W).fill(H);
    // height of the crest: a dome that swells to a rolled-over front peak, a steep drop in front of it, a ragged top
    for (let x = x0; x < W; x++) {
      let h = 0;
      if (x <= xf) { const t = (xf - x) / (xf - x0); h = pk * Math.pow(Math.max(0, 1 - t * t), 0.55); }
      else h = Math.max(0, pk * (1 - (x - xf) / 2.6));
      h += (hash(x, f, 5) - 0.5) * 2.2 * Math.min(1, (x - x0) / 8);
      h = Math.round(h);
      if (h > 0) top[x] = H - 1 - h;
    }
    const solid = (x, y) => x >= 0 && x < W && y >= top[x] && y < H - 1 && top[x] < H;
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
      if (y === H - 1) { if (x >= x0 && x <= xf + 4) px[y * W + x] = SHELL.char; continue; }
      if (!solid(x, y)) continue;
      const depth = y - top[x];
      const strata = (y + f) % 5 === 0;
      let c = SHELL.slate;
      if (depth === 0) c = NEW && hash(x, y, f + 3) < 0.3 ? SHELL.slate : SHELL.ivory;  // the lit top edge (new skin: weathered, broken)
      else if (depth === 1 && x > xf - 8) c = NEW ? SHELL.char : SHELL.lav;
      else if (strata) c = SHELL.char;
      else if (!solid(x + 1, y) || !solid(x + 2, y - 1)) c = NEW ? (hash(x, y, f) < 0.55 ? SHELL.ivory : SHELL.slate) : SHELL.lav; // the front face catches the light
      else if (depth > 8 && (x + y) % 4 === 0) c = SHELL.char;
      // the back of the wave is thrown-up dust: it thins out into a 4x4 ordered dither toward the tail
      if (x < x0 + 9) {
        const keep = (x - x0) / 9;
        if (bayer[y & 3][x & 3] / 16 > keep * 1.05 + 0.1) { c = 0; }
        else if (c === SHELL.slate && (x + y) % 2 === 0) c = NEW ? SHELL.ivory : SHELL.lav;  // new skin: stone dust
      }
      px[y * W + x] = c;
    }
    // the base: a rust line along the floor (the red tell: dodge it) with hot red flicker on the front face
    for (let x = x0 + 2; x <= xf + 3; x++) {
      const i = (H - 2) * W + x;
      if (px[i]) px[i] = NEW ? SHELL.gold : SHELL.rust;  // new skin: a gold seam of Ichor along the floor
      if (((x + f * 2) & 3) === 0 && x > xf - 12) { const j = (H - 3) * W + x; if (px[j]) px[j] = 0xff2f3bff; /* danger_red ff3b2f as ABGR */ }
    }
    // the leading edge: a white hairline down the front, the hottest pixels
    for (let y = 0; y < H - 1; y++) {
      for (let x = W - 1; x >= 0; x--) { if (solid(x, y) && !solid(x + 1, y) && x > xf - 4) { px[y * W + x] = SHELL.white; break; } }
    }
    // chips thrown off the top: 5 per frame at their own heights, drifting forward and up (a dither of life, no two frames alike)
    for (let k = 0; k < 5; k++) {
      const cx = Math.round(xf - 4 + hash(f, k, 7) * 9 + f * 0.6), cy = Math.round(H - 1 - pk - 2 - hash(f, k, 8) * 4 - ((f + k) % 3));
      const big = hash(f, k, 9) > 0.55;
      for (let dy = 0; dy < (big ? 2 : 1); dy++) for (let dx = 0; dx < (big ? 2 : 1); dx++) {
        const x = cx + dx, y = cy + dy;
        if (x >= 0 && x < W && y >= 0 && y < H && !px[y * W + x]) px[y * W + x] = dy === 0 && dx === 0 ? SHELL.ivory : (NEW ? SHELL.slate : SHELL.bone);
      }
    }
    out.push({ name: `wave_${f}`, w: W, h: H, px });
  }
  return out;
}

// ------------------------------------------------------------------------------- the phase-2 shockwave (new skin only)
/** wave_tall_0..3: 32 x 96, drawn toward +x, feet on the bottom row, the front peak at x 24. A wall of broken slab and boulders
 *  (courses of stone chunks that shift by 1-2 px each drawing, so it rolls), a gold crack core that runs up the middle with a hot
 *  centre, a gold seam along the floor, a dither of dust at the tail and chips thrown off the top. */
export function waveTall(count = 4, W = 32, H = 96) {
  const out = [], FRONT = [24, 25, 24, 26];
  const bayer = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]];
  for (let f = 0; f < count; f++) {
    const px = new Uint32Array(W * H), xf = FRONT[f % FRONT.length], x0 = 3;
    const top = new Int16Array(W).fill(H);
    for (let x = x0; x <= xf + 3; x++) {
      const t = Math.min(1, (x - x0) / (xf - x0));
      let h = x <= xf ? (H - 8) * (1 - Math.pow(1 - t, 2.4)) : (H - 8) * (1 - (x - xf) / 4.5);
      h += (hash(x, f, 11) - 0.5) * 5 * Math.min(1, t * 3); // a ragged, broken top
      h = Math.round(Math.max(0, h));
      if (h > 0) top[x] = H - 2 - h;
    }
    const solid = (x, y) => x >= 0 && x < W && y >= top[x] && y < H - 1 && top[x] < H;
    // chunk courses: rows of ~11 px with a brick offset that shifts every drawing; each chunk is a slab with its own light and dark side
    const ROW = 11, COLW = 9;
    const chunkAt = (x, y) => {
      const row = Math.floor((H - 1 - y) / ROW), off = (row * 5 + f * 2 + (row % 2) * 4) % COLW;
      const col = Math.floor((x + off) / COLW), lx = (x + off) % COLW, ly = (H - 1 - y) % ROW;
      return { row, col, lx, ly };
    };
    // the crack core: a jagged line up the wall, 2 px wide, wiggling per drawing; it fills the whole height
    const crackX = (y) => Math.round(xf - 9 + Math.sin(y * 0.33 + f * 1.3) * 3 + Math.sin(y * 0.9 + f) * 1.2);
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
      if (y === H - 1) { if (x >= x0 && x <= xf + 4) px[y * W + x] = SHELL.gold; continue; } // the gold seam on the floor
      if (!solid(x, y)) continue;
      const depth = y - top[x], { row, col, lx, ly } = chunkAt(x, y);
      let c = SHELL.slate;
      const hsh = hash(col, row, 21);
      // a chunk: lit top-left edge, dark bottom-right edge, a darker or lighter stone per chunk
      if (ly === ROW - 1 || lx === 0) c = SHELL.char;                 // the seam between chunks (its dark side)
      else if (ly === ROW - 2 && hsh > 0.35) c = SHELL.ivory;         // the lit top lip of the chunk
      else if (lx === 1 && ly > 1) c = hsh > 0.5 ? SHELL.ivory : SHELL.slate;
      else if (ly <= 2 || lx >= COLW - 2) c = SHELL.char;
      else if (hsh < 0.3) c = SHELL.char;
      else if (((x + y) & 1) === 0 && hsh < 0.5) c = SHELL.char;     // a dither on the shaded stone
      if (depth === 0) c = hash(x, y, f + 5) < 0.35 ? SHELL.slate : SHELL.ivory;
      else if (depth === 1 && c !== SHELL.ivory) c = SHELL.char;
      // the front face of the wall: a lit ivory column along the leading edge
      if (!solid(x + 1, y) && x > xf - 3) c = hash(x, y, f) < 0.6 ? SHELL.ivory : SHELL.white;
      // the gold crack core
      const cxx = crackX(y);
      if (x === cxx || x === cxx + 1) c = SHELL.gold;
      if (x === cxx && (y + f) % 5 < 2) c = SHELL.hot;
      else if (Math.abs(x - cxx - 0.5) < 2.6 && (x + y) % 5 === 0 && c !== SHELL.gold) c = SHELL.ichor2; // a halo of embers beside the crack
      // the back of the wall thins into dust: a dither toward the tail
      if (x < x0 + 8) {
        const keep = (x - x0) / 8;
        if (bayer[y & 3][x & 3] / 16 > keep * 1.05 + 0.1) c = 0;
        else if (c === SHELL.slate && (x + y) % 2 === 0) c = SHELL.ivory;
      }
      px[y * W + x] = c;
    }
    // chips thrown off the top and the front: bigger blocks and single specks, a different set per drawing
    for (let k = 0; k < 9; k++) {
      const cx = Math.round(xf - 6 + hash(f, k, 7) * 11 + f * 0.7), cy = Math.round(top[Math.min(W - 1, Math.max(0, xf - 4))] - 2 - hash(f, k, 8) * 14 + hash(f, k, 12) * 30);
      const big = hash(f, k, 9) > 0.5;
      for (let dy = 0; dy < (big ? 3 : 1); dy++) for (let dx = 0; dx < (big ? 3 : 1); dx++) {
        const x = cx + dx, y = cy + dy;
        if (x >= 0 && x < W && y >= 0 && y < H - 1 && !px[y * W + x] && !solid(x, y)) px[y * W + x] = dx === 0 && dy === 0 ? SHELL.ivory : SHELL.slate;
      }
    }
    // the outline: ink round the whole silhouette so it reads against the arena
    const copy = px.slice();
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
      if (copy[y * W + x]) continue;
      if ((x > 0 && copy[y * W + x - 1]) || (x < W - 1 && copy[y * W + x + 1]) || (y > 0 && copy[(y - 1) * W + x]) || (y < H - 1 && copy[(y + 1) * W + x])) px[y * W + x] = SHELL.ink;
    }
    out.push({ name: `wave_tall_${f}`, w: W, h: H, px });
  }
  return out;
}
