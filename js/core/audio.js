/**
 * LongLast — Multi-Track Dynamic Music & Rich Action SFX Engine.
 * Supports 4 distinct layered music tracks (menu, prep, combat, boss) that switch
 * automatically by game state, 22 distinct synthesized SFX, and a PCM WAV fallback
 * so audio is reliably audible on Android WebView, iOS Safari, and desktop!
 */

const AUDIO_PREF_KEY = 'fateforge_audio_prefs_v1';

function makeWavDataUrl(notes, sampleRate = 11025) {
  let totalSamples = 0;
  for (const [, dur] of notes) totalSamples += Math.floor(dur * sampleRate);
  const dataBytes = totalSamples * 2;
  const buf = new ArrayBuffer(44 + dataBytes);
  const view = new DataView(buf);
  const writeStr = (off, str) => { for (let i = 0; i < str.length; i++) view.setUint8(off + i, str.charCodeAt(i)); };

  writeStr(0, 'RIFF');
  view.setUint32(4, 36 + dataBytes, true);
  writeStr(8, 'WAVE');
  writeStr(12, 'fmt ');
  view.setUint32(16, 16, true);
  view.setUint16(20, 1, true);
  view.setUint16(22, 1, true);
  view.setUint32(24, sampleRate, true);
  view.setUint32(28, sampleRate * 2, true);
  view.setUint16(32, 2, true);
  view.setUint16(34, 16, true);
  writeStr(36, 'data');
  view.setUint32(40, dataBytes, true);

  let offset = 44;
  for (const [freq, dur, vol = 0.35] of notes) {
    const n = Math.floor(dur * sampleRate);
    for (let i = 0; i < n; i++) {
      const t = i / sampleRate;
      const env = Math.min(1, i / 100) * Math.max(0, 1 - i / n);
      const val = Math.sin(2 * Math.PI * freq * t) * vol * env;
      view.setInt16(offset, Math.max(-32767, Math.min(32767, Math.round(val * 32767))), true);
      offset += 2;
    }
  }
  const bytes = new Uint8Array(buf);
  let bin = '';
  for (let i = 0; i < bytes.length; i++) bin += String.fromCharCode(bytes[i]);
  return typeof btoa === 'function' ? `data:audio/wav;base64,${btoa(bin)}` : null;
}

// 4 genuinely distinct musical arrangements (tempo, scale, bassline, waveform!)
const TRACKS = {
  menu: {
    bpmMs: 420,
    leadType: 'triangle',
    bassType: 'sine',
    melody: [293.66, 349.23, 440.0, 523.25, 587.33, 523.25, 440.0, 392.0, 329.63, 392.0, 440.0, 349.23],
    bass:   [146.83, 146.83, 174.61, 130.81],
    leadGain: 0.16,
    bassGain: 0.15,
    perc: false,
  },
  prep: {
    bpmMs: 360,
    leadType: 'triangle',
    bassType: 'triangle',
    melody: [261.63, 329.63, 392.0, 329.63, 293.66, 349.23, 440.0, 392.0, 329.63, 392.0, 493.88, 392.0],
    bass:   [130.81, 146.83, 164.81, 196.0],
    leadGain: 0.15,
    bassGain: 0.12,
    perc: true,
    percFreq: 190,
  },
  combat: {
    bpmMs: 225,
    leadType: 'triangle',
    bassType: 'sine',
    melody: [220.0, 261.63, 293.66, 329.63, 392.0, 329.63, 293.66, 261.63, 246.94, 293.66, 329.63, 293.66, 220.0, 196.0, 220.0, 261.63],
    bass:   [110.0, 110.0, 130.81, 98.0],
    leadGain: 0.13,
    bassGain: 0.14,
    perc: true,
    percFreq: 120,
  },
  boss: {
    bpmMs: 195,
    leadType: 'triangle',
    bassType: 'triangle',
    melody: [146.83, 155.56, 146.83, 220.0, 207.65, 196.0, 174.61, 164.81, 146.83, 130.81, 146.83, 233.08, 220.0, 196.0, 155.56, 146.83],
    bass:   [73.42, 73.42, 82.41, 69.30],
    leadGain: 0.14,
    bassGain: 0.15,
    perc: true,
    percFreq: 88,
  },
};

const BGM_URL = 'assets/audio/battle_theme.wav';
const REAL_SFX_URLS = {
  clash_1:       'assets/audio/sfx_sword_clash_1.ogg',
  clash_2:       'assets/audio/sfx_sword_clash_2.ogg',
  clash_3:       'assets/audio/sfx_sword_clash_3.ogg',
  slash_1:       'assets/audio/sfx_sword_slash_1.ogg',
  slash_2:       'assets/audio/sfx_sword_slash_2.ogg',
  slash_3:       'assets/audio/sfx_sword_slash_3.ogg',
  slash_4:       'assets/audio/sfx_sword_slash_4.wav',
  hit:           'assets/audio/sfx_heavy_hit.ogg',
  shield:        'assets/audio/sfx_shield_block.ogg',
  arrow:         'assets/audio/sfx_arrow_shot.wav',
  fireball:      'assets/audio/sfx_fire_blast.wav',
  fire_whoosh_1: 'assets/audio/sfx_fire_whoosh_1.ogg',
  fire_whoosh_2: 'assets/audio/sfx_fire_whoosh_2.ogg',
  crit:          'assets/audio/sfx_crit_slam.ogg',
  spell:         'assets/audio/sfx_magic_spell.ogg',
  boss:          'assets/audio/sfx_boss_roar.ogg',
  hurt:          'assets/audio/sfx_enemy_hurt.ogg',
  death:         'assets/audio/sfx_enemy_death.ogg',
  coin:          'assets/audio/sfx_coin_loot.ogg',
  gem:           'assets/audio/sfx_gem_reward.ogg',
};
const REAL_SFX_POOLS = {
  clash: ['clash_1', 'clash_2', 'clash_3'],
  slash: ['slash_1', 'slash_2', 'slash_3', 'slash_4'],
  fire_whoosh: ['fire_whoosh_1', 'fire_whoosh_2'],
};
const BGM_MIX = {
  menu:   { vol: 0.50, rate: 1.00 },
  prep:   { vol: 0.34, rate: 0.98 },
  combat: { vol: 0.76, rate: 1.00 },
  boss:   { vol: 0.86, rate: 1.04 },
};

class AudioManager {
  constructor() {
    this.ctx = null;
    this.masterGain = null;
    this.sfxGain = null;
    this.sfxRawGain = null;
    this.musicGain = null;
    this.sfxEnabled = true;
    this.musicEnabled = true;
    this.volume = 0.85;
    this.status = 'ready';
    this.track = 'menu';
    this._musicTimer = null;
    this._musicTimers = new Set();
    this._activeOscs = new Set();
    this._activeMusicOscs = new Set();
    this._activeSfxOscs = new Set();
    this._musicStep = 0;
    this._wavCache = {};
    this._activeWavEls = new Set();
    this._compNode = null;
    this._destConnected = false;
    this._bgmEl = null;
    this._bgmFailed = false;
    this._bgmPending = false;
    this._sfxBuffers = {};
    this._sfxLoading = false;
    this._sfxFallbackFailed = {};
    this._loadPrefs();
  }

  _loadPrefs() {
    try {
      if (typeof localStorage === 'undefined') return;
      const raw = localStorage.getItem(AUDIO_PREF_KEY);
      if (!raw) return;
      const p = JSON.parse(raw);
      if (typeof p.sfxEnabled === 'boolean') this.sfxEnabled = p.sfxEnabled;
      if (typeof p.musicEnabled === 'boolean') this.musicEnabled = p.musicEnabled;
      if (typeof p.volume === 'number') this.volume = Math.max(0, Math.min(1, p.volume));
    } catch { /* ignore */ }
  }

  _savePrefs() {
    try {
      if (typeof localStorage === 'undefined') return;
      localStorage.setItem(AUDIO_PREF_KEY, JSON.stringify({
        sfxEnabled: this.sfxEnabled,
        musicEnabled: this.musicEnabled,
        volume: this.volume,
      }));
    } catch { /* ignore */ }
  }

  get muted() { return !this.sfxEnabled && !this.musicEnabled; }
  set muted(v) {
    this.setAllEnabled(!v);
  }

  unlock() {
    if (typeof window === 'undefined') return null;
    // HARD MUTE GATE: Never create or resume AudioContext when both SFX & Music are OFF!
    if (!this.sfxEnabled && !this.musicEnabled) {
      this.status = 'muted';
      return null;
    }
    const AC = window.AudioContext || window.webkitAudioContext;
    if (!AC) { this.status = 'wav-only'; return null; }
    try {
      if (!this.ctx) {
        this.ctx = new AC();
        const comp = this.ctx.createDynamicsCompressor ? this.ctx.createDynamicsCompressor() : null;
        this.masterGain = this.ctx.createGain();
        this.sfxGain = this.ctx.createGain();
        this.sfxRawGain = this.ctx.createGain();
        this.musicGain = this.ctx.createGain();
        // Warm lowpass filters apply ONLY to procedural synth tones — real CC0 Foley bypasses via sfxRawGain!
        const sfxFilter = this.ctx.createBiquadFilter ? this.ctx.createBiquadFilter() : null;
        const musFilter = this.ctx.createBiquadFilter ? this.ctx.createBiquadFilter() : null;
        if (sfxFilter) {
          sfxFilter.type = 'lowpass'; sfxFilter.frequency.value = 3400; sfxFilter.Q.value = 0.65;
          this.sfxGain.connect(sfxFilter); sfxFilter.connect(this.masterGain);
        } else this.sfxGain.connect(this.masterGain);
        this.sfxRawGain.connect(this.masterGain);
        if (musFilter) {
          musFilter.type = 'lowpass'; musFilter.frequency.value = 980; musFilter.Q.value = 0.6;
          this.musicGain.connect(musFilter); musFilter.connect(this.masterGain);
        } else this.musicGain.connect(this.masterGain);
        if (comp) {
          this._compNode = comp;
          this.masterGain.connect(comp);
          comp.connect(this.ctx.destination);
        } else {
          this._compNode = null;
          this.masterGain.connect(this.ctx.destination);
        }
        this._destConnected = true;
        const buf = this.ctx.createBuffer(1, 1, 22050);
        const src = this.ctx.createBufferSource();
        src.buffer = buf;
        src.connect(this.ctx.destination);
        src.start(0);
      }
      if (this.ctx.state === 'suspended') this.ctx.resume().catch(() => {});
      this.status = this.ctx.state === 'running' ? 'active' : 'resuming';
      this._syncGains();
      this._preloadRealSfx();
      if (this.musicEnabled && this._bgmPending) this.startMusic();
      return this.ctx;
    } catch {
      this.status = 'wav-only';
      return null;
    }
  }

  _syncGains() {
    if (!this.masterGain || !this.ctx) return;
    const now = this.ctx.currentTime || 0;
    const masterVal = (this.sfxEnabled || this.musicEnabled) ? this.volume : 0.0;
    const sfxVal = this.sfxEnabled ? 1.0 : 0.0;
    const musVal = this.musicEnabled ? 0.72 : 0.0;
    try {
      this.masterGain.gain.cancelScheduledValues?.(now);
      this.masterGain.gain.setValueAtTime(masterVal, now);
      if (this.sfxGain) {
        this.sfxGain.gain.cancelScheduledValues?.(now);
        this.sfxGain.gain.setValueAtTime(sfxVal, now);
      }
      if (this.sfxRawGain) {
        this.sfxRawGain.gain.cancelScheduledValues?.(now);
        this.sfxRawGain.gain.setValueAtTime(sfxVal, now);
      }
      if (this.musicGain) {
        this.musicGain.gain.cancelScheduledValues?.(now);
        this.musicGain.gain.setValueAtTime(musVal, now);
      }
    } catch {
      this.masterGain.gain.value = masterVal;
      if (this.sfxGain) this.sfxGain.gain.value = sfxVal;
      if (this.musicGain) this.musicGain.gain.value = musVal;
    }
  }

  _stopAllWav() {
    for (const el of this._activeWavEls) {
      try { el.pause(); el.currentTime = 0; } catch { /* ignore */ }
    }
    this._activeWavEls.clear();
  }

  setVolume(val) {
    const n = Number(val);
    if (!Number.isFinite(n)) return;
    this.volume = Math.max(0, Math.min(1, n));
    if (this.volume <= 0) {
      this._stopAllWav();
      this._stopAllNodes();
      if (this._bgmEl) { try { this._bgmEl.volume = 0; this._bgmEl.pause(); } catch { /* ignore */ } }
    } else if (this.sfxEnabled || this.musicEnabled) {
      this.unlock();
      if (this.musicEnabled && this._bgmEl && !this._bgmFailed) {
        this._applyBgmMix();
        if (this._bgmEl.paused) this._bgmEl.play().catch(() => { this._bgmPending = true; });
      }
    }
    this._syncGains();
    this._savePrefs();
  }

  _stopNodeSet(set) {
    for (const node of set) {
      try { node.stop?.(0); } catch { /* ignore */ }
      try { node.disconnect?.(); } catch { /* ignore */ }
      this._activeOscs.delete(node);
    }
    set.clear();
  }

  _stopAllNodes() {
    this._stopNodeSet(this._activeMusicOscs);
    this._stopNodeSet(this._activeSfxOscs);
    for (const node of this._activeOscs) {
      try { node.stop?.(0); } catch { /* ignore */ }
      try { node.disconnect?.(); } catch { /* ignore */ }
    }
    this._activeOscs.clear();
  }

  _closeContext() {
    const c = this.ctx;
    this.ctx = null;
    this.masterGain = null;
    this.sfxGain = null;
    this.sfxRawGain = null;
    this.musicGain = null;
    this._compNode = null;
    this._destConnected = false;
    if (c && typeof c.close === 'function') {
      try { c.close().catch(() => {}); } catch { /* ignore */ }
    }
  }

  _disconnectOutput() {
    if (!this.ctx || !this.masterGain || !this._destConnected) return;
    try {
      this.masterGain.disconnect();
      if (this._compNode) this._compNode.disconnect();
      this._destConnected = false;
    } catch { /* ignore */ }
  }

  _reconnectOutput() {
    if (!this.ctx || !this.masterGain || this._destConnected) return;
    try {
      if (this._compNode) {
        this.masterGain.connect(this._compNode);
        this._compNode.connect(this.ctx.destination);
      } else {
        this.masterGain.connect(this.ctx.destination);
      }
      this._destConnected = true;
    } catch { /* ignore */ }
  }

  setSfx(on) {
    this.sfxEnabled = Boolean(on);
    if (!this.sfxEnabled) {
      this._stopAllWav();
      this._stopNodeSet(this._activeSfxOscs);
    }
    if (this.sfxEnabled || this.musicEnabled) {
      this.unlock();
      this._reconnectOutput();
      this._syncGains();
      this._syncSuspendState();
    } else {
      this.stopMusic();
      this._stopAllNodes();
      this._disconnectOutput();
      this._closeContext();
      this.status = 'muted';
    }
    this._savePrefs();
    return this.sfxEnabled;
  }

  setMusic(on) {
    this.musicEnabled = Boolean(on);
    if (!this.musicEnabled) {
      this.stopMusic();
      this._stopNodeSet(this._activeMusicOscs);
    }
    if (this.sfxEnabled || this.musicEnabled) {
      this.unlock();
      this._reconnectOutput();
      this._syncGains();
      this._syncSuspendState();
    } else {
      this._stopAllWav();
      this._stopAllNodes();
      this._disconnectOutput();
      this._closeContext();
      this.status = 'muted';
    }
    this._savePrefs();
    if (this.musicEnabled) this.startMusic();
    return this.musicEnabled;
  }

  setAllEnabled(on) {
    this.sfxEnabled = Boolean(on);
    this.musicEnabled = Boolean(on);
    if (!on) {
      this.stopMusic();
      this._stopAllWav();
      this._stopAllNodes();
      this._disconnectOutput();
      this._closeContext();
      this.status = 'muted';
    } else {
      this.unlock();
      this._reconnectOutput();
      this._syncGains();
      this._syncSuspendState();
    }
    this._savePrefs();
    if (on) this.startMusic();
    return on;
  }

  _syncSuspendState() {
    if (!this.ctx) {
      if (!this.sfxEnabled && !this.musicEnabled) this.status = 'muted';
      return;
    }
    try {
      if (!this.sfxEnabled && !this.musicEnabled) {
        this.status = 'muted';
        if (this.ctx.state === 'running' && this.ctx.suspend) this.ctx.suspend().catch(() => {});
      } else if (this.ctx.state === 'suspended' && this.ctx.resume) {
        this.ctx.resume().catch(() => {});
      }
    } catch { /* ignore */ }
  }

  toggleSfx() { return this.setSfx(!this.sfxEnabled); }

  toggleMusic() { return this.setMusic(!this.musicEnabled); }

  toggleMute() { return !this.setAllEnabled(this.muted); }

  _playWav(key, notes) {
    if (typeof Audio === 'undefined' || !this.sfxEnabled || this.volume <= 0) return;
    try {
      if (!this._wavCache[key]) this._wavCache[key] = makeWavDataUrl(notes);
      const url = this._wavCache[key];
      if (!url) return;
      const el = new Audio(url);
      el.volume = Math.max(0, Math.min(1, this.volume));
      this._activeWavEls.add(el);
      el.onended = () => this._activeWavEls.delete(el);
      el.onerror = () => this._activeWavEls.delete(el);
      el.play().catch(() => this._activeWavEls.delete(el));
    } catch { /* ignore */ }
  }

  _playOn(bus, freq, dur = 0.09, type = 'triangle', gainPeak = 0.24, delay = 0, slideTo = null) {
    if (!this.sfxEnabled && !this.musicEnabled) return false;
    if (bus === this.sfxGain && !this.sfxEnabled) return false;
    if (bus === this.musicGain && !this.musicEnabled) return false;
    if (this.volume <= 0) return false;
    const ctx = this.unlock();
    if (!ctx || !bus) return false;
    try {
      const t0 = ctx.currentTime + delay;
      const osc = ctx.createOscillator();
      const g = ctx.createGain();
      osc.type = type;
      osc.frequency.setValueAtTime(freq, t0);
      if (slideTo) osc.frequency.exponentialRampToValueAtTime(Math.max(30, slideTo), t0 + dur);
      g.gain.setValueAtTime(0.0001, t0);
      g.gain.exponentialRampToValueAtTime(gainPeak, t0 + 0.012);
      g.gain.exponentialRampToValueAtTime(0.0001, t0 + dur);
      osc.connect(g);
      g.connect(bus);
      const bucket = bus === this.musicGain ? this._activeMusicOscs : this._activeSfxOscs;
      this._activeOscs.add(osc);
      bucket.add(osc);
      osc.onended = () => { this._activeOscs.delete(osc); bucket.delete(osc); };
      osc.start(t0);
      osc.stop(t0 + dur + 0.03);
      return true;
    } catch {
      return false;
    }
  }

  tone(freq, dur = 0.09, type = 'triangle', gainPeak = 0.22, delay = 0, slideTo = null) {
    if (!this.sfxEnabled) return;
    const ctx = this.unlock();
    if (ctx && ctx.state === 'running') {
      this._playOn(this.sfxGain, freq, dur, type, gainPeak, delay, slideTo);
    } else if (delay === 0) {
      this._playWav(`t_${Math.round(freq)}_${Math.round(dur * 100)}`, [[freq, dur, 0.32]]);
    }
  }

  _noiseBurst(dur = 0.12, gainPeak = 0.14, delay = 0) {
    if (!this.sfxEnabled || this.volume <= 0) return;
    const ctx = this.unlock();
    if (!ctx || !this.sfxGain || ctx.state !== 'running') return;
    try {
      const len = Math.max(1, Math.floor(ctx.sampleRate * dur));
      const buf = ctx.createBuffer(1, len, ctx.sampleRate);
      const d = buf.getChannelData(0);
      for (let i = 0; i < len; i++) d[i] = (Math.random() * 2 - 1) * (1 - i / len);
      const src = ctx.createBufferSource();
      const g = ctx.createGain();
      src.buffer = buf;
      g.gain.value = gainPeak;
      src.connect(g);
      g.connect(this.sfxGain);
      this._activeOscs.add(src);
      this._activeSfxOscs.add(src);
      src.onended = () => { this._activeOscs.delete(src); this._activeSfxOscs.delete(src); };
      src.start(ctx.currentTime + delay);
    } catch { /* ignore */ }
  }

  _ensureBgm() {
    if (this._bgmFailed || typeof Audio === 'undefined') return null;
    if (!this._bgmEl) {
      try {
        const el = new Audio(BGM_URL);
        el.loop = true;
        el.preload = 'auto';
        el.onerror = () => { this._bgmFailed = true; };
        this._bgmEl = el;
      } catch {
        this._bgmFailed = true;
        return null;
      }
    }
    return this._bgmEl;
  }

  _applyBgmMix() {
    if (!this._bgmEl) return;
    const mix = BGM_MIX[this.track] || BGM_MIX.menu;
    try {
      this._bgmEl.volume = Math.max(0, Math.min(1, this.volume * mix.vol));
      this._bgmEl.playbackRate = mix.rate;
    } catch { /* ignore */ }
  }

  setTrack(name) {
    if (!TRACKS[name]) return;
    this.track = name;
    this._musicStep = 0;
    // Play main battle music ONLY on the home/menu screen (gameplay & spin use their own audio!).
    if (name !== 'menu') {
      this.stopMusic();
      return;
    }
    if (this._bgmEl && !this._bgmFailed) {
      this._applyBgmMix();
      if (this.musicEnabled && this.volume > 0 && this._bgmEl.paused) {
        this._bgmEl.play().catch(() => { this._bgmPending = true; });
      }
      return;
    }
    if (this.musicEnabled && this._musicTimer) {
      this.stopMusic();
      this.startMusic();
    }
  }

  _playMusicStep() {
    if (!this.musicEnabled || this.track !== 'menu') return;
    const ctx = this.unlock();
    if (!ctx || !this.musicGain || ctx.state !== 'running') return;
    const tr = TRACKS[this.track] || TRACKS.menu;
    const note = tr.melody[this._musicStep % tr.melody.length];
    this._playOn(this.musicGain, note, (tr.bpmMs / 1000) * 0.85, tr.leadType, tr.leadGain, 0);
    if (this._musicStep % 4 === 0) {
      const bNote = tr.bass[Math.floor(this._musicStep / 4) % tr.bass.length];
      this._playOn(this.musicGain, bNote, (tr.bpmMs / 1000) * 2.2, tr.bassType, tr.bassGain, 0);
    }
    if (tr.perc && this._musicStep % 2 === 0) {
      this._playOn(this.musicGain, tr.percFreq, 0.08, 'triangle', 0.14, 0, 48);
    }
    this._musicStep++;
  }

  startMusic() {
    if (!this.musicEnabled || this.volume <= 0) return;
    if (this.track !== 'menu') {
      this.stopMusic();
      return;
    }
    const bgm = this._ensureBgm();
    if (bgm && !this._bgmFailed) {
      this._applyBgmMix();
      this._bgmPending = false;
      const p = bgm.play?.();
      if (p && typeof p.catch === 'function') {
        p.catch(() => { this._bgmPending = true; });
      }
      return;
    }
    // Headless / fallback procedural loop only if WAV unavailable
    this.unlock();
    this._reconnectOutput();
    this._syncGains();
    if (this._musicTimer) return;
    const tr = TRACKS[this.track] || TRACKS.menu;
    this._playMusicStep();
    if (typeof setInterval !== 'undefined') {
      const id = setInterval(() => this._playMusicStep(), tr.bpmMs);
      this._musicTimer = id;
      this._musicTimers.add(id);
      if (typeof window !== 'undefined') {
        if (!window.__ffMusicTimers) window.__ffMusicTimers = [];
        window.__ffMusicTimers.push(id);
      }
    }
  }

  stopMusic() {
    this._bgmPending = false;
    if (this._bgmEl) {
      try { this._bgmEl.pause(); } catch { /* ignore */ }
    }
    if (this._musicTimer) {
      clearInterval(this._musicTimer);
      this._musicTimer = null;
    }
    for (const id of this._musicTimers) clearInterval(id);
    this._musicTimers.clear();
    if (typeof window !== 'undefined' && Array.isArray(window.__ffMusicTimers)) {
      for (const id of window.__ffMusicTimers) clearInterval(id);
      window.__ffMusicTimers.length = 0;
    }
  }

  // 22 Distinct Action SFX!
  click()     { this.tone(560, 0.045, 'triangle', 0.16, 0, 420); }
  tab()       { this.tone(680, 0.04, 'sine', 0.14, 0, 520); }
  lock()      { this.tone(760, 0.055, 'square', 0.11, 0, 500); }
  nudge()     { this.tone(360, 0.085, 'triangle', 0.19, 0, 560); }
  rotate()    { this.tone(310, 0.06, 'triangle', 0.17, 0, 440); this.tone(440, 0.07, 'triangle', 0.17, 0.06, 600); }
  spin() {
    // Cool mechanical slot lever clunk + rapid ascending reel ticks + lock chime
    this.tone(128, 0.065, 'triangle', 0.22, 0, 78);
    this.tone(240, 0.04, 'square', 0.11, 0.03, 180);
    [290, 355, 430, 515, 610, 720].forEach((f, i) => this.tone(f, 0.032, 'triangle', 0.11, 0.06 + i * 0.055, f * 1.12));
    this.tone(195, 0.05, 'square', 0.12, 0.41, 110);
  }
  _preloadRealSfx() {
    if (this._sfxLoading || !this.ctx || typeof fetch !== 'function') return;
    this._sfxLoading = true;
    const ctxRef = this.ctx;
    for (const [key, url] of Object.entries(REAL_SFX_URLS)) {
      if (this._sfxBuffers[key]) continue;
      fetch(url)
        .then((r) => (r.ok ? r.arrayBuffer() : null))
        .then((ab) => (ab && ctxRef && typeof ctxRef.decodeAudioData === 'function' ? ctxRef.decodeAudioData(ab) : null))
        .then((buf) => { if (buf) this._sfxBuffers[key] = buf; })
        .catch(() => { /* fallback synth remains active */ });
    }
  }

  _pickSfxKey(key) {
    const pool = REAL_SFX_POOLS[key];
    if (pool && pool.length) {
      return pool[Math.floor(Math.random() * pool.length)];
    }
    return key;
  }

  _playRealSfx(key, gain = 0.80, pitchSpread = 0.06) {
    if (!this.sfxEnabled || this.volume <= 0) return false;
    const chosen = this._pickSfxKey(key);
    const url = REAL_SFX_URLS[chosen];
    if (!url) return false;
    const ctx = this.unlock();
    const buf = this._sfxBuffers[chosen];
    const outBus = this.sfxRawGain || this.sfxGain;
    if (ctx && outBus && buf && ctx.state === 'running') {
      try {
        const src = ctx.createBufferSource();
        const g = ctx.createGain();
        src.buffer = buf;
        if (pitchSpread > 0) src.playbackRate.value = 1 + (Math.random() * 2 - 1) * pitchSpread;
        g.gain.value = gain;
        src.connect(g);
        g.connect(outBus);
        this._activeOscs.add(src);
        this._activeSfxOscs.add(src);
        src.onended = () => { this._activeOscs.delete(src); this._activeSfxOscs.delete(src); };
        src.start(0);
        return true;
      } catch { /* fall through */ }
    }
    if (typeof Audio !== 'undefined' && !this._sfxFallbackFailed[chosen]) {
      try {
        const el = new Audio(url);
        el.volume = Math.max(0, Math.min(1, this.volume * gain));
        if (pitchSpread > 0) el.playbackRate = 1 + (Math.random() * 2 - 1) * pitchSpread;
        this._activeWavEls.add(el);
        el.onended = () => this._activeWavEls.delete(el);
        el.onerror = () => { this._sfxFallbackFailed[chosen] = true; this._activeWavEls.delete(el); };
        el.play().catch(() => this._activeWavEls.delete(el));
        return true;
      } catch { /* fall through */ }
    }
    return false;
  }

  slash() {
    if (this._playRealSfx('slash', 0.72, 0.08)) return;
    this._noiseBurst(0.065, 0.13);
    this.tone(920, 0.055, 'sawtooth', 0.12, 0, 260);
    this.tone(1320, 0.035, 'triangle', 0.08, 0.01, 640);
  }
  clash() {
    if (this._playRealSfx('clash', 0.70, 0.07)) return;
    this._noiseBurst(0.055, 0.15);
    this.tone(1480, 0.12, 'triangle', 0.14, 0, 1120);
  }
  fireWhoosh() {
    if (this._playRealSfx('fire_whoosh', 0.74, 0.08)) return;
    this._noiseBurst(0.18, 0.16);
  }
  reelStop()  { this.tone(215, 0.045, 'square', 0.12, 0, 105); }
  match()     { if (this._playRealSfx('gem', 0.72, 0.04)) return; [440, 554.37, 659.25, 880].forEach((f, i) => this.tone(f, 0.17, 'triangle', 0.22, i * 0.05)); }
  jackpot()   { this._playRealSfx('gem', 0.85, 0.02); [523.25, 659.25, 783.99, 1046.5, 1318.5].forEach((f, i) => this.tone(f, 0.28, 'triangle', 0.24, i * 0.055)); }
  chest()     { this._playRealSfx('coin', 0.82, 0.03); [392, 493.88, 587.33, 783.99, 987.77].forEach((f, i) => this.tone(f, 0.24, 'triangle', 0.20, i * 0.07)); }
  coin()      { if (this._playRealSfx('coin', 0.72, 0.05)) return; this.tone(988, 0.06, 'sine', 0.20, 0); this.tone(1319, 0.13, 'sine', 0.20, 0.055); }
  buy()       { if (this._playRealSfx('coin', 0.78, 0.03)) return; this.tone(620, 0.06, 'triangle', 0.18, 0, 740); this.tone(880, 0.11, 'triangle', 0.20, 0.06); }
  equip()     { this.tone(290, 0.07, 'square', 0.12, 0, 460); this.tone(520, 0.06, 'triangle', 0.15, 0.05); }
  absorb()    { this.tone(180, 0.22, 'sawtooth', 0.14, 0, 540); this.tone(480, 0.16, 'sine', 0.18, 0.12, 760); }
  hit() {
    if (this._playRealSfx('hit', 0.78, 0.08)) return;
    this._noiseBurst(0.05, 0.09); this.tone(145, 0.055, 'square', 0.08, 0, 68);
  }
  crit() {
    if (this._playRealSfx('crit', 0.88, 0.05)) return;
    this._noiseBurst(0.08, 0.14); this.tone(260, 0.08, 'sawtooth', 0.14, 0, 88); this.tone(820, 0.1, 'triangle', 0.14, 0.01, 460);
  }
  fireball() {
    if (this._playRealSfx('fireball', 0.80, 0.05)) {
      this._playRealSfx('fire_whoosh', 0.45, 0.08);
      return;
    }
    // Layered roaring blaze: sub ignition boom + crackle burst + flame whoosh tail
    this._noiseBurst(0.28, 0.22, 0);
    this._noiseBurst(0.16, 0.18, 0.05);
    this.tone(115, 0.26, 'sawtooth', 0.18, 0, 42);
    this.tone(290, 0.19, 'triangle', 0.15, 0.02, 74);
    this.tone(620, 0.05, 'square', 0.05, 0.08, 220);
  }
  lightning() {
    if (this._playRealSfx('spell', 0.82, 0.06)) return;
    this._noiseBurst(0.11, 0.18); this.tone(1180, 0.06, 'square', 0.10, 0, 260); this.tone(860, 0.08, 'square', 0.08, 0.05, 190);
  }
  arrow() {
    if (this._playRealSfx('arrow', 0.90, 0.06)) return;
    this.tone(920, 0.05, 'triangle', 0.09, 0, 340);
  }
  shield() {
    if (this._playRealSfx('shield', 0.72, 0.05)) return;
    this.tone(440, 0.12, 'sine', 0.16, 0, 620);
  }
  hurt()      { if (this._playRealSfx('hurt', 0.65, 0.08)) return; this.hit(); }
  death()     { if (this._playRealSfx('death', 0.82, 0.06)) return; this._noiseBurst(0.14, 0.13); this.tone(160, 0.18, 'sawtooth', 0.10, 0, 55); }
  heal()      { this.tone(520, 0.11, 'sine', 0.14, 0, 680); this.tone(680, 0.14, 'sine', 0.14, 0.06, 860); }
  evolve()    { [330, 440, 554.37, 659.25, 880].forEach((f, i) => this.tone(f, 0.24, 'sine', 0.22, i * 0.065)); }
  waveClear() { [392, 493.88, 587.33, 783.99, 987.77].forEach((f, i) => this.tone(f, 0.26, 'triangle', 0.24, i * 0.065)); }
  levelClear() {
    [261.63, 329.63, 392, 523.25, 659.25, 783.99, 1046.5].forEach((f, i) => this.tone(f, 0.34, 'triangle', 0.25, i * 0.07));
    this.tone(523.25, 0.48, 'sine', 0.18, 0.42);
  }
  levelUp()   { this.levelClear(); }
  bossHorn()  {
    if (this._playRealSfx('boss', 0.88, 0.04)) return;
    this.tone(110, 0.44, 'sawtooth', 0.22, 0, 92); this.tone(82.4, 0.55, 'sawtooth', 0.18, 0.09, 70);
  }
  victory()   { [392, 523.25, 659.25, 783.99, 1046.5].forEach((f, i) => this.tone(f, 0.32, 'triangle', 0.26, i * 0.085)); }
  defeat()    { [293.66, 261.63, 220, 164.81].forEach((f, i) => this.tone(f, 0.30, 'sawtooth', 0.17, i * 0.1)); }

  // 10 Distinct Characterful Emote Sound Effects (with full multi-note PCM WAV fallback for mobile WebViews!)
  emote(id) {
    if (!this.sfxEnabled) return;
    const patterns = {
      emote_gg:     { notes: [[523.25,0.14,'triangle',0.26,0],[659.25,0.14,'triangle',0.26,0.055],[783.99,0.16,'triangle',0.28,0.11],[1046.5,0.22,'triangle',0.3,0.165]], wav: [[523,0.09,0.4],[659,0.09,0.4],[784,0.1,0.42],[1047,0.16,0.44]] },
      emote_charge: { notes: [[196,0.16,'sawtooth',0.22,0,261.63],[261.63,0.16,'sawtooth',0.24,0.1,329.63],[392,0.34,'sawtooth',0.26,0.2,392]], wav: [[262,0.1,0.42],[330,0.1,0.44],[392,0.22,0.46]] },
      emote_hold:   { notes: [[220,0.18,'square',0.2,0,175],[440,0.24,'triangle',0.22,0.02,330]], wav: [[220,0.12,0.44],[330,0.16,0.42]] },
      emote_nice:   { notes: [[880,0.14,'sine',0.24,0,915],[1108.73,0.14,'sine',0.24,0.05,1152],[1318.5,0.18,'sine',0.26,0.1,1370]], wav: [[880,0.08,0.38],[1109,0.08,0.38],[1319,0.14,0.42]] },
      emote_crown:  { notes: [[392,0.24,'triangle',0.22,0],[493.88,0.24,'triangle',0.2,0],[587.33,0.34,'triangle',0.24,0.14],[783.99,0.36,'triangle',0.26,0.16]], wav: [[392,0.1,0.4],[587,0.12,0.42],[784,0.2,0.46]] },
      emote_laugh:  { notes: [[520,0.065,'triangle',0.26,0,440],[620,0.065,'triangle',0.26,0.07,520],[480,0.065,'triangle',0.26,0.14,410],[580,0.065,'triangle',0.26,0.21,490]], wav: [[520,0.06,0.42],[620,0.06,0.42],[480,0.06,0.42],[580,0.08,0.44]] },
      emote_boom:   { notes: [[150,0.32,'sawtooth',0.28,0,38],[95,0.26,'sine',0.3,0,32]], wav: [[160,0.14,0.48],[95,0.16,0.48],[60,0.18,0.46]] },
      emote_ez:     { notes: [[420,0.09,'sine',0.26,0,740],[740,0.16,'triangle',0.26,0.09,980]], wav: [[440,0.08,0.4],[740,0.12,0.42],[980,0.12,0.4]] },
      emote_cold:   { notes: [[987.77,0.2,'sine',0.22,0,965],[1318.5,0.22,'sine',0.22,0.06,1290],[1661.2,0.24,'sine',0.22,0.12,1630]], wav: [[988,0.1,0.36],[1319,0.1,0.38],[1661,0.16,0.38]] },
      emote_rip:    { notes: [[329.63,0.24,'triangle',0.26,0,315],[311.13,0.24,'triangle',0.26,0.1,298],[246.94,0.24,'triangle',0.26,0.2,236],[196,0.28,'triangle',0.26,0.3,186]], wav: [[330,0.12,0.4],[311,0.12,0.4],[247,0.12,0.42],[196,0.2,0.44]] },
    };
    const p = patterns[id] || patterns.emote_gg;
    const ctx = this.unlock();
    if (ctx && ctx.state === 'running' && this.sfxGain) {
      if (id === 'emote_hold') this._noiseBurst(0.06, 0.16);
      if (id === 'emote_boom') this._noiseBurst(0.26, 0.24);
      for (const [f, d, type, gp, del, slide] of p.notes) {
        this._playOn(this.sfxGain, f, d, type, gp, del, slide || null);
      }
    } else {
      this._playWav(`em_${id}`, p.wav);
    }
  }
}

// Kill any stale previously-loaded AudioManager timers/nodes when module reloads in WebView
if (typeof window !== 'undefined' && window.__ffAudio && typeof window.__ffAudio.stopMusic === 'function') {
  try {
    window.__ffAudio.stopMusic();
    window.__ffAudio._stopAllNodes?.();
    window.__ffAudio._stopAllWav?.();
    window.__ffAudio._closeContext?.();
  } catch { /* ignore */ }
}

export const audio = new AudioManager();

if (typeof window !== 'undefined') {
  window.__ffAudio = audio;
  window.addEventListener?.('pagehide', () => { try { audio.stopMusic(); audio._stopAllNodes(); audio._stopAllWav(); } catch { /* ignore */ } });
}
