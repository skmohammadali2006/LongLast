/**
 * FATEFORGE — Seeded RNG Service with independent split streams.
 * Algorithm: Mulberry32 (fast, deterministic, well-distributed for games).
 */

export function hashSeed(input) {
  const str = String(input ?? 'FATEFORGE');
  let h = 2166136261 >>> 0;
  for (let i = 0; i < str.length; i++) {
    h ^= str.charCodeAt(i);
    h = Math.imul(h, 16777619);
  }
  return h >>> 0;
}

export class SeededRng {
  constructor(seed) {
    this.seed = (typeof seed === 'number' ? seed : hashSeed(seed)) >>> 0;
    this.state = this.seed;
    this.calls = 0;
  }

  /** Returns float in [0, 1). */
  next() {
    this.calls++;
    let t = (this.state += 0x6d2b79f5);
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  }

  /** Returns integer in [min, max] inclusive. */
  int(min, max) {
    return min + Math.floor(this.next() * (max - min + 1));
  }

  /** Returns true with probability p. */
  chance(p) {
    return this.next() < p;
  }

  /** Picks one element uniformly from non-empty array. */
  pick(arr) {
    if (!arr.length) throw new Error('SeededRng.pick called on empty array');
    return arr[Math.floor(this.next() * arr.length)];
  }

  /** Picks one entry from [{ item, weight }] using weighted sampling. */
  weighted(entries) {
    let total = 0;
    for (const e of entries) {
      if (e.weight > 0) total += e.weight;
    }
    if (total <= 0) throw new Error('SeededRng.weighted total weight must be > 0');
    let r = this.next() * total;
    for (const e of entries) {
      if (e.weight <= 0) continue;
      r -= e.weight;
      if (r < 0) return e.item;
    }
    return entries[entries.length - 1].item;
  }

  /** Snapshot state for deterministic save/load. */
  snapshot() {
    return { seed: this.seed, state: this.state, calls: this.calls };
  }

  static restore(snap) {
    const r = new SeededRng(snap.seed);
    r.state = snap.state >>> 0;
    r.calls = snap.calls || 0;
    return r;
  }
}

export class RngService {
  constructor(seedStr) {
    this.seedLabel = String(seedStr || 'FATE-' + Math.floor(Math.random() * 999999));
    this.baseSeed = hashSeed(this.seedLabel);
    this.streams = {
      slot: new SeededRng(this.baseSeed ^ 0x9e3779b9),
      combat: new SeededRng(this.baseSeed ^ 0x85ebca6b),
      rewards: new SeededRng(this.baseSeed ^ 0xc2b2ae35),
      enemies: new SeededRng(this.baseSeed ^ 0x27d4eb2f),
    };
  }

  stream(name) {
    const s = this.streams[name];
    if (!s) throw new Error(`Unknown RNG stream: ${name}`);
    return s;
  }

  snapshot() {
    const streams = {};
    for (const [k, v] of Object.entries(this.streams)) {
      streams[k] = v.snapshot();
    }
    return { seedLabel: this.seedLabel, baseSeed: this.baseSeed, streams };
  }

  static restore(snap) {
    const svc = new RngService(snap.seedLabel);
    svc.baseSeed = snap.baseSeed >>> 0;
    for (const [k, v] of Object.entries(snap.streams || {})) {
      svc.streams[k] = SeededRng.restore(v);
    }
    return svc;
  }
}
