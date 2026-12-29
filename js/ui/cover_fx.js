/**
 * LongLast — Individual Character-Only Animated Cover-Art Overlay.
 * Aligned pixel-precisely to ALL 6 characters in the NEW homepage cover_art.jpg:
 *  1. Sorceress (left) — staff flame pulse & right casting hand glow
 *  2. Golden Knight (front-left) — traveling steel glint along rune sword
 *  3. Elf Archer (mid-left) — enchanted icy-blue arrowhead shimmer
 *  4. Siege Golem (top-right) — molten chest furnace, visor glow & hammer ember
 *  5. Orc Raider (bottom-right) — glowing battleaxe edge flicker
 *  6. Shadow Necromancer (far-right) — twin counter-rotating crimson-violet void orbs
 */

export class CoverFx {
  constructor(canvas) {
    this.canvas = canvas;
    this.ctx = canvas.getContext('2d');
    this.width = 640;
    this.height = 360;
    this.time = 0;
    this.motes = Array.from({ length: 18 }, (_, i) => ({
      phase: i * 1.37,
      r: 1.0 + (i % 2) * 0.6,
      kind: i % 3,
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
  }

  render() {
    const ctx = this.ctx;
    const w = this.width;
    const h = this.height;
    const t = this.time;
    ctx.clearRect(0, 0, w, h);

    ctx.save();
    ctx.globalCompositeOperation = 'lighter';

    const glow = (nx, ny, r, inner, outer) => {
      const gx = w * nx;
      const gy = h * ny;
      const gr = ctx.createRadialGradient(gx, gy, 1, gx, gy, r);
      gr.addColorStop(0, inner);
      gr.addColorStop(1, outer);
      ctx.fillStyle = gr;
      ctx.beginPath();
      ctx.arc(gx, gy, r, 0, Math.PI * 2);
      ctx.fill();
    };

    // 1. Sorceress (supporting hero — calm golden staff & buffing hand aura)
    const sp = 0.58 + 0.42 * Math.sin(t * 2.8);
    glow(0.052, 0.312, Math.max(16, h * 0.058), `rgba(255, 224, 128, ${(0.28 * sp).toFixed(2)})`, 'rgba(255, 160, 40, 0)');
    const hp = 0.62 + 0.38 * Math.sin(t * 2.4 + 1.0);
    glow(0.191, 0.334, Math.max(12, h * 0.042), `rgba(255, 218, 118, ${(0.24 * hp).toFixed(2)})`, 'rgba(255, 168, 52, 0)');

    // 2. Golden Knight (BIG aggressive centerpiece — fierce rune sword glint & chest breath)
    const kf = (t * 0.52) % 1;
    const kx = w * (0.180 + kf * 0.190);
    const ky = h * (0.630 + kf * 0.185);
    const ka = Math.sin(kf * Math.PI);
    ctx.strokeStyle = `rgba(255, 248, 196, ${(0.90 * ka).toFixed(2)})`;
    ctx.lineWidth = 2.8;
    ctx.beginPath();
    ctx.moveTo(kx - 6, ky + 5);
    ctx.lineTo(kx + 6, ky - 5);
    ctx.stroke();
    glow(0.275, 0.722, Math.max(20, h * 0.060), `rgba(255, 206, 62, ${(0.30 * (0.55 + 0.45 * Math.sin(t * 3.8))).toFixed(2)})`, 'rgba(255, 165, 30, 0)');
    glow(0.274, 0.365, Math.max(10, h * 0.028), `rgba(255, 214, 92, ${(0.24 * (0.5 + 0.5 * Math.sin(t * 4.4))).toFixed(2)})`, 'rgba(255, 148, 28, 0)');

    // 3. Elf Archer (supporting hero — calm steady cyan arrowhead shimmer)
    const ap = 0.55 + 0.45 * Math.sin(t * 3.2);
    glow(0.486, 0.482, Math.max(9, h * 0.026), `rgba(190, 248, 255, ${(0.48 * ap).toFixed(2)})`, 'rgba(56, 189, 248, 0)');

    // 4. Siege Golem (BIG aggressive centerpiece — roaring chest furnace, eyes, fist & warhammer)
    const gp = 0.45 + 0.55 * Math.sin(t * 3.4);
    glow(0.708, 0.422, Math.max(22, h * 0.068), `rgba(255, 122, 24, ${(0.42 * gp).toFixed(2)})`, 'rgba(249, 100, 18, 0)');
    glow(0.686, 0.258, Math.max(9, h * 0.026), `rgba(255, 198, 56, ${(0.52 * gp).toFixed(2)})`, 'rgba(249, 115, 22, 0)');
    const hmp = 0.48 + 0.52 * Math.sin(t * 3.9 + 0.8);
    glow(0.822, 0.140, Math.max(15, h * 0.048), `rgba(255, 134, 28, ${(0.36 * hmp).toFixed(2)})`, 'rgba(239, 68, 68, 0)');
    glow(0.608, 0.562, Math.max(13, h * 0.038), `rgba(255, 112, 24, ${(0.32 * hmp).toFixed(2)})`, 'rgba(239, 68, 68, 0)');

    // 5. Orc Raider (supporting guard — gentle molten battleaxe edge glow)
    const op = 0.58 + 0.42 * Math.sin(t * 2.9 + 0.4);
    glow(0.558, 0.692, Math.max(11, h * 0.034), `rgba(255, 162, 54, ${(0.24 * op).toFixed(2)})`, 'rgba(249, 115, 22, 0)');

    // 6. Shadow Necromancer (supporting caster — calm twin counter-rotating crimson-violet void orbs)
    [[0.858, 0.432, 1], [0.958, 0.398, -1]].forEach(([nx, ny, dir], idx) => {
      const np = 0.60 + 0.40 * Math.sin(t * 2.6 + idx * 1.6);
      glow(nx, ny, Math.max(12, h * 0.038), `rgba(240, 68, 136, ${(0.28 * np).toFixed(2)})`, 'rgba(168, 25, 92, 0)');
      const rr = Math.max(5, h * 0.017);
      ctx.fillStyle = `rgba(255, 180, 220, ${(0.52 * np).toFixed(2)})`;
      for (let k = 0; k < 3; k++) {
        const ang = dir * t * 1.8 + (k / 3) * Math.PI * 2;
        ctx.beginPath();
        ctx.arc(w * nx + Math.cos(ang) * rr, h * ny + Math.sin(ang) * rr, 1.4, 0, Math.PI * 2);
        ctx.fill();
      }
    });

    // Subtle floating golden rune ring sparks above the citadel
    for (let i = 0; i < 6; i++) {
      const ang = t * 0.5 + (i / 6) * Math.PI * 2;
      ctx.fillStyle = `rgba(255, 236, 148, ${(0.50 + 0.34 * Math.sin(t * 2.4 + i)).toFixed(2)})`;
      ctx.beginPath();
      ctx.arc(w * (0.545 + Math.cos(ang) * 0.145), h * (0.088 + Math.sin(ang) * 0.045), 1.5, 0, Math.PI * 2);
      ctx.fill();
    }

    // Rising embers from Sorceress staff, Golem furnace & Necromancer void aura
    for (const m of this.motes) {
      const u = (t * 0.24 + m.phase * 0.17) % 1;
      const fade = Math.sin(u * Math.PI);
      if (m.kind === 0) {
        ctx.fillStyle = `rgba(255, 206, 86, ${(0.45 * fade).toFixed(2)})`;
        ctx.beginPath(); ctx.arc(w * (0.052 + Math.sin(m.phase + u * 4) * 0.016), h * (0.31 - u * 0.11), m.r, 0, Math.PI * 2); ctx.fill();
      } else if (m.kind === 1) {
        ctx.fillStyle = `rgba(255, 118, 36, ${(0.58 * fade).toFixed(2)})`;
        ctx.beginPath(); ctx.arc(w * (0.715 + Math.sin(m.phase + u * 3) * 0.024), h * (0.42 - u * 0.18), m.r + 0.3, 0, Math.PI * 2); ctx.fill();
      } else {
        ctx.fillStyle = `rgba(232, 72, 138, ${(0.40 * fade).toFixed(2)})`;
        ctx.beginPath(); ctx.arc(w * (0.908 + Math.cos(m.phase + u * 4) * 0.042), h * (0.42 - u * 0.09), m.r, 0, Math.PI * 2); ctx.fill();
      }
    }
    ctx.restore();
  }
}
