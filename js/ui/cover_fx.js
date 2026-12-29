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
    glow(0.056, 0.285, Math.max(15, h * 0.055), `rgba(255, 224, 128, ${(0.28 * sp).toFixed(2)})`, 'rgba(255, 160, 40, 0)');
    const hp = 0.62 + 0.38 * Math.sin(t * 2.4 + 1.0);
    glow(0.175, 0.305, Math.max(12, h * 0.042), `rgba(255, 218, 118, ${(0.24 * hp).toFixed(2)})`, 'rgba(255, 168, 52, 0)');

    // 2. Golden Knight (BIG aggressive centerpiece — fierce rune sword glint & visor glint)
    const kf = (t * 0.52) % 1;
    const kx = w * (0.195 + kf * 0.180);
    const ky = h * (0.625 + kf * 0.185);
    const ka = Math.sin(kf * Math.PI);
    ctx.strokeStyle = `rgba(255, 248, 196, ${(0.90 * ka).toFixed(2)})`;
    ctx.lineWidth = 2.6;
    ctx.beginPath();
    ctx.moveTo(kx - 6, ky + 5);
    ctx.lineTo(kx + 6, ky - 5);
    ctx.stroke();
    glow(0.285, 0.720, Math.max(20, h * 0.058), `rgba(255, 206, 62, ${(0.28 * (0.55 + 0.45 * Math.sin(t * 3.8))).toFixed(2)})`, 'rgba(255, 165, 30, 0)');
    glow(0.275, 0.285, Math.max(9, h * 0.025), `rgba(255, 214, 92, ${(0.20 * (0.5 + 0.5 * Math.sin(t * 4.4))).toFixed(2)})`, 'rgba(255, 148, 28, 0)');

    // 3. Elf Archer (supporting hero — calm subtle emerald/silver bow glint)
    const ap = 0.55 + 0.45 * Math.sin(t * 3.0);
    glow(0.388, 0.435, Math.max(8, h * 0.022), `rgba(180, 248, 214, ${(0.34 * ap).toFixed(2)})`, 'rgba(52, 211, 153, 0)');

    // 4. Siege Golem (BIG aggressive centerpiece — roaring chest furnace, eyes & shoulder hammer ember)
    const gp = 0.45 + 0.55 * Math.sin(t * 3.4);
    glow(0.732, 0.402, Math.max(22, h * 0.068), `rgba(255, 122, 24, ${(0.42 * gp).toFixed(2)})`, 'rgba(249, 100, 18, 0)');
    glow(0.720, 0.245, Math.max(9, h * 0.026), `rgba(255, 198, 56, ${(0.50 * gp).toFixed(2)})`, 'rgba(249, 115, 22, 0)');
    const hmp = 0.48 + 0.52 * Math.sin(t * 3.9 + 0.8);
    glow(0.822, 0.145, Math.max(15, h * 0.046), `rgba(255, 134, 28, ${(0.32 * hmp).toFixed(2)})`, 'rgba(239, 68, 68, 0)');

    // 5. Orc Raider (supporting guard — gentle molten battleaxe edge glow)
    const op = 0.58 + 0.42 * Math.sin(t * 2.9 + 0.4);
    glow(0.558, 0.618, Math.max(11, h * 0.034), `rgba(255, 162, 54, ${(0.24 * op).toFixed(2)})`, 'rgba(249, 115, 22, 0)');

    // 6. Plague Doctor (supporting alchemist — glowing emerald green potion flask & vapor + belt vials)
    {
      const nx = 0.858, ny = 0.568;
      const np = 0.58 + 0.42 * Math.sin(t * 2.8);
      glow(nx, ny, Math.max(14, h * 0.044), `rgba(74, 245, 92, ${(0.34 * np).toFixed(2)})`, 'rgba(22, 163, 74, 0)');
      glow(0.878, 0.695, Math.max(6, h * 0.018), `rgba(110, 255, 118, ${(0.36 * np).toFixed(2)})`, 'rgba(22, 163, 74, 0)');
      glow(0.902, 0.720, Math.max(5, h * 0.015), `rgba(110, 255, 118, ${(0.30 * np).toFixed(2)})`, 'rgba(22, 163, 74, 0)');
      const rr = Math.max(5, h * 0.017);
      ctx.fillStyle = `rgba(167, 255, 174, ${(0.55 * np).toFixed(2)})`;
      for (let k = 0; k < 3; k++) {
        const ang = t * 1.7 + (k / 3) * Math.PI * 2;
        ctx.beginPath();
        ctx.arc(w * nx + Math.cos(ang) * rr, h * (ny - 0.01) + Math.sin(ang) * rr * 0.7, 1.4, 0, Math.PI * 2);
        ctx.fill();
      }
    }

    // Subtle floating golden rune ring sparks above the citadel
    for (let i = 0; i < 6; i++) {
      const ang = t * 0.5 + (i / 6) * Math.PI * 2;
      ctx.fillStyle = `rgba(255, 236, 148, ${(0.48 + 0.32 * Math.sin(t * 2.4 + i)).toFixed(2)})`;
      ctx.beginPath();
      ctx.arc(w * (0.535 + Math.cos(ang) * 0.14), h * (0.058 + Math.sin(ang) * 0.036), 1.4, 0, Math.PI * 2);
      ctx.fill();
    }

    // Rising embers from Sorceress staff, Golem furnace & Plague Doctor emerald vapor
    for (const m of this.motes) {
      const u = (t * 0.24 + m.phase * 0.17) % 1;
      const fade = Math.sin(u * Math.PI);
      if (m.kind === 0) {
        ctx.fillStyle = `rgba(255, 206, 86, ${(0.44 * fade).toFixed(2)})`;
        ctx.beginPath(); ctx.arc(w * (0.056 + Math.sin(m.phase + u * 4) * 0.015), h * (0.285 - u * 0.10), m.r, 0, Math.PI * 2); ctx.fill();
      } else if (m.kind === 1) {
        ctx.fillStyle = `rgba(255, 118, 36, ${(0.56 * fade).toFixed(2)})`;
        ctx.beginPath(); ctx.arc(w * (0.735 + Math.sin(m.phase + u * 3) * 0.024), h * (0.40 - u * 0.17), m.r + 0.3, 0, Math.PI * 2); ctx.fill();
      } else {
        ctx.fillStyle = `rgba(92, 248, 108, ${(0.44 * fade).toFixed(2)})`;
        ctx.beginPath(); ctx.arc(w * (0.858 + Math.cos(m.phase + u * 4) * 0.020), h * (0.55 - u * 0.10), m.r, 0, Math.PI * 2); ctx.fill();
      }
    }
    ctx.restore();

    // Seamlessly cover the tiny baked dark mark on the right side of PLAY > (no black spot!)
    {
      const iw = 1495, ih = 672;
      const sc = Math.max(w / iw, h / ih);
      const dw = iw * sc, dh = ih * sc;
      const ox = (w - dw) * 0.5, oy = (h - dh) * 0.5;
      const px = ox + dw * 0.938;
      const py = oy + dh * 0.865;
      const pw = dw * 0.036;
      const ph = dh * 0.042;
      ctx.save();
      const grad = ctx.createLinearGradient(0, py, 0, py + ph);
      grad.addColorStop(0, '#ffd422');
      grad.addColorStop(0.55, '#ffc210');
      grad.addColorStop(1, '#f5a506');
      ctx.fillStyle = grad;
      ctx.fillRect(px, py, pw, ph);
      ctx.restore();
    }
  }
}
