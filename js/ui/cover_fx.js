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
    this.motes = Array.from({ length: 18 }, (_, i) => ({
      x: (i * 0.193) % 1,
      y: (i * 0.271) % 1,
      vx: 0.005 + (i % 3) * 0.003,
      vy: -0.008 - (i % 3) * 0.004,
      r: 0.85 + (i % 2) * 0.45,
      gold: i % 4 !== 0,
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

    // 1. Clean rotating golden-amber rune circle aligned to Sorceress's casting hand
    //    (All misplaced floating orbs/dots on staff, valley, plume & Colossus removed!)
    this.drawRuneCircle(w * 0.485, h * 0.455, Math.max(18, Math.min(34, h * 0.064)));

    // 2. Ultra-subtle drifting dust specks only (tiny, soft, never looks like misplaced dots)
    ctx.save();
    ctx.globalCompositeOperation = 'lighter';
    for (const m of this.motes) {
      const tw = 0.35 + 0.65 * Math.sin(this.time * 2.6 + m.phase);
      const px = m.x * w + Math.sin(this.time * 1.1 + m.phase) * 5;
      const py = m.y * h;
      ctx.globalAlpha = tw * 0.42;
      ctx.fillStyle = m.gold ? '#fde047' : '#bae6fd';
      ctx.beginPath();
      ctx.arc(px, py, m.r, 0, Math.PI * 2);
      ctx.fill();
    }
    ctx.restore();
  }
}
