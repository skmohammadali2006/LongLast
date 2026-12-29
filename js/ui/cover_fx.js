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

    // 1. Sorceress staff tip flame & casting hand warm breath
    const sp = 0.55 + 0.45 * Math.sin(t * 3.6);
    glow(0.148, 0.355, Math.max(18, h * 0.065), `rgba(255, 224, 128, ${(0.34 * sp).toFixed(2)})`, 'rgba(255, 160, 40, 0)');
    const hp = 0.6 + 0.4 * Math.sin(t * 2.9 + 1.1);
    glow(0.036, 0.562, Math.max(10, h * 0.035), `rgba(255, 212, 96, ${(0.30 * hp).toFixed(2)})`, 'rgba(255, 160, 40, 0)');

    // 2. Golden Knight glowing rune sword traveling steel glint
    const kf = (t * 0.42) % 1;
    const kx = w * (0.145 + kf * 0.140);
    const ky = h * (0.680 + kf * 0.098);
    const ka = Math.sin(kf * Math.PI);
    ctx.strokeStyle = `rgba(255, 245, 184, ${(0.82 * ka).toFixed(2)})`;
    ctx.lineWidth = 2.4;
    ctx.beginPath();
    ctx.moveTo(kx - 5, ky + 4);
    ctx.lineTo(kx + 5, ky - 4);
    ctx.stroke();
    glow(0.215, 0.730, Math.max(16, h * 0.048), `rgba(255, 210, 72, ${(0.22 * (0.55 + 0.45 * Math.sin(t * 3.1))).toFixed(2)})`, 'rgba(255, 180, 40, 0)');

    // 3. Elf Archer enchanted icy-blue arrowhead shimmer
    const ap = 0.5 + 0.5 * Math.sin(t * 4.5);
    glow(0.295, 0.484, Math.max(9, h * 0.028), `rgba(190, 248, 255, ${(0.62 * ap).toFixed(2)})`, 'rgba(56, 189, 248, 0)');

    // 4. Siege Golem chest furnace, fiery visor eyes & hammer ember
    const gp = 0.48 + 0.52 * Math.sin(t * 2.3);
    glow(0.753, 0.402, Math.max(18, h * 0.058), `rgba(255, 130, 32, ${(0.34 * gp).toFixed(2)})`, 'rgba(249, 115, 22, 0)');
    glow(0.742, 0.278, Math.max(7, h * 0.022), `rgba(255, 196, 64, ${(0.42 * gp).toFixed(2)})`, 'rgba(249, 115, 22, 0)');
    const hmp = 0.5 + 0.5 * Math.sin(t * 2.8 + 0.9);
    glow(0.840, 0.118, Math.max(13, h * 0.042), `rgba(255, 140, 36, ${(0.30 * hmp).toFixed(2)})`, 'rgba(239, 68, 68, 0)');

    // 5. Orc Raider glowing molten battleaxe flicker
    const op = 0.48 + 0.52 * Math.sin(t * 5.2 + 0.4);
    glow(0.642, 0.692, Math.max(15, h * 0.048), `rgba(255, 168, 56, ${(0.38 * op).toFixed(2)})`, 'rgba(249, 115, 22, 0)');

    // 6. Shadow Necromancer twin counter-rotating crimson-violet void orbs
    [[0.838, 0.495, 1], [0.955, 0.460, -1]].forEach(([nx, ny, dir], idx) => {
      const np = 0.55 + 0.45 * Math.sin(t * 3.8 + idx * 1.6);
      glow(nx, ny, Math.max(14, h * 0.044), `rgba(255, 78, 148, ${(0.36 * np).toFixed(2)})`, 'rgba(168, 25, 92, 0)');
      const rr = Math.max(6, h * 0.020);
      ctx.fillStyle = `rgba(255, 180, 220, ${(0.62 * np).toFixed(2)})`;
      for (let k = 0; k < 3; k++) {
        const ang = dir * t * 2.4 + (k / 3) * Math.PI * 2;
        ctx.beginPath();
        ctx.arc(w * nx + Math.cos(ang) * rr, h * ny + Math.sin(ang) * rr, 1.5, 0, Math.PI * 2);
        ctx.fill();
      }
    });

    // Subtle floating golden rune ring sparks above the citadel
    for (let i = 0; i < 6; i++) {
      const ang = t * 0.55 + (i / 6) * Math.PI * 2;
      ctx.fillStyle = `rgba(255, 236, 148, ${(0.52 + 0.35 * Math.sin(t * 2.5 + i)).toFixed(2)})`;
      ctx.beginPath();
      ctx.arc(w * (0.365 + Math.cos(ang) * 0.12), h * (0.088 + Math.sin(ang) * 0.048), 1.5, 0, Math.PI * 2);
      ctx.fill();
    }

    // Rising embers from Sorceress staff, Orc axe & Necromancer void aura
    for (const m of this.motes) {
      const u = (t * 0.26 + m.phase * 0.17) % 1;
      const fade = Math.sin(u * Math.PI);
      if (m.kind === 0) {
        ctx.fillStyle = `rgba(255, 206, 86, ${(0.5 * fade).toFixed(2)})`;
        ctx.beginPath(); ctx.arc(w * (0.148 + Math.sin(m.phase + u * 4) * 0.018), h * (0.36 - u * 0.12), m.r, 0, Math.PI * 2); ctx.fill();
      } else if (m.kind === 1) {
        ctx.fillStyle = `rgba(255, 128, 42, ${(0.48 * fade).toFixed(2)})`;
        ctx.beginPath(); ctx.arc(w * (0.642 + Math.sin(m.phase + u * 3) * 0.015), h * (0.69 - u * 0.11), m.r, 0, Math.PI * 2); ctx.fill();
      } else {
        ctx.fillStyle = `rgba(244, 72, 132, ${(0.46 * fade).toFixed(2)})`;
        ctx.beginPath(); ctx.arc(w * (0.896 + Math.cos(m.phase + u * 4) * 0.045), h * (0.48 - u * 0.10), m.r, 0, Math.PI * 2); ctx.fill();
      }
    }
    ctx.restore();
  }
}
