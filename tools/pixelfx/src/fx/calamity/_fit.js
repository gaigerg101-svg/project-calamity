// CALAMITY ADDITION (Run 10 C2, lane C): fits a library effect to a hero-sized, one-shot game move without touching its code. The effect
// draws through a painter whose local space is scaled (sx, sy) about its origin: every shape is still drawn on the native pixel grid
// (1 px lines stay 1 px, shaders are evaluated per screen pixel), nothing is resampled. Time is remapped (t0 + t * speed, so a 3 s loop
// can play a fast half-turn), and the move gets its own envelope: it grows in over `grow` s (scale 0.55 -> 1) and dithers out (the
// painter's fade, the library's own Bayer threshold) over the last `out` s, so it ends empty like every one-shot.

export function fitDraw(draw, p, t, o, f) {
  const D = f.dur, sx0 = f.sx, sy0 = f.sy ?? f.sx;
  const g = f.grow > 0 ? Math.min(1, t / f.grow) : 1, grow = 0.55 + 0.45 * (1 - (1 - g) * (1 - g));
  const fade = f.out > 0 ? Math.max(0, Math.min(1, (D - t) / f.out)) : 1;
  if (fade <= 0.02) return;
  const sx = sx0 * grow, sy = sy0 * grow;
  const q = Object.create(p);
  q.toX = (x, y) => p.tx + (x * sx) * p.fx * p.cs - (y * sy) * p.sn;
  q.toY = (x, y) => p.ty + (x * sx) * p.fx * p.sn + (y * sy) * p.cs;
  q.fromX = (X, Y) => { const dx = X - p.tx, dy = Y - p.ty; return ((dx * p.cs + dy * p.sn) * p.fx) / sx; };
  q.fromY = (X, Y) => { const dx = X - p.tx, dy = Y - p.ty; return (-dx * p.sn + dy * p.cs) / sy; };
  q.fade = p.fade * fade;
  if (f.hole > 0) {
    // a gap f.hole px either side of the origin's column, where the hero stands: nothing of the effect is drawn there
    const keep = (X) => Math.abs(X + 0.5 - p.tx) >= f.hole;
    q.put = function (X, Y, c, a = 1) { if (keep(X)) p.put.call(this, X, Y, c, a); };
    q.blendPx = function (X, Y, c, a) { if (keep(X)) p.blendPx.call(this, X, Y, c, a); };
  }
  draw(q, (f.t0 || 0) + t * (f.speed || 1), o);
}
