/**
 * LongLast — Hanging Plum-Wood & Cream-Parchment 3x3 Slot Cabinet Canvas.
 * Original clean-room crest (Forged Gear Crown), 3 cream vertical reel strips,
 * steel/ruby pull lever, 3 integrated column nudge arrows beneath the reels,
 * and golden win flash!
 */
import { getSprite, getHdSprite } from './sprites.js';
import { PAYLINES, SYMBOLS } from '../data/content.js';

const ALL_SYM_IDS = Object.keys(SYMBOLS);

export class SlotRenderer {
  constructor(canvas) {
    this.canvas = canvas;
    this.ctx = canvas.getContext('2d');
    this.width = 264;
    this.height = 266;
    this.time = 0;

    this.spinning = false;
    this.spinStartedAt = 0;
    this.colStopsAt = [0, 0, 0];
    this.colOffsets = [0, 0, 0];
    this.colStopped = [true, true, true];
    this.onFinish = null;
    this.fallbackTimer = null;

    this.leverPull = 0;
    this.leverDragging = false;
    this.leverHot = false;
    this.sparks = [];
    this.flashTimer = 0;
  }

  resize() {
    const rect = this.canvas.getBoundingClientRect();
    const w = Math.max(140, Math.round(rect.width || this.canvas.clientWidth || 156));
    const h = Math.max(140, Math.round(rect.height || this.canvas.clientHeight || 156));
    const dpr = Math.min(2, window.devicePixelRatio || 1);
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

  getLayout() {
    const compact = this.height < 185;
    const leverZone = compact ? 26 : 30;
    const frameX = 4;
    const frameY = compact ? 14 : 22;
    const frameW = this.width - leverZone - 6;
    const frameH = this.height - frameY - 4;
    const pad = compact ? 5 : 8;
    const topBand = compact ? 19 : 24;
    const arrowH = compact ? 14 : 18;
    const winX = frameX + pad;
    const winY = frameY + topBand;
    const winW = frameW - pad * 2;
    const winH = Math.max(72, frameH - topBand - arrowH - 8);
    const gap = compact ? 3 : 4;
    const colW = (winW - gap * 2) / 3;
    const cellH = winH / 3;
    const arrowY = winY + winH + 4;
    return { frameX, frameY, frameW, frameH, winX, winY, winW, winH, gap, colW, cellH, arrowY, arrowH, compact };
  }

  cellRect(idx) {
    const L = this.getLayout();
    const r = Math.floor(idx / 3);
    const c = idx % 3;
    return {
      x: L.winX + c * (L.colW + L.gap),
      y: L.winY + r * L.cellH,
      w: L.colW,
      h: L.cellH,
    };
  }

  hitTestClient(clientX, clientY) {
    const rect = this.canvas.getBoundingClientRect();
    if (!rect.width || !rect.height) return null;
    const px = ((clientX - rect.left) / rect.width) * this.width;
    const py = ((clientY - rect.top) / rect.height) * this.height;
    const L = this.getLayout();

    // Generous thumb-friendly hitbox for the pull lever / ruby spin handle
    if (px >= L.frameX + L.frameW - 10) return { type: 'lever' };
    // Clicking the embedded spin-cost plaque directly spins too!
    const emX = L.frameX + L.frameW / 2;
    if (py >= L.frameY && py <= L.frameY + 26 && px >= emX - 36 && px <= emX + 36) {
      return { type: 'lever' };
    }

    // Integrated ▼ Nudge buttons beneath each column
    if (py >= L.arrowY && py <= L.arrowY + L.arrowH) {
      for (let c = 0; c < 3; c++) {
        const ax = L.winX + c * (L.colW + L.gap);
        if (px >= ax && px <= ax + L.colW) return { type: 'nudge', col: c };
      }
    }

    for (let i = 0; i < 9; i++) {
      const cr = this.cellRect(i);
      if (px >= cr.x && px <= cr.x + cr.w && py >= cr.y && py <= cr.y + cr.h) {
        return { type: 'cell', index: i };
      }
    }
    return null;
  }

  _finishSpin() {
    if (!this.spinning) return;
    this.spinning = false;
    this.colStopped = [true, true, true];
    this.colOffsets = [0, 0, 0];
    if (this.fallbackTimer) { clearTimeout(this.fallbackTimer); this.fallbackTimer = null; }
    const cb = this.onFinish;
    this.onFinish = null;
    if (cb) cb();
  }

  triggerSpinAnim(onFinish) {
    if (this.fallbackTimer) clearTimeout(this.fallbackTimer);
    const now = performance.now();
    this.spinning = true;
    this.spinStartedAt = now;
    this.colStopped = [false, false, false];
    this.colStopsAt = [now + 260, now + 440, now + 620];
    this.leverPull = 1.0;
    this.onFinish = onFinish;
    this.fallbackTimer = setTimeout(() => this._finishSpin(), 760);
  }

  triggerMatchSparks(matchedCells = []) {
    this.flashTimer = 0.95;
    for (const idx of matchedCells) {
      const cr = this.cellRect(idx);
      const cx = cr.x + cr.w / 2;
      const cy = cr.y + cr.h / 2;
      for (let i = 0; i < 8; i++) {
        const a = Math.random() * Math.PI * 2;
        const v = 36 + Math.random() * 68;
        this.sparks.push({
          x: cx, y: cy,
          vx: Math.cos(a) * v,
          vy: Math.sin(a) * v - 18,
          life: 0.4 + Math.random() * 0.25,
          c: i % 2 === 0 ? '#fff2b2' : '#f0be48',
        });
      }
    }
  }

  setLeverPull(val, dragging = false) {
    this.leverPull = Math.max(0, Math.min(1, Number(val) || 0));
    this.leverDragging = Boolean(dragging);
  }

  triggerLeverBounce() {
    this.leverDragging = false;
    this.leverPull = 0.85;
  }

  update(dt) {
    this.time += dt;
    if (!this.leverDragging && this.leverPull > 0) this.leverPull = Math.max(0, this.leverPull - dt * 4.2);
    if (this.flashTimer > 0) this.flashTimer = Math.max(0, this.flashTimer - dt);

    if (this.spinning) {
      const now = performance.now();
      let done = true;
      for (let c = 0; c < 3; c++) {
        if (now < this.colStopsAt[c]) {
          done = false;
          this.colOffsets[c] = (now - this.spinStartedAt) * 0.65;
        } else {
          this.colStopped[c] = true;
          this.colOffsets[c] = 0;
        }
      }
      if (done) this._finishSpin();
    }

    this.sparks = this.sparks.filter((s) => {
      s.x += s.vx * dt;
      s.y += s.vy * dt;
      s.vy += 100 * dt;
      s.life -= dt;
      return s.life > 0;
    });
  }

  render(slotState, wildConvertMode = false, spinCostLabel = '22', modes = null) {
    const ctx = this.ctx;
    const L = this.getLayout();
    const isWild = typeof wildConvertMode === 'object' && wildConvertMode !== null ? Boolean(wildConvertMode.wild) : Boolean(wildConvertMode);
    const isNudge = Boolean(modes?.nudge || (typeof wildConvertMode === 'object' && wildConvertMode?.nudge));
    const isRotate = Boolean(modes?.rotate || (typeof wildConvertMode === 'object' && wildConvertMode?.rotate));
    ctx.clearRect(0, 0, this.width, this.height);

    // Hanging chains/straps at top (scaled cleanly inside frameY!)
    ctx.fillStyle = '#6c5a63';
    const strapOff = Math.min(28, Math.round(L.frameW * 0.18));
    ctx.fillRect(L.frameX + strapOff, 0, 5, L.frameY + 2);
    ctx.fillRect(L.frameX + L.frameW - strapOff - 5, 0, 5, L.frameY + 2);

    // Cabinet body (royal navy & aged brass trim — matches unified UI shell!)
    const isFlash = this.flashTimer > 0;
    ctx.fillStyle = '#0e131e';
    ctx.fillRect(L.frameX - 2, L.frameY - 2, L.frameW + 4, L.frameH + 4);
    ctx.fillStyle = isFlash ? '#e6b84c' : slotState.overclockActive ? '#7d2f24' : '#24314a';
    ctx.fillRect(L.frameX, L.frameY, L.frameW, L.frameH);
    // Aged brass inner bevel
    ctx.fillStyle = isFlash ? '#fff2b2' : '#d4a64a';
    ctx.fillRect(L.frameX, L.frameY, L.frameW, 2);
    ctx.fillRect(L.frameX, L.frameY, 2, L.frameH);
    ctx.fillStyle = '#946818';
    ctx.fillRect(L.frameX, L.frameY + L.frameH - 2, L.frameW, 2);
    ctx.fillRect(L.frameX + L.frameW - 2, L.frameY, 2, L.frameH);

    // Original forged gear-crown emblem perched strictly inside [0..frameY+4]!
    const emX = Math.round(L.frameX + L.frameW / 2);
    const crH = Math.min(L.frameY + 2, 18);
    const crY = Math.max(1, L.frameY - crH + 4);
    const crW = L.compact ? 32 : 42;
    ctx.fillStyle = '#201820';
    ctx.fillRect(emX - crW / 2, crY, crW, crH);
    ctx.fillStyle = '#c8b8a6';
    ctx.fillRect(emX - crW / 2 + 2, crY + 2, crW - 4, crH - 4);
    ctx.fillStyle = '#f0be48';
    ctx.fillRect(emX - 7, crY + Math.max(3, Math.floor(crH * 0.28)), 14, Math.max(6, crH - 7));
    ctx.fillStyle = '#201820';
    ctx.fillRect(emX - 4, crY + Math.floor(crH * 0.42), 3, 3);
    ctx.fillRect(emX + 1, crY + Math.floor(crH * 0.42), 3, 3);

    // Cost plaque strictly centered between top bevel & reel bay (zero overlap!)
    const pqH = L.compact ? 12 : 14;
    const pqW = L.compact ? 42 : 52;
    const pqY = L.frameY + Math.max(3, Math.floor((L.winY - L.frameY - pqH) / 2));
    ctx.fillStyle = '#201820';
    ctx.fillRect(emX - pqW / 2, pqY, pqW, pqH);
    ctx.font = L.compact ? 'bold 9.5px monospace' : 'bold 11px monospace';
    ctx.textAlign = 'center';
    ctx.fillStyle = slotState.fortuneCharge >= 100 ? '#55b9e8' : '#f6cf5e';
    ctx.fillText(slotState.fortuneCharge >= 100 ? 'WILD!' : `${spinCostLabel}g`, emX, pqY + pqH - 3);

    // Dark recessed reel bay
    ctx.fillStyle = '#201820';
    ctx.fillRect(L.winX - 3, L.winY - 3, L.winW + 6, L.winH + 6);

    const evalWins = slotState.lastEvaluation?.wins || [];
    const matchedSet = new Set(slotState.lastEvaluation?.matchedCells || []);

    // 3 vertical cream-parchment reel strips!
    for (let c = 0; c < 3; c++) {
      const rx = Math.round(L.winX + c * (L.colW + L.gap));
      const ry = Math.round(L.winY);
      const rw = Math.round(L.colW);
      const rh = Math.round(L.winH);
      // Warm cream-gray reel strip
      ctx.fillStyle = '#dcd4c8';
      ctx.fillRect(rx, ry, rw, rh);
      // Top & bottom roller shadow bands
      ctx.fillStyle = 'rgba(42, 32, 38, 0.24)';
      ctx.fillRect(rx, ry, rw, 10);
      ctx.fillRect(rx, ry + rh - 10, rw, 10);
    }

    // Draw symbols inside the 3x3 reel grid
    for (let i = 0; i < 9; i++) {
      const c = i % 3;
      const cr = this.cellRect(i);
      const locked = slotState.locks[i];
      const matched = !this.spinning && matchedSet.has(i);
      const symId = slotState.grid[i];

      if (matched) {
        ctx.fillStyle = 'rgba(246, 207, 94, 0.52)';
        ctx.fillRect(Math.round(cr.x + 2), Math.round(cr.y + 2), Math.round(cr.w - 4), Math.round(cr.h - 4));
      } else if (locked) {
        ctx.fillStyle = 'rgba(85, 185, 232, 0.35)';
        ctx.fillRect(Math.round(cr.x + 2), Math.round(cr.y + 2), Math.round(cr.w - 4), Math.round(cr.h - 4));
      }

      ctx.save();
      ctx.beginPath();
      ctx.rect(cr.x, cr.y, cr.w, cr.h);
      ctx.clip();

      const drawSym = (id, dy = 0, ratio = 0.74) => {
        const hd = getHdSprite(id, false);
        if (hd) {
          const sz = Math.round(Math.min(cr.w, cr.h) * Math.min(0.90, ratio + 0.14));
          ctx.imageSmoothingEnabled = true;
          ctx.imageSmoothingQuality = 'high';
          ctx.drawImage(hd, Math.round(cr.x + (cr.w - sz) / 2), Math.round(cr.y + (cr.h - sz) / 2 + dy), sz, sz);
        } else {
          const sp = getSprite(id);
          const sz = Math.round(Math.min(cr.w, cr.h) * ratio);
          ctx.imageSmoothingEnabled = false;
          ctx.drawImage(sp, Math.round(cr.x + (cr.w - sz) / 2), Math.round(cr.y + (cr.h - sz) / 2 + dy), sz, sz);
        }
      };
      if (this.spinning && !this.colStopped[c] && !locked) {
        const shift = this.colOffsets[c] % cr.h;
        const idxA = Math.floor(this.colOffsets[c] / cr.h + i) % ALL_SYM_IDS.length;
        const idxB = (idxA + 1) % ALL_SYM_IDS.length;
        drawSym(ALL_SYM_IDS[idxA], shift - cr.h, 0.72);
        drawSym(ALL_SYM_IDS[idxB], shift, 0.72);
      } else {
        drawSym(symId, 0, matched ? 0.8 : 0.74);
      }
      ctx.restore();

      if (isWild && symId !== 'wild') {
        ctx.strokeStyle = '#c084fc';
        ctx.lineWidth = 2.5;
        ctx.strokeRect(Math.round(cr.x + 2), Math.round(cr.y + 2), Math.round(cr.w - 4), Math.round(cr.h - 4));
      } else if (isNudge && !locked) {
        ctx.strokeStyle = '#38bdf8';
        ctx.lineWidth = 2;
        ctx.strokeRect(Math.round(cr.x + 2), Math.round(cr.y + 2), Math.round(cr.w - 4), Math.round(cr.h - 4));
      } else if (isRotate && !locked) {
        ctx.strokeStyle = '#f6cf5e';
        ctx.lineWidth = 2;
        ctx.strokeRect(Math.round(cr.x + 2), Math.round(cr.y + 2), Math.round(cr.w - 4), Math.round(cr.h - 4));
      }
      if (locked) {
        ctx.drawImage(getSprite('lock'), Math.round(cr.x + cr.w - 13), Math.round(cr.y + 3), 10, 8);
      }
    }

    // Integrated ▼ Nudge arrows directly below each reel column!
    for (let c = 0; c < 3; c++) {
      const ax = Math.round(L.winX + c * (L.colW + L.gap));
      const ay = Math.round(L.arrowY);
      const aw = Math.round(L.colW);
      const ah = Math.round(L.arrowH);
      ctx.fillStyle = isFlash ? '#dda232' : isNudge ? '#0c4a6e' : '#1b263b';
      ctx.fillRect(ax, ay, aw, ah);
      ctx.strokeStyle = isNudge ? '#7dd3fc' : '#946818';
      ctx.lineWidth = 2;
      ctx.strokeRect(ax, ay, aw, ah);
      ctx.fillStyle = isFlash ? '#1e181b' : isNudge ? '#e0f2fe' : '#e6b84c';
      ctx.beginPath();
      ctx.moveTo(ax + aw / 2 - 7, ay + 6);
      ctx.lineTo(ax + aw / 2 + 7, ay + 6);
      ctx.lineTo(ax + aw / 2, ay + ah - 5);
      ctx.closePath();
      ctx.fill();
    }

    // Winning payline streaks
    if (!this.spinning && evalWins.length > 0 && this.flashTimer > 0) {
      ctx.strokeStyle = '#d94646';
      ctx.lineWidth = 3;
      ctx.globalAlpha = Math.min(0.95, this.flashTimer * 1.4);
      for (const w of evalWins) {
        const def = PAYLINES.find((p) => p.id === w.lineId);
        if (!def) continue;
        const a = this.cellRect(def.cells[0]);
        const b = this.cellRect(def.cells[2]);
        ctx.beginPath();
        ctx.moveTo(a.x + a.w / 2, a.y + a.h / 2);
        ctx.lineTo(b.x + b.w / 2, b.y + b.h / 2);
        ctx.stroke();
      }
      ctx.globalAlpha = 1;
    }

    // Classic steel arm + round crimson knob pull lever (thumb-friendly & interactive!)
    const lx = Math.round(L.frameX + L.frameW + 4);
    const baseY = Math.round(L.frameY + L.frameH * 0.56);
    const travel = Math.max(26, Math.round(L.frameH * 0.34));
    const knobR = L.compact ? 9 : 11;
    const rawKnobY = Math.round(baseY - travel + this.leverPull * (travel * 1.7));
    const knobY = Math.max(knobR + 4, Math.min(this.height - knobR - 4, rawKnobY));
    // Vertical track guide groove
    ctx.fillStyle = '#18111a';
    ctx.fillRect(lx + 1, Math.max(knobR, baseY - travel), 6, Math.min(this.height - 8, travel * 1.75));
    ctx.fillStyle = '#201820';
    ctx.fillRect(lx - 2, baseY - 10, 9, 20);
    ctx.fillStyle = '#dcd4c8';
    ctx.fillRect(lx + 3, Math.min(baseY, knobY), 4, Math.abs(baseY - knobY) + 3);
    ctx.fillStyle = '#8b7e76';
    ctx.fillRect(lx + 6, Math.min(baseY, knobY), 1.5, Math.abs(baseY - knobY) + 3);

    // Round ruby knob with glowing interactive halo
    const kcx = Math.min(this.width - knobR - 1, lx + 5);
    const fortuneReady = slotState.fortuneCharge >= 100;
    const pulse = 0.5 + 0.5 * Math.sin(this.time * 5);
    if (this.leverDragging || this.leverHot || fortuneReady) {
      ctx.save();
      ctx.strokeStyle = fortuneReady ? `rgba(85,185,232,${0.55 + pulse * 0.4})` : 'rgba(246,207,94,0.85)';
      ctx.lineWidth = 2.5;
      ctx.beginPath();
      ctx.arc(kcx, knobY, knobR + 4, 0, Math.PI * 2);
      ctx.stroke();
      ctx.restore();
    }
    ctx.fillStyle = '#201820';
    ctx.beginPath();
    ctx.arc(kcx, knobY, knobR + 2, 0, Math.PI * 2);
    ctx.fill();
    ctx.fillStyle = fortuneReady ? '#55b9e8' : (this.leverDragging ? '#dc2626' : '#b91c1c');
    ctx.beginPath();
    ctx.arc(kcx, knobY, knobR, 0, Math.PI * 2);
    ctx.fill();
    ctx.fillStyle = '#ff9a85';
    ctx.beginPath();
    ctx.arc(kcx - knobR * 0.3, knobY - knobR * 0.32, 2.5, 0, Math.PI * 2);
    ctx.fill();
    // Subtle downward arrow cue directly beneath idle knob
    if (!this.spinning && !this.leverDragging && knobY < this.height - knobR - 14) {
      const ay = Math.min(this.height - 6, knobY + knobR + 8 + Math.round(pulse * 2));
      ctx.fillStyle = fortuneReady ? '#7dd3fc' : '#f6cf5e';
      ctx.beginPath();
      ctx.moveTo(kcx - 4, ay - 3);
      ctx.lineTo(kcx + 4, ay - 3);
      ctx.lineTo(kcx, ay + 2);
      ctx.closePath();
      ctx.fill();
    }

    for (const sp of this.sparks) {
      ctx.globalAlpha = Math.max(0, sp.life * 2);
      ctx.fillStyle = sp.c;
      ctx.fillRect(Math.round(sp.x), Math.round(sp.y), 4, 4);
    }
    ctx.globalAlpha = 1;
  }
}
