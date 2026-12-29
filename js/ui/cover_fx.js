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
    this.motes = Array.from({ length: 14 }, (_, i) => ({
      x: 0.72 + ((i * 0.031) % 0.24),
      y: 0.60 + ((i * 0.043) % 0.16),
      vx: -0.008 - (i % 3) * 0.003,
      vy: -0.006 - (i % 2) * 0.004,
      r: 0.8 + (i % 2) * 0.45,
      phase: i * 1.1,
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

    ctx.save();
    ctx.globalCompositeOperation = 'lighter';

    // 1. Paladin lion shield subtle warm breathing sheen (far left)
    const pPulse = 0.5 + 0.5 * Math.sin(this.time * 1.9);
    const pg = ctx.createRadialGradient(w * 0.228, h * 0.565, 1, w * 0.228, h * 0.565, Math.max(12, h * 0.05));
    pg.addColorStop(0, `rgba(255, 224, 128, ${(0.12 * pPulse).toFixed(3)})`);
    pg.addColorStop(1, 'rgba(255, 196, 64, 0)');
    ctx.fillStyle = pg;
    ctx.beginPath(); ctx.ellipse(w * 0.228, h * 0.565, w * 0.032, h * 0.058, 0, 0, Math.PI * 2); ctx.fill();

    // 2. Knight greatsword razor-thin diagonal steel glint (never crosses plume!)
    const kf = (this.time * 0.36) % 1;
    const kx = w * (0.285 + kf * 0.032);
    const ky = h * (0.435 - kf * 0.225);
    const ka = Math.sin(kf * Math.PI);
    ctx.strokeStyle = `rgba(224, 244, 255, ${(0.62 * ka).toFixed(2)})`;
    ctx.lineWidth = 2;
    ctx.beginPath(); ctx.moveTo(kx - 4, ky + 6); ctx.lineTo(kx + 4, ky - 6); ctx.stroke();

    // 3. Sorceress casting hand rotating thin golden rune arc (aligned strictly to painted circle)
    const rcx = w * 0.486, rcy = h * 0.456, rr = Math.max(16, Math.min(30, h * 0.058));
    const sp = 0.65 + 0.35 * Math.sin(this.time * 3.4);
    ctx.strokeStyle = `rgba(255, 232, 118, ${(0.55 * sp).toFixed(2)})`;
    ctx.lineWidth = 1.4;
    ctx.beginPath(); ctx.arc(rcx, rcy, rr, 0, Math.PI * 2); ctx.stroke();
    for (let i = 0; i < 6; i++) {
      const ang = this.time * 1.05 + (i / 6) * Math.PI * 2;
      ctx.fillStyle = `rgba(255, 246, 200, ${(0.85 * sp).toFixed(2)})`;
      ctx.beginPath(); ctx.arc(rcx + Math.cos(ang) * rr, rcy + Math.sin(ang) * rr, 1.5, 0, Math.PI * 2); ctx.fill();
    }

    // 4. Ranger enchanted cyan arrowhead tiny micro-shimmer (strictly on arrow tip!)
    const ap = 0.45 + 0.55 * Math.sin(this.time * 4.4);
    ctx.fillStyle = `rgba(82, 220, 255, ${(0.28 * ap).toFixed(2)})`;
    ctx.beginPath(); ctx.arc(w * 0.588, h * 0.548, 4.5, 0, Math.PI * 2); ctx.fill();
    ctx.fillStyle = `rgba(232, 250, 255, ${(0.68 * ap).toFixed(2)})`;
    ctx.beginPath(); ctx.arc(w * 0.588, h * 0.548, 1.8, 0, Math.PI * 2); ctx.fill();

    // 5. Colossus chest furnace subtle molten pulse (strictly inside crack)
    const gp = 0.45 + 0.55 * Math.sin(this.time * 2.2);
    ctx.fillStyle = `rgba(255, 128, 36, ${(0.18 * gp).toFixed(2)})`;
    ctx.beginPath(); ctx.ellipse(w * 0.706, h * 0.362, 11, 7, 0, 0, Math.PI * 2); ctx.fill();

    // 6. Orc army road dust specks (right foreground road)
    for (const m of this.motes) {
      const tw = 0.35 + 0.65 * Math.sin(this.time * 2.4 + m.phase);
      const px = (m.x + ((m.vx * this.time) % 0.08)) * w;
      const py = (m.y + ((m.vy * this.time) % 0.06)) * h;
      ctx.fillStyle = `rgba(245, 214, 138, ${(0.36 * tw).toFixed(2)})`;
      ctx.beginPath(); ctx.arc(px, py, m.r, 0, Math.PI * 2); ctx.fill();
    }
    ctx.restore();
  }
}
