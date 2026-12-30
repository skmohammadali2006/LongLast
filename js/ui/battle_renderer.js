/**
 * LongLast — Cozy Daylight / Earthy Pixel-Art Battlefield Renderer.
 * Matches clean classic indie pixel-art craft (bright sunlit meadow, leafy trees,
 * warm cream clouds, bold ink-outlined sprites with rarity glow, Boss HP bar,
 * golden summon light beam, and crisp icy ridge for Frostveil Citadel).
 */
import { getSprite, getHdSprite, initHdSprites } from './sprites.js';
import { getUnitColor } from '../core/units.js';
import { ENEMIES, BOSSES } from '../data/content.js';
import { computeActiveBonds } from '../core/map.js';

// Module-level shared backdrop cache so ALL 4 studio biome JPGs preload once & swap instantaneously!
const SHARED_BG_URLS = {
  ashen_sanctum: 'assets/bg_meadow.jpg',
  deep_cavern: 'assets/bg_cavern.jpg',
  redrock_canyon: 'assets/bg_canyon.jpg',
  frostveil_citadel: 'assets/bg_winter.jpg',
  sky_citadel: 'assets/bg_sky.jpg',
  sunken_sanctum: 'assets/bg_sunken.jpg',
  obsidian_caldera: 'assets/bg_obsidian.jpg',
  starlight_nexus: 'assets/bg_starlight.jpg',
};
const sharedBgImages = {};
let sharedBgInit = false;
function initSharedBackdrops() {
  if (sharedBgInit || typeof Image === 'undefined') return;
  sharedBgInit = true;
  for (const [biomeId, url] of Object.entries(SHARED_BG_URLS)) {
    const img = new Image();
    img.onload = () => {
      if (img.naturalWidth > 0) sharedBgImages[biomeId] = img;
    };
    img.onerror = () => { delete sharedBgImages[biomeId]; };
    img.src = url;
    if (img.complete && img.naturalWidth > 0) sharedBgImages[biomeId] = img;
  }
}

export class BattleRenderer {
  constructor(canvas) {
    initHdSprites();
    this.canvas = canvas;
    this.ctx = canvas.getContext('2d');
    this.width = 640;
    this.height = 320;
    this.particles = [];
    this.popups = [];
    this.slashes = [];
    this.clashes = [];
    this.lightnings = [];
    this.pillars = [];
    this.crescents = [];
    this.firePatches = [];
    this.fireBlasts = [];
    this.arrowVolleys = [];
    this.lasers = [];
    this.gems = [];
    this.rings = [];
    this.emotes = [];
    this.beamTimer = 0;
    this.beamX = 0;
    this.beamColor = '#fde047';
    this.shake = 0;
    this.shakeEnabled = true;
    this.popupsEnabled = true;
    this.time = 0;
    this.bgImages = sharedBgImages;
    initSharedBackdrops();

    this.motes = Array.from({ length: 16 }, (_, i) => ({
      x: (i * 0.173) % 1,
      y: 0.2 + ((i * 0.291) % 0.72),
      vx: -0.012 - (i % 3) * 0.005,
      vy: 0.012 + (i % 2) * 0.008,
      s: i % 3 === 0 ? 4 : 3,
    }));
  }

  resize() {
    const rect = this.canvas.getBoundingClientRect();
    const w = Math.max(280, Math.round(rect.width || this.canvas.clientWidth || 640));
    const h = Math.max(220, Math.round(rect.height || this.canvas.clientHeight || 320));
    const dpr = Math.min(3, window.devicePixelRatio || 1);
    const pw = Math.round(w * dpr);
    const ph = Math.round(h * dpr);
    if (this.canvas.width === pw && this.canvas.height === ph) return;
    this.width = w;
    this.height = h;
    this.canvas.width = pw;
    this.canvas.height = ph;
    this.ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    this.ctx.imageSmoothingEnabled = false;
  }

  getBoardMetrics() {
    const w = this.width;
    const h = this.height;
    const wallW = Math.round(Math.max(12, w * 0.025));
    const padR = Math.round(Math.max(12, w * 0.025));
    const laneTop = Math.round(h * 0.28);
    const laneBot = Math.round(h * 0.94);
    const gridW = w - wallW - padR;
    const gridH = laneBot - laneTop;
    const cellW = gridW / 5;
    const cellH = gridH / 3;
    return { wallW, laneTop, laneBot, gridW, gridH, cellW, cellH };
  }

  cellCenter(col, row) {
    const m = this.getBoardMetrics();
    return {
      x: m.wallW + (col + 0.5) * m.cellW,
      y: m.laneTop + (row + 0.5) * m.cellH,
    };
  }

  hitTestClient(clientX, clientY) {
    const rect = this.canvas.getBoundingClientRect();
    if (!rect.width || !rect.height) return null;
    const px = ((clientX - rect.left) / rect.width) * this.width;
    const py = ((clientY - rect.top) / rect.height) * this.height;
    const m = this.getBoardMetrics();
    if (px < m.wallW - 10 || px > m.wallW + m.gridW + 10 || py < m.laneTop - 10 || py > m.laneBot + 10) return null;
    const fx = Math.min(4, Math.max(0, (px - m.wallW) / m.cellW - 0.5));
    const fy = Math.min(2, Math.max(0, (py - m.laneTop) / m.cellH - 0.5));
    const col = Math.min(4, Math.max(0, Math.round(fx)));
    const row = Math.min(2, Math.max(0, Math.round(fy)));
    return { row, col, fx, fy };
  }

  addRing(col, row, color = '#f6cf5e', maxR = 46, dur = 0.55) {
    const pt = this.cellCenter(col, row);
    this.rings.push({ x: pt.x, y: pt.y, color, maxR, life: dur, maxLife: dur });
  }

  /** Clamp pointer position smoothly inside [0,4]x[0,2] even if dragged past the canvas edge! */
  clampCoordsClient(clientX, clientY) {
    const rect = this.canvas.getBoundingClientRect();
    if (!rect.width || !rect.height) return { row: 1, col: 2, fx: 2, fy: 1 };
    const px = ((clientX - rect.left) / rect.width) * this.width;
    const py = ((clientY - rect.top) / rect.height) * this.height;
    const m = this.getBoardMetrics();
    const fx = Math.min(4, Math.max(0, (px - m.wallW) / m.cellW - 0.5));
    const fy = Math.min(2, Math.max(0, (py - m.laneTop) / m.cellH - 0.5));
    return { row: Math.min(2, Math.max(0, Math.round(fy))), col: Math.min(4, Math.max(0, Math.round(fx))), fx, fy };
  }

  addEmote(col, row, emoteObj, ownerUid = null) {
    const id = emoteObj?.id || 'emote_gg';
    const dur = id === 'emote_rip' ? 2.6 : id === 'emote_crown' ? 2.5 : id === 'emote_boom' ? 2.1 : 2.3;
    this.emotes.push({
      id,
      x: col, y: row, ownerUid,
      label: emoteObj.label || 'GG!',
      bg: emoteObj.bg || '#fef3c7',
      border: emoteObj.border || '#d97706',
      accent: emoteObj.accent || '#f59e0b',
      glyph: emoteObj.glyph || 'star',
      life: dur, maxLife: dur,
    });
    if (this.emotes.length > 6) this.emotes.shift();
    // Instant world VFX burst tailored to each emote!
    const pt = this.cellCenter(col, row);
    if (id === 'emote_boom') {
      this.shake = Math.max(this.shake, 7);
      this.spawnBurst(pt.x, pt.y - 10, '#fb7185', 18, 120);
      this.spawnBurst(pt.x, pt.y - 10, '#fde047', 12, 95);
    } else if (id === 'emote_charge') {
      this.shake = Math.max(this.shake, 3);
      this.spawnBurst(pt.x + 12, pt.y - 12, '#ef4444', 12, 105);
    } else if (id === 'emote_hold') {
      this.shake = Math.max(this.shake, 2.5);
      this.spawnBurst(pt.x, pt.y + 8, '#38bdf8', 12, 70);
    } else if (id === 'emote_crown') {
      this.spawnBurst(pt.x, pt.y - 26, '#fde047', 16, 75);
    } else if (id === 'emote_cold') {
      this.spawnBurst(pt.x, pt.y - 14, '#7dd3fc', 14, 65);
    } else if (id === 'emote_nice') {
      this.spawnBurst(pt.x, pt.y - 16, '#4ade80', 14, 90);
    } else if (id === 'emote_ez') {
      this.spawnBurst(pt.x, pt.y - 14, '#c084fc', 12, 80);
    } else if (id === 'emote_laugh') {
      this.spawnBurst(pt.x, pt.y - 18, '#fb923c', 10, 72);
    } else if (id === 'emote_rip') {
      this.spawnBurst(pt.x, pt.y - 8, '#94a3b8', 12, 48);
    } else {
      this.spawnBurst(pt.x, pt.y - 18, emoteObj.accent || '#f59e0b', 14, 85);
    }
  }

  getActiveEmoteFor(uid) {
    if (!uid) return null;
    for (let i = this.emotes.length - 1; i >= 0; i--) {
      if (this.emotes[i].ownerUid === uid) return this.emotes[i];
    }
    return null;
  }

  getEmotePose(em) {
    if (!em) return null;
    const t = Math.max(0, em.maxLife - em.life);
    const p = Math.min(1, t / em.maxLife);
    const fadeOut = em.life < 0.35 ? Math.max(0, em.life / 0.35) : 1;
    let dx = 0, dy = 0, rot = 0, sx = 1, sy = 1, alpha = 1;
    switch (em.id) {
      case 'emote_gg': {
        // Double happy victory hop + gentle wave tilt
        const h1 = Math.sin(Math.min(1, t / 0.42) * Math.PI);
        const h2 = t > 0.45 && t < 0.9 ? Math.sin(((t - 0.45) / 0.45) * Math.PI) : 0;
        const hop = Math.max(h1, h2 * 0.85);
        dy = -hop * 18;
        sy = 1 + hop * 0.14 - (t > 0.4 && t < 0.48 ? 0.12 : 0);
        sx = 1 / Math.sqrt(Math.max(0.7, sy));
        rot = Math.sin(t * 14) * 0.11 * fadeOut;
        break;
      }
      case 'emote_charge': {
        // Brief windup crouch -> fierce forward lunge thrust!
        if (t < 0.16) {
          dx = -7 * (t / 0.16);
          rot = -0.18 * (t / 0.16);
          sx = 1.1; sy = 0.9;
        } else if (t < 0.58) {
          const lp = Math.sin(((t - 0.16) / 0.42) * Math.PI);
          dx = lp * 28;
          dy = -Math.sin(lp * Math.PI) * 5;
          rot = 0.24 * lp;
          sx = 1 + lp * 0.16; sy = 1 - lp * 0.08;
        } else {
          const settle = Math.max(0, 1 - (t - 0.58) / 0.5);
          dx = settle * 8;
          rot = settle * 0.08;
        }
        break;
      }
      case 'emote_hold': {
        // Heavy shield-slam brace crouch + impact shudder
        const slam = t < 0.12 ? t / 0.12 : Math.max(0, 1 - (t - 0.12) / 0.55);
        dy = slam * 5;
        sy = 1 - slam * 0.16;
        sx = 1 + slam * 0.18;
        dx = t < 0.45 ? Math.sin(t * 68) * 3.5 * (1 - t / 0.45) : 0;
        break;
      }
      case 'emote_nice': {
        // Joyful bouncy wiggle & celebratory pop
        const w = Math.sin(t * 20) * (1 - p * 0.75);
        dy = -Math.abs(Math.sin(t * 11)) * 12 * (1 - p * 0.7);
        rot = w * 0.2;
        const pop = t < 0.18 ? 1 + Math.sin((t / 0.18) * Math.PI) * 0.22 : 1;
        sx = pop; sy = pop;
        break;
      }
      case 'emote_crown': {
        // Regal floating levitation with majestic slow hover
        const lift = t < 0.35 ? t / 0.35 : fadeOut;
        dy = -lift * 14 + Math.sin(t * 5) * 3 * lift;
        rot = Math.sin(t * 2.5) * 0.06 * lift;
        sx = 1 + 0.06 * lift; sy = 1 + 0.06 * lift;
        break;
      }
      case 'emote_laugh': {
        // Rapid belly-laugh rock & tilt bounce
        const env = Math.max(0, 1 - p * 0.85);
        const bob = Math.abs(Math.sin(t * 22));
        dy = -bob * 7 * env;
        rot = -0.14 * env + Math.sin(t * 22) * 0.16 * env;
        sy = 0.92 + bob * 0.14;
        sx = 1.08 - bob * 0.1;
        break;
      }
      case 'emote_boom': {
        // Explosive blast recoil jump + squash landing
        if (t < 0.45) {
          const arc = Math.sin((t / 0.45) * Math.PI);
          dy = -arc * 24;
          dx = -arc * 9;
          rot = -arc * 0.32;
          sx = 1 + arc * 0.22; sy = 1 + arc * 0.22;
        } else if (t < 0.7) {
          const sq = Math.sin(((t - 0.45) / 0.25) * Math.PI);
          sy = 1 - sq * 0.22; sx = 1 + sq * 0.22;
        } else {
          dx = Math.sin(t * 42) * 2 * Math.max(0, 1 - (t - 0.7) / 0.4);
        }
        break;
      }
      case 'emote_ez': {
        // Smooth cocky 360° celebratory spin-flip + swagger lean!
        if (t < 0.55) {
          const sp = t / 0.55;
          dy = -Math.sin(sp * Math.PI) * 18;
          rot = sp * Math.PI * 2;
        } else {
          rot = -0.12 * fadeOut;
          dy = -Math.sin(t * 6) * 2 * fadeOut;
        }
        break;
      }
      case 'emote_cold': {
        // Frosty chill shiver tremble + icy glide
        const env = fadeOut;
        dx = Math.sin(t * 52) * 2.8 * env;
        rot = Math.sin(t * 28) * 0.06 * env;
        dy = -Math.sin(t * 3.5) * 3 * env;
        break;
      }
      case 'emote_rip': {
        // Dramatic slump collapse tip-over + ghostly flicker
        const slump = t < 0.35 ? t / 0.35 : fadeOut;
        rot = -0.78 * slump;
        dy = slump * 8;
        alpha = 1 - slump * 0.28 + Math.sin(t * 16) * 0.08 * slump;
        break;
      }
    }
    return { dx, dy, rot, sx, sy, alpha, elapsed: t, progress: p, fadeOut };
  }

  drawEmoteCharacterFx(em, cx, cy, drawW, drawH) {
    const ctx = this.ctx;
    const t = Math.max(0, em.maxLife - em.life);
    const p = Math.min(1, t / em.maxLife);
    const fade = em.life < 0.38 ? Math.max(0, em.life / 0.38) : 1;
    ctx.save();
    ctx.translate(Math.round(cx), Math.round(cy));
    ctx.globalAlpha = fade;

    if (em.id === 'emote_crown') {
      // Royal golden light pillar + descending floating crown above head!
      ctx.save();
      ctx.globalCompositeOperation = 'lighter';
      const g = ctx.createLinearGradient(0, -drawH * 1.4, 0, drawH * 0.35);
      g.addColorStop(0, 'rgba(253,224,71,0)');
      g.addColorStop(0.5, `rgba(253,224,71,${0.28 * fade})`);
      g.addColorStop(1, 'rgba(250,204,21,0)');
      ctx.fillStyle = g;
      ctx.fillRect(-drawW * 0.55, -drawH * 1.4, drawW * 1.1, drawH * 1.75);
      ctx.restore();
      const crownDrop = t < 0.3 ? (1 - t / 0.3) * 26 : Math.sin(t * 6) * 2.5;
      const cyCrown = -drawH * 0.85 - crownDrop;
      ctx.save();
      ctx.translate(0, cyCrown);
      ctx.scale(1.25, 1.25);
      this.drawEmoteGlyph('crown', '#fde047', '#78350f');
      ctx.restore();
    } else if (em.id === 'emote_charge') {
      // Horizontal speed lines + gleaming crimson slash arc!
      ctx.strokeStyle = '#ef4444';
      ctx.lineWidth = 2.5;
      for (let i = -1; i <= 1; i++) {
        const lx = -drawW * 0.7 - ((t * 90 + i * 18) % 24);
        ctx.beginPath();
        ctx.moveTo(lx, i * 12 - 12);
        ctx.lineTo(lx - 20, i * 12 - 12);
        ctx.stroke();
      }
      if (t > 0.12 && t < 0.65) {
        const sa = Math.sin(((t - 0.12) / 0.53) * Math.PI);
        ctx.save();
        ctx.globalCompositeOperation = 'lighter';
        ctx.strokeStyle = `rgba(254,226,226,${sa})`;
        ctx.lineWidth = 4;
        ctx.beginPath();
        ctx.arc(10, -10, drawW * 0.62, -Math.PI * 0.55, Math.PI * 0.35);
        ctx.stroke();
        ctx.strokeStyle = `rgba(239,68,68,${sa})`;
        ctx.lineWidth = 2;
        ctx.beginPath();
        ctx.arc(14, -10, drawW * 0.68, -Math.PI * 0.45, Math.PI * 0.4);
        ctx.stroke();
        ctx.restore();
      }
    } else if (em.id === 'emote_hold') {
      // Expanding blue faceted aegis barrier dome!
      const pulse = 0.85 + Math.sin(t * 14) * 0.08;
      const rad = drawW * 0.68 * Math.min(1.05, 0.5 + t * 2.5) * pulse;
      ctx.save();
      ctx.globalCompositeOperation = 'lighter';
      ctx.strokeStyle = `rgba(56,189,248,${0.85 * fade})`;
      ctx.fillStyle = `rgba(59,130,246,${0.22 * fade})`;
      ctx.lineWidth = 3;
      ctx.beginPath();
      for (let i = 0; i < 6; i++) {
        const a = (i / 6) * Math.PI * 2 - Math.PI / 6;
        const px = Math.cos(a) * rad, py = Math.sin(a) * rad * 0.9 - 6;
        if (i === 0) ctx.moveTo(px, py); else ctx.lineTo(px, py);
      }
      ctx.closePath();
      ctx.fill();
      ctx.stroke();
      ctx.restore();
    } else if (em.id === 'emote_boom') {
      // Fiery comic starburst explosion behind hero!
      const exScale = t < 0.2 ? 0.4 + (t / 0.2) * 0.95 : 1.35 + (t - 0.2) * 0.2;
      const ba = t < 0.15 ? 1 : Math.max(0, 1 - (t - 0.15) / 0.75);
      if (ba > 0.02) {
        ctx.save();
        ctx.translate(0, -10);
        ctx.rotate(t * 1.4);
        ctx.scale(exScale, exScale);
        ctx.globalAlpha = ba;
        ctx.fillStyle = '#ef4444';
        ctx.beginPath();
        for (let i = 0; i < 16; i++) {
          const r = i % 2 === 0 ? 34 : 16;
          const a = (i / 16) * Math.PI * 2;
          if (i === 0) ctx.moveTo(Math.cos(a) * r, Math.sin(a) * r);
          else ctx.lineTo(Math.cos(a) * r, Math.sin(a) * r);
        }
        ctx.closePath();
        ctx.fill();
        ctx.fillStyle = '#fde047';
        ctx.beginPath();
        for (let i = 0; i < 12; i++) {
          const r = i % 2 === 0 ? 22 : 9;
          const a = (i / 12) * Math.PI * 2 + 0.2;
          if (i === 0) ctx.moveTo(Math.cos(a) * r, Math.sin(a) * r);
          else ctx.lineTo(Math.cos(a) * r, Math.sin(a) * r);
        }
        ctx.closePath();
        ctx.fill();
        ctx.restore();
      }
    } else if (em.id === 'emote_cold') {
      // Rotating crystalline snowflake aura + frosty mist ring!
      ctx.save();
      ctx.strokeStyle = `rgba(125,211,252,${0.75 * fade})`;
      ctx.lineWidth = 2;
      ctx.beginPath();
      ctx.ellipse(0, drawH * 0.28, drawW * (0.48 + Math.sin(t * 6) * 0.06), 7, 0, 0, Math.PI * 2);
      ctx.stroke();
      for (let i = 0; i < 3; i++) {
        const a = t * 2.2 + (i * Math.PI * 2) / 3;
        ctx.save();
        ctx.translate(Math.cos(a) * drawW * 0.56, Math.sin(a) * 16 - 14);
        ctx.rotate(t * 3 + i);
        ctx.scale(0.65, 0.65);
        this.drawEmoteGlyph('ice', '#e0f2fe', '#0284c7');
        ctx.restore();
      }
      ctx.restore();
    } else if (em.id === 'emote_ez') {
      // Orbiting purple crystal diamonds + diagonal sheen sweep!
      for (let i = 0; i < 3; i++) {
        const a = t * 3.8 + (i * Math.PI * 2) / 3;
        ctx.save();
        ctx.translate(Math.cos(a) * drawW * 0.58, Math.sin(a) * 12 - 14);
        ctx.scale(0.62, 0.62);
        this.drawEmoteGlyph('gem', '#d8b4fe', '#581c87');
        ctx.restore();
      }
    } else if (em.id === 'emote_laugh') {
      // Floating comic "HA!" pops bouncing up left and right!
      ctx.font = '900 10px monospace';
      ctx.textAlign = 'center';
      for (let i = 0; i < 3; i++) {
        const lt = (t * 1.6 + i * 0.34) % 1;
        const hx = (i % 2 === 0 ? -1 : 1) * (18 + lt * 12);
        const hy = -16 - lt * 34;
        ctx.save();
        ctx.globalAlpha = fade * (1 - lt);
        ctx.lineWidth = 3;
        ctx.strokeStyle = '#140e14';
        ctx.strokeText('HA!', hx, hy);
        ctx.fillStyle = '#fb923c';
        ctx.fillText('HA!', hx, hy);
        ctx.restore();
      }
    } else if (em.id === 'emote_nice') {
      // Green twinkling spark stars bursting outward!
      for (let i = 0; i < 4; i++) {
        const a = (i / 4) * Math.PI * 2 + 0.5;
        const dist = 16 + ((t * 36 + i * 8) % 24);
        ctx.save();
        ctx.translate(Math.cos(a) * dist, Math.sin(a) * dist * 0.7 - 14);
        ctx.rotate(t * 4 + i);
        ctx.scale(0.58 + 0.2 * Math.sin(t * 12 + i), 0.58 + 0.2 * Math.sin(t * 12 + i));
        this.drawEmoteGlyph('spark', '#4ade80', '#14532d');
        ctx.restore();
      }
    } else if (em.id === 'emote_rip') {
      // Rising translucent spectral skull spirit ascending into mist!
      const rise = p * 38;
      ctx.save();
      ctx.translate(Math.sin(t * 6) * 5, -drawH * 0.45 - rise);
      ctx.globalAlpha = fade * (0.85 - p * 0.35);
      ctx.scale(1.15, 1.15);
      this.drawEmoteGlyph('skull', '#e2e8f0', '#334155');
      ctx.restore();
    } else {
      // GG! — Twin orbiting golden victory stars
      for (let i = 0; i < 2; i++) {
        const a = t * 4 + i * Math.PI;
        ctx.save();
        ctx.translate(Math.cos(a) * drawW * 0.54, Math.sin(a) * 10 - 20 - p * 10);
        ctx.rotate(t * 5);
        ctx.scale(0.65, 0.65);
        this.drawEmoteGlyph('star', '#fde047', '#92400e');
        ctx.restore();
      }
    }
    ctx.restore();
  }

  drawEmoteGlyph(glyph, fill = '#f59e0b', stroke = '#140e14') {
    const ctx = this.ctx;
    ctx.save();
    ctx.fillStyle = fill;
    ctx.strokeStyle = stroke;
    ctx.lineWidth = 1.8;
    ctx.lineJoin = 'round';
    ctx.lineCap = 'round';
    switch (glyph) {
      case 'star':
        ctx.beginPath();
        for (let i = 0; i < 10; i++) {
          const r = i % 2 === 0 ? 8 : 3.6;
          const a = (i / 10) * Math.PI * 2 - Math.PI / 2;
          if (i === 0) ctx.moveTo(Math.cos(a) * r, Math.sin(a) * r);
          else ctx.lineTo(Math.cos(a) * r, Math.sin(a) * r);
        }
        ctx.closePath(); ctx.fill(); ctx.stroke();
        break;
      case 'sword':
        ctx.strokeStyle = '#140e14'; ctx.lineWidth = 3.2;
        ctx.beginPath(); ctx.moveTo(-6, 6); ctx.lineTo(6, -6); ctx.stroke();
        ctx.strokeStyle = fill; ctx.lineWidth = 1.8;
        ctx.beginPath(); ctx.moveTo(-6, 6); ctx.lineTo(6, -6); ctx.stroke();
        ctx.strokeStyle = stroke; ctx.lineWidth = 2;
        ctx.beginPath(); ctx.moveTo(-5, 1); ctx.lineTo(-1, 5); ctx.stroke();
        break;
      case 'shield':
        ctx.beginPath();
        ctx.moveTo(0, -8); ctx.lineTo(6.5, -5); ctx.lineTo(6.5, 0.5);
        ctx.quadraticCurveTo(6.5, 5.5, 0, 8);
        ctx.quadraticCurveTo(-6.5, 5.5, -6.5, 0.5);
        ctx.lineTo(-6.5, -5); ctx.closePath();
        ctx.fill(); ctx.stroke();
        break;
      case 'spark':
        ctx.beginPath();
        for (let i = 0; i < 8; i++) {
          const r = i % 2 === 0 ? 8 : 2.6;
          const a = (i / 8) * Math.PI * 2;
          if (i === 0) ctx.moveTo(Math.cos(a) * r, Math.sin(a) * r);
          else ctx.lineTo(Math.cos(a) * r, Math.sin(a) * r);
        }
        ctx.closePath(); ctx.fill(); ctx.stroke();
        break;
      case 'crown':
        ctx.beginPath();
        ctx.moveTo(-7, 5); ctx.lineTo(-8, -4); ctx.lineTo(-3.5, 0);
        ctx.lineTo(0, -6.5); ctx.lineTo(3.5, 0); ctx.lineTo(8, -4); ctx.lineTo(7, 5);
        ctx.closePath(); ctx.fill(); ctx.stroke();
        break;
      case 'grin':
        ctx.beginPath(); ctx.arc(0, 0, 7.2, 0, Math.PI * 2); ctx.fill(); ctx.stroke();
        ctx.fillStyle = '#140e14';
        ctx.beginPath(); ctx.arc(-2.5, -2, 1.1, 0, Math.PI * 2); ctx.arc(2.5, -2, 1.1, 0, Math.PI * 2); ctx.fill();
        ctx.beginPath(); ctx.arc(0, 0.5, 4, 0.15, Math.PI - 0.15); ctx.stroke();
        break;
      case 'burst':
        ctx.beginPath();
        for (let i = 0; i < 12; i++) {
          const r = i % 2 === 0 ? 8.5 : 3.8;
          const a = (i / 12) * Math.PI * 2;
          if (i === 0) ctx.moveTo(Math.cos(a) * r, Math.sin(a) * r);
          else ctx.lineTo(Math.cos(a) * r, Math.sin(a) * r);
        }
        ctx.closePath(); ctx.fill(); ctx.stroke();
        break;
      case 'gem':
        ctx.beginPath();
        ctx.moveTo(0, -7.5); ctx.lineTo(6.5, -1.5); ctx.lineTo(0, 7.5); ctx.lineTo(-6.5, -1.5);
        ctx.closePath(); ctx.fill(); ctx.stroke();
        ctx.strokeStyle = '#fff'; ctx.lineWidth = 1.2;
        ctx.beginPath(); ctx.moveTo(-4, -1.5); ctx.lineTo(4, -1.5); ctx.stroke();
        break;
      case 'ice':
        ctx.strokeStyle = stroke; ctx.lineWidth = 3;
        ctx.beginPath();
        ctx.moveTo(0, -7.5); ctx.lineTo(0, 7.5); ctx.moveTo(-7.5, 0); ctx.lineTo(7.5, 0);
        ctx.moveTo(-5, -5); ctx.lineTo(5, 5); ctx.moveTo(5, -5); ctx.lineTo(-5, 5);
        ctx.stroke();
        ctx.strokeStyle = fill; ctx.lineWidth = 1.6;
        ctx.beginPath();
        ctx.moveTo(0, -7.5); ctx.lineTo(0, 7.5); ctx.moveTo(-7.5, 0); ctx.lineTo(7.5, 0);
        ctx.moveTo(-5, -5); ctx.lineTo(5, 5); ctx.moveTo(5, -5); ctx.lineTo(-5, 5);
        ctx.stroke();
        break;
      case 'skull':
        ctx.beginPath(); ctx.arc(0, -1.5, 5.8, 0, Math.PI * 2); ctx.fill(); ctx.stroke();
        ctx.fillRect(-3.6, 2, 7.2, 4.5); ctx.strokeRect(-3.6, 2, 7.2, 4.5);
        ctx.fillStyle = '#140e14';
        ctx.beginPath(); ctx.arc(-2.1, -1.5, 1.5, 0, Math.PI * 2); ctx.arc(2.1, -1.5, 1.5, 0, Math.PI * 2); ctx.fill();
        break;
    }
    ctx.restore();
  }

  triggerBeam(col, color = '#fde047') {
    const pt = this.cellCenter(col, 1);
    this.beamX = pt.x;
    this.beamColor = color;
    this.beamTimer = 0.85;
  }

  spawnBurst(x, y, color, count = 10, speed = 80) {
    for (let i = 0; i < count; i++) {
      const a = Math.random() * Math.PI * 2;
      const v = speed * (0.35 + Math.random() * 0.75);
      this.particles.push({
        x, y,
        vx: Math.cos(a) * v,
        vy: Math.sin(a) * v - 26,
        life: 0.35 + Math.random() * 0.25,
        maxLife: 0.6,
        color,
        s: Math.random() > 0.4 ? 4 : 6,
      });
    }
  }

  addPopup(col, row, text, color = '#2a2026', big = false) {
    if (!this.popupsEnabled) return;
    const pt = this.cellCenter(col, row);
    this.popups.push({
      x: pt.x + (Math.random() * 14 - 7),
      y: pt.y - 28,
      vy: -38,
      text,
      color,
      big,
      life: 0.85,
    });
  }

  addArrowVolley(fromCol, fromRow) {
    const a = this.cellCenter(fromCol, fromRow);
    for (let i = -2; i <= 2; i++) {
      this.arrowVolleys.push({ x: a.x, y: a.y + i * 7, vx: 300, vy: i * 14, life: 0.42 });
    }
  }

  _initBackdrops() {
    initSharedBackdrops();
  }

  drawEmberGlow(x, y, radius = 10, seed = 0, intensity = 1.0) {
    // Cinema-grade multi-layered roaring flame: curled smoke + radial heat bloom + 5 fluid Bezier tongues + incandescent core + cascading embers!
    const ctx = this.ctx;
    const t = this.time;
    const pulse = 0.72 + 0.28 * Math.sin(t * 11 + seed * 1.9);
    const flicker = 0.85 + 0.15 * Math.sin(t * 23 + seed * 3.1);
    const r = radius * (0.94 + 0.14 * pulse) * intensity;
    const sway1 = Math.sin(t * 9.5 + seed * 1.7) * (r * 0.34);
    const sway2 = Math.sin(t * 13.2 + seed * 2.9 + 1.4) * (r * 0.28);
    const sway3 = Math.cos(t * 10.8 + seed * 0.9) * (r * 0.24);

    // 1. Subtle rising dark-warm smoke puffs behind flame
    ctx.save();
    for (let i = 0; i < 2; i++) {
      const sp = (t * 0.75 + seed * 0.4 + i * 0.5) % 1;
      const smx = x + Math.sin(sp * 5 + seed + i * 2) * r * 0.55;
      const smy = y - r * (0.9 + sp * 2.2);
      ctx.globalAlpha = (1 - sp) * 0.26;
      ctx.fillStyle = '#241410';
      ctx.beginPath();
      ctx.arc(smx, smy, r * (0.35 + sp * 0.48), 0, Math.PI * 2);
      ctx.fill();
    }
    ctx.restore();

    // 2. Additive radial firelight bloom & layered fluid flame tongues
    ctx.save();
    ctx.globalCompositeOperation = 'lighter';
    const halo = ctx.createRadialGradient(x, y - r * 0.35, 1, x, y - r * 0.35, r * 2.45);
    halo.addColorStop(0, `rgba(255, 245, 190, ${(0.58 * flicker).toFixed(2)})`);
    halo.addColorStop(0.32, `rgba(255, 150, 35, ${(0.42 * pulse).toFixed(2)})`);
    halo.addColorStop(0.68, `rgba(220, 48, 12, ${(0.22 * pulse).toFixed(2)})`);
    halo.addColorStop(1, 'rgba(180, 20, 0, 0)');
    ctx.fillStyle = halo;
    ctx.beginPath();
    ctx.arc(x, y - r * 0.35, r * 2.45, 0, Math.PI * 2);
    ctx.fill();

    const drawTongue = (ox, bw, h, sw, gradCols) => {
      const fg = ctx.createLinearGradient(x + ox, y + r * 0.25, x + ox + sw, y - h);
      fg.addColorStop(0, gradCols[0]);
      fg.addColorStop(0.45, gradCols[1]);
      fg.addColorStop(1, gradCols[2]);
      ctx.fillStyle = fg;
      ctx.beginPath();
      ctx.moveTo(x + ox - bw, y + r * 0.22);
      ctx.bezierCurveTo(
        x + ox - bw * 1.15, y - h * 0.35,
        x + ox - bw * 0.25 + sw * 0.55, y - h * 0.72,
        x + ox + sw, y - h
      );
      ctx.bezierCurveTo(
        x + ox + bw * 0.35 + sw * 0.45, y - h * 0.68,
        x + ox + bw * 1.15, y - h * 0.32,
        x + ox + bw, y + r * 0.22
      );
      ctx.closePath();
      ctx.fill();
    };

    // Outer crimson roaring body
    drawTongue(0, r * 0.88, r * (2.05 + pulse * 0.5), sway1, [
      'rgba(210, 38, 10, 0.85)', 'rgba(249, 100, 18, 0.78)', 'rgba(251, 146, 60, 0)',
    ]);
    // Left licking flame tongue
    drawTongue(-r * 0.38, r * 0.52, r * (1.45 + flicker * 0.42), sway2 - r * 0.28, [
      'rgba(234, 62, 12, 0.82)', 'rgba(251, 146, 60, 0.72)', 'rgba(253, 224, 71, 0)',
    ]);
    // Right licking flame tongue
    drawTongue(r * 0.38, r * 0.5, r * (1.4 + pulse * 0.44), sway3 + r * 0.28, [
      'rgba(234, 62, 12, 0.82)', 'rgba(251, 146, 60, 0.72)', 'rgba(253, 224, 71, 0)',
    ]);
    // Bright amber-gold main flame core
    drawTongue(0, r * 0.54, r * (1.58 + flicker * 0.32), sway2 * 0.65, [
      'rgba(255, 195, 45, 0.92)', 'rgba(254, 240, 138, 0.86)', 'rgba(255, 180, 40, 0)',
    ]);
    // Incandescent white-hot inner flame heart
    drawTongue(0, r * 0.28, r * (0.95 + pulse * 0.22), sway1 * 0.3, [
      'rgba(255, 255, 240, 0.98)', 'rgba(255, 248, 195, 0.88)', 'rgba(253, 224, 71, 0)',
    ]);

    // 3. Cascading upward embers with velocity glow streaks
    const emberCount = Math.max(4, Math.min(7, Math.round(r * 0.42)));
    for (let i = 0; i < emberCount; i++) {
      const ep = (t * (1.4 + (i % 3) * 0.35) + seed * 0.7 + i * (1 / emberCount)) % 1;
      const ex = x + Math.sin(seed * 2.1 + i * 2.7 + t * 7.5) * r * (0.65 + ep * 0.55);
      const ey = y - ep * r * 3.4;
      const sz = (1 - ep * 0.55) * (i % 2 === 0 ? 2.1 : 1.5);
      ctx.globalAlpha = (1 - ep) * 0.95;
      ctx.strokeStyle = i % 2 === 0 ? '#fbbf24' : '#f97316';
      ctx.lineWidth = sz;
      ctx.beginPath();
      ctx.moveTo(ex, ey);
      ctx.lineTo(ex - sway1 * 0.14, ey + sz * 2.4);
      ctx.stroke();
      ctx.fillStyle = '#fffde6';
      ctx.beginPath();
      ctx.arc(ex, ey, sz * 0.55, 0, Math.PI * 2);
      ctx.fill();
    }
    ctx.restore();
  }

  addFireExplosion(col, row, radius = 44) {
    const pt = this.cellCenter(col, row);
    this.fireBlasts.push({
      x: pt.x, y: pt.y - 20, radius,
      life: 0.62, maxLife: 0.62,
      seed: Math.random() * 12,
    });
    if (this.fireBlasts.length > 10) this.fireBlasts.shift();
    this.spawnBurst(pt.x, pt.y - 20, '#fbbf24', 12, 115);
    this.spawnBurst(pt.x, pt.y - 20, '#ef4444', 10, 88);
  }

  drawPixelFlame(x, y, scale = 1.0, seed = 0) {
    this.drawEmberGlow(x, y - 4, Math.max(5, Math.round(5.5 * scale)), seed);
  }

  addSlash(col, row, color = '#fff2b2') {
    const pt = this.cellCenter(col, row);
    this.slashes.push({ x: pt.x, y: pt.y - 4, color, life: 0.2 });
  }

  addClash(col, row, color = '#fde68a') {
    const pt = this.cellCenter(col, row);
    this.clashes.push({ x: pt.x, y: pt.y - 8, color, life: 0.28, maxLife: 0.28 });
    if (this.clashes.length > 12) this.clashes.shift();
    this.spawnBurst(pt.x, pt.y - 8, '#fff7cc', 9, 125);
    this.spawnBurst(pt.x, pt.y - 8, '#fb923c', 6, 95);
  }

  addLightning(fromCol, fromRow, toCol, toRow, color = '#c084fc') {
    const a = this.cellCenter(fromCol, fromRow);
    const b = this.cellCenter(toCol, toRow);
    const pts = [{ x: a.x, y: a.y - 48 }];
    const steps = 6;
    for (let i = 1; i < steps; i++) {
      const t = i / steps;
      pts.push({
        x: a.x + (b.x - a.x) * t + (Math.random() - 0.5) * 28,
        y: (a.y - 48) + (b.y - (a.y - 48)) * t + (Math.random() - 0.5) * 18,
      });
    }
    pts.push({ x: b.x, y: b.y });
    this.lightnings.push({ pts, color, life: 0.34, maxLife: 0.34 });
  }

  addPillar(col, row, color = '#ef4444') {
    const pt = this.cellCenter(col, row);
    this.pillars.push({ x: pt.x, y: pt.y, color, life: 0.48, maxLife: 0.48 });
  }

  addCrescent(col, row, color = '#7dd3fc') {
    const pt = this.cellCenter(col, row);
    this.crescents.push({ x: pt.x, y: pt.y - 6, color, life: 0.36, maxLife: 0.36 });
  }

  addFirePatch(col, row, dur = 3.2) {
    const pt = this.cellCenter(col, row);
    this.firePatches.push({
      x: pt.x + (Math.random() - 0.5) * 16,
      y: pt.y - 18 + (Math.random() - 0.5) * 8,
      life: dur, maxLife: dur,
      seed: Math.random() * 10,
    });
    if (this.firePatches.length > 18) this.firePatches.shift();
  }

  addLaser(fromCol, fromRow, toCol, toRow, color = '#ef4444') {
    const a = this.cellCenter(fromCol, fromRow);
    const b = this.cellCenter(toCol, toRow);
    this.lasers.push({ x1: a.x, y1: a.y - 8, x2: b.x, y2: b.y - 8, color, life: 0.28, maxLife: 0.28 });
  }

  addGem(col, row) {
    const pt = this.cellCenter(col, row);
    const colors = ['#38bdf8', '#4ade80', '#f43f5e', '#facc15'];
    this.gems.push({
      x: pt.x + (Math.random() - 0.5) * 18,
      y: pt.y + 8,
      vy: -55,
      groundY: pt.y + 10 + Math.random() * 6,
      color: colors[Math.floor(Math.random() * colors.length)],
      life: 5.5,
    });
    if (this.gems.length > 22) this.gems.shift();
  }

  triggerShake(amount = 6) {
    if (!this.shakeEnabled) return;
    this.shake = Math.max(this.shake, amount);
  }

  update(dt) {
    this.time += dt;
    if (this.shake > 0) this.shake = Math.max(0, this.shake - dt * 28);
    if (this.beamTimer > 0) this.beamTimer = Math.max(0, this.beamTimer - dt);

    for (const mt of this.motes) {
      mt.x += mt.vx * dt;
      mt.y += mt.vy * dt;
      if (mt.y > 0.95 || mt.x < 0) {
        mt.x = 0.2 + Math.random() * 0.85;
        mt.y = 0.05 + Math.random() * 0.25;
      }
    }

    this.particles = this.particles.filter((p) => {
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.vy += 120 * dt;
      p.life -= dt;
      return p.life > 0;
    });
    this.popups = this.popups.filter((p) => {
      p.y += p.vy * dt;
      p.vy *= 0.92;
      p.life -= dt;
      return p.life > 0;
    });
    this.slashes = this.slashes.filter((s) => {
      s.life -= dt;
      return s.life > 0;
    });
    this.clashes = this.clashes.filter((c) => { c.life -= dt; return c.life > 0; });
    this.lightnings = this.lightnings.filter((l) => { l.life -= dt; return l.life > 0; });
    this.pillars = this.pillars.filter((p) => { p.life -= dt; return p.life > 0; });
    this.crescents = this.crescents.filter((c) => { c.life -= dt; c.x += 120 * dt; return c.life > 0; });
    this.firePatches = this.firePatches.filter((f) => { f.life -= dt; return f.life > 0; });
    this.fireBlasts = this.fireBlasts.filter((b) => { b.life -= dt; return b.life > 0; });
    this.arrowVolleys = this.arrowVolleys.filter((a) => {
      a.life -= dt;
      a.x += a.vx * dt;
      a.y += a.vy * dt;
      return a.life > 0;
    });
    this.lasers = this.lasers.filter((l) => { l.life -= dt; return l.life > 0; });
    this.gems = this.gems.filter((g) => {
      g.life -= dt;
      if (g.y < g.groundY || g.vy < 0) {
        g.y += g.vy * dt;
        g.vy += 190 * dt;
        if (g.y > g.groundY) { g.y = g.groundY; g.vy = 0; }
      }
      return g.life > 0;
    });
    this.rings = this.rings.filter((r) => { r.life -= dt; return r.life > 0; });
    this.emotes = this.emotes.filter((em) => { em.life -= dt; return em.life > 0; });
  }

  drawPixelTree(x, baseY, s, foliageDark, foliageMid, foliageLight, trunk) {
    const ctx = this.ctx;
    const drawDisc = (cx, cy, r, col) => {
      ctx.fillStyle = col;
      ctx.fillRect(Math.round(cx - r), Math.round(cy - r * 0.65), Math.round(r * 2), Math.round(r * 1.3));
      ctx.fillRect(Math.round(cx - r * 0.72), Math.round(cy - r), Math.round(r * 1.44), Math.round(r * 2));
    };
    const px = Math.round(x + 18 * s);
    // Textured bark trunk with dark outline
    ctx.fillStyle = '#1d1518';
    ctx.fillRect(px - 6 * s, baseY - 26 * s, 12 * s, 28 * s);
    ctx.fillStyle = trunk;
    ctx.fillRect(px - 4 * s, baseY - 25 * s, 8 * s, 26 * s);
    ctx.fillStyle = '#8d6448';
    ctx.fillRect(px - 2 * s, baseY - 24 * s, 3 * s, 24 * s);
    // Multi-layered rounded pixel-art foliage canopy with crisp dark ink outline!
    drawDisc(px, baseY - 40 * s, 19 * s, '#1d2d22');
    drawDisc(px - 10 * s, baseY - 34 * s, 12 * s, '#1d2d22');
    drawDisc(px + 10 * s, baseY - 34 * s, 12 * s, '#1d2d22');

    drawDisc(px, baseY - 40 * s, 17 * s, foliageDark);
    drawDisc(px - 10 * s, baseY - 34 * s, 10 * s, foliageDark);
    drawDisc(px + 10 * s, baseY - 34 * s, 10 * s, foliageDark);

    drawDisc(px - 1 * s, baseY - 43 * s, 14 * s, foliageMid);
    drawDisc(px - 9 * s, baseY - 36 * s, 8 * s, foliageMid);
    drawDisc(px + 8 * s, baseY - 36 * s, 8 * s, foliageMid);

    drawDisc(px - 4 * s, baseY - 47 * s, 8 * s, foliageLight);
    drawDisc(px + 5 * s, baseY - 41 * s, 5 * s, foliageLight);
  }

  drawPixelPine(px, baseY, h, cDark, cMid, cTop) {
    const ctx = this.ctx;
    const tiers = [
      [0.36, 0.96, 1.0],
      [0.24, 0.72, 0.76],
      [0.12, 0.48, 0.52],
    ];
    // Trunk
    ctx.fillStyle = '#3c291f';
    ctx.fillRect(Math.round(px - 3), Math.round(baseY - 8), 6, 10);
    // Stepped crisp pixel tiers (matches pixel sprites — NO smooth vector cone!)
    for (const [topR, botR, wMult] of tiers) {
      const y0 = Math.round(baseY - h * (1 - topR));
      const y1 = Math.round(baseY - h * (1 - botR));
      const rows = Math.max(2, Math.round((y1 - y0) / 4));
      for (let i = 0; i < rows; i++) {
        const hw = Math.round((4 + (i / rows) * 18) * wMult);
        const ry = y0 + i * 4;
        ctx.fillStyle = '#18241d';
        ctx.fillRect(Math.round(px - hw - 1), ry, hw * 2 + 2, 5);
        ctx.fillStyle = i < 2 ? cTop : i < rows - 2 ? cMid : cDark;
        ctx.fillRect(Math.round(px - hw), ry, hw * 2, 4);
      }
    }
  }

  drawBackdrop(biomeId = 'ashen_sanctum') {
    const ctx = this.ctx;
    const w = this.width;
    const h = this.height;
    const m = this.getBoardMetrics();
    const isFrost = biomeId === 'frostveil_citadel';
    const isCave = biomeId === 'deep_cavern';
    const isCanyon = biomeId === 'redrock_canyon';

    const bgImg = this.bgImages[biomeId] || sharedBgImages[biomeId];
    if (bgImg && bgImg.complete && bgImg.naturalWidth > 0) {
      // Studio pixel-art battlefield backdrop (cover-scaled cleanly with zero stretching!)
      const iw = bgImg.naturalWidth || w;
      const ih = bgImg.naturalHeight || h;
      const scale = Math.max(w / iw, h / ih);
      const dw = iw * scale;
      const dh = ih * scale;
      ctx.imageSmoothingEnabled = true;
      ctx.imageSmoothingQuality = 'high';
      ctx.drawImage(bgImg, Math.round((w - dw) / 2), Math.round((h - dh) / 2), Math.round(dw), Math.round(dh));
      ctx.imageSmoothingEnabled = false;
      // Subtle atmospheric ground shading so sprites pop cleanly off the clearing
      const grad = ctx.createLinearGradient(0, 0, 0, h);
      grad.addColorStop(0, isFrost ? 'rgba(18, 30, 48, 0.22)' : 'rgba(20, 32, 18, 0.14)');
      grad.addColorStop(0.45, 'rgba(0,0,0,0)');
      grad.addColorStop(1, isFrost ? 'rgba(18, 32, 50, 0.34)' : 'rgba(24, 34, 18, 0.26)');
      ctx.fillStyle = grad;
      ctx.fillRect(0, 0, w, h);
      // Subtle dashed lane divider between allies and enemies
      const divX = Math.round(m.wallW + m.cellW * 3);
      ctx.fillStyle = isFrost ? 'rgba(220, 240, 255, 0.24)' : 'rgba(255, 248, 220, 0.24)';
      for (let y = m.laneTop + 8; y < m.laneBot - 8; y += 16) {
        ctx.fillRect(divX - 1, y, 2, 7);
      }
      return;
    }

    if (isCave) {
      // Echoing subterranean cavern with stalactites & glowing floor pool
      ctx.fillStyle = '#1b1824';
      ctx.fillRect(0, 0, w, m.laneTop + 6);
      // Slate rock wall arches + flickering cyan dungeon sconces (Shot #2!)
      ctx.fillStyle = '#2d293a';
      for (let x = 0; x < w; x += 64) {
        ctx.fillRect(x + 8, 0, 44, m.laneTop - 10);
        ctx.fillStyle = '#3c374f';
        ctx.fillRect(x + 14, 0, 14, m.laneTop - 14);
        ctx.fillStyle = '#2d293a';
      }
      // Wall sconces with flickering cyan glow
      for (const sx of [Math.round(w * 0.14), Math.round(w * 0.5), Math.round(w * 0.86)]) {
        const gPulse = 0.22 + 0.12 * Math.sin(this.time * 7 + sx);
        ctx.fillStyle = `rgba(96, 210, 255, ${gPulse.toFixed(2)})`;
        ctx.beginPath();
        ctx.arc(sx, m.laneTop - 22, 18, 0, Math.PI * 2);
        ctx.fill();
        ctx.fillStyle = '#55b9e8';
        ctx.fillRect(sx - 2, m.laneTop - 26, 4, 8);
        ctx.fillStyle = '#e0f7ff';
        ctx.fillRect(sx - 1, m.laneTop - 25, 2, 4);
      }
      // Stalactites hanging from ceiling
      for (let x = 12; x < w; x += 48) {
        const sh = 24 + ((x * 13) % 36);
        ctx.fillStyle = '#423c52';
        ctx.fillRect(x, 0, 18, Math.round(sh * 0.6));
        ctx.fillRect(x + 4, Math.round(sh * 0.6), 10, Math.round(sh * 0.4));
        ctx.fillRect(x + 7, sh, 4, 8);
      }
      // Cavern stone floor
      ctx.fillStyle = '#3d3a4f';
      ctx.fillRect(0, m.laneTop, w, h - m.laneTop);
      ctx.fillStyle = '#4d4963';
      ctx.fillRect(0, m.laneTop + 12, w, m.gridH * 0.65);
      // Ambient stone ring glow
      ctx.fillStyle = 'rgba(246, 207, 94, 0.14)';
      ctx.beginPath();
      ctx.ellipse(w * 0.52, m.laneTop + m.gridH * 0.52, w * 0.34, m.gridH * 0.42, 0, 0, Math.PI * 2);
      ctx.fill();
      ctx.fillStyle = '#282536';
      ctx.fillRect(0, m.laneBot, w, h - m.laneBot);
    } else if (isCanyon) {
      // Warm terracotta Redrock Canyon with sandstone mesas & fossil ribs
      ctx.fillStyle = '#d9b58f';
      ctx.fillRect(0, 0, w, m.laneTop);
      ctx.fillStyle = '#e8cba8';
      ctx.fillRect(0, Math.round(m.laneTop * 0.56), w, m.laneTop);
      // Layered redrock mesas
      const mesas = [[0.0, 96, 0.18], [0.16, 68, 0.14], [0.58, 86, 0.17], [0.74, 102, 0.28]];
      for (const [mx, mh, mw] of mesas) {
        ctx.fillStyle = '#9e5c3f';
        ctx.fillRect(Math.round(mx * w), Math.round(m.laneTop - mh), Math.round(mw * w), mh + 4);
        ctx.fillStyle = '#bd734f';
        ctx.fillRect(Math.round(mx * w + 8), Math.round(m.laneTop - mh), Math.round(mw * w * 0.48), mh);
        ctx.fillStyle = '#75412b';
        ctx.fillRect(Math.round(mx * w), Math.round(m.laneTop - mh), Math.round(mw * w), 6);
      }
      // Ancient fossil ribs silhouette
      ctx.fillStyle = '#f0e6d2';
      for (let i = 0; i < 4; i++) {
        const fx = Math.round(w * 0.28 + i * 16);
        ctx.fillRect(fx, m.laneTop - 18 - (i % 2) * 4, 5, 22);
      }
      // Dusty desert sand arena floor
      ctx.fillStyle = '#cfab78';
      ctx.fillRect(0, m.laneTop, w, h - m.laneTop);
      ctx.fillStyle = '#bfa06e';
      ctx.fillRect(0, m.laneTop + m.gridH * 0.55, w, m.gridH * 0.2);
      ctx.fillStyle = '#8f6942';
      ctx.fillRect(0, m.laneBot, w, h - m.laneBot);
      for (let i = 0; i < 16; i++) {
        ctx.fillStyle = '#9e7447';
        ctx.fillRect(((i * 67) % Math.max(40, w - 20)) + 10, m.laneTop + 14 + ((i * 31) % Math.max(20, Math.round(m.gridH - 22))), 10, 4);
      }
    } else if (isFrost) {
      // Crisp daylight icy canyon / snowy ridge
      ctx.fillStyle = '#92b8d4';
      ctx.fillRect(0, 0, w, m.laneTop);
      ctx.fillStyle = '#b4d3e8';
      ctx.fillRect(0, Math.round(m.laneTop * 0.52), w, m.laneTop);

      // Pale winter sun
      const sx = Math.round(w * 0.62);
      const sy = Math.round(m.laneTop - 16);
      ctx.fillStyle = '#e8f4fa';
      ctx.fillRect(sx - 44, sy - 44, 88, 60);
      ctx.fillStyle = '#ffffff';
      ctx.fillRect(sx - 34, sy - 34, 68, 50);

      // Rocky icy mesa pillars
      const cliffs = [
        [w * 0.04, 84, 58], [w * 0.16, 62, 46], [w * 0.72, 92, 62], [w * 0.85, 74, 52],
      ];
      for (const [cx, ch, cw] of cliffs) {
        ctx.fillStyle = '#53677d';
        ctx.fillRect(Math.round(cx), Math.round(m.laneTop - ch), Math.round(cw), Math.round(ch + 4));
        ctx.fillStyle = '#6f87a1';
        ctx.fillRect(Math.round(cx + 6), Math.round(m.laneTop - ch), Math.round(cw * 0.45), Math.round(ch));
        ctx.fillStyle = '#d8ebf5';
        ctx.fillRect(Math.round(cx), Math.round(m.laneTop - ch), Math.round(cw), 8);
      }

      // Crisp stepped snow-dusted pixel pines (NO smooth vector cones!)
      for (let px = 22; px < w - 12; px += 46) {
        this.drawPixelPine(px, m.laneTop + 4, 52 + ((px * 7) % 18), '#28454d', '#3e6a73', '#e6f2f7');
      }
      ctx.fillStyle = '#c4dae8';
      ctx.fillRect(0, m.laneTop, w, h - m.laneTop);
      ctx.fillStyle = '#a6c2d6';
      ctx.fillRect(0, m.laneTop + m.gridH * 0.45, w, m.gridH * 0.22);
      ctx.fillStyle = '#5e7991';
      ctx.fillRect(0, m.laneBot, w, h - m.laneBot);
    } else {
      // Bright, cozy, sunlit meadow glade!
      ctx.fillStyle = '#9fd0ee';
      ctx.fillRect(0, 0, w, m.laneTop);

      // Warm golden rising sun disc peeking above clouds
      const sx = Math.round(w * 0.52);
      const sy = Math.round(m.laneTop - 16);
      ctx.fillStyle = '#f2c86b';
      ctx.beginPath();
      ctx.arc(sx, sy, 66, Math.PI, 0);
      ctx.fill();
      ctx.fillStyle = '#fff0b2';
      ctx.beginPath();
      ctx.arc(sx, sy, 56, Math.PI, 0);
      ctx.fill();

      // Fluffy stepped pixel clouds
      ctx.fillStyle = '#f8f9fa';
      const cloudBlocks = [
        [0.02, 0.30, 0.28, 0.22], [0.22, 0.26, 0.24, 0.26], [0.38, 0.22, 0.26, 0.30],
        [0.58, 0.26, 0.24, 0.26], [0.76, 0.30, 0.28, 0.22],
      ];
      for (const [bx, by, bw, bh] of cloudBlocks) {
        ctx.fillRect(Math.round(bx * w), Math.round(by * h), Math.round(bw * w), Math.round(bh * h));
      }

      // Far leafy hedge horizon
      ctx.fillStyle = '#5a8249';
      for (let x = 0; x < w; x += 26) {
        const hh = 14 + ((x * 7) % 12);
        ctx.fillRect(x, m.laneTop - hh, 28, hh + 6);
      }

      // Stepped pixel evergreen forest along meadow horizon (cohesive pixel art!)
      for (let px = 22; px < w - 12; px += 42) {
        this.drawPixelPine(px, m.laneTop + 5, 48 + ((px * 11) % 18), '#23422f', '#356643', '#568d57');
      }
      // Left & right framing rounded pixel oak trees
      const ts = Math.max(1.5, Math.min(2.2, h / 138));
      this.drawPixelTree(Math.round(w * -0.01), m.laneTop + 8, ts, '#315838', '#4f8248', '#7cb060', '#5e402f');
      this.drawPixelTree(Math.round(w * 0.80), m.laneTop + 8, ts, '#315838', '#4f8248', '#7cb060', '#5e402f');

      // Lush dappled pixel meadow grass + pebble-bordered dirt road
      ctx.fillStyle = '#7ea65e';
      ctx.fillRect(0, m.laneTop, w, h - m.laneTop);
      for (let gy = m.laneTop + 6; gy < m.laneBot - 4; gy += 16) {
        for (let gx = (gy % 32 === 0 ? 10 : 26); gx < w - 8; gx += 38) {
          ctx.fillStyle = '#6c924f';
          ctx.fillRect(gx, gy, 8, 3);
          ctx.fillStyle = '#95ba72';
          ctx.fillRect(gx + 16, gy + 6, 4, 2);
        }
      }
      const roadY = Math.round(m.laneTop + m.gridH * 0.34);
      const roadH = Math.round(m.gridH * 0.34);
      ctx.fillStyle = '#a08758';
      ctx.fillRect(0, roadY - 2, w, roadH + 4);
      ctx.fillStyle = '#c8b07b';
      ctx.fillRect(0, roadY, w, roadH);
      for (let rx = 8; rx < w; rx += 26) {
        ctx.fillStyle = (rx % 52 === 0) ? '#b89f6d' : '#d6c18f';
        ctx.fillRect(rx, roadY + 6 + (rx % Math.max(8, roadH - 12)), 7, 3);
      }

      // Detailed pixel Stone Keep Tower + banner flag on left edge
      const kx = 2;
      const ky = Math.round(m.laneTop + m.gridH * 0.30);
      ctx.fillStyle = '#18131a';
      ctx.fillRect(kx, ky - 24, 24, 42);
      ctx.fillStyle = '#9aa3b0';
      ctx.fillRect(kx + 2, ky - 18, 20, 34);
      ctx.fillStyle = '#cfd5de';
      ctx.fillRect(kx + 2, ky - 18, 10, 34);
      // Crenellations & blue-gold roof cap
      ctx.fillStyle = '#2563eb';
      ctx.fillRect(kx + 1, ky - 26, 6, 9);
      ctx.fillRect(kx + 9, ky - 26, 6, 9);
      ctx.fillRect(kx + 17, ky - 26, 6, 9);
      // Banner pole
      ctx.fillStyle = '#18131a';
      ctx.fillRect(kx + 11, ky - 38, 2, 13);
      ctx.fillStyle = '#e6b84c';
      ctx.fillRect(kx + 13, ky - 37 + Math.round(Math.sin(this.time * 5)), 9, 6);
      // Arched gate
      ctx.fillStyle = '#3b2820';
      ctx.fillRect(kx + 8, ky + 4, 8, 12);
      ctx.fillStyle = '#604030';
      ctx.fillRect(kx + 9, ky + 5, 6, 10);

      // Detailed pixel stone retaining wall + glistening teal river
      ctx.fillStyle = '#181f24';
      ctx.fillRect(0, m.laneBot, w, 10);
      for (let wx = 0; wx < w; wx += 16) {
        ctx.fillStyle = wx % 32 === 0 ? '#687982' : '#53626b';
        ctx.fillRect(wx + 1, m.laneBot + 1, 14, 7);
        ctx.fillStyle = '#8596a0';
        ctx.fillRect(wx + 2, m.laneBot + 2, 10, 2);
      }
      ctx.fillStyle = '#3d9699';
      ctx.fillRect(0, m.laneBot + 10, w, Math.max(8, h - (m.laneBot + 10)));
      ctx.fillStyle = '#7ad5d6';
      for (let rx = 14; rx < w; rx += 56) {
        ctx.fillRect(rx + Math.round(Math.sin(this.time * 2 + rx) * 4), m.laneBot + 13, 18, 2);
      }

      // Scattered meadow mushrooms, pumpkins & wooden Scarecrow landmark (Shots #1 & #3!)
      const scX = Math.round(w * 0.45);
      const scY = Math.round(m.laneTop + 4);
      ctx.fillStyle = '#5c3824';
      ctx.fillRect(scX - 2, scY - 22, 4, 24);
      ctx.fillRect(scX - 11, scY - 15, 22, 3);
      ctx.fillStyle = '#d4a64a';
      ctx.fillRect(scX - 5, scY - 17, 10, 11);
      ctx.fillStyle = '#e8c47a';
      ctx.fillRect(scX - 4, scY - 24, 8, 7);
      ctx.fillStyle = '#4a3628';
      ctx.fillRect(scX - 6, scY - 26, 12, 3);
      ctx.fillRect(scX - 4, scY - 30, 8, 4);
      // Orange pumpkins
      for (const px of [Math.round(w * 0.25), Math.round(w * 0.30)]) {
        ctx.fillStyle = '#e86820';
        ctx.fillRect(px, scY - 4, 9, 7);
        ctx.fillStyle = '#f89438';
        ctx.fillRect(px + 2, scY - 3, 5, 5);
        ctx.fillStyle = '#3a6e34';
        ctx.fillRect(px + 4, scY - 6, 2, 2);
      }
      ctx.fillStyle = '#d94646';
      for (const [mx, my] of [[0.28, 0.14], [0.64, 0.16], [0.46, 0.86]]) {
        ctx.fillRect(Math.round(w * mx), Math.round(m.laneTop + m.gridH * my), 6, 4);
        ctx.fillStyle = '#f8f0d8';
        ctx.fillRect(Math.round(w * mx + 2), Math.round(m.laneTop + m.gridH * my + 4), 2, 3);
        ctx.fillStyle = '#d94646';
      }
    }

    // Subtle ground lane shadows dividing ally vs enemy area
    const divX = Math.round(m.wallW + m.cellW * 3);
    ctx.fillStyle = isFrost ? 'rgba(32, 48, 68, 0.16)' : 'rgba(42, 62, 34, 0.18)';
    for (let y = m.laneTop + 8; y < m.laneBot - 8; y += 14) {
      ctx.fillRect(divX - 1, y, 2, 7);
    }
  }

  drawDeployPads(selectedUnit, absorbMode) {
    const ctx = this.ctx;
    const m = this.getBoardMetrics();
    // Clean open meadow — NO checkerboard boxes! Only highlight selected unit / absorb targets.
    if (!selectedUnit && !absorbMode) return;
    for (let r = 0; r < 3; r++) {
      for (let c = 0; c < 3; c++) {
        const isSel = selectedUnit && selectedUnit.row === r && selectedUnit.col === c;
        if (!isSel && !absorbMode) continue;
        const x = m.wallW + c * m.cellW + 6;
        const y = m.laneTop + r * m.cellH + 6;
        const pw = m.cellW - 12;
        const ph = m.cellH - 12;
        ctx.fillStyle = isSel ? 'rgba(246, 207, 94, 0.22)' : 'rgba(217, 70, 70, 0.12)';
        ctx.fillRect(Math.round(x), Math.round(y), Math.round(pw), Math.round(ph));
        ctx.strokeStyle = isSel ? '#f6cf5e' : 'rgba(217, 70, 70, 0.55)';
        ctx.lineWidth = isSel ? 2.5 : 1.5;
        ctx.strokeRect(Math.round(x), Math.round(y), Math.round(pw), Math.round(ph));
      }
    }
  }

  drawSpriteEntity(opts) {
    const {
      spriteId, cx, cy, scale = 3.2, flipX = false, flash = false,
      bobPhase = 0, hpPct = 1, energyPct = null, shield = 0,
      stars = 0, locked = false, evolveReady = false,
      burn = false, poison = 0, isEnemy = false, focused = false,
      label = null, labelColor = '#2a2026', isBoss = false, advanced = false,
      selected = false, evolved = false, customColors = null, customCrest = null,
      emote = null,
    } = opts;
    const ctx = this.ctx;
    const emotePose = this.getEmotePose(emote);
    const eDx = emotePose ? emotePose.dx : 0;
    const eDy = emotePose ? emotePose.dy : 0;
    const drawCx = cx + eDx;
    const drawCy = cy + eDy;
    // True 1px pixel-art silhouette rim outline (no ugly solid rectangle behind sprites!)
    const rimCol = evolveReady
      ? '#f6cf5e'
      : selected
        ? '#fff2b2'
        : evolved
          ? '#f0be48'
          : advanced
            ? '#55b9e8'
            : shield > 0
              ? '#55b9e8'
              : focused
                ? '#ff6b6b'
                : (!isEnemy ? '#fffaf0' : null);
    const sp = getSprite(spriteId, { flipX, flash, outline: rimCol });
    const drawW = Math.round(sp.width * scale);
    const drawH = Math.round(sp.height * scale);
    const bob = Math.round(Math.sin(this.time * 4.4 + bobPhase) * 2);

    // Glowing threat/enemy ring OR custom dual-tone allied aura ring
    if (isEnemy || isBoss) {
      ctx.save();
      ctx.strokeStyle = isBoss ? 'rgba(255, 72, 72, 0.92)' : 'rgba(244, 63, 94, 0.68)';
      ctx.lineWidth = isBoss ? 3.5 : 2.2;
      ctx.beginPath();
      ctx.ellipse(Math.round(drawCx), Math.round(cy + drawH * 0.34), Math.round(drawW * (isBoss ? 0.56 : 0.44)), isBoss ? 8 : 5, 0, 0, Math.PI * 2);
      ctx.stroke();
      ctx.restore();
    } else if (!isEnemy && !isBoss) {
      if (customColors && customColors.length >= 2) {
        const g = ctx.createLinearGradient(cx - drawW * 0.45, cy, cx + drawW * 0.45, cy);
        g.addColorStop(0, customColors[0]);
        g.addColorStop(1, customColors[1]);
        ctx.strokeStyle = g;
        ctx.lineWidth = 3;
      } else {
        ctx.strokeStyle = evolveReady ? 'rgba(246, 207, 94, 0.85)' : advanced ? 'rgba(96, 210, 255, 0.9)' : 'rgba(64, 232, 224, 0.65)';
        ctx.lineWidth = 2;
      }
      ctx.beginPath();
      ctx.ellipse(Math.round(cx), Math.round(cy + drawH * 0.34), Math.round(drawW * 0.42), 5, 0, 0, Math.PI * 2);
      ctx.stroke();
    }
    if (customCrest && !isEnemy) {
      ctx.font = 'bold 10px monospace';
      ctx.textAlign = 'center';
      ctx.fillStyle = customColors?.[0] || '#f6cf5e';
      ctx.fillText(customCrest, Math.round(cx + drawW * 0.36), Math.round(cy - drawH * 0.56 + bob));
    }
    // Cover-art rotating golden rune circle behind charged Arcanist / evolved mages!
    if (!isEnemy && (spriteId === 'arcanist' || spriteId === 'pyromancer') && (energyPct === null || energyPct >= 0.55)) {
      ctx.save();
      ctx.globalCompositeOperation = 'lighter';
      ctx.translate(Math.round(cx + 10), Math.round(cy - 10 + bob));
      ctx.rotate(this.time * 1.2);
      ctx.strokeStyle = 'rgba(253, 224, 71, 0.58)';
      ctx.lineWidth = 1.5;
      ctx.beginPath();
      ctx.arc(0, 0, 15, 0, Math.PI * 2);
      ctx.stroke();
      ctx.setLineDash([3, 4]);
      ctx.strokeStyle = 'rgba(251, 146, 60, 0.55)';
      ctx.beginPath();
      ctx.arc(0, 0, 10, 0, Math.PI * 2);
      ctx.stroke();
      ctx.restore();
    }
    // Subtle dark pixel contact shadow
    ctx.fillStyle = 'rgba(32, 24, 32, 0.34)';
    ctx.fillRect(Math.round(drawCx - drawW * 0.34), Math.round(cy + drawH * 0.31), Math.round(drawW * 0.68), isBoss ? 8 : 5);

    // Prefer razor-sharp auto-cropped 320px chroma-keyed studio sprite when loaded!
    const hd = !flash ? getHdSprite(spriteId, flipX && isEnemy ? false : flipX) : null;
    ctx.save();
    if (isEnemy && hd) {
      // Menacing crisp silhouette contrast filter so every opponent is distinct & crystal clear!
      const filterMap = {
        cinder_bolt:  'hue-rotate(-140deg) saturate(1.4) contrast(1.08)',
        null_hexer:   'hue-rotate(55deg) saturate(1.45) brightness(0.92)',
        shade_blade:  'hue-rotate(120deg) saturate(1.25) brightness(0.82) contrast(1.15)',
        ember_mender: 'hue-rotate(-40deg) saturate(1.5) brightness(0.96)',
        rift_caller:  'hue-rotate(175deg) saturate(1.55) brightness(0.92)',
        shard_mimic:  'hue-rotate(135deg) saturate(1.3) brightness(0.88)',
        gatebreaker:  'hue-rotate(-25deg) saturate(1.6) brightness(0.95) contrast(1.18)',
        mirror_queen: 'hue-rotate(155deg) saturate(1.4) brightness(1.08)',
        ash_colossus: 'hue-rotate(-30deg) saturate(1.65) brightness(0.92) contrast(1.18)',
        time_warden:  'hue-rotate(165deg) saturate(1.5) brightness(1.04)',
        reel_eater:   'hue-rotate(-45deg) saturate(1.75) brightness(0.82) contrast(1.25)',
      };
      if (filterMap[spriteId]) ctx.filter = filterMap[spriteId];
    }
    if (emotePose) {
      ctx.globalAlpha = emotePose.alpha;
      ctx.translate(Math.round(drawCx), Math.round(drawCy + bob));
      ctx.rotate(emotePose.rot);
      ctx.scale(emotePose.sx, emotePose.sy);
      if (hd) {
        const hdSize = isBoss ? Math.round(scale * 26) : Math.round(scale * 22);
        ctx.imageSmoothingEnabled = true;
        ctx.imageSmoothingQuality = 'high';
        ctx.drawImage(hd, Math.round(-hdSize / 2), Math.round(-hdSize * 0.72), hdSize, hdSize);
        ctx.imageSmoothingEnabled = false;
      } else {
        ctx.imageSmoothingEnabled = false;
        ctx.drawImage(sp, Math.round(-drawW / 2), Math.round(-drawH * 0.62), drawW, drawH);
      }
    } else if (hd) {
      const hdSize = isBoss ? Math.round(scale * 26) : Math.round(scale * 22);
      ctx.imageSmoothingEnabled = true;
      ctx.imageSmoothingQuality = 'high';
      ctx.drawImage(hd, Math.round(cx - hdSize / 2), Math.round(cy - hdSize * 0.72 + bob), hdSize, hdSize);
      ctx.imageSmoothingEnabled = false;
    } else {
      ctx.imageSmoothingEnabled = false;
      ctx.drawImage(sp, Math.round(cx - drawW / 2), Math.round(cy - drawH * 0.62 + bob), drawW, drawH);
    }
    ctx.restore();

    // Per-emote animated world VFX around/over character body!
    if (emote) this.drawEmoteCharacterFx(emote, drawCx, drawCy + bob, drawW, drawH);

    // Engulfing multi-tongue flame aura around burning characters!
    if (burn) {
      this.drawEmberGlow(cx - drawW * 0.24, cy - drawH * 0.08 + bob, 8.5, bobPhase, 1.0);
      this.drawEmberGlow(cx + drawW * 0.22, cy - drawH * 0.05 + bob, 7.5, bobPhase + 2.4, 0.92);
      this.drawEmberGlow(cx, cy - drawH * 0.35 + bob, 8, bobPhase + 4.7, 0.95);
    }
    const visTop = hd
      ? (cy - (isBoss ? Math.round(scale * 26) : Math.round(scale * 22)) * 0.72)
      : (cy - drawH * 0.62);
    const visHalfW = hd ? (isBoss ? Math.round(scale * 26) : Math.round(scale * 22)) * 0.5 : (drawW * 0.5);

    if (poison > 0) {
      ctx.fillStyle = '#9e52e0';
      ctx.fillRect(Math.round(cx + visHalfW * 0.75), Math.round(visTop - 8 + bob), 6, 6);
    }

    // Crisp pixel HP bar floating CLEANLY ABOVE character head/crown (never across the face!)
    if (!isBoss) {
      const bw = 36;
      const bh = 5;
      const bx = Math.round(drawCx - bw / 2);
      const by = Math.max(20, Math.round(visTop - 13 + bob));
      ctx.fillStyle = '#140e14';
      ctx.fillRect(bx - 1, by - 1, bw + 2, bh + (energyPct !== null ? 5 : 2));
      ctx.fillStyle = '#2d2028';
      ctx.fillRect(bx, by, bw, bh);
      ctx.fillStyle = isEnemy ? '#ef4444' : '#4ade80';
      ctx.fillRect(bx, by, Math.max(0, Math.round(bw * hpPct)), bh);
      if (energyPct !== null) {
        ctx.fillStyle = '#182438';
        ctx.fillRect(bx, by + bh + 1, bw, 2);
        ctx.fillStyle = '#38bdf8';
        ctx.fillRect(bx, by + bh + 1, Math.max(0, Math.round(bw * energyPct)), 2);
      }
    }

    if (locked) {
      ctx.drawImage(getSprite('lock'), Math.round(drawCx + 20), Math.max(16, Math.round(visTop - 15 + bob)), 11, 9);
    }
    if (evolveReady) {
      const ex = Math.round(drawCx - 31);
      const ey = Math.max(16, Math.round(visTop - 16 + bob));
      ctx.fillStyle = '#f6cf5e';
      ctx.fillRect(ex, ey, 11, 11);
      ctx.strokeStyle = '#201820';
      ctx.lineWidth = 1.5;
      ctx.strokeRect(ex, ey, 11, 11);
      ctx.fillStyle = '#201820';
      ctx.font = '900 9px monospace';
      ctx.textAlign = 'center';
      ctx.fillText('↑', ex + 5.5, ey + 9);
    }
    if (label && !isBoss) {
      ctx.font = 'bold 9px monospace';
      ctx.textAlign = 'center';
      ctx.fillStyle = '#fffdf4';
      ctx.fillText(label, Math.round(cx + 1), Math.round(cy + drawH * 0.48 + 1));
      ctx.fillStyle = '#201820';
      ctx.fillText(label, Math.round(cx), Math.round(cy + drawH * 0.48));
    }
  }

  renderFrame({ mode, units = [], waveDef = null, combatSim = null, selectedUnitUid = null, absorbMode = false, computeStats = null, dragPos = null, rallyMode = false }) {
    const ctx = this.ctx;
    const sx = this.shake > 0 ? (Math.random() - 0.5) * this.shake : 0;
    const sy = this.shake > 0 ? (Math.random() - 0.5) * this.shake : 0;

    ctx.save();
    ctx.translate(Math.round(sx), Math.round(sy));
    const biomeId = waveDef?.biome || combatSim?.biomeId || 'ashen_sanctum';
    this.drawBackdrop(biomeId);

    // Dramatic vertical golden light beam on Jackpot / Advanced / Evolution!
    if (this.beamTimer > 0) {
      const bw = 24 + (1 - this.beamTimer / 0.85) * 44;
      ctx.globalAlpha = Math.min(0.85, this.beamTimer * 1.4);
      ctx.fillStyle = this.beamColor;
      ctx.fillRect(Math.round(this.beamX - bw / 2), 0, Math.round(bw), this.height);
      ctx.fillStyle = '#ffffff';
      ctx.fillRect(Math.round(this.beamX - bw * 0.2), 0, Math.round(bw * 0.4), this.height);
      ctx.globalAlpha = 1;
    }

    // Boss HP Bar cleanly spanning top inside frame
    if (mode === 'combat' && combatSim) {
      // Active burning ground tiles (Ash Colossus / Redrock Canyon) — roaring magma wall + undulating flames!
      if (combatSim.burningTiles && combatSim.burningTiles.length) {
        const bm = this.getBoardMetrics();
        for (const bt of combatSim.burningTiles) {
          const ry = bm.laneTop + bt.row * bm.cellH;
          const lava = ctx.createLinearGradient(0, ry, 0, ry + bm.cellH);
          lava.addColorStop(0, 'rgba(234, 88, 12, 0.14)');
          lava.addColorStop(0.5, 'rgba(220, 38, 38, 0.34)');
          lava.addColorStop(1, 'rgba(251, 146, 60, 0.22)');
          ctx.fillStyle = lava;
          ctx.fillRect(bm.wallW, Math.round(ry), Math.round(bm.gridW), Math.round(bm.cellH));
          ctx.fillStyle = 'rgba(253, 224, 71, 0.55)';
          ctx.fillRect(bm.wallW, Math.round(ry), Math.round(bm.gridW), 2);
          ctx.fillRect(bm.wallW, Math.round(ry + bm.cellH - 2), Math.round(bm.gridW), 2);
          for (let fx = 0; fx < 8; fx++) {
            const xPos = bm.wallW + ((fx + 0.5) / 8) * bm.gridW;
            const yOff = Math.sin(this.time * 5 + fx * 1.4) * 4;
            this.drawEmberGlow(xPos, ry + bm.cellH * 0.68 + yOff, 11 + (fx % 2) * 3, fx * 1.3 + bt.row, 1.05);
          }
        }
      }
      const boss = combatSim.enemies.find((e) => e.isBoss && e.alive);
      if (boss) {
        const bw = Math.round(this.width * 0.64);
        const bx = Math.round((this.width - bw) / 2);
        const by = 42;
        ctx.font = 'bold 11px monospace';
        ctx.textAlign = 'center';
        ctx.fillStyle = '#fffdf4';
        ctx.fillText(boss.name, this.width / 2 + 1, by - 5);
        ctx.fillStyle = '#201820';
        ctx.fillText(boss.name, this.width / 2, by - 6);
        ctx.fillStyle = '#201820';
        ctx.fillRect(bx - 2, by - 2, bw + 4, 12);
        ctx.fillStyle = '#d94646';
        ctx.fillRect(bx, by, Math.max(0, Math.round(bw * (boss.hp / boss.maxHp))), 8);
      }

      // Boss telegraphed crimson lanes
      const m = this.getBoardMetrics();
      for (const e of combatSim.enemies) {
        if (e.isBoss && e.alive && e.telegraphActive) {
          const pulse = 0.26 + 0.16 * Math.abs(Math.sin(this.time * 12));
          for (const r of e.telegraphRows) {
            const ry = m.laneTop + r * m.cellH;
            ctx.fillStyle = `rgba(217, 70, 70, ${pulse.toFixed(2)})`;
            ctx.fillRect(m.wallW, Math.round(ry), Math.round(m.gridW), Math.round(m.cellH));
            ctx.strokeStyle = '#7d1e24';
            ctx.lineWidth = 2;
            ctx.strokeRect(m.wallW + 2, Math.round(ry + 2), Math.round(m.gridW - 4), Math.round(m.cellH - 4));
            ctx.fillStyle = '#fff6e0';
            ctx.font = 'bold 12px monospace';
            ctx.textAlign = 'center';
            ctx.fillText(`SLAM ${e.telegraphTimer.toFixed(1)}s`, Math.round(m.wallW + m.gridW * 0.44), Math.round(ry + m.cellH * 0.56));
          }
        }
      }
    }

    if (mode === 'prep' || mode === 'title') {
      const selUnit = mode === 'prep' ? units.find((u) => u.uid === selectedUnitUid) : null;
      if (mode === 'prep') {
        this.drawDeployPads(selUnit, absorbMode);
        for (const b of computeActiveBonds(units)) {
          const pa = this.cellCenter(b.a.col, b.a.row);
          const pb = this.cellCenter(b.b.col, b.b.row);
          ctx.strokeStyle = b.bond.color;
          ctx.lineWidth = 3;
          ctx.beginPath();
          ctx.moveTo(pa.x, pa.y);
          ctx.lineTo(pb.x, pb.y);
          ctx.stroke();
        }
      }

      for (const u of [...units].sort((a, b) => a.row - b.row)) {
        const pt = this.cellCenter(u.col, u.row);
        const eff = computeStats ? computeStats(u) : { maxHp: 200 };
        this.drawSpriteEntity({
          spriteId: u.evolutionId || u.baseId,
          cx: pt.x, cy: pt.y,
          scale: Math.max(2.4, Math.min(3.5, this.height / 98)),
          bobPhase: u.row * 1.3 + u.col,
          hpPct: Math.max(0, Math.min(1, (u.currentHp || eff.maxHp) / eff.maxHp)),
          advanced: mode === 'prep' && Boolean(u.advanced),
          evolved: mode === 'prep' && Boolean(u.evolutionId),
          selected: mode === 'prep' && u.uid === selectedUnitUid,
          locked: mode === 'prep' && u.locked,
          evolveReady: mode === 'prep' && u.readyToEvolve && !u.evolutionId,
          customColors: u.customColors || null,
          customCrest: u.customCrest || null,
          emote: this.getActiveEmoteFor(u.uid),
          label: null, // Clean open meadow — tap unit to inspect its card below!
        });
      }

      if (waveDef) {
        const seen = new Map();
        for (const sp of waveDef.spawns) {
          const key = `${sp.row},${sp.col}`;
          const off = seen.get(key) || 0;
          seen.set(key, off + 1);
          const def = sp.isBoss ? (BOSSES[sp.id] || BOSSES.gatebreaker) : ENEMIES[sp.id];
          const pt = this.cellCenter(sp.col, sp.row);
          this.drawSpriteEntity({
            spriteId: def.id,
            cx: pt.x + off * 10 - (sp.col === 4 && off ? 10 : 0),
            cy: pt.y + (off % 2 ? -5 : 4),
            scale: sp.isBoss ? Math.max(2.9, Math.min(4.1, this.height / 82)) : Math.max(2.2, Math.min(3.2, this.height / 102)),
            flipX: true,
            bobPhase: sp.row * 2.1 + off,
            hpPct: 1,
            isEnemy: true,
            isBoss: Boolean(sp.isBoss),
            label: null, // Clean silhouettes without stacked overlapping text in enemy column
          });
        }
      }
    } else if (mode === 'combat' && combatSim) {
      const m = this.getBoardMetrics();

      // Interactive Terrain Power Tiles (stand here for live buffs!)
      for (const t of combatSim.terrainTiles || []) {
        const tx = m.wallW + (t.x + 0.5) * m.cellW;
        const ty = m.laneTop + (t.y + 0.5) * m.cellH;
        const pulse = 0.65 + 0.35 * Math.sin(this.time * 4 + t.x);
        const col = t.type === 'aether' ? '#38bdf8' : t.type === 'bastion' ? '#f6cf5e' : '#4ade80';
        const lbl = t.type === 'aether' ? '+ATK' : t.type === 'bastion' ? '+DEF' : '+SPD';
        ctx.save();
        ctx.strokeStyle = col;
        ctx.globalAlpha = 0.55 + pulse * 0.35;
        ctx.lineWidth = 2;
        ctx.beginPath();
        ctx.ellipse(Math.round(tx), Math.round(ty + 6), Math.round(m.cellW * 0.38), Math.round(m.cellH * 0.28), 0, 0, Math.PI * 2);
        ctx.stroke();
        ctx.fillStyle = col;
        ctx.globalAlpha = 0.14 + pulse * 0.08;
        ctx.fill();
        ctx.globalAlpha = 0.92;
        ctx.font = '900 8px monospace';
        ctx.textAlign = 'center';
        ctx.fillStyle = '#0e131e';
        ctx.fillText(lbl, Math.round(tx + 1), Math.round(ty + 10));
        ctx.fillStyle = col;
        ctx.fillText(lbl, Math.round(tx), Math.round(ty + 9));
        ctx.restore();
      }

      // Draw dashed tactical move paths & destination beacon rings for moving allies
      for (const a of combatSim.allies) {
        if (!a.alive || !a.moveTarget) continue;
        const ax = m.wallW + (a.x + 0.5) * m.cellW;
        const ay = m.laneTop + (a.y + 0.5) * m.cellH + 8;
        const tx = m.wallW + (a.moveTarget.x + 0.5) * m.cellW;
        const ty = m.laneTop + (a.moveTarget.y + 0.5) * m.cellH + 8;
        ctx.save();
        ctx.setLineDash([5, 5]);
        ctx.strokeStyle = '#fde047';
        ctx.lineWidth = 2;
        ctx.beginPath();
        ctx.moveTo(ax, ay);
        ctx.lineTo(tx, ty);
        ctx.stroke();
        ctx.setLineDash([]);
        ctx.strokeStyle = '#fef08a';
        ctx.beginPath();
        ctx.arc(tx, ty, 7 + Math.sin(this.time * 10) * 2, 0, Math.PI * 2);
        ctx.stroke();
        ctx.restore();
      }

      for (const u of [...combatSim.allies, ...combatSim.enemies].filter((x) => x.alive).sort((a, b) => a.y - b.y)) {
        const cx = m.wallW + (u.x + 0.5) * m.cellW;
        const cy = m.laneTop + (u.y + 0.5) * m.cellH;
        const isAlly = u.team === 'ally';
        const swT = Math.max(0, (u.swingTimer || 0) / 0.30);
        const paT = Math.max(0, (u.parryTimer || 0) / 0.30);
        const isDuelSwing = swT > 0 || paT > 0;
        const lungeX = isDuelSwing ? Math.sin(Math.max(swT, paT) * Math.PI) * (isAlly ? 22 : -22) : 0;
        this.drawSpriteEntity({
          spriteId: isAlly ? (u.evolutionId || u.baseId) : u.enemyId,
          cx: cx + lungeX, cy,
          scale: u.isBoss ? Math.max(2.9, Math.min(4.1, this.height / 82)) : Math.max(2.3, Math.min(3.3, this.height / 100)),
          flipX: !isAlly,
          flash: u.flashTimer > 0,
          bobPhase: u.x * 2 + u.y,
          hpPct: Math.max(0, u.hp / u.maxHp),
          energyPct: isAlly ? Math.min(1, u.energy / (u.energyMax || 100)) : null,
          shield: u.shield,
          burn: u.statuses.burnTimer > 0,
          poison: u.statuses.poisonStacks,
          isEnemy: !isAlly,
          isBoss: Boolean(u.isBoss),
          selected: isAlly && u.uid === selectedUnitUid,
          focused: !isAlly && combatSim.order === 'focus' && combatSim.focusEnemyUid === u.uid,
          customColors: isAlly ? u.customColors || null : null,
          customCrest: isAlly ? u.customCrest || null : null,
          emote: this.getActiveEmoteFor(u.uid),
        });
        // Real animated gleaming Broadsword meeting opponent blade-to-blade!
        if ((u.range || 1) <= 1.6) {
          const dir = isAlly ? 1 : -1;
          const swCol = isAlly ? (combatSim.swordColor || '#f6cf5e') : '#fb7185';
          const ang = paT > 0
            ? dir * (0.48 + Math.sin(paT * Math.PI) * 0.42)
            : swT > 0
              ? dir * (-0.75 + Math.sin((1 - swT) * Math.PI) * 1.68)
              : dir * 0.28;
          ctx.save();
          ctx.translate(cx + lungeX + dir * 13, cy - 6);
          ctx.rotate(ang);
          ctx.fillStyle = '#5c3b20';
          ctx.fillRect(-2.5, 0, 5, 9);
          ctx.fillStyle = '#f5c542';
          ctx.fillRect(-9, -2.5, 18, 3.5);
          ctx.fillStyle = swCol;
          ctx.beginPath();
          ctx.moveTo(-3.6, -2); ctx.lineTo(-2.6, -33); ctx.lineTo(0, -42); ctx.lineTo(2.6, -33); ctx.lineTo(3.6, -2);
          ctx.closePath();
          ctx.fill();
          ctx.strokeStyle = 'rgba(20,14,10,0.65)';
          ctx.lineWidth = 1.1;
          ctx.stroke();
          ctx.fillStyle = isDuelSwing ? 'rgba(255,255,255,0.98)' : 'rgba(255,255,255,0.60)';
          ctx.fillRect(-0.9, -35, 1.8, 32);
          ctx.restore();
          if (swT > 0) {
            const p = 1 - swT;
            ctx.save();
            ctx.translate(cx + lungeX * 0.7 + dir * 16, cy - 8);
            ctx.scale(dir, 1);
            ctx.globalCompositeOperation = 'lighter';
            ctx.strokeStyle = swCol;
            ctx.globalAlpha = swT * 0.9;
            ctx.lineWidth = 7 * swT + 1.5;
            ctx.beginPath();
            ctx.arc(-4, 0, 22 + p * 16, -1.2 + p * 0.5, 0.8 + p * 0.55);
            ctx.stroke();
            ctx.strokeStyle = '#ffffff';
            ctx.lineWidth = 2.5 * swT + 0.5;
            ctx.beginPath();
            ctx.arc(-4, 0, 22 + p * 16, -1.05 + p * 0.5, 0.65 + p * 0.55);
            ctx.stroke();
            ctx.restore();
          }
        }
        if (isAlly && u.activeTileBuff) {
          ctx.fillStyle = u.activeTileBuff === 'aether' ? '#38bdf8' : u.activeTileBuff === 'bastion' ? '#f6cf5e' : '#4ade80';
          ctx.fillRect(Math.round(cx - 3), Math.round(cy - 44), 6, 6);
        }
      }

      // Live drag preview reticle when dragging a hero across the battlefield
      if (dragPos) {
        const dx = m.wallW + (dragPos.fx + 0.5) * m.cellW;
        const dy = m.laneTop + (dragPos.fy + 0.5) * m.cellH;
        ctx.save();
        ctx.strokeStyle = rallyMode ? '#38bdf8' : '#f6cf5e';
        ctx.lineWidth = 2.5;
        ctx.beginPath();
        ctx.ellipse(dx, dy + 8, 18, 9, 0, 0, Math.PI * 2);
        ctx.stroke();
        ctx.restore();
      }

      for (const p of combatSim.projectiles) {
        const dur = p.maxLife || 0.24;
        const t = 1 - Math.max(0, p.life / dur);
        const fx = m.wallW + (p.fromX + 0.5) * m.cellW;
        const fy = m.laneTop + (p.fromY + 0.5) * m.cellH - (p.fromBoss ? 30 : 20);
        const tx = m.wallW + (p.toX + 0.5) * m.cellW;
        const ty = m.laneTop + (p.toY + 0.5) * m.cellH - (p.toBoss ? 30 : 20);
        const arc = p.kind === 'arrow' ? 16 : 10;
        const posAt = (u) => ({
          x: fx + (tx - fx) * u,
          y: fy + (ty - fy) * u - Math.sin(u * Math.PI) * arc,
        });
        const cur = posAt(t);
        const prev = posAt(Math.max(0, t - 0.08));
        const ang = Math.atan2(cur.y - prev.y, cur.x - prev.x);

        if (p.kind === 'arrow') {
          // Crisp feathered arrow with subtle velocity streak
          ctx.save();
          const tail = posAt(Math.max(0, t - 0.22));
          ctx.strokeStyle = 'rgba(255, 244, 180, 0.32)';
          ctx.lineWidth = 2;
          ctx.beginPath();
          ctx.moveTo(tail.x, tail.y);
          ctx.lineTo(cur.x, cur.y);
          ctx.stroke();

          ctx.translate(cur.x, cur.y);
          ctx.rotate(ang);
          ctx.fillStyle = '#3b2416';
          ctx.fillRect(-13, -1, 14, 2);
          // Steel/cyan arrowhead
          ctx.fillStyle = '#140e14';
          ctx.fillRect(0, -3, 5, 6);
          ctx.fillStyle = '#7dd3fc';
          ctx.fillRect(1, -2, 4, 4);
          // Feather fletching
          ctx.fillStyle = '#f4eedb';
          ctx.fillRect(-14, -3, 3, 2);
          ctx.fillRect(-14, 1, 3, 2);
          ctx.restore();
        } else {
          // Roaring multi-layered fire comet / arcane energy bolt with curling smoke, flame tongues & embers!
          const isFire = p.kind !== 'aether' && p.kind !== 'hex';
          const outerCol = p.kind === 'aether' ? '#38bdf8' : p.kind === 'hex' ? '#a855f7' : '#dc2626';
          const midCol   = p.kind === 'aether' ? '#bae6fd' : p.kind === 'hex' ? '#e879f9' : '#f97316';
          const hotCol   = p.kind === 'aether' ? '#e0f2fe' : p.kind === 'hex' ? '#fae8ff' : '#fde047';

          // Soft dark soot smoke wake behind firebolts
          if (isFire) {
            ctx.save();
            for (let s = 7; s >= 2; s--) {
              const pt0 = posAt(Math.max(0, t - s * 0.055));
              ctx.globalAlpha = (1 - s / 8) * 0.28;
              ctx.fillStyle = '#241410';
              ctx.beginPath();
              ctx.arc(pt0.x, pt0.y - s * 0.8 + Math.sin(this.time * 16 + s) * 2.5, 4 + s * 0.9, 0, Math.PI * 2);
              ctx.fill();
            }
            ctx.restore();
          }

          ctx.save();
          ctx.globalCompositeOperation = 'lighter';
          // 9-segment undulating roaring flame ribbon trail
          for (let s = 8; s >= 1; s--) {
            const u0 = Math.max(0, t - s * 0.048);
            const pt0 = posAt(u0);
            const wave = Math.sin(this.time * 28 + s * 1.6) * (isFire ? 3.2 : 1.5);
            const nx = -Math.sin(ang) * wave;
            const ny = Math.cos(ang) * wave;
            ctx.globalAlpha = (1 - s / 9) * 0.78;
            ctx.fillStyle = s > 5 ? outerCol : s > 2 ? midCol : hotCol;
            ctx.beginPath();
            ctx.arc(pt0.x + nx, pt0.y + ny, Math.max(1.8, (isFire ? 9.5 : 7.2) - s * 0.85), 0, Math.PI * 2);
            ctx.fill();
          }

          // Directional blazing fireball head with licking flame tips!
          ctx.save();
          ctx.translate(cur.x, cur.y);
          ctx.rotate(ang);
          const fh = ctx.createRadialGradient(0, 0, 1, 0, 0, isFire ? 17 : 13);
          fh.addColorStop(0, 'rgba(255,255,245,0.95)');
          fh.addColorStop(0.32, isFire ? 'rgba(253,224,71,0.8)' : midCol);
          fh.addColorStop(0.68, isFire ? 'rgba(249,115,22,0.45)' : outerCol);
          fh.addColorStop(1, 'rgba(0,0,0,0)');
          ctx.fillStyle = fh;
          ctx.beginPath();
          ctx.arc(0, 0, isFire ? 17 : 13, 0, Math.PI * 2);
          ctx.fill();

          // Outer jagged roaring flame silhouette trailing backward
          ctx.fillStyle = midCol;
          const tailLen = 19 + Math.sin(this.time * 36) * 5;
          ctx.beginPath();
          ctx.moveTo(7, 0);
          ctx.quadraticCurveTo(3, -8, -tailLen, -2 + Math.sin(this.time * 30) * 3);
          ctx.quadraticCurveTo(-8, 0, -tailLen * 0.85, 3 + Math.cos(this.time * 26) * 3);
          ctx.quadraticCurveTo(3, 8, 7, 0);
          ctx.closePath();
          ctx.fill();

          // White-hot incandescent inner spearhead
          ctx.fillStyle = hotCol;
          ctx.beginPath();
          ctx.ellipse(1, 0, 6.2, 3.8, 0, 0, Math.PI * 2);
          ctx.fill();
          ctx.fillStyle = '#ffffff';
          ctx.beginPath();
          ctx.ellipse(2.2, 0, 3.2, 2.0, 0, 0, Math.PI * 2);
          ctx.fill();
          ctx.restore();

          // Trailing bright ember sparks snapping off the comet!
          for (let i = 0; i < 3; i++) {
            const sp = posAt(Math.max(0, t - 0.1 - i * 0.08));
            const sy = Math.sin(this.time * 42 + i * 2.3 + t * 14) * 5;
            ctx.globalAlpha = 0.9;
            ctx.fillStyle = i === 0 ? '#ffffff' : '#fde047';
            ctx.beginPath();
            ctx.arc(sp.x, sp.y + sy, i === 0 ? 1.8 : 1.4, 0, Math.PI * 2);
            ctx.fill();
          }
          ctx.restore();
        }
      }
    }

    // Bouncing crystal diamond gems dropped by defeated enemies (Shots #1 & #3!)
    for (const g of this.gems) {
      ctx.fillStyle = '#140e14';
      ctx.beginPath();
      ctx.moveTo(g.x, g.y - 6); ctx.lineTo(g.x + 5, g.y); ctx.lineTo(g.x, g.y + 6); ctx.lineTo(g.x - 5, g.y);
      ctx.closePath(); ctx.fill();
      ctx.fillStyle = g.color;
      ctx.beginPath();
      ctx.moveTo(g.x, g.y - 4); ctx.lineTo(g.x + 3.5, g.y); ctx.lineTo(g.x, g.y + 4); ctx.lineTo(g.x - 3.5, g.y);
      ctx.closePath(); ctx.fill();
    }

    // Glowing orange Arrow Fan Volley
    for (const av of this.arrowVolleys) {
      ctx.strokeStyle = '#ff8a1f';
      ctx.lineWidth = 3;
      ctx.beginPath();
      ctx.moveTo(av.x - 16, av.y);
      ctx.lineTo(av.x + 2, av.y);
      ctx.stroke();
      ctx.fillStyle = '#fff6b2';
      ctx.fillRect(Math.round(av.x), Math.round(av.y - 2), 4, 4);
    }

    // Roaring multi-layered ground fire blazes (fade gently as life expires!)
    for (const f of this.firePatches) {
      const lifeRatio = Math.min(1, f.life / Math.max(0.4, f.maxLife * 0.35));
      this.drawEmberGlow(f.x, f.y - 2, 13.5 * Math.max(0.45, lifeRatio), f.seed, lifeRatio);
    }

    // Explosive Fire Blasts (shockwave ring + radial roaring flame tongues + white-hot core + dark smoke!)
    for (const b of this.fireBlasts) {
      const p = 1 - Math.max(0, b.life / b.maxLife);
      const fade = Math.max(0, b.life / b.maxLife);
      ctx.save();
      ctx.translate(Math.round(b.x), Math.round(b.y));
      // Expanding dark smoke ring
      ctx.globalAlpha = fade * 0.38;
      ctx.fillStyle = '#241410';
      for (let i = 0; i < 6; i++) {
        const a = (i / 6) * Math.PI * 2 + b.seed;
        const d = b.radius * (0.28 + p * 0.9);
        ctx.beginPath();
        ctx.arc(Math.cos(a) * d, Math.sin(a) * d * 0.72 - p * 18, 9 + p * 10, 0, Math.PI * 2);
        ctx.fill();
      }
      ctx.globalCompositeOperation = 'lighter';
      // Shockwave heat ring
      ctx.globalAlpha = fade * 0.85;
      ctx.strokeStyle = p < 0.35 ? '#fef08a' : '#f97316';
      ctx.lineWidth = Math.max(1.5, 6 * fade);
      ctx.beginPath();
      ctx.ellipse(0, 4, b.radius * (0.35 + p * 1.15), b.radius * (0.22 + p * 0.7), 0, 0, Math.PI * 2);
      ctx.stroke();

      // 10 radial roaring flame tongues fanning outward!
      const rad = b.radius * (0.3 + p * 0.85);
      for (let i = 0; i < 10; i++) {
        const a = (i / 10) * Math.PI * 2 + b.seed * 0.5;
        const len = rad * (0.75 + 0.35 * Math.sin(i * 3.1 + p * 10));
        ctx.save();
        ctx.rotate(a);
        const fg = ctx.createLinearGradient(0, 0, len, 0);
        fg.addColorStop(0, `rgba(255,255,240,${fade})`);
        fg.addColorStop(0.4, `rgba(251,146,60,${fade * 0.9})`);
        fg.addColorStop(1, 'rgba(220,38,38,0)');
        ctx.fillStyle = fg;
        ctx.beginPath();
        ctx.moveTo(0, -8 * fade);
        ctx.quadraticCurveTo(len * 0.55, -12 * fade, len, 0);
        ctx.quadraticCurveTo(len * 0.55, 12 * fade, 0, 8 * fade);
        ctx.closePath();
        ctx.fill();
        ctx.restore();
      }

      // White-hot center flash
      const core = ctx.createRadialGradient(0, 0, 1, 0, 0, rad * 0.65);
      core.addColorStop(0, `rgba(255,255,250,${fade})`);
      core.addColorStop(0.5, `rgba(253,224,71,${fade * 0.7})`);
      core.addColorStop(1, 'rgba(249,115,22,0)');
      ctx.fillStyle = core;
      ctx.beginPath();
      ctx.arc(0, 0, rad * 0.65, 0, Math.PI * 2);
      ctx.fill();
      ctx.restore();
    }

    // Sweeping Crimson / Gold Laser Beams (additive plasma glow!)
    for (const ls of this.lasers) {
      const a = Math.max(0, ls.life / ls.maxLife);
      ctx.save();
      ctx.globalCompositeOperation = 'lighter';
      ctx.globalAlpha = a;
      ctx.strokeStyle = ls.color;
      ctx.lineWidth = 10;
      ctx.beginPath();
      ctx.moveTo(ls.x1, ls.y1);
      ctx.lineTo(ls.x2, ls.y2);
      ctx.stroke();
      ctx.strokeStyle = '#fff6e0';
      ctx.lineWidth = 2.5;
      ctx.stroke();
      ctx.restore();
    }

    // Towering roaring sky fire pillars (molten gradient core + rising base blaze + heat waves!)
    for (const pl of this.pillars) {
      const a = Math.max(0, pl.life / pl.maxLife);
      const pw = Math.round(24 + (1 - a) * 42);
      ctx.save();
      ctx.globalCompositeOperation = 'lighter';
      const pg = ctx.createLinearGradient(pl.x - pw / 2, 0, pl.x + pw / 2, 0);
      pg.addColorStop(0, 'rgba(220,38,38,0)');
      pg.addColorStop(0.28, pl.color);
      pg.addColorStop(0.5, '#fff7d6');
      pg.addColorStop(0.72, pl.color);
      pg.addColorStop(1, 'rgba(220,38,38,0)');
      ctx.globalAlpha = a * 0.95;
      ctx.fillStyle = pg;
      ctx.fillRect(Math.round(pl.x - pw / 2), 0, pw, Math.round(pl.y + 18));
      // Undulating edge flames licking up the pillar
      ctx.fillStyle = '#fde047';
      ctx.globalAlpha = a * 0.85;
      for (let k = 0; k < 5; k++) {
        const ky = pl.y - ((this.time * 240 + k * 56) % (pl.y + 40));
        const kx = pl.x + Math.sin(this.time * 18 + k * 2.1) * (pw * 0.35);
        ctx.beginPath();
        ctx.ellipse(kx, ky, 5, 16, 0, 0, Math.PI * 2);
        ctx.fill();
      }
      ctx.restore();
      this.drawEmberGlow(pl.x, pl.y + 4, 18 * a, pl.x * 0.1, a);
    }

    // Crescent energy slash waves (additive glow!)
    for (const cr of this.crescents) {
      const a = Math.max(0, cr.life / cr.maxLife);
      ctx.save();
      ctx.globalCompositeOperation = 'lighter';
      ctx.globalAlpha = a;
      ctx.strokeStyle = cr.color;
      ctx.lineWidth = 8;
      ctx.beginPath();
      ctx.arc(cr.x, cr.y, 28, -Math.PI * 0.48, Math.PI * 0.48);
      ctx.stroke();
      ctx.strokeStyle = '#ffffff';
      ctx.lineWidth = 2.5;
      ctx.beginPath();
      ctx.arc(cr.x + 2, cr.y, 28, -Math.PI * 0.42, Math.PI * 0.42);
      ctx.stroke();
      ctx.restore();
    }

    // Multi-branch Forked Electric Chain Lightning (Shots #1 & #2!)
    for (const lt of this.lightnings) {
      const a = Math.max(0, lt.life / lt.maxLife);
      ctx.save();
      ctx.globalCompositeOperation = 'lighter';
      ctx.globalAlpha = a;
      ctx.lineJoin = 'round';
      ctx.strokeStyle = lt.color;
      ctx.lineWidth = 8;
      ctx.beginPath();
      lt.pts.forEach((pt, idx) => idx === 0 ? ctx.moveTo(pt.x, pt.y) : ctx.lineTo(pt.x, pt.y));
      ctx.stroke();
      // Sub-branch forks!
      if (lt.pts.length > 3) {
        const mid = lt.pts[Math.floor(lt.pts.length / 2)];
        ctx.lineWidth = 4;
        ctx.beginPath();
        ctx.moveTo(mid.x, mid.y);
        ctx.lineTo(mid.x - 24, mid.y + 22);
        ctx.moveTo(mid.x, mid.y);
        ctx.lineTo(mid.x + 26, mid.y + 18);
        ctx.stroke();
      }
      ctx.strokeStyle = '#ffffff';
      ctx.lineWidth = 2.5;
      ctx.beginPath();
      lt.pts.forEach((pt, idx) => idx === 0 ? ctx.moveTo(pt.x, pt.y) : ctx.lineTo(pt.x, pt.y));
      ctx.stroke();
      ctx.restore();
    }

    for (const sl of this.slashes) {
      ctx.strokeStyle = sl.color;
      ctx.globalAlpha = Math.max(0, sl.life / 0.2);
      ctx.lineWidth = 4;
      ctx.beginPath();
      ctx.arc(sl.x, sl.y, 18, -Math.PI * 0.7, Math.PI * 0.25);
      ctx.stroke();
      ctx.globalAlpha = 1;
    }

    // Crossed Blade-Clash X-Star Flare & Metallic Shock Ring!
    for (const cl of this.clashes) {
      const p = 1 - Math.max(0, cl.life / cl.maxLife);
      const a = Math.max(0, cl.life / cl.maxLife);
      ctx.save();
      ctx.globalCompositeOperation = 'lighter';
      ctx.strokeStyle = cl.color || '#fde68a';
      ctx.globalAlpha = a * 0.85;
      ctx.lineWidth = 2.5 * a + 0.8;
      ctx.beginPath();
      ctx.arc(cl.x, cl.y, 8 + p * 26, 0, Math.PI * 2);
      ctx.stroke();
      const arm = 14 + p * 16;
      ctx.strokeStyle = '#fffce6';
      ctx.globalAlpha = a;
      ctx.lineWidth = 3.2 * a + 0.8;
      ctx.beginPath();
      ctx.moveTo(cl.x - arm, cl.y - arm * 0.75);
      ctx.lineTo(cl.x + arm, cl.y + arm * 0.75);
      ctx.moveTo(cl.x - arm, cl.y + arm * 0.75);
      ctx.lineTo(cl.x + arm, cl.y - arm * 0.75);
      ctx.stroke();
      ctx.fillStyle = '#ffffff';
      ctx.beginPath();
      ctx.arc(cl.x, cl.y, 7 * a, 0, Math.PI * 2);
      ctx.fill();
      ctx.restore();
    }

    if (biomeId === 'frostveil_citadel') {
      // Atmospheric multi-layer Frostveil winter storm: glowing icy mist, crystalline snow glints & layered drifting flurries!
      ctx.save();
      const mistTop = ctx.createLinearGradient(0, 0, 0, this.height * 0.42);
      mistTop.addColorStop(0, 'rgba(186, 230, 253, 0.24)');
      mistTop.addColorStop(1, 'rgba(186, 230, 253, 0)');
      ctx.fillStyle = mistTop;
      ctx.fillRect(0, 0, this.width, this.height * 0.42);

      const mistBot = ctx.createLinearGradient(0, this.height * 0.68, 0, this.height);
      mistBot.addColorStop(0, 'rgba(224, 242, 254, 0)');
      mistBot.addColorStop(1, 'rgba(186, 230, 253, 0.28)');
      ctx.fillStyle = mistBot;
      ctx.fillRect(0, this.height * 0.68, this.width, this.height * 0.32);

      // Soft translucent frost-crystal rim vignette
      ctx.strokeStyle = 'rgba(224, 242, 254, 0.38)';
      ctx.lineWidth = 4;
      ctx.strokeRect(2, 2, this.width - 4, this.height - 4);

      // Shimmering diamond frost sparkles drifting across the snowfield
      for (let i = 0; i < 8; i++) {
        const gx = ((i * 97 + 41) % Math.max(40, this.width - 20)) + 10;
        const gy = this.height * 0.52 + ((i * 43) % Math.max(20, this.height * 0.36));
        const twinkle = Math.max(0, Math.sin(this.time * 3.8 + i * 1.9));
        if (twinkle < 0.25) continue;
        const r = 2 + twinkle * 3.5;
        ctx.globalAlpha = twinkle * 0.85;
        ctx.fillStyle = '#e0f7ff';
        ctx.fillRect(Math.round(gx - r), Math.round(gy), Math.round(r * 2), 1.5);
        ctx.fillRect(Math.round(gx), Math.round(gy - r), 1.5, Math.round(r * 2));
      }

      // 3-depth layered blowing snow flurries (gentle diagonal wind + soft halo)
      for (let i = 0; i < 38; i++) {
        const layer = i % 3; // 0 far, 1 mid, 2 near
        const spd = layer === 0 ? 0.06 : layer === 1 ? 0.11 : 0.17;
        const wind = layer === 0 ? -0.025 : layer === 1 ? -0.045 : -0.07;
        const sx = (((i * 0.173) + this.time * wind + Math.sin(this.time * 1.6 + i) * 0.015) % 1 + 1) % 1;
        const sy = (((i * 0.291) + this.time * spd) % 1 + 1) % 1;
        const px = sx * this.width;
        const py = sy * this.height;
        const r = layer === 0 ? 1.2 : layer === 1 ? 2.1 : 3.2;
        ctx.globalAlpha = layer === 0 ? 0.45 : layer === 1 ? 0.7 : 0.82;
        ctx.fillStyle = '#bae6fd';
        ctx.beginPath();
        ctx.arc(px, py, r + 1.2, 0, Math.PI * 2);
        ctx.fill();
        ctx.fillStyle = '#ffffff';
        ctx.beginPath();
        ctx.arc(px, py, r, 0, Math.PI * 2);
        ctx.fill();
      }
      ctx.restore();
    } else {
      // Cover-art diagonal sunlit / cavern / canyon / new-arena volumetric shafts + floating colored motes!
      const beamMap = {
        deep_cavern: [56, 189, 248],
        redrock_canyon: [251, 146, 60],
        sky_citadel: [254, 240, 138],
        sunken_sanctum: [45, 212, 191],
        obsidian_caldera: [249, 115, 22],
        starlight_nexus: [192, 132, 252],
      };
      const moteMap = {
        deep_cavern: '#7dd3fc',
        redrock_canyon: '#fb923c',
        sky_citadel: '#fef08a',
        sunken_sanctum: '#5eead4',
        obsidian_caldera: '#fb923c',
        starlight_nexus: '#e9d5ff',
      };
      const beamCol = beamMap[biomeId] || [255, 232, 145];
      const moteCol = moteMap[biomeId] || '#fde68a';
      ctx.save();
      ctx.globalCompositeOperation = 'lighter';
      for (let i = 0; i < 2; i++) {
        const sway = Math.sin(this.time * 0.5 + i * 2.2) * 18;
        const a = 0.055 + 0.025 * Math.sin(this.time * 0.9 + i);
        const bx = this.width * (0.48 + i * 0.24) + sway;
        const bg = ctx.createLinearGradient(bx, 0, bx - 90, this.height * 0.85);
        bg.addColorStop(0, `rgba(${beamCol[0]}, ${beamCol[1]}, ${beamCol[2]}, ${a.toFixed(3)})`);
        bg.addColorStop(1, `rgba(${beamCol[0]}, ${beamCol[1]}, ${beamCol[2]}, 0)`);
        ctx.fillStyle = bg;
        ctx.beginPath();
        ctx.moveTo(bx - 20, 0);
        ctx.lineTo(bx + 36, 0);
        ctx.lineTo(bx - 68, this.height * 0.85);
        ctx.lineTo(bx - 120, this.height * 0.85);
        ctx.closePath();
        ctx.fill();
      }
      for (let i = 0; i < 18; i++) {
        const mx = (((i * 0.173) + this.time * 0.012 + Math.sin(this.time * 1.4 + i) * 0.018) % 1 + 1) % 1;
        const my = (((i * 0.291) - this.time * (0.018 + (i % 3) * 0.008)) % 1 + 1) % 1;
        const tw = 0.35 + 0.65 * Math.sin(this.time * 3.4 + i * 1.7);
        ctx.globalAlpha = tw * 0.72;
        ctx.fillStyle = moteCol;
        ctx.beginPath();
        ctx.arc(mx * this.width, my * this.height, i % 3 === 0 ? 2.6 : 1.7, 0, Math.PI * 2);
        ctx.fill();
        ctx.fillStyle = '#fff9d6';
        ctx.beginPath();
        ctx.arc(mx * this.width, my * this.height, 0.9, 0, Math.PI * 2);
        ctx.fill();
      }
      ctx.restore();
    }

    // Expanding tactical move / rally / Forge Surge shockwave rings
    for (const rg of this.rings) {
      const t = 1 - Math.max(0, rg.life / rg.maxLife);
      ctx.save();
      ctx.strokeStyle = rg.color;
      ctx.globalAlpha = Math.max(0, 1 - t);
      ctx.lineWidth = 3 - t * 1.5;
      ctx.beginPath();
      ctx.arc(rg.x, rg.y, 8 + t * rg.maxR, 0, Math.PI * 2);
      ctx.stroke();
      ctx.restore();
    }

    for (const p of this.particles) {
      ctx.globalAlpha = Math.max(0, p.life / p.maxLife);
      ctx.fillStyle = p.color;
      ctx.fillRect(Math.round(p.x), Math.round(p.y), p.s, p.s);
    }
    ctx.globalAlpha = 1;

    // Punchy comic-style black-outlined crit popups ("91!!", Shot #6!)
    for (const pop of this.popups) {
      ctx.globalAlpha = Math.min(1, pop.life * 2);
      ctx.font = pop.big ? '900 16px monospace' : '900 12px monospace';
      ctx.textAlign = 'center';
      ctx.lineWidth = 3;
      ctx.strokeStyle = '#140e14';
      ctx.strokeText(pop.text, Math.round(pop.x), Math.round(pop.y));
      ctx.fillStyle = pop.color;
      ctx.fillText(pop.text, Math.round(pop.x), Math.round(pop.y));
    }
    ctx.globalAlpha = 1;

    // Animated Emote Speech Bubbles with animated vector icons floating above heroes & bosses!
    for (const em of this.emotes) {
      const elapsed = em.maxLife - em.life;
      let ex = em.x, ey = em.y;
      if (em.ownerUid && combatSim) {
        const owner = [...combatSim.allies, ...combatSim.enemies].find((u) => u.uid === em.ownerUid && u.alive);
        if (owner) { ex = owner.x; ey = owner.y; }
      } else if (em.ownerUid && units) {
        const owner = units.find((u) => u.uid === em.ownerUid);
        if (owner) { ex = owner.col; ey = owner.row; }
      }
      const pt = this.cellCenter(ex, ey);
      const pop = elapsed < 0.14 ? 0.52 + (elapsed / 0.14) * 0.62 : elapsed < 0.24 ? 1.14 - ((elapsed - 0.14) / 0.1) * 0.14 : 1.0;
      const alpha = em.life < 0.35 ? Math.max(0, em.life / 0.35) : 1;
      const bx = Math.round(Math.min(this.width - 52, Math.max(52, pt.x)));
      const by = Math.round(Math.max(38, pt.y - 68 + Math.sin(this.time * 7 + ex) * 2.5));
      ctx.save();
      ctx.globalAlpha = alpha;
      ctx.translate(bx, by);
      ctx.scale(pop, pop);
      const bw = Math.max(62, em.label.length * 7.6 + 32);
      const bh = 25;
      // Speech bubble body + crisp pointer tail
      ctx.fillStyle = '#140e14';
      ctx.fillRect(-bw / 2 - 2, -bh / 2 - 2, bw + 4, bh + 4);
      ctx.fillStyle = em.border;
      ctx.fillRect(-bw / 2 - 1, -bh / 2 - 1, bw + 2, bh + 2);
      ctx.fillStyle = em.bg;
      ctx.fillRect(-bw / 2 + 1, -bh / 2 + 1, bw - 2, bh - 2);
      ctx.beginPath();
      ctx.moveTo(-5, bh / 2); ctx.lineTo(0, bh / 2 + 6); ctx.lineTo(5, bh / 2);
      ctx.closePath();
      ctx.fillStyle = '#140e14'; ctx.fill();
      // Animated vector icon badge inside speech bubble!
      ctx.save();
      ctx.translate(-bw / 2 + 12, 0);
      const iconRot = em.glyph === 'star' || em.glyph === 'ice' || em.glyph === 'spark'
        ? elapsed * 2.6
        : em.glyph === 'grin' || em.glyph === 'skull'
          ? Math.sin(elapsed * 14) * 0.24
          : em.glyph === 'sword'
            ? -0.3 + Math.sin(elapsed * 16) * 0.28
            : 0;
      const iconScale = 0.85 + Math.sin(elapsed * 12) * 0.1;
      ctx.rotate(iconScale ? iconRot : 0);
      ctx.scale(iconScale, iconScale);
      this.drawEmoteGlyph(em.glyph, em.accent, '#140e14');
      ctx.restore();
      ctx.font = '900 10.5px monospace';
      ctx.textAlign = 'center';
      ctx.fillStyle = '#140e14';
      ctx.fillText(em.label, 9, 3.8);
      ctx.restore();
    }
    ctx.restore();
  }
}
