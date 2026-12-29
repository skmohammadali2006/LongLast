/**
 * LongLast — Character-Only Animated Cover-Art Overlay.
 * Cover background stays static; ONLY subtle character glints/auras animate:
 *  - Paladin shield gleam
 *  - Knight greatsword shimmer
 *  - Rotating golden-amber arcane rune circle at the Sorceress's casting hand
 *  - Subtle cyan energy glimmer on the Ranger's arrow tip
 *  - Breathing amber core glow on the distant Colossus siege golem
 *  - Soft floating golden ember & arcane motes near the heroes
 */

export class CoverFx {
  constructor(canvas) {
    this.canvas = canvas;
    this.ctx = canvas.getContext('2d');
    this.width = 640;
    this.height = 360;
    this.time = 0;
    this.motes = Array.from({ length: 34 }, (_, i) => ({
      x: (i * 0.137) % 1,
      y: (i * 0.241) % 1,
      vx: 0.008 + (i % 4) * 0.004,
      vy: -0.012 - (i % 3) * 0.007,
      r: 1.2 + (i % 3) * 0.85,
      gold: i % 3 !== 0,
      phase: i * 1.3,
    }));
  }

  resize() {
    const rect = this.canvas.getBoundingClientRect();
    const w = Math.max(200, Math.round(rect.width || 640));
    const h = Math.max(200, Math.round(rect.height || 360));
    const dpr = Math.min(2, window.devicePixelRatio || 1);
    const pw = Math.round(w * dpr);
    const ph = Math.round(h * dpr);
    if (this.canvas.width === pw && this.canvas.height === ph) return;
    this.width = w;
    this.height = h;
    this.canvas.width = pw;
    this.canvas.height = ph;
    this.ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
  }

  update(dt) {
    this.time += dt;
    for (const m of this.motes) {
      m.x = (m.x + m.vx * dt + 1) % 1;
      m.y = (m.y + m.vy * dt + 1) % 1;
    }
  }

  drawRuneCircle(cx, cy, r) {
    const ctx = this.ctx;
    ctx.save();
    ctx.globalCompositeOperation = 'lighter';
    ctx.translate(cx, cy);
    // Warm breathing outer aura
    const pulse = 0.72 + 0.28 * Math.sin(this.time * 4.2);
    const halo = ctx.createRadialGradient(0, 0, r * 0.1, 0, 0, r * 1.7);
    halo.addColorStop(0, `rgba(255, 240, 170, ${(0.55 * pulse).toFixed(2)})`);
    halo.addColorStop(0.5, `rgba(249, 158, 38, ${(0.28 * pulse).toFixed(2)})`);
    halo.addColorStop(1, 'rgba(249, 115, 22, 0)');
    ctx.fillStyle = halo;
    ctx.beginPath();
    ctx.arc(0, 0, r * 1.7, 0, Math.PI * 2);
    ctx.fill();

    // Outer rotating rune ring
    ctx.rotate(this.time * 0.9);
    ctx.strokeStyle = `rgba(253, 224, 71, ${(0.72 * pulse).toFixed(2)})`;
    ctx.lineWidth = 1.8;
    ctx.beginPath();
    ctx.arc(0, 0, r, 0, Math.PI * 2);
    ctx.stroke();

    ctx.strokeStyle = `rgba(251, 146, 60, ${(0.6 * pulse).toFixed(2)})`;
    ctx.setLineDash([4, 5]);
    ctx.beginPath();
    ctx.arc(0, 0, r * 0.74, 0, Math.PI * 2);
    ctx.stroke();
    ctx.setLineDash([]);

    // Orbiting tiny golden ember glyphs
    for (let i = 0; i < 6; i++) {
      const a = (i / 6) * Math.PI * 2;
      ctx.fillStyle = '#fff6c2';
      ctx.beginPath();
      ctx.arc(Math.cos(a) * r, Math.sin(a) * r, 2, 0, Math.PI * 2);
      ctx.fill();
    }
    ctx.restore();
  }

  render() {
    const ctx = this.ctx;
    const w = this.width;
    const h = this.height;
    ctx.clearRect(0, 0, w, h);

    // 1. Subtle hero glints (static sky/background — character-only animations!)
    ctx.save();
    ctx.globalCompositeOperation = 'lighter';
    // Paladin lion shield gleam
    const pxS = w * 0.205, pyS = h * 0.61;
    const sp = 0.40 + 0.60 * Math.max(0, Math.sin(this.time * 2.1));
    const sg = ctx.createRadialGradient(pxS, pyS, 1, pxS, pyS, Math.max(18, h * 0.055));
    sg.addColorStop(0, `rgba(255, 244, 196, ${(0.52 * sp).toFixed(2)})`);
    sg.addColorStop(0.55, `rgba(245, 190, 72, ${(0.22 * sp).toFixed(2)})`);
    sg.addColorStop(1, 'rgba(245, 190, 72, 0)');
    ctx.fillStyle = sg;
    ctx.beginPath();
    ctx.arc(pxS, pyS, Math.max(18, h * 0.055), 0, Math.PI * 2);
    ctx.fill();

    // Knight greatsword blade shimmer traveling gently up the steel edge
    const kFrac = (this.time * 0.42) % 1;
    const kx = w * (0.285 - kFrac * 0.028);
    const ky = h * (0.50 - kFrac * 0.20);
    const ka = Math.sin(kFrac * Math.PI);
    const kg = ctx.createRadialGradient(kx, ky, 1, kx, ky, Math.max(14, h * 0.04));
    kg.addColorStop(0, `rgba(235, 247, 255, ${(0.72 * ka).toFixed(2)})`);
    kg.addColorStop(0.5, `rgba(148, 210, 255, ${(0.28 * ka).toFixed(2)})`);
    kg.addColorStop(1, 'rgba(148, 210, 255, 0)');
    ctx.fillStyle = kg;
    ctx.beginPath();
    ctx.arc(kx, ky, Math.max(14, h * 0.04), 0, Math.PI * 2);
    ctx.fill();
    ctx.restore();

    // 2. Rotating golden-amber rune circle hovering at Sorceress's casting hand
    this.drawRuneCircle(w * 0.48, h * 0.45, Math.max(18, Math.min(34, h * 0.065)));

    // 3. Soft cyan arrow-tip glimmer on the Ranger's bow
    ctx.save();
    ctx.globalCompositeOperation = 'lighter';
    const ax = w * 0.615;
    const ay = h * 0.51;
    const ap = 0.55 + 0.45 * Math.sin(this.time * 5.2);
    const ag = ctx.createRadialGradient(ax, ay, 1, ax, ay, 18);
    ag.addColorStop(0, `rgba(224, 247, 255, ${(0.85 * ap).toFixed(2)})`);
    ag.addColorStop(0.5, `rgba(56, 189, 248, ${(0.45 * ap).toFixed(2)})`);
    ag.addColorStop(1, 'rgba(56, 189, 248, 0)');
    ctx.fillStyle = ag;
    ctx.beginPath();
    ctx.arc(ax, ay, 18, 0, Math.PI * 2);
    ctx.fill();
    ctx.restore();

    // 4. Distant Gatebreaker amber furnace core pulse
    ctx.save();
    ctx.globalCompositeOperation = 'lighter';
    const gx = w * 0.72;
    const gy = h * 0.33;
    const gp = 0.45 + 0.55 * Math.sin(this.time * 2.4);
    const gg = ctx.createRadialGradient(gx, gy, 1, gx, gy, 24);
    gg.addColorStop(0, `rgba(255, 200, 96, ${(0.55 * gp).toFixed(2)})`);
    gg.addColorStop(1, 'rgba(249, 115, 22, 0)');
    ctx.fillStyle = gg;
    ctx.beginPath();
    ctx.arc(gx, gy, 24, 0, Math.PI * 2);
    ctx.fill();
    ctx.restore();

    // 5. Drifting golden ember & warm sunlit dust motes across the scene
    ctx.save();
    ctx.globalCompositeOperation = 'lighter';
    for (const m of this.motes) {
      const tw = 0.45 + 0.55 * Math.sin(this.time * 3.1 + m.phase);
      const px = m.x * w + Math.sin(this.time * 1.4 + m.phase) * 8;
      const py = m.y * h;
      ctx.globalAlpha = tw * 0.78;
      ctx.fillStyle = m.gold ? '#fbbf24' : '#7dd3fc';
      ctx.beginPath();
      ctx.arc(px, py, m.r * 1.8, 0, Math.PI * 2);
      ctx.fill();
      ctx.fillStyle = '#fff9d6';
      ctx.beginPath();
      ctx.arc(px, py, m.r * 0.75, 0, Math.PI * 2);
      ctx.fill();
    }
    ctx.restore();
  }
}
