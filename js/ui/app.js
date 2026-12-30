/**
 * LongLast — Bulletproof Game Controller (Zero Dead Buttons, Zero Duplicate Loops).
 * Fixes:
 *  - Generation-guarded single RAF loop (rafGen)
 *  - ResizeObserver + hitTestClient() exact mapping at every viewport size
 *  - Real Pause modal during combat (freezes simulation cleanly)
 *  - Wall-clock guaranteed spin completion (never deadlocks)
 *  - Clean Cancel banners for Absorb & Wild targeting modes
 *  - Zero AI-slop text; sharp, premium arcade buttons
 */
import {
  BIOMES, COMMANDERS, UNITS, EVOLUTIONS, BOSSES, RIVALS,
  SYMBOLS, CORES, RELICS, EQUIPMENT, WAVES, SYNERGIES, DESTINY_MODS, IMPRINTS, TRAITS, ELEMENTS,
} from '../data/content.js';
import { RngService } from '../core/rng.js';
import { validateContent } from '../core/registry.js';
import {
  createSlotState, getProbabilityTable, toggleLock, clearLocks,
  convertCellToWild, spinMachine, rerollColumn, nudgeColumn, rotate2x2, FORTUNE_THRESHOLD,
} from '../core/slot_engine.js';
import { ACHIEVEMENTS, evaluateAchievements } from '../core/achievements.js';
import { drawShopScene } from './art_views.js';
import { evaluateGrid } from '../core/payline.js';
import {
  createUnit, computeEffectiveStats, previewAbsorb, applyAbsorb, rollTrait,
  evolveUnit, getUnitAbility, getUnitColor, syncUidCounter,
} from '../core/units.js';
import { createEconomy, addShards, spendGold, spendGems, spendCoins, addBandages, spendBandages, spendColReroll, SHARDS_PER_SUMMON } from '../core/economy.js';
import { generateRewardChoices } from '../core/rewards.js';
import { generateShopOffers } from '../core/shop.js';
import { createCombatSim, stepCombat, commandUnitMove, commandSquadRally, triggerForgeSurge, swapCombatAlly, deployReserveAlly, useBandage, computeArmyPower, DT } from '../core/combat.js';
import { DEBT_PACTS, computeActiveBonds, generateMapChoices, buildEndlessWave, buildBossRushWave, getDailyChallenge } from '../core/map.js';
import { saveRun, loadRun, clearRun, loadMeta, saveMeta, META_UPGRADES } from '../core/save.js';
import {
  getActiveAccount, saveAccount, signUp, signIn, signOutToGuest,
  grantXp, xpForNextLevel, buyStoreItem, STORE_ITEMS, CURRENCY_PACKS,
  AVATAR_CHOICES, FRAME_COLORS, TITLE_BADGES, listAccounts, switchAccount, renameAccount,
  updateAccountProfile, changeAccountPassword,
  loadBattleReports, saveBattleReport, clearBattleReports,
} from '../core/accounts.js';
import { audio } from '../core/audio.js';
import { initSentry, addBreadcrumb, captureError } from '../core/sentry_logger.js';
import { initPostHog, trackScreen, captureEvent } from '../core/posthog_analytics.js';
import {
  isAuthGateDone, markAuthGateDone, isCloudSignedIn, isDirty, getSyncStatus, onSyncStatusChange,
  cloudSignUp, cloudSignIn, cloudSignOut, cloudResetPassword, submitDeletionRequest, formatConfigError,
  registerSnapshotProvider, retryPendingSync,
  buildFullLocalSnapshot, pushFullSnapshot, pullFullSnapshot, writeRestoredRawStorage, scheduleCloudSync,
} from '../core/supabase_sync.js';
import { createTebexCheckout, getTebexOrderStatus } from '../core/tebex.js';
import { CURRENT_VERSION, checkForUpdate } from '../core/updater.js';
import { GAME_VERSION, LEGAL_TABS, SUPPORT_EMAIL, getLegalHtml, saveBugReport } from '../data/legal.js';
import { EMOTES, getEmoteById, getOwnedEmotes, emoteSvg } from '../data/emotes.js';
import {
  CUSTOM_CLASSES, CUSTOM_ELEMENTS, CUSTOM_TRAITS, CUSTOM_COLORS, CUSTOM_CRESTS, MAX_STAT_POINTS,
  loadCustomHeroes, saveCustomHero, deleteCustomHero, buildCustomUnit,
} from '../core/custom_heroes.js';
import {
  ARENA_ORDER, ARENA_MAPS, NODE_STYLE, mapNodeSvg, getNextArenaBiome,
  createArenaMapProgress, getMapNode, markMapNodeCleared, isArenaCleared, buildMapNodeWave,
} from '../data/arena_maps.js';
import { getSpriteDataUrl, getHdSpriteDataUrl, initHdSprites, onHdSpritesReady } from './sprites.js';
import { BattleRenderer } from './battle_renderer.js';
import { SlotRenderer } from './slot_renderer.js';
import { CoverFx } from './cover_fx.js';

// Begin chroma-keying HD hero/enemy portraits immediately on boot so Title/Account/Store never show magenta JPGs!
initHdSprites();
onHdSpritesReady((id) => {
  if (typeof document === 'undefined') return;
  const fresh = getHdSpriteDataUrl(id);
  document.querySelectorAll(`[data-hd-portrait="${id}"]`).forEach((img) => {
    img.src = fresh;
  });
});
const hdImgAttr = (id) => `src="${getHdSpriteDataUrl(id)}" data-hd-portrait="${id}"`;
const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (ch) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[ch]));
const safeColor = (c, fb = '#f6cf5e') => (typeof c === 'string' && /^#[0-9a-fA-F]{6}$/.test(c)) ? c : fb;
const swordSvg = (color = '#cbd5e1', glow = '#94a3b8') => `<svg viewBox="0 0 40 40" aria-hidden="true">
  <defs><linearGradient id="sg_${color.slice(1)}" x1="0" y1="1" x2="1" y2="0"><stop offset="0%" stop-color="${glow}"/><stop offset="55%" stop-color="${color}"/><stop offset="100%" stop-color="#ffffff"/></linearGradient></defs>
  <path d="M32 6L28 15L15 28L11 24L24 11L32 6Z" fill="url(#sg_${color.slice(1)})" stroke="#140e14" stroke-width="1.8" stroke-linejoin="round"/>
  <path d="M12 22L18 28M10 27L6 31M7 33L11 29" stroke="#f6cf5e" stroke-width="2.6" stroke-linecap="round"/>
  <circle cx="6.5" cy="32.5" r="2.2" fill="${color}" stroke="#140e14" stroke-width="1.2"/>
</svg>`;
const getEquippedSword = () => STORE_ITEMS.find((x) => x.type === 'sword' && x.id === (account?.equippedSword || 'sword_iron')) || STORE_ITEMS.find((x) => x.id === 'sword_iron');
const syncEmbersTo = (val) => {
  const n = Math.max(0, Math.floor(Number(val) || 0));
  meta.embers = n;
  if (account) { account.embers = n; saveAccount(account); }
  saveMeta(meta);
  scheduleCloudSync(getCloudSnapshot);
};

const root = document.getElementById('app');

const ICO = {
  coin: getSpriteDataUrl('coin', 2),
  heart: getSpriteDataUrl('heart', 2),
  reroll: getSpriteDataUrl('reroll', 2),
  wild: getSpriteDataUrl('wild_pip', 2),
  sword: getSpriteDataUrl('sword', 2),
  skull: getSpriteDataUrl('skull', 2),
  shield: getSpriteDataUrl('shield', 2),
  gem: getSpriteDataUrl('gem', 2),
  potion: getSpriteDataUrl('potion', 2),
  flame: getSpriteDataUrl('flame', 2),
  scroll: getSpriteDataUrl('scroll', 2),
};

const CORE_ICONS = ['gem', 'wild', 'scroll', 'flame', 'shield'];
const RELIC_ICONS = ['coin', 'shield', 'potion', 'flame', 'scroll'];
function pickTrayIcon(kind, id) {
  let h = 0;
  for (let i = 0; i < id.length; i++) h = (h * 31 + id.charCodeAt(i)) >>> 0;
  if (kind === 'core') return ICO[CORE_ICONS[h % CORE_ICONS.length]];
  if (kind === 'relic') return ICO[RELIC_ICONS[h % RELIC_ICONS.length]];
  return ICO.sword;
}

let state = null;
let meta = loadMeta();
let account = getActiveAccount();
if (!Array.isArray(meta.unlocks)) meta.unlocks = [];
{
  const syncedEmb = Math.max(0, Math.floor(Number(meta.embers) || 0), Math.floor(Number(account?.embers) || 0));
  meta.embers = syncedEmb;
  if (account) account.embers = syncedEmb;
  saveMeta(meta);
  if (account) saveAccount(account);
}
const reconcileEmbers = () => {
  const n = Math.max(0, Math.floor(Number(meta.embers) || 0), Math.floor(Number(account?.embers) || 0));
  meta.embers = n;
  if (account) account.embers = n;
  return n;
};
let screen = 'splash'; // 'splash' | 'menu' | 'prep' | 'combat' | 'reward' | 'results'
let authTab = 'signin';
let modal = null;
let packCheckoutBusy = false;
let paused = false;
let selectedUnitUid = null;
let absorbMode = false;
let wildConvertMode = false;
let nudgeMode = false;
let rotateMode = false;
let rallyMode = false;
let emoteTrayOpen = false;
let emoteBannerTimer = null;
let dragUnitUid = null;
let dragPos = null;
let codexTab = 'units';
let codexSelectedId = 'vanguard';
let selectedMetaNode = 'start_gold';
let legalTab = 'about';
let accountTab = 'hub';
let reportFilter = 'all';
let expandedReportId = null;
let selectedMapNodeId = null;
let heroDraft = {
  id: null, name: 'Dawn Warden', baseId: 'vanguard', element: 'fire', trait: 'loyal',
  primary: '#f6cf5e', secondary: '#38bdf8', crest: '★', stats: { hp: 3, atk: 3, arm: 2, spd: 2 },
};
let chestLoot = null;
let lastBattleReport = [];
let combatSim = null;
let combatSpeed = 1;
let menuSeedInput = 'FORGE-777';
let menuCommanderId = 'forgemaster';
let menuMode = 'campaign'; // 'campaign' | 'boss_rush' | 'daily' | 'lab'
let menuStartStage = 1; // 1 = Glade, 4 = Cavern, 7 = Canyon, 10 = Frostveil
let menuBiome = 'ashen_sanctum';
let mpState = null; // Real 2P Hotseat VS state: { round, p1Wins, p2Wins, turn: 1|2, p1Units, p2Units }
let pendingFight = false; // Fixes "click 2 times for fight" when spin is finishing!
let toastTimer = null;

let battleRenderer = null;
let slotRenderer = null;
let coverFx = null;
let resizeObs = null;
let mainRaf = null;
let rafGen = 0; // Guarantees only ONE active RAF loop ever runs
let lastFrameTs = 0;
let combatAccum = 0;

const titlePreviewUnits = [
  { ...createUnit('ironclad', 0, 2), currentHp: 310 },
  { ...createUnit('vanguard', 1, 2), currentHp: 210 },
  { ...createUnit('skirmisher', 2, 0), currentHp: 135 },
  { ...createUnit('arcanist', 0, 0), currentHp: 145 },
];

const validation = validateContent();
if (!validation.ok) console.error('Validation failed:', validation.errors);

const STAGE_BIOMES = {
  1: 'ashen_sanctum',
  4: 'deep_cavern',
  7: 'redrock_canyon',
  10: 'frostveil_citadel',
  13: 'sky_citadel',
  16: 'sunken_sanctum',
  19: 'obsidian_caldera',
  22: 'starlight_nexus',
};

function getWaveDef(waveNum = state?.wave || 1) {
  if (state?.activeRivalWave) {
    return state.preferredBiome ? { ...state.activeRivalWave, biome: state.preferredBiome } : state.activeRivalWave;
  }
  if (state?.activeMapWave) {
    return state.activeMapWave;
  }
  if (state?.mode === 'boss_rush') {
    const bw = buildBossRushWave(waveNum);
    return state.preferredBiome && waveNum === 1 ? { ...bw, biome: state.preferredBiome } : bw;
  }
  if (state?.mode === 'infinite' || state?.endless) {
    return buildEndlessWave(waveNum, state.preferredBiome);
  }
  const base = waveNum <= WAVES.length ? WAVES[waveNum - 1] : buildEndlessWave(waveNum, state.preferredBiome);
  if (state?.preferredBiome) {
    return { ...base, biome: state.preferredBiome };
  }
  return base;
}
function getCommander() {
  return COMMANDERS[state?.commanderId || menuCommanderId] || COMMANDERS.forgemaster;
}

function showToast(msg, ms = 1900) {
  if (toastTimer) clearTimeout(toastTimer);
  let el = document.querySelector('.toast');
  if (!el) {
    el = document.createElement('div');
    el.className = 'toast';
    document.body.appendChild(el);
  }
  el.textContent = msg;
  toastTimer = setTimeout(() => {
    const t = document.querySelector('.toast');
    if (t) t.remove();
  }, ms);
}

function addLog(msg) {
  if (!state) return;
  state.logs.unshift(msg);
  if (state.logs.length > 20) state.logs.pop();
}
function recordDiscovery(kind, id) {
  if (!id) return false;
  const map = {
    unit: 'discoveredUnits',
    evo: 'discoveredEvolutions',
    core: 'discoveredCores',
    relic: 'discoveredRelics',
    equipment: 'discoveredEquipment',
    boss: 'discoveredBosses',
  };
  const key = map[kind];
  if (!key) return false;
  if (!Array.isArray(meta[key])) meta[key] = [];
  if (!meta[key].includes(id)) {
    meta[key].push(id);
    saveMeta(meta);
    return true;
  }
  return false;
}
function getRng() { return RngService.restore(state.rngSnap); }
function syncRng(rng) { state.rngSnap = rng.snapshot(); }
let _restoringCloud = false;
function getCloudSnapshot() {
  return buildFullLocalSnapshot({
    meta,
    account,
    customHeroes: loadCustomHeroes(),
    // Include ALL local battle reports (including Guest history) when syncing/migrating!
    battleReports: loadBattleReports(null),
    audioPrefs: { sfxEnabled: audio.sfxEnabled, musicEnabled: audio.musicEnabled, volume: audio.volume },
  });
}

function applyCloudSnapshot(snap) {
  if (!snap) return false;
  _restoringCloud = true;
  try {
    writeRestoredRawStorage(snap);
    meta = loadMeta();
    const a = snap.accountSnapshot || {};
    const p = snap.profile || {};
    if (Object.keys(a).length || Object.keys(p).length) {
      account.username = a.username || p.username || account.username;
      account.avatar = a.avatar || p.avatar || account.avatar;
      account.frameColor = Math.max(1, Math.min(6, Number(a.frameColor ?? p.frame_color ?? account.frameColor) || 1));
      account.titleBadge = a.titleBadge || p.title_badge || account.titleBadge;
      account.bio = a.bio || p.bio || account.bio;
      account.level = Math.max(1, Number(a.level ?? p.level ?? account.level) || 1);
      account.xp = Math.max(0, Number(a.xp ?? p.xp ?? account.xp) || 0);
      // Trust cloud balance verbatim so spent Embers are NEVER resurrected!
      const cloudEmbers = a.embers ?? p.embers;
      if (cloudEmbers !== undefined && cloudEmbers !== null && Number.isFinite(Number(cloudEmbers))) {
        account.embers = Math.max(0, Math.floor(Number(cloudEmbers)));
        meta.embers = account.embers;
      }
      account.bankedGems = Math.max(0, Math.floor(Number(a.bankedGems ?? p.banked_gems ?? 0) || 0));
      account.bankedCoins = Math.max(0, Math.floor(Number(a.bankedCoins ?? p.banked_coins ?? 0) || 0));
      if (Array.isArray(a.ownedItems)) account.ownedItems = [...a.ownedItems];
      if (a.equippedTheme || p.equipped_theme) account.equippedTheme = a.equippedTheme || p.equipped_theme;
      if (a.equippedSword || p.equipped_sword) account.equippedSword = a.equippedSword || p.equipped_sword;
      if (a.activeCustomHeroId !== undefined) account.activeCustomHeroId = a.activeCustomHeroId;
      if (a.starterHeroId !== undefined) account.starterHeroId = a.starterHeroId;
      if (Array.isArray(a.purchaseHistory)) account.purchaseHistory = [...a.purchaseHistory];
      if (a.stats && typeof a.stats === 'object') account.stats = { ...account.stats, ...a.stats };
      if (a.prefs && typeof a.prefs === 'object') account.prefs = { ...account.prefs, ...a.prefs };
      const st = getSyncStatus();
      if (st.userId) account.cloudUserId = st.userId;
      saveMeta(meta);
      saveAccount(account);
    }
    if (snap.audioPrefs && typeof snap.audioPrefs === 'object') {
      if (typeof snap.audioPrefs.sfxEnabled === 'boolean') audio.setSfx(snap.audioPrefs.sfxEnabled);
      if (typeof snap.audioPrefs.musicEnabled === 'boolean') audio.setMusic(snap.audioPrefs.musicEnabled);
      if (typeof snap.audioPrefs.volume === 'number' && Number.isFinite(snap.audioPrefs.volume)) audio.setVolume(snap.audioPrefs.volume);
    }
    applyAccountTheme();
    return true;
  } finally {
    _restoringCloud = false;
  }
}

registerSnapshotProvider(getCloudSnapshot);
initSentry();
initPostHog();
retryPendingSync();

onSyncStatusChange(() => {
  if (modal?.type === 'account' && accountTab === 'hub') renderModal();
});

function persist() {
  if (state && screen !== 'results' && account?.prefs?.autoSave !== false) {
    saveRun({ ...state, savedScreen: screen === 'combat' ? 'prep' : screen });
  }
  if (!_restoringCloud) scheduleCloudSync(getCloudSnapshot);
}
function stopLoop() {
  rafGen++;
  if (mainRaf) { cancelAnimationFrame(mainRaf); mainRaf = null; }
}
function cleanupObserver() {
  if (resizeObs) { resizeObs.disconnect(); resizeObs = null; }
}

function newRun(seed, commanderId = menuCommanderId, mode = menuMode) {
  const cmd = COMMANDERS[commanderId] || COMMANDERS.forgemaster;
  const daily = mode === 'daily' ? getDailyChallenge() : null;
  const runSeed = mode === 'daily' ? daily.seed : (seed || `FORGE-${Math.floor(100 + Math.random() * 899)}`);
  const rng = new RngService(runSeed);
  const eco = createEconomy();
  eco.gold = cmd.startingGold + (meta.unlocks?.includes('start_gold') ? 22 : 0);
  eco.essence = 2 + (meta.unlocks?.includes('start_essence') ? 2 : 0);
  eco.nudges = 1 + (meta.unlocks?.includes('start_nudge') ? 1 : 0);
  eco.rotates = 1 + (meta.unlocks?.includes('start_nudge') ? 1 : 0);
  eco.rerolls = cmd.startingRerolls;
  eco.wildTokens = cmd.startingWildTokens + (meta.unlocks?.includes('stage_frostveil') ? 1 : 0);
  eco.spinCost = cmd.spinCost;
  eco.colRerollCost = cmd.colRerollCost;
  if (account && (account.bankedGems > 0 || account.bankedCoins > 0)) {
    eco.gems = (eco.gems || 0) + Math.floor(account.bankedGems || 0);
    eco.coins = (eco.coins || 0) + Math.floor(account.bankedCoins || 0);
    account.bankedGems = 0;
    account.bankedCoins = 0;
    saveAccount(account);
  }

  const cores = [];
  const relics = [...(cmd.startingRelics || [])];
  const units = [];
  const starter = createUnit(cmd.startingUnit, 1, cmd.startingUnit === 'arcanist' ? 0 : 2);
  units.push(starter);
  recordDiscovery('unit', starter.baseId);
  const deployedStoreHeroes = [];
  if (account?.starterHeroId && (account.ownedItems || []).includes(account.starterHeroId)) {
    const sh = STORE_ITEMS.find((x) => x.id === account.starterHeroId && x.type === 'character' && x.unitId);
    if (sh) {
      const su = createUnit(sh.unitId, 0, sh.unitId === 'arcanist' || sh.unitId === 'skirmisher' ? 0 : 2, { advanced: true });
      su.name = sh.name;
      su.storeHeroId = sh.id;
      su.currentHp = computeEffectiveStats(su, relics).maxHp;
      units.push(su);
      deployedStoreHeroes.push(sh.id);
      recordDiscovery('unit', su.baseId);
    }
  }

  if (mode === 'boss_rush') {
    eco.gold = 140;
    eco.rerolls = 3;
    eco.wildTokens = 2;
    const bonusAlly = createUnit('wisp', 0, 0);
    units.push(bonusAlly);
  } else if (mode === 'daily' && daily) {
    if (daily.rule.id === 'double_wild') { eco.wildTokens += 2; cores.push('echo_core'); }
    else if (daily.rule.id === 'pack_hunt') { cores.push('pack_core'); units.push(createUnit('warg', 2, 1)); }
    else if (daily.rule.id === 'blood_pact') { cores.push('blood_core'); eco.gold += 40; }
    else if (daily.rule.id === 'no_reroll') { eco.rerolls = 0; eco.gold += 55; }
  } else if (mode === 'lab') {
    eco.gold = 999;
    eco.rerolls = 99;
    eco.wildTokens = 99;
    units.push(createUnit('ironclad', 0, 2));
    units.push(createUnit('skirmisher', 2, 0));
    units.push(createUnit('warg', 2, 1));
    units.push(createUnit('wisp', 0, 0));
    units.forEach((u) => { u.readyToEvolve = true; });
    cores.push('echo_core', 'pack_core');
    relics.push('whetstone', 'ember_sigil');
  }

  state = {
    seedLabel: rng.seedLabel,
    commanderId: cmd.id,
    mode,
    dailyRule: daily?.rule || null,
    endless: mode === 'infinite',
    rngSnap: rng.snapshot(),
    wave: mode === 'lab' ? menuStartStage : (mode === 'campaign' ? Math.min(12, menuStartStage) : 1),
    preferredBiome: menuBiome || STAGE_BIOMES[menuStartStage] || 'ashen_sanctum',
    arenaMap: createArenaMapProgress(menuBiome || STAGE_BIOMES[menuStartStage] || 'ashen_sanctum'),
    deployedStoreHeroes,
    activeMapNodeId: null,
    activeMapWave: null,
    returnToWorldMap: false,
    lives: mode === 'boss_rush' ? 2 : cmd.startingLives,
    armyCap: mode === 'lab' ? 9 : cmd.armyCapBase + (meta.unlocks?.includes('tactics_cap') ? 1 : 0),
    deployLimit: null, // null = ALL un-benched heroes fight; number = exact active squad count!
    economy: eco,
    slot: createSlotState(),
    units,
    cores,
    relics,
    inventoryEquipment: mode === 'lab' ? ['vampiric_fang', 'stormfeather', 'flame_blade'] : [],
    rewardChoices: [],
    mapChoices: [],
    shopState: null,
    pendingContract: null,
    fateDebt: 0,
    destinyMod: null,
    destinyRolledThisWave: false,
    order: 'balanced',
    stats: { spins: 0, matches: 0, jackpots: 0, summons: units.length, absorbs: 0, evolutions: 0, damageDealt: 0 },
    runLevel: 1,
    runXp: 0,
    morale: 0, // -10 to +20: real performance up/down momentum!
    winStreak: 0,
    lastGrade: 'B',
    lastBonusText: '',
    result: null,
    resultReason: '',
    logs: [daily ? `Daily: ${daily.rule.name}` : mode === 'boss_rush' ? 'Boss Rush: 5 Bosses!' : mode === 'lab' ? 'Build Lab: Test any build!' : 'Ready. Spin or tap Fight.'],
  };
  if (mode === 'campaign' && menuStartStage > 1) {
    const tier = Math.floor((menuStartStage - 1) / 3); // 1=Cavern, 2=Canyon, 3=Frost
    eco.gold += tier * 60;
    eco.gems = (eco.gems || 0) + tier;
    eco.coins = (eco.coins || 0) + tier * 2;
    eco.rerolls += tier;
    const bonusPool = ['ironclad', 'skirmisher', 'arcanist', 'wisp'];
    for (let i = 0; i < Math.min(bonusPool.length, tier + 1); i++) {
      if (state.units.length < state.armyCap) {
        const u = createUnit(bonusPool[i], i % 3, i < 2 ? 2 : 0, { advanced: tier >= 2, element: menuStartStage === 10 && i === 2 ? 'frost' : null });
        u.stars = Math.min(3, 1 + (tier >= 2 ? 1 : 0));
        u.readyToEvolve = tier >= 2;
        u.currentHp = computeEffectiveStats(u, state.relics).maxHp;
        state.units.push(u);
      }
    }
  }
  selectedUnitUid = starter.uid;
  absorbMode = false;
  wildConvertMode = false;
  nudgeMode = false;
  rotateMode = false;
  paused = false;
  modal = null;
  combatSim = null;
  screen = 'prep';
  captureEvent('run_started', { mode, commander_id: commanderId, biome: state.preferredBiome || 'ancient_forest' });
  if (mode !== 'lab') persist();
  render();
}

function continueSaved() {
  const loaded = loadRun();
  if (!loaded) { showToast('No saved run.'); return; }
  state = { fateDebt: 0, destinyMod: null, destinyRolledThisWave: false, mapChoices: [], endless: false, ...loaded.run };
  syncUidCounter(state.units);
  selectedUnitUid = state.units[0]?.uid || null;
  absorbMode = false;
  wildConvertMode = false;
  nudgeMode = false;
  rotateMode = false;
  paused = false;
  combatSim = null;
  modal = null;
  screen = 'prep';
  if (state.savedScreen === 'reward' && state.rewardChoices?.length) modal = { type: 'reward' };
  else if (state.mapChoices?.length) modal = { type: 'map' };
  if (!state.arenaMap) state.arenaMap = createArenaMapProgress(state.preferredBiome || 'ashen_sanctum');
  showToast(`Resumed Wave ${state.wave}`);
  render();
}

function getActiveUnits() {
  if (!state?.units?.length) return [];
  const eligible = state.units.filter((u) => !u.benched);
  const pool = eligible.length ? eligible : [state.units.find((u) => u.uid === selectedUnitUid) || state.units[0]];
  const rawLim = state.deployLimit;
  const lim = (rawLim === null || rawLim === undefined || rawLim === '' || rawLim === 'all') ? null : Number(rawLim);
  if (Number.isFinite(lim) && lim >= 1 && lim < pool.length) {
    return pool.slice(0, Math.floor(lim));
  }
  return pool;
}

function dedupeUnitPositions(units) {
  const used = new Set();
  for (const u of (units || [])) {
    let c = Math.max(0, Math.min(2, Math.round(u.col ?? 1)));
    let r = Math.max(0, Math.min(2, Math.round(u.row ?? 1)));
    if (used.has(`${c}:${r}`)) {
      outer: for (const cc of [2, 1, 0]) {
        for (const rr of [1, 0, 2]) {
          if (!used.has(`${cc}:${rr}`)) { c = cc; r = rr; break outer; }
        }
      }
    }
    u.col = c;
    u.row = r;
    used.add(`${c}:${r}`);
  }
}

function getBenchedUnits() {
  if (!state?.units?.length) return [];
  const activeIds = new Set(getActiveUnits().map((u) => u.uid));
  return state.units.filter((u) => !activeIds.has(u.uid));
}

function setDeployLimit(limit) {
  if (!state?.units?.length) return;
  if (limit === null || limit >= state.units.length) {
    state.deployLimit = null;
    for (const u of state.units) u.benched = false;
    dedupeUnitPositions(state.units);
    audio.click();
    showToast(`ALL ${state.units.length} heroes ready to fight!`);
  } else {
    const n = Math.max(1, Math.min(state.units.length, Number(limit)));
    state.deployLimit = n;
    let unbenched = state.units.filter((u) => !u.benched).length;
    if (unbenched < n) {
      for (const u of state.units) {
        if (unbenched >= n) break;
        if (u.benched) { u.benched = false; unbenched++; }
      }
    }
    audio.tab();
    showToast(`${n} hero${n > 1 ? 'es' : ''} fighting · ${state.units.length - n} resting on bench`);
  }
  persist();
  refreshUI();
}

function toggleUnitBench(uid) {
  if (!state?.units?.length) return;
  const u = state.units.find((x) => x.uid === uid);
  if (!u) return;
  const activeNow = getActiveUnits();
  const isActive = activeNow.some((a) => a.uid === uid);
  if (isActive && activeNow.length <= 1) {
    showToast('At least 1 hero must fight!');
    return;
  }
  if (isActive) {
    u.benched = true;
    if (typeof state.deployLimit === 'number' && state.units.filter((x) => !x.benched).length < state.deployLimit) {
      state.deployLimit = null;
    }
    showToast(`${u.name} moved to Bench`);
  } else {
    u.benched = false;
    const nextUnbenched = state.units.filter((x) => !x.benched).length;
    if (typeof state.deployLimit === 'number' && state.deployLimit < nextUnbenched) {
      state.deployLimit = nextUnbenched;
    }
    showToast(`${u.name} set to FIGHT!`);
  }
  audio.click();
  persist();
  refreshUI();
}

function tagInReserveUnit(inUid, mode = 'swap') {
  if (screen !== 'combat' || !combatSim || combatSim.done) return;
  const inUnit = state.units.find((u) => u.uid === inUid);
  if (!inUnit) return;
  const opts = {
    metaUnlocks: meta.unlocks || [],
    morale: state.morale || 0,
    runLevel: state.runLevel || 1,
    cores: state.cores,
    order: state.order,
    destinyMod: state.destinyMod,
  };
  const outUid = combatSim.allies.find((a) => a.alive && a.uid === selectedUnitUid)?.uid
    || combatSim.allies.find((a) => a.alive)?.uid;
  const res = mode === 'deploy'
    ? deployReserveAlly(combatSim, inUnit, state.relics, opts)
    : swapCombatAlly(combatSim, outUid, inUnit, state.relics, opts);
  if (!res.ok) { showToast(res.reason); return; }
  if (res.outSnapshot) {
    const outRoster = state.units.find((u) => u.uid === res.outSnapshot.uid);
    if (outRoster) {
      const eff = computeEffectiveStats(outRoster, state.relics);
      outRoster.currentHp = Math.min(eff.maxHp, Math.max(1, Math.round(res.outSnapshot.hp)));
      outRoster.benched = true;
    }
  }
  inUnit.benched = false;
  selectedUnitUid = inUnit.uid;
  audio.evolve();
  drainCombatEvents();
  refreshUI();
}

function findFreeDeployCell(preferredCol = 2) {
  const cols = [preferredCol, 2, 1, 0].filter((c, i, a) => a.indexOf(c) === i);
  for (const c of cols) {
    for (const r of [1, 0, 2]) {
      if (!state.units.some((u) => u.row === r && u.col === c)) return { row: r, col: c };
    }
  }
  return null;
}

function summonUnitOrShard(unitId, sourceLabel, forceAdvanced = false) {
  const def = UNITS[unitId];
  recordDiscovery('unit', unitId);
  if (state.units.length >= state.armyCap) {
    addShards(state.economy, unitId, 2);
    state.economy.gold += 14;
    addLog(`Roster full: +14g & +2 ${def.name} shards.`);
    return;
  }
  const pos = findFreeDeployCell(def.preferredCol);
  if (!pos) return;
  let isAdv = forceAdvanced;
  const rSvc = getRng();
  const sRng = rSvc.stream('slot');
  if (!isAdv) isAdv = sRng.chance(0.15); // ~15% Advanced variant (2 Imprint slots!)
  const traitObj = rollTrait(sRng);
  syncRng(rSvc);
  const u = createUnit(unitId, pos.row, pos.col, { advanced: isAdv, trait: traitObj.id });
  u.currentHp = computeEffectiveStats(u, state.relics).maxHp;
  state.units.push(u);
  state.stats.summons++;
  selectedUnitUid = u.uid;
  if (battleRenderer) {
    const pt = battleRenderer.cellCenter(pos.col, pos.row);
    battleRenderer.spawnBurst(pt.x, pt.y, isAdv ? '#55b9e8' : def.color, isAdv ? 18 : 12, 95);
    battleRenderer.addPopup(pos.col, pos.row, isAdv ? `ADV ${u.name.split(' ')[0]}!` : `+${u.name.split(' ')[0]}`, isAdv ? '#bcebff' : '#fff2b2', true);
    if (isAdv || sourceLabel === 'Jackpot') battleRenderer.triggerBeam(pos.col, isAdv ? '#55b9e8' : '#f6cf5e');
  }
  addLog(`${sourceLabel}: +${isAdv ? 'ADV ' : ''}${u.name}`);
}

function resolveSpinEvaluation(evaluation, sourceLabel, rng) {
  const hasEcho = state.cores.includes('echo_core');
  const hasForge = state.cores.includes('forge_core');

  if (evaluation.partialGold > 0) state.economy.gold += evaluation.partialGold;
  for (const [symId, count] of Object.entries(evaluation.shardGrants)) {
    const sym = SYMBOLS[symId];
    if (sym?.unitId) {
      const spawns = addShards(state.economy, sym.unitId, count);
      for (let i = 0; i < spawns; i++) summonUnitOrShard(sym.unitId, 'Shard Forge');
    }
  }
  if (!evaluation.wins.length) {
    if (evaluation.partialGold > 0) addLog(`Near miss: +${evaluation.partialGold}g`);
    else addLog('No match — Fortune charged.');
    return;
  }

  if (slotRenderer) slotRenderer.triggerMatchSparks(evaluation.matchedCells);
  if (battleRenderer) battleRenderer.triggerShake(4);

  let anyJackpot = false;
  const hasPack = state.cores.includes('pack_core');
  for (const w of evaluation.wins) {
    state.stats.matches++;
    if (hasPack) state.economy.gold += 12;
    if (w.kind === 'jackpot') {
      anyJackpot = true;
      state.stats.jackpots++;
      state.economy.gold += 65;
      state.economy.gems = (state.economy.gems || 0) + 2;
      state.economy.coins = (state.economy.coins || 0) + 2;
      addBandages(state.economy, 2);
      meta.bandagesCollected = (meta.bandagesCollected || 0) + 2;
      meta.discoveredBandage = true;
      saveMeta(meta);
      state.economy.rerolls += 1;
      summonUnitOrShard(rng.pick(Object.keys(UNITS)), 'Jackpot');
      showToast('JACKPOT! +65g · +2 Gems · +2 Coins · +2 Bandages');
    } else if (w.kind === 'treasure') {
      state.economy.gold += 36;
      state.economy.coins = (state.economy.coins || 0) + 2;
      addBandages(state.economy, 1);
      meta.bandagesCollected = (meta.bandagesCollected || 0) + 1;
      meta.discoveredBandage = true;
      saveMeta(meta);
      state.economy.rerolls += 1;
      showToast('Coins ×3! +36g · +2 Valor Coins · +1 Bandage');
      addLog('Coins ×3: +36g, +2 Valor Coins, +1 Bandage, +1 Reroll');
    } else if (w.kind === 'unit' && w.unitId) {
      state.economy.coins = (state.economy.coins || 0) + 1;
      const dup = state.units.some((u) => u.baseId === w.unitId);
      summonUnitOrShard(w.unitId, w.label);
      if (dup && hasForge) { state.economy.gold += 15; addLog('Forge Core: +15g'); }
      if (hasEcho) {
        if (addShards(state.economy, w.unitId, 1) > 0) summonUnitOrShard(w.unitId, 'Echo Shard');
        if (rng.chance(0.35)) summonUnitOrShard(w.unitId, 'Echo');
      }
    }
  }
  if (anyJackpot) audio.jackpot(); else audio.match();
}

function handleSpin() {
  if (screen !== 'prep') { showToast('Wait for combat to finish.'); return; }
  if (slotRenderer?.spinning) return;
  wildConvertMode = false;
  absorbMode = false;
  const cmd = getCommander();
  const lockFee = state.slot.locks.filter(Boolean).length * cmd.lockCost;
  const totalCost = state.economy.spinCost + lockFee;
  if (!spendGold(state.economy, totalCost)) {
    showToast(`Need ${totalCost}g to spin.`);
    return;
  }
  audio.spin();

  const rngSvc = getRng();
  const slotRng = rngSvc.stream('slot');
  const res = spinMachine(state.slot, slotRng, { hasLuckyGear: state.relics.includes('lucky_gear') });

  if (state.cores.includes('mirror_core') && !state.slot.locks[4] && slotRng.chance(0.28)) {
    const edgeIdx = slotRng.pick([0, 1, 2, 3, 5, 6, 7, 8]);
    state.slot.grid[4] = state.slot.grid[edgeIdx];
    res.grid = [...state.slot.grid];
    res.evaluation = evaluateGrid(state.slot.grid);
    state.slot.lastEvaluation = res.evaluation;
  }
  if (state.cores.includes('chaos_core') && slotRng.chance(0.2)) {
    state.economy.wildTokens += 1;
    addLog('Chaos Core: +1 bonus Wild Token!');
  }
  syncRng(rngSvc);
  state.stats.spins++;

  const finishSpin = () => {
    if (res.fortuneTriggered) showToast('Fortune Spin: Wild guaranteed!');
    const r2Svc = getRng();
    resolveSpinEvaluation(res.evaluation, 'Spin', r2Svc.stream('slot'));
    syncRng(r2Svc);
    if (res.fortuneTriggered) showToast('FORTUNE TRIGGERED! Guaranteed Wild!', 2200);
    else if (res.fortuneDelta > 0) showToast(`Fortune +${res.fortuneDelta}% (${state.slot.fortuneCharge}%)`, 1200);
    if (res.evaluation.wins.length > 0) {
      for (const idx of res.evaluation.matchedCells) state.slot.locks[idx] = false;
    }
    if (state.stats.spins > 0 && state.stats.spins % 12 === 0) {
      state.economy.gold += 35;
      state.economy.wildTokens += 1;
      chestLoot = [
        { name: '+35 Gold', rarity: 'rare', img: ICO.coin },
        { name: '+1 Wild', rarity: 'epic', img: ICO.wild },
        { name: '+1 Essence', rarity: 'legendary', img: ICO.gem },
      ];
      state.economy.essence = (state.economy.essence || 0) + 1;
      modal = { type: 'chest', returnToPrep: true };
      renderModal();
      showToast('Artifact Chest Unlocked!');
    }
    persist();
    refreshUI();
    if (pendingFight && !modal) {
      pendingFight = false;
      startCombat();
    }
  };

  if (slotRenderer) slotRenderer.triggerSpinAnim(finishSpin);
  else finishSpin();
  refreshUI();
}

function handleColReroll(colIdx) {
  if (screen !== 'prep') { showToast('Cannot reroll during combat.'); return; }
  if (slotRenderer?.spinning) return;
  wildConvertMode = false;
  nudgeMode = false;
  rotateMode = false;
  absorbMode = false;
  const paid = spendColReroll(state.economy);
  if (!paid.ok) { showToast(paid.reason); return; }
  const rngSvc = getRng();
  const slotRng = rngSvc.stream('slot');
  const res = rerollColumn(state.slot, colIdx, slotRng, { hasLuckyGear: state.relics.includes('lucky_gear') });
  if (!res.ok) {
    if (paid.mode === 'charge') state.economy.rerolls++; else state.economy.gold += state.economy.colRerollCost;
    showToast(res.reason);
    return;
  }
  audio.spin();
  if (slotRenderer) slotRenderer.triggerMatchSparks([colIdx, colIdx + 3, colIdx + 6]);
  if (!res.evaluation.wins.length) {
    showToast(`Col ${colIdx + 1} rerolled${res.fortuneDelta > 0 ? ` · Fortune +${res.fortuneDelta}%` : ''}`, 1300);
  }
  resolveSpinEvaluation(res.evaluation, `Col ${colIdx + 1}`, slotRng);
  syncRng(rngSvc);
  persist();
  refreshUI();
}

function handleSlotCellClick(idx) {
  if (screen !== 'prep') { showToast('Reels locked during combat.'); return; }
  if (slotRenderer?.spinning) return;
  if (rotateMode) {
    if ((state.economy.rotates || 0) <= 0) { rotateMode = false; refreshUI(); return; }
    const tl = [0, 1, 3, 4].includes(idx) ? idx : idx === 2 ? 1 : idx >= 6 ? 3 : 4;
    const res = rotate2x2(state.slot, tl, state.relics.includes('lucky_gear'));
    if (!res.ok) { showToast(res.reason); return; }
    state.economy.rotates -= 1;
    rotateMode = false;
    audio.spin();
    if (res.fortuneDelta > 0) showToast(`Fortune +${res.fortuneDelta}% (${state.slot.fortuneCharge}%)`, 1100);
    const rngSvc = getRng();
    resolveSpinEvaluation(res.evaluation, '2×2 Turn', rngSvc.stream('slot'));
    syncRng(rngSvc);
    persist();
    refreshUI();
    return;
  }
  if (nudgeMode) {
    if ((state.economy.nudges || 0) <= 0) { nudgeMode = false; refreshUI(); return; }
    const res = nudgeColumn(state.slot, idx, state.relics.includes('lucky_gear'));
    if (!res.ok) { showToast(res.reason); return; }
    state.economy.nudges -= 1;
    nudgeMode = false;
    audio.spin();
    if (res.fortuneDelta > 0) showToast(`Fortune +${res.fortuneDelta}% (${state.slot.fortuneCharge}%)`, 1100);
    const rngSvc = getRng();
    resolveSpinEvaluation(res.evaluation, `Nudge C${res.col + 1}`, rngSvc.stream('slot'));
    syncRng(rngSvc);
    persist();
    refreshUI();
    return;
  }
  if (wildConvertMode) {
    if (state.economy.wildTokens <= 0) { wildConvertMode = false; refreshUI(); return; }
    const res = convertCellToWild(state.slot, idx);
    if (!res.ok) { showToast(res.reason); return; }
    state.economy.wildTokens -= 1;
    wildConvertMode = false;
    const rngSvc = getRng();
    resolveSpinEvaluation(res.evaluation, 'Wild', rngSvc.stream('slot'));
    syncRng(rngSvc);
    persist();
    refreshUI();
    return;
  }
  const res = toggleLock(state.slot, idx);
  if (!res.ok) showToast(res.reason);
  else { audio.click(); showToast(res.locked ? 'Locked (+4g on spin)' : 'Unlocked'); }
  persist();
  refreshUI();
}

function handleToggleOverclock() {
  if (screen !== 'prep' || slotRenderer?.spinning) return;
  state.slot.overclockActive = !state.slot.overclockActive;
  if (state.slot.overclockActive) {
    state.economy.overclockDebt = Math.min(0.45, Number((state.economy.overclockDebt + 0.18).toFixed(2)));
    showToast('Boost ON! 2× Wild · +45% Coin odds (+18% foe debt)');
  } else {
    state.economy.overclockDebt = Math.max(0, Number((state.economy.overclockDebt - 0.18).toFixed(2)));
    showToast('Boost OFF — standard reel odds.');
  }
  audio.click();
  persist();
  refreshUI();
}

function handleDebtPact(pactId) {
  const pact = DEBT_PACTS.find((p) => p.id === pactId);
  if (!pact) return;
  if (pact.gold) state.economy.gold += pact.gold;
  if (pact.rerolls) state.economy.rerolls += pact.rerolls;
  if (pact.wildTokens) state.economy.wildTokens += pact.wildTokens;
  state.fateDebt = Number((state.fateDebt + pact.debt).toFixed(2));
  showToast(`${pact.name} (+${Math.round(pact.debt * 100)}% Debt)`);
  audio.bossHorn();
  modal = null;
  paused = false;
  persist();
  refreshUI();
  renderModal();
}

function handleDestinyRoll() {
  if (state.destinyRolledThisWave) { showToast('Already rolled this wave.'); return; }
  if (!spendGold(state.economy, 15)) { showToast('Need 15g.'); return; }
  const rngSvc = getRng();
  const mod = rngSvc.stream('rewards').pick(DESTINY_MODS);
  syncRng(rngSvc);
  state.destinyMod = mod.id;
  state.destinyRolledThisWave = true;
  audio.match();
  showToast(`Destiny: ${mod.name}`);
  addLog(`Destiny: ${mod.name}`);
  modal = null;
  paused = false;
  persist();
  refreshUI();
  renderModal();
}

function handleMapChoice(nodeId) {
  const rngSvc = getRng();
  const rng = rngSvc.stream('rewards');
  if (nodeId === 'shrine') {
    for (const u of state.units) {
      u.bonusStats.maxHp += 25;
      u.currentHp = computeEffectiveStats(u, state.relics).maxHp;
    }
    showToast('Shrine: Army healed & +25 HP!');
  } else if (nodeId === 'merchant') {
    if (spendGold(state.economy, 35)) {
      const avail = Object.values(CORES).filter((c) => !state.cores.includes(c.id));
      const rp = Object.values(RELICS).filter((r) => !state.relics.includes(r.id));
      if (avail.length && rng.chance(0.45)) {
        const c = rng.pick(avail);
        state.cores.push(c.id);
        recordDiscovery('core', c.id);
        showToast(`Bought ${c.name}!`);
      } else if (rp.length) {
        const r = rng.pick(rp);
        state.relics.push(r.id);
        showToast(`Bought ${r.name}!`);
      } else {
        state.economy.wildTokens += 2;
        showToast('Bought 2 Wild Tokens!');
      }
    } else {
      state.economy.rerolls += 1;
      showToast('Free +1 Reroll!');
    }
  } else if (nodeId === 'altar') {
    state.fateDebt = Number((state.fateDebt + 0.22).toFixed(2));
    state.economy.gold += 40;
    const availCores = Object.values(CORES).filter((c) => !state.cores.includes(c.id));
    if (availCores.length) {
      const c = rng.pick(availCores);
      state.cores.push(c.id);
      recordDiscovery('core', c.id);
      showToast(`${c.name} + 40g (+22% Debt)`);
    } else {
      const eq = rng.pick(Object.keys(EQUIPMENT));
      state.inventoryEquipment.push(eq);
      showToast(`${EQUIPMENT[eq].name} + 40g`);
    }
  } else if (nodeId === 'vault') {
    state.economy.gold += 55;
    state.economy.rerolls += 1;
    state.economy.wildTokens += 1;
    showToast('Vault: +55g, +1 Reroll, +1 Wild');
  } else if (nodeId === 'rival') {
    const rival = rng.pick(RIVALS);
    state.activeRivalWave = {
      wave: state.wave,
      biome: 'redrock_canyon',
      name: `Rival: ${rival.name}`,
      isJudgment: false,
      isBoss: false,
      isRival: true,
      goldReward: 65,
      rerollReward: 2,
      scale: Number((1.0 + state.wave * 0.24).toFixed(2)),
      spawns: [
        { id: 'obsidian_guard', row: 1, col: 4 },
        { id: 'null_hexer', row: 0, col: 4 },
        { id: 'shard_mimic', row: 2, col: 4 },
        { id: 'shade_blade', row: 1, col: 3 },
      ],
    };
    state.economy.essence = (state.economy.essence || 0) + 2;
    showToast(`Rival Duel: ${rival.name}! Ready your army!`);
  }
  syncRng(rngSvc);
  state.mapChoices = [];
  modal = null;
  screen = 'prep';
  audio.match();
  persist();
  refreshUI();
  renderModal();
}

function handleBoardClick(row, col, fx = col, fy = row) {
  if (screen === 'combat' && combatSim) {
    // 1. If Rally mode is active, move ENTIRE squad into formation at exact tapped coordinates!
    if (rallyMode) {
      rallyMode = false;
      commandSquadRally(combatSim, fx, fy);
      if (battleRenderer) battleRenderer.addRing(fx, fy, '#38bdf8', 58, 0.65);
      audio.tab();
      showToast('Squad rallying!');
      refreshUI();
      return;
    }

    // 2. Check if user tapped an ALLIED hero -> select them for free movement
    const ally = combatSim.allies
      .filter((a) => a.alive)
      .sort((a, b) => Math.hypot(a.x - fx, a.y - fy) - Math.hypot(b.x - fx, b.y - fy))[0];
    if (ally && Math.hypot(ally.x - fx, ally.y - fy) < 0.62) {
      selectedUnitUid = ally.uid;
      audio.click();
      if (battleRenderer) battleRenderer.addRing(ally.x, ally.y, '#f6cf5e', 28, 0.4);
      showToast(`Selected ${ally.name.split(' ')[0]} — tap or drag anywhere to move!`);
      refreshUI();
      return;
    }

    // 3. Check if user tapped an ENEMY -> focus-fire that target
    const enemy = combatSim.enemies
      .filter((e) => e.alive)
      .sort((a, b) => Math.hypot(a.x - fx, a.y - fy) - Math.hypot(b.x - fx, b.y - fy))[0];
    if (enemy && Math.hypot(enemy.x - fx, enemy.y - fy) < 0.72) {
      combatSim.focusEnemyUid = enemy.uid;
      state.order = 'focus';
      combatSim.order = 'focus';
      audio.click();
      if (battleRenderer) battleRenderer.addRing(enemy.x, enemy.y, '#fb7185', 34, 0.45);
      showToast(`Focusing ${enemy.name}`);
      refreshUI();
      return;
    }

    // 4. Otherwise move SELECTED hero (or first living ally) ANYWHERE on the battlefield!
    const mover = combatSim.allies.find((a) => a.alive && a.uid === selectedUnitUid)
      || combatSim.allies.find((a) => a.alive);
    if (mover) {
      selectedUnitUid = mover.uid;
      commandUnitMove(combatSim, mover.uid, fx, fy);
      audio.click();
      if (battleRenderer) battleRenderer.addRing(fx, fy, '#f6cf5e', 30, 0.45);
      refreshUI();
    }
    return;
  }
  if (screen !== 'prep') return;

  const occ = state.units.find((u) => u.row === row && u.col === col);
  if (absorbMode && selectedUnitUid) {
    if (!occ) { showToast('Tap another unit to absorb.'); return; }
    if (occ.uid === selectedUnitUid) { absorbMode = false; refreshUI(); return; }
    const target = state.units.find((u) => u.uid === selectedUnitUid);
    const prev = previewAbsorb(target, occ, state.cores.includes('forge_core'));
    if (!prev.ok) { showToast(prev.reason); return; }
    modal = { type: 'absorb', targetUid: target.uid, fodderUid: occ.uid, preview: prev };
    renderModal();
    return;
  }
  if (occ) {
    selectedUnitUid = occ.uid;
    audio.click();
    refreshUI();
    return;
  }
  if (col <= 2 && selectedUnitUid) {
    const sel = state.units.find((u) => u.uid === selectedUnitUid);
    if (sel) {
      sel.row = row;
      sel.col = col;
      audio.click();
      if (battleRenderer) {
        const pt = battleRenderer.cellCenter(col, row);
        battleRenderer.spawnBurst(pt.x, pt.y, '#fde047', 6, 48);
      }
      persist();
      refreshUI();
    }
  }
}

function commitAbsorb(targetUid, fodderUid, mode = 'imprint') {
  const target = state.units.find((u) => u.uid === targetUid);
  const idx = state.units.findIndex((u) => u.uid === fodderUid);
  if (!target || idx < 0) return;
  const fodder = state.units[idx];
  const rngSvc = getRng();
  const res = applyAbsorb(target, fodder, state.cores.includes('forge_core'), state.inventoryEquipment, rngSvc.stream('rewards'), mode);
  syncRng(rngSvc);
  if (!res.ok) { showToast(res.reason); return; }
  state.units.splice(idx, 1);
  state.stats.absorbs++;
  absorbMode = false;
  modal = null;
  audio.evolve();
  if (res.imprint) showToast(`Imprint: ${res.imprint.name} (${res.imprint.rarity})`, 2400);
  else if (res.element) showToast(`Affinity: ${res.element.name}!`, 2400);
  else if (mode === 'stats') showToast('Absorbed for +55% bonus stats!', 2200);
  else if (mode === 'evolve') showToast('Evolution branch unlocked!', 2200);
  if (battleRenderer) {
    const pt = battleRenderer.cellCenter(target.col, target.row);
    battleRenderer.spawnBurst(pt.x, pt.y, '#fde047', 16, 110);
    battleRenderer.addPopup(target.col, target.row, `+${res.gain.attack} ATK`, '#fde047', true);
    battleRenderer.triggerShake(5);
  }
  if (target.readyToEvolve && !target.evolutionId) modal = { type: 'evolve', unitUid: target.uid };
  persist();
  refreshUI();
  renderModal();
}

function commitEvolution(unitUid, evoId) {
  const u = state.units.find((x) => x.uid === unitUid);
  if (!u) return;
  const res = evolveUnit(u, evoId, state.relics);
  if (!res.ok) { showToast(res.reason); return; }
  recordDiscovery('evo', evoId);
  state.stats.evolutions++;
  modal = null;
  audio.evolve();
  if (battleRenderer) {
    const pt = battleRenderer.cellCenter(u.col, u.row);
    battleRenderer.spawnBurst(pt.x, pt.y, EVOLUTIONS[evoId].color, 22, 130);
    battleRenderer.addPopup(u.col, u.row, 'EVOLVED!', '#fff2b2', true);
    battleRenderer.triggerBeam(u.col, '#f6cf5e');
    battleRenderer.triggerShake(6);
  }
  persist();
  refreshUI();
  renderModal();
}

function startCombat() {
  if (screen !== 'prep') return;
  if (slotRenderer?.spinning) {
    pendingFight = true;
    if (typeof slotRenderer._finishSpin === 'function') slotRenderer._finishSpin();
    return;
  }
  pendingFight = false;
  if (!state.units.length) { showToast('Summon a unit first.'); return; }

  const activeSquad = getActiveUnits();
  dedupeUnitPositions(activeSquad);
  // Real 2-Player Hotseat VS handoff!
  if (mpState && mpState.turn === 1) {
    mpState.p1Units = activeSquad.map((u) => ({ ...u }));
    mpState.turn = 2;
    const prevRound = mpState.round;
    state.units = [createUnit('ironclad', 1, 2)];
    state.deployLimit = null;
    state.economy.gold = 95 + prevRound * 15;
    state.economy.rerolls = 3;
    clearLocks(state.slot);
    selectedUnitUid = state.units[0].uid;
    showToast(`2P Duel R${mpState.round}: Player 2 Draft! Tap FIGHT to CLASH!`, 2600);
    audio.tab();
    refreshUI();
    return;
  }

  let waveDef = getWaveDef();
  if (mpState && mpState.turn === 2 && mpState.p1Units) {
    const enemyMap = { vanguard: 'obsidian_guard', ironclad: 'obsidian_guard', skirmisher: 'cinder_bolt', arcanist: 'null_hexer', warg: 'shade_blade', wisp: 'ember_mender' };
    waveDef = {
      wave: mpState.round, biome: state.preferredBiome || 'ashen_sanctum', name: `2P DUEL R${mpState.round}`,
      isBoss: false, isJudgment: false, goldReward: 0, rerollReward: 0, scale: 1.0,
      spawns: activeSquad.map((u) => ({ id: enemyMap[u.baseId] || 'obsidian_guard', row: u.row, col: 4 - Math.min(1, u.col) })),
    };
  }
  const rngSvc = getRng();
  const team = (mpState && mpState.turn === 2 && mpState.p1Units) ? mpState.p1Units : activeSquad;
  combatSim = createCombatSim(team, waveDef, state.relics, rngSvc.stream('combat'), {
    overclockDebt: state.economy.overclockDebt,
    order: state.order,
    cores: state.cores,
    destinyMod: state.destinyMod,
    fateDebt: state.fateDebt,
    gold: state.economy.gold,
    metaUnlocks: meta.unlocks || [],
    morale: state.morale || 0,
    runLevel: state.runLevel || 1,
    equippedSword: getEquippedSword(),
  });
  const msgs = [];
  if (combatSim.activeSynergies?.length) msgs.push(`Synergy: ${combatSim.activeSynergies.join(' · ')}`);
  if (combatSim.activeSkills?.length) msgs.push(`Skills: ${combatSim.activeSkills.join(', ')}`);
  if (team.length > 1) msgs.unshift(`${team.length}/${state.units.length} heroes fighting`);
  if (msgs.length) showToast(msgs.join(' | '), 2600);
  state.economy.overclockDebt = 0;
  state.slot.overclockActive = false;
  syncRng(rngSvc);
  combatAccum = 0;
  absorbMode = false;
  wildConvertMode = false;
  nudgeMode = false;
  rotateMode = false;
  paused = false;
  modal = null;
  if (waveDef.isBoss) { audio.setTrack('boss'); audio.bossHorn(); }
  else audio.setTrack('combat');
  screen = 'combat';
  refreshUI();
}

function applyAccountTheme() {
  if (typeof document === 'undefined' || !document.body) return;
  const item = STORE_ITEMS.find((x) => x.id === account?.equippedTheme);
  document.body.className = item?.cssClass || '';
  if (battleRenderer) {
    battleRenderer.shakeEnabled = account?.prefs?.screenShake !== false;
    battleRenderer.popupsEnabled = account?.prefs?.showPopups !== false;
  }
  if (account?.prefs?.defaultSpeed && screen === 'menu') {
    combatSpeed = account.prefs.defaultSpeed;
  }
}

function awardAccountXp(amount) {
  const res = grantXp(account, amount);
  saveAccount(account);
  if (res.leveledUp) {
    audio.levelUp();
    showToast(`LEVEL UP! Lv.${account.level} (+${res.bonusEmbers}◆)`, 2600);
  }
}

let hitFxCounter = 0;
function drainCombatEvents() {
  if (!combatSim || !battleRenderer) return;
  while (combatSim.events.length) {
    const ev = combatSim.events.shift();
    if (ev.type === 'clash') {
      battleRenderer.addClash(ev.x, ev.y, ev.color || '#fde68a');
      audio.clash();
    } else if (ev.type === 'slash') {
      const pt = battleRenderer.cellCenter(ev.x, ev.y);
      battleRenderer.spawnBurst(pt.x, pt.y, ev.color || '#f6cf5e', 7, 90);
      audio.slash();
    } else if (ev.type === 'arrow') {
      audio.arrow();
    } else if (ev.type === 'fire') {
      audio.fireball();
    } else if (ev.type === 'dmg') {
      hitFxCounter++;
      battleRenderer.addPopup(ev.x, ev.y, ev.crit ? `${ev.amount}!!` : `-${ev.amount}`, ev.crit ? '#f6cf5e' : ev.color, ev.crit);
      battleRenderer.addSlash(ev.x, ev.y, ev.crit ? '#fef08a' : (combatSim?.swordColor || '#e2e8f0'));
      if (ev.crit) {
        battleRenderer.triggerShake(5);
        battleRenderer.addFireExplosion(ev.x, ev.y, 34);
        battleRenderer.addLightning(ev.x, Math.max(0, ev.y - 0.8), ev.x, ev.y, '#c084fc');
        audio.crit();
      } else if (ev.blocked || ev.shielded) {
        audio.shield();
      } else {
        audio.hit();
      }
    } else if (ev.type === 'heal') {
      battleRenderer.addPopup(ev.x, ev.y, `+${ev.amount}`, '#4ade80', false);
      audio.heal();
    } else if (ev.type === 'revive') {
      battleRenderer.addPillar(ev.x, ev.y, '#4ade80');
      battleRenderer.addRing(ev.x, ev.y, '#86efac', 48, 0.65);
      battleRenderer.addPopup(ev.x, ev.y, `REVIVED +${ev.amount}`, '#86efac', true);
      audio.evolve();
    } else if (ev.type === 'death') {
      const pt = battleRenderer.cellCenter(ev.x, ev.y);
      battleRenderer.addFireExplosion(ev.x, ev.y, 40);
      battleRenderer.spawnBurst(pt.x, pt.y, ev.color || '#f97316', 14, 95);
      battleRenderer.addGem(ev.x, ev.y);
      battleRenderer.triggerShake(4.5);
      audio.death();
    } else if (ev.type === 'shockwave') {
      battleRenderer.triggerShake(10);
      battleRenderer.addFireExplosion(ev.x, ev.y, 64);
      battleRenderer.addFirePatch(ev.x, ev.y, 2.8);
      battleRenderer.addPillar(ev.x, ev.y, '#ef4444');
      audio.fireball();
    } else if (ev.type === 'corrupt_reel') {
      const unlocked = [];
      for (let i = 0; i < 9; i++) if (!state.slot.locks[i] && state.slot.grid[i] !== 'slag') unlocked.push(i);
      if (unlocked.length) {
        const rngSvc = getRng();
        const pick = rngSvc.stream('enemies').pick(unlocked);
        syncRng(rngSvc);
        state.slot.grid[pick] = 'slag';
        showToast('Reel corrupted to Ash!');
      }
    } else if (ev.type === 'banner' || ev.type === 'telegraph') {
      audio.bossHorn();
      if (ev.type === 'banner') {
        battleRenderer.addPillar(3.8, 1, '#ef4444');
        battleRenderer.addPillar(2.4, 1, '#f97316');
        const boss = combatSim.enemies.find((e) => e.isBoss && e.alive);
        if (boss) {
          battleRenderer.addEmote(boss.x, boss.y, getEmoteById('emote_rip'), boss.uid);
          audio.emote('emote_rip');
        }
        showToast(ev.text, 2400);
      }
    } else if (ev.type === 'ability') {
      battleRenderer.addPopup(ev.x, Math.max(0, ev.y - 0.3), ev.name, ev.color, false);
      if (/fire|ember|pyro|inferno|meteor|blast|blaze|burn|flame|ash|magma/i.test(ev.name || '')) {
        battleRenderer.addFireExplosion(Math.min(4, ev.x + 0.8), ev.y, 52);
        battleRenderer.addFirePatch(Math.min(4, ev.x + 1.0), ev.y, 2.6);
        battleRenderer.triggerShake(6);
        audio.fireball();
      } else if (/nova|storm|bloom|surge|lance/i.test(ev.name || '')) {
        battleRenderer.addFireExplosion(Math.min(4, ev.x + 1.0), ev.y, 44);
        battleRenderer.addLightning(ev.x, ev.y, Math.min(4, ev.x + 2), ev.y, '#e879f9');
        audio.lightning();
      } else {
        battleRenderer.addCrescent(ev.x + 0.4, ev.y, ev.color || '#7dd3fc');
      }
    } else if (ev.type === 'text') {
      battleRenderer.addPopup(ev.x, ev.y, ev.text, ev.color || '#e2e8f0', false);
    } else if (ev.type === 'move_cmd') {
      battleRenderer.addRing(ev.x, ev.y, '#fde047', 26, 0.38);
    } else if (ev.type === 'rally') {
      battleRenderer.addRing(ev.x, ev.y, '#38bdf8', 62, 0.6);
    } else if (ev.type === 'tag_in') {
      battleRenderer.addRing(ev.x, ev.y, '#4ade80', 48, 0.55);
      battleRenderer.addRing(ev.x, ev.y, '#f6cf5e', 30, 0.38);
      const tp = battleRenderer.cellCenter(ev.x, ev.y);
      battleRenderer.spawnBurst(tp.x, tp.y - 8, '#4ade80', 14, 95);
      battleRenderer.spawnBurst(tp.x, tp.y - 8, '#f6cf5e', 10, 70);
      showToast(ev.outName ? `Swapped ${ev.outName} → ${ev.inName}!` : `${ev.inName} joined the fight!`, 1800);
    } else if (ev.type === 'surge') {
      battleRenderer.triggerShake(10);
      battleRenderer.addRing(2, 1, '#f6cf5e', 240, 0.85);
      battleRenderer.addRing(2, 1, '#7dd3fc', 180, 0.72);
      audio.jackpot();
      showToast('FORGE SURGE!', 1600);
    }
  }
}

function finishCombat() {
  dragUnitUid = null;
  dragPos = null;
  rallyMode = false;
  emoteTrayOpen = false;
  const waveDef = getWaveDef();
  const allCombatAllies = [...(combatSim.tagHistory || []), ...combatSim.allies];
  lastBattleReport = allCombatAllies.map((a) => ({
    name: a.name,
    spriteId: a.evolutionId || a.baseId,
    damage: Math.round(a.damageDealt || 0),
    healing: Math.round(a.healingDone || 0),
    kills: a.kills || 0,
    alive: a.alive !== false && a.hp > 0,
  })).sort((a, b) => b.damage - a.damage);
  const totalDmgNow = lastBattleReport.reduce((s, r) => s + r.damage, 0);
  const totalHealNow = lastBattleReport.reduce((s, r) => s + r.healing, 0);
  const aliveR = combatSim.allies.filter((a) => a.alive).length / Math.max(1, combatSim.allies.length);
  const hpR = combatSim.allies.reduce((s, a) => s + Math.max(0, a.hp), 0) / Math.max(1, combatSim.allies.reduce((s, a) => s + a.maxHp, 0));
  const reportGrade = combatSim.outcome === 'win'
    ? ((aliveR >= 1 && combatSim.time <= 18 && hpR >= 0.55) ? 'S' : (aliveR >= 0.7 && combatSim.time <= 28) ? 'A' : (aliveR >= 0.4) ? 'B' : 'C')
    : 'C';
  saveBattleReport({
    accountId: account?.id || 'guest',
    wave: state.wave,
    mode: mpState ? 'mp_hotseat' : (state.mode || 'campaign'),
    biome: waveDef.biome || state.preferredBiome || 'ashen_sanctum',
    waveName: waveDef.name || `Wave ${state.wave}`,
    outcome: combatSim.outcome,
    grade: reportGrade,
    duration: combatSim.time,
    totalDmg: totalDmgNow,
    totalHeal: totalHealNow,
    enemiesDefeated: combatSim.enemies.filter((e) => !e.alive).length,
    squadCount: allCombatAllies.length,
    mvpName: lastBattleReport[0]?.name || '',
    units: lastBattleReport,
  });
  scheduleCloudSync(getCloudSnapshot);
  captureEvent('battle_finished', {
    wave: state.wave,
    outcome: combatSim.outcome,
    grade: reportGrade,
    mode: state.mode || 'campaign',
    duration: Math.round(combatSim.time || 0),
  });
  const foughtUids = new Set();
  for (const a of [...(combatSim.tagHistory || []), ...combatSim.allies]) {
    foughtUids.add(a.uid);
    state.stats.damageDealt += Math.round(a.damageDealt || 0);
    const u = state.units.find((x) => x.uid === a.uid);
    if (u) {
      const eff = computeEffectiveStats(u, state.relics);
      u.currentHp = (a.alive !== false && a.hp > 0)
        ? Math.min(eff.maxHp, Math.round(a.hp + eff.maxHp * (state.relics.includes('lifeblood_vial') ? 0.2 : 0.12)))
        : Math.round(eff.maxHp * 0.55);
    }
  }
  // Rested benched heroes recover +15% HP between waves!
  for (const u of state.units) {
    if (!foughtUids.has(u.uid)) {
      const eff = computeEffectiveStats(u, state.relics);
      u.currentHp = Math.min(eff.maxHp, Math.round((u.currentHp || eff.maxHp) + eff.maxHp * 0.15));
    }
  }

  if (mpState && mpState.turn === 2) {
    const p1Won = combatSim.outcome === 'win';
    if (p1Won) mpState.p1Wins++; else mpState.p2Wins++;
    if (mpState.p1Wins >= 2 || mpState.p2Wins >= 2 || mpState.round >= 3) {
      const winner = mpState.p1Wins > mpState.p2Wins ? 'PLAYER 1 WINS!' : 'PLAYER 2 WINS!';
      state.result = 'victory';
      state.resultReason = `${winner} (${mpState.p1Wins} - ${mpState.p2Wins})`;
      mpState = null;
      audio.victory();
      screen = 'results';
      render();
      return;
    }
    mpState.round++;
    mpState.turn = 1;
    mpState.p1Units = null;
    state.units = [createUnit('vanguard', 1, 2)];
    state.economy.gold = 95 + mpState.round * 15;
    state.economy.rerolls = 3;
    clearLocks(state.slot);
    selectedUnitUid = state.units[0].uid;
    showToast(`${p1Won ? 'P1' : 'P2'} takes round! Round ${mpState.round}: P1 Draft!`, 2600);
    audio.setTrack('prep');
    audio.match();
    screen = 'prep';
    refreshUI();
    return;
  }

  if (combatSim.outcome === 'win') {
    // Calculate real Performance Grade (S / A / B / C), Morale Up/Down, Streak Bonus & In-Run Level/XP!
    const aliveRatio = combatSim.allies.filter((a) => a.alive).length / Math.max(1, combatSim.allies.length);
    const hpRatio = combatSim.allies.reduce((s, a) => s + Math.max(0, a.hp), 0) / Math.max(1, combatSim.allies.reduce((s, a) => s + a.maxHp, 0));
    const grade = (aliveRatio >= 1 && combatSim.time <= 18 && hpRatio >= 0.55) ? 'S'
      : (aliveRatio >= 0.7 && combatSim.time <= 28) ? 'A'
      : (aliveRatio >= 0.4) ? 'B' : 'C';
    state.lastGrade = grade;
    state.winStreak = (state.winStreak || 0) + 1;
    const moraleDelta = grade === 'S' ? 8 : grade === 'A' ? 4 : grade === 'B' ? 0 : -6;
    state.morale = Math.max(-12, Math.min(24, (state.morale || 0) + moraleDelta));

    const gildedBonus = state.destinyMod === 'gilded' ? 35 : 0;
    const gradeBonusGold = grade === 'S' ? Math.round(waveDef.goldReward * 0.45) : grade === 'A' ? Math.round(waveDef.goldReward * 0.22) : 0;
    const streakGold = Math.min(35, Math.max(0, (state.winStreak - 1) * 8));
    const dividendGold = meta.unlocks?.includes('lucky_dividend') ? 12 : 0;
    state.economy.gold += waveDef.goldReward + gildedBonus + gradeBonusGold + streakGold + dividendGold;
    if (grade === 'S') state.economy.rerolls += 1;

    // In-run XP & Level Up!
    state.runXp = (state.runXp || 0) + (waveDef.isBoss ? 120 : 55) + (grade === 'S' ? 30 : 0);
    const xpNeed = (state.runLevel || 1) * 100;
    let leveledUpRun = false;
    if (state.runXp >= xpNeed) {
      state.runXp -= xpNeed;
      state.runLevel = (state.runLevel || 1) + 1;
      state.armyCap = Math.min(9, state.armyCap + 1);
      for (const u of state.units) { u.bonusStats.maxHp += 15; u.bonusStats.attack += 3; }
      leveledUpRun = true;
    }
    state.lastBonusText = `Rank ${grade} · +${gradeBonusGold}g perf · +${streakGold}g streak${leveledUpRun ? ` · LV ${state.runLevel}! (+Cap)` : ''}`;
    state.economy.essence = (state.economy.essence || 0) + (waveDef.isBoss ? 2 : 1);
    state.economy.gems = (state.economy.gems || 0) + (waveDef.isBoss ? 3 : (state.wave % 2 === 0 ? 1 : 0));
    state.economy.coins = (state.economy.coins || 0) + (waveDef.isBoss ? 4 : (grade === 'S' || grade === 'A' ? 3 : 2));
    const bGain = (waveDef.isBoss ? 2 : 1) + (grade === 'S' ? 1 : 0);
    addBandages(state.economy, bGain);
    meta.bandagesCollected = (meta.bandagesCollected || 0) + bGain;
    meta.discoveredBandage = true;
    state.economy.rotates = Math.max(1, state.economy.rotates || 0);
    if (state.wave % 2 === 0) state.economy.nudges = (state.economy.nudges || 0) + 1;
    state.economy.rerolls += waveDef.rerollReward;
    if (state.cores.includes('chrono_core')) state.economy.rerolls += 1;
    if (state.relics.includes('brass_clock') && state.wave % 2 === 0) state.economy.rerolls += 1;
    state.destinyMod = null;
    state.destinyRolledThisWave = false;
    state.shopState = null;
    clearLocks(state.slot);
    if (state.mode !== 'lab' && state.wave > meta.bestWave) { meta.bestWave = state.wave; }
    // Sync ALL active squad units, defeated bosses, cores, relics & equipment into Collection!
    for (const u of state.units) { recordDiscovery('unit', u.baseId); if (u.evolutionId) recordDiscovery('evo', u.evolutionId); }
    for (const cId of state.cores) recordDiscovery('core', cId);
    for (const rId of state.relics) recordDiscovery('relic', rId);
    for (const eId of state.inventoryEquipment) recordDiscovery('equipment', eId);
    for (const e of combatSim.enemies) { if (e.isBoss && !e.alive) recordDiscovery('boss', e.enemyId); }
    awardAccountXp(waveDef.isBoss ? 85 : 35);
    account.stats.bestWave = Math.max(account.stats.bestWave || 0, state.wave);
    saveAccount(account);
    const newAch = evaluateAchievements(meta, { jackpots: state.stats.jackpots });
    if (newAch.length) showToast(`Achievement: ${newAch[0].name}!`, 2600);
    saveMeta(meta);

    if (state.mode === 'lab') {
      showToast(`Lab Clear in ${combatSim.time.toFixed(1)}s · DMG ${Math.round(combatSim.allies.reduce((s, a) => s + (a.damageDealt || 0), 0))}`);
      screen = 'prep';
      refreshUI();
      return;
    }

    if (state.activeRivalWave) {
      state.activeRivalWave = null;
      showToast('Rival Defeated! +65g, +2 Rerolls!');
      audio.match();
      screen = 'prep';
      persist();
      refreshUI();
      return;
    }

    // Advance interactive Arena World Map when clearing a map node!
    if (state.arenaMap && state.activeMapNodeId) {
      const mNode = getMapNode(state.arenaMap.biomeId, state.activeMapNodeId);
      const clearedBoss = mNode?.type === 'boss';
      if (mNode?.type === 'elite') {
        state.economy.gold += 65;
        state.economy.rerolls += 1;
        state.economy.essence = (state.economy.essence || 0) + 1;
        showToast('Elite Cleared! +65g · +1R · +1 Essence', 2400);
      } else if (clearedBoss) {
        meta.embers = (meta.embers || 0) + 25;
        account.embers = (account.embers || 0) + 25;
        saveMeta(meta); saveAccount(account);
        showToast(`${mNode.name} Conquered! +25◆ Embers!`, 2600);
      }
      markMapNodeCleared(state.arenaMap, state.activeMapNodeId);
      state.activeMapNodeId = null;
      state.activeMapWave = null;
      state.returnToWorldMap = true;

      // Final boss of Starlight Nexus triggers Campaign Victory!
      if (clearedBoss && !getNextArenaBiome(state.arenaMap.biomeId) && !state.endless) {
        const embers = 60 + state.wave * 6;
        meta.runsPlayed++; meta.wins++; meta.embers = (meta.embers || 0) + embers; saveMeta(meta);
        account.embers = (account.embers || 0) + embers;
        account.stats.runs = (account.stats.runs || 0) + 1;
        account.stats.wins = (account.stats.wins || 0) + 1;
        awardAccountXp(140);
        state.result = 'victory';
        state.resultReason = `All 8 Realms Conquered! +${embers} Embers · Lv.${account.level}`;
        clearRun(); audio.levelClear(); screen = 'results'; render(); return;
      }
    }

    const finalWave = state.mode === 'boss_rush' ? 5 : WAVES.length;
    if (!state.endless && !state.returnToWorldMap && state.wave >= finalWave) {
      const embers = 45 + state.wave * 6;
      meta.runsPlayed++; meta.wins++; meta.embers = (meta.embers || 0) + embers; saveMeta(meta);
      account.embers = (account.embers || 0) + embers;
      account.stats.runs = (account.stats.runs || 0) + 1;
      account.stats.wins = (account.stats.wins || 0) + 1;
      awardAccountXp(120);
      state.result = 'victory';
      state.resultReason = `Victory! +${embers} Embers · Lv.${account.level}`;
      clearRun(); audio.levelClear(); screen = 'results'; render(); return;
    }

    const rngSvc = getRng();
    state.rewardChoices = generateRewardChoices(state, rngSvc.stream('rewards'));
    syncRng(rngSvc);
    audio.setTrack('prep');
    audio.waveClear();
    screen = 'reward';
    if (waveDef.isBoss) {
      audio.chest();
      // Shot #4: Boss Treasure Chest Bonus Reveal!
      chestLoot = [
        { name: '+45 Gold', rarity: 'rare', img: ICO.coin },
        { name: '+2 Essence', rarity: 'epic', img: ICO.gem },
        { name: '+1 Wild', rarity: 'legendary', img: ICO.wild },
      ];
      state.economy.gold += 45;
      state.economy.essence = (state.economy.essence || 0) + 2;
      state.economy.wildTokens += 1;
      modal = { type: 'chest' };
    } else {
      modal = { type: 'reward' };
    }
    persist();
    refreshUI();
    renderModal();
  } else {
    state.activeRivalWave = null;
    const lostOnMap = Boolean(state.activeMapNodeId);
    state.winStreak = 0;
    state.lastGrade = 'C';
    state.morale = Math.max(-12, (state.morale || 0) - 8);
    state.slot.fortuneCharge = Math.min(FORTUNE_THRESHOLD, state.slot.fortuneCharge + 25); // Comeback boost!
    audio.setTrack('prep');
    const instantLoss = (waveDef.isJudgment && !lostOnMap) || (waveDef.isBoss && state.lives <= 1);
    if (instantLoss || state.lives <= 1) {
      state.activeMapNodeId = null;
      state.activeMapWave = null;
      const embers = 10 + state.wave * 4;
      state.lives = Math.max(0, state.lives - 1);
      meta.runsPlayed++; meta.bestWave = Math.max(meta.bestWave, state.wave); meta.embers = (meta.embers || 0) + embers; saveMeta(meta);
      account.embers = (account.embers || 0) + embers;
      account.stats.runs = (account.stats.runs || 0) + 1;
      awardAccountXp(20 + state.wave * 8);
      state.result = 'defeat';
      state.resultReason = `${waveDef.isJudgment ? `Defeated on ${waveDef.name}.` : `Fell on Wave ${waveDef.wave}.`} +${embers}◆`;
      clearRun(); audio.defeat(); screen = 'results'; render();
    } else {
      state.activeMapNodeId = null;
      state.activeMapWave = null;
      state.lives -= 1;
      state.economy.gold += Math.round(waveDef.goldReward * 0.65);
      state.destinyMod = null;
      state.destinyRolledThisWave = false;
      showToast(`Wave failed · ${state.lives} lives left`);
      audio.defeat();
      screen = 'prep';
      persist();
      refreshUI();
    }
  }
}

function advanceAfterReward() {
  const doneWave = state.wave;
  state.rewardChoices = [];
  if (state.returnToWorldMap && state.arenaMap) {
    state.returnToWorldMap = false;
    selectedMapNodeId = state.arenaMap.available[0] || state.arenaMap.currentNodeId;
    modal = { type: 'world_map' };
    screen = 'prep';
    persist();
    refreshUI();
    renderModal();
    return;
  }
  state.wave += 1;
  if (doneWave === 2 || doneWave === 4 || doneWave === 6 || (state.endless && doneWave % 3 === 0)) {
    const rngSvc = getRng();
    state.mapChoices = generateMapChoices(doneWave, rngSvc.stream('rewards'));
    syncRng(rngSvc);
    modal = { type: 'map' };
  } else {
    modal = null;
  }
  screen = 'prep';
  persist();
  refreshUI();
  renderModal();
}

function chooseReward(choice) {
  let discoveredNew = false;
  if (choice.type === 'core') {
    if (!state.cores.includes(choice.id)) state.cores.push(choice.id);
    discoveredNew = recordDiscovery('core', choice.id);
  } else if (choice.type === 'relic') {
    if (!state.relics.includes(choice.id)) state.relics.push(choice.id);
    if (choice.id === 'brass_clock') state.economy.rerolls += 1;
    discoveredNew = recordDiscovery('relic', choice.id);
  } else if (choice.type === 'equipment') {
    state.inventoryEquipment.push(choice.id);
    discoveredNew = recordDiscovery('equipment', choice.id);
  } else if (choice.type === 'bundle') {
    state.economy.gold += 45; state.economy.rerolls += 1; state.economy.wildTokens += 1;
    addBandages(state.economy, 1);
    meta.bandagesCollected = (meta.bandagesCollected || 0) + 1;
    meta.discoveredBandage = true;
  } else if (choice.type === 'bandage') {
    addBandages(state.economy, 3);
    meta.bandagesCollected = (meta.bandagesCollected || 0) + 3;
    meta.discoveredBandage = true;
    for (const u of state.units) {
      const eff = computeEffectiveStats(u, state.relics);
      u.currentHp = Math.min(eff.maxHp, Math.round((u.currentHp || eff.maxHp) + eff.maxHp * 0.15));
    }
    discoveredNew = true;
  } else if (choice.type === 'unit_recruit') {
    summonUnitOrShard(choice.id, 'Reward');
    discoveredNew = recordDiscovery('unit', choice.id);
  }
  const newAch = evaluateAchievements(meta, { jackpots: state.stats.jackpots });
  saveMeta(meta);
  if (discoveredNew) showToast(`Collection Updated: ${choice.name}!`, 2200);
  else if (newAch.length) showToast(`Trophy Unlocked: ${newAch[0].name}!`, 2200);
  audio.click();
  advanceAfterReward();
}

function equipOnSelected(eqId) {
  const u = state.units.find((x) => x.uid === selectedUnitUid);
  if (!u) return;
  const idx = state.inventoryEquipment.indexOf(eqId);
  if (idx < 0) return;
  state.inventoryEquipment.splice(idx, 1);
  if (u.equipmentId) state.inventoryEquipment.push(u.equipmentId);
  u.equipmentId = eqId;
  audio.click();
  showToast(`Equipped ${EQUIPMENT[eqId].name}`);
  persist();
  refreshUI();
}

function openModal(type) {
  if (screen === 'combat') paused = true;
  modal = { type };
  renderModal();
}

function closeModal() {
  const wasRunSelect = modal?.type === 'run_select';
  const reopenMap = Boolean(modal?.returnToMap && state?.arenaMap && screen === 'prep');
  modal = null;
  paused = false;
  if (wasRunSelect && screen === 'menu') {
    audio.setTrack('menu');
  }
  if (reopenMap) {
    selectedMapNodeId = state.arenaMap.available[0] || state.arenaMap.currentNodeId;
    modal = { type: 'world_map' };
  }
  renderModal();
}

/* ---------- SINGLE GUARDED LOOP ---------- */
function startLoop() {
  stopLoop();
  const myGen = rafGen;
  lastFrameTs = performance.now();

  const tick = (ts) => {
    if (myGen !== rafGen) return; // Prevents ANY duplicate loop!
    const dt = Math.min(0.06, Math.max(0.001, (ts - lastFrameTs) / 1000));
    lastFrameTs = ts;

    if (coverFx && screen === 'menu') {
      coverFx.update(dt);
      coverFx.render();
    }
    if (battleRenderer) {
      if (!paused) battleRenderer.update(dt);
      if (screen === 'menu' || screen === 'results') {
        battleRenderer.renderFrame({
          mode: 'title',
          units: titlePreviewUnits,
          waveDef: WAVES[screen === 'results' && state?.result === 'victory' ? 7 : 3],
        });
      } else if (state) {
        if (screen === 'combat' && combatSim && !paused) {
          combatAccum += dt * combatSpeed;
          const rngSvc = getRng();
          const combatRng = rngSvc.stream('combat');
          while (combatAccum >= DT && !combatSim.done) {
            stepCombat(combatSim, combatRng, DT);
            combatAccum -= DT;
          }
          syncRng(rngSvc);
          drainCombatEvents();
          const clk = document.getElementById('combatClock');
          if (clk) clk.textContent = `${combatSim.time.toFixed(1)}s`;
          const sBtn = document.getElementById('btnSurge');
          if (sBtn) {
            const pct = Math.min(100, Math.floor(combatSim.surge || 0));
            sBtn.textContent = pct >= 100 ? '⚡ SURGE!' : `⚡ ${pct}%`;
            sBtn.className = `btn-xs ${pct >= 100 ? 'btn-surge-ready' : ''}`;
            sBtn.disabled = pct < 100;
          }
          if (combatSim.done) {
            finishCombat();
            if (myGen !== rafGen) return; // Stop ONLY if finishCombat replaced the loop via render()
          }
        }
        battleRenderer.renderFrame({
          mode: screen === 'combat' ? 'combat' : 'prep',
          units: screen === 'combat' ? state.units : getActiveUnits(),
          waveDef: getWaveDef(),
          combatSim,
          selectedUnitUid,
          absorbMode,
          dragPos,
          rallyMode,
          computeStats: (u) => computeEffectiveStats(u, state.relics),
        });
      }
    }

    if (slotRenderer && state && screen !== 'menu' && screen !== 'results') {
      if (!paused) slotRenderer.update(dt);
      const lf = state.slot.locks.filter(Boolean).length * getCommander().lockCost;
      slotRenderer.render(state.slot, wildConvertMode, String(state.economy.spinCost + lf), { nudge: nudgeMode, rotate: rotateMode });
    }

    mainRaf = requestAnimationFrame(tick);
  };
  mainRaf = requestAnimationFrame(tick);
}

function attachResizeObserver() {
  cleanupObserver();
  if (typeof ResizeObserver === 'undefined') return;
  resizeObs = new ResizeObserver(() => {
    if (battleRenderer) battleRenderer.resize();
    if (slotRenderer) slotRenderer.resize();
  });
  if (battleRenderer?.canvas) resizeObs.observe(battleRenderer.canvas);
  if (slotRenderer?.canvas) resizeObs.observe(slotRenderer.canvas);
}

/* ---------- SCREENS ---------- */
function render() {
  stopLoop();
  cleanupObserver();
  addBreadcrumb('screen', `Entered ${screen}`, 'info');
  trackScreen(screen);

  if (screen === 'splash') {
    applyAccountTheme();
    root.innerHTML = `
      <div class="splash-screen" id="splashSkip">
        <img class="splash-bg" src="assets/splash_cover.jpg" alt="" />
        <div class="splash-inner">
          <div class="splash-logo ff-wordmark" aria-label="LongLast"><span class="ff-flank">L</span><span class="ff-mid">ONG</span><span class="ff-center">L</span><span class="ff-mid">AS</span><span class="ff-flank">T</span></div>
          <div class="splash-bottom">
            <div class="splash-bar"><div class="splash-fill"></div></div>
            <div style="font-size:11px;color:#fff4c2;letter-spacing:3px;text-shadow:0 2px 4px #000;">TAP TO START</div>
          </div>
        </div>
      </div>
      <div id="modalHost"></div>
    `;
    const goMenu = () => {
      if (screen !== 'splash') return;
      audio.click();
      audio.setTrack('menu');
      audio.startMusic();
      screen = isAuthGateDone() ? 'menu' : 'auth';
      render();
    };
    document.getElementById('splashSkip').onclick = goMenu;
    setTimeout(goMenu, 1400);
    return;
  }

  if (screen === 'auth') {
    applyAccountTheme();
    const isUp = authTab === 'signup';
    root.innerHTML = `
      <div class="auth-screen">
        <img class="splash-bg" src="assets/splash_cover.jpg" alt="" style="filter:brightness(0.45) blur(2px);" />
        <div class="auth-card">
          <div class="auth-title">LONGLAST</div>
          <div class="auth-tabs">
            <button id="gateTabIn" class="btn-xs ${!isUp ? 'btn-active' : 'btn-parch'}">Sign In</button>
            <button id="gateTabUp" class="btn-xs ${isUp ? 'btn-active' : 'btn-parch'}">Sign Up</button>
          </div>
          <div id="gateMsg"></div>
          ${isUp ? `<input id="gateUser" class="auth-input" type="text" maxlength="18" placeholder="Username (optional)" />` : ''}
          <input id="gateEmail" class="auth-input" type="email" autocomplete="email" placeholder="Email Address" />
          <input id="gatePass" class="auth-input" type="password" autocomplete="${isUp ? 'new-password' : 'current-password'}" placeholder="Password (min 6 characters)" />
          <button id="gateSubmit" class="btn-spin" style="width:100%;height:38px;font-size:13px;font-weight:900;letter-spacing:0.8px;">${isUp ? 'SIGN UP' : 'SIGN IN'}</button>
          <button id="gateGuest" class="btn-xs btn-parch" style="width:100%;height:30px;margin-top:8px;">Play Offline / Guest</button>
        </div>
      </div>
      <div id="modalHost"></div>
    `;
    const msgEl = document.getElementById('gateMsg');
    const setMsg = (txt, kind = '') => {
      if (!msgEl) return;
      msgEl.innerHTML = txt ? `<div class="auth-msg ${kind}">${esc(txt)}</div>` : '';
    };
    document.getElementById('gateTabIn').onclick = () => { authTab = 'signin'; audio.tab(); render(); };
    document.getElementById('gateTabUp').onclick = () => { authTab = 'signup'; audio.tab(); render(); };
    document.getElementById('gateGuest').onclick = () => {
      audio.click();
      markAuthGateDone('guest');
      screen = 'menu';
      render();
    };
    document.getElementById('gateSubmit').onclick = async () => {
      const email = document.getElementById('gateEmail')?.value || '';
      const pass = document.getElementById('gatePass')?.value || '';
      const uname = document.getElementById('gateUser')?.value || '';
      const btn = document.getElementById('gateSubmit');
      if (btn) { btn.disabled = true; btn.textContent = isUp ? 'SIGNING UP...' : 'SIGNING IN...'; }
      setMsg('');
      const preSwitchUser = account.cloudUserId || null;
      const res = isUp ? await cloudSignUp(email, pass, uname) : await cloudSignIn(email, pass);
      if (!res.ok) {
        if (btn) { btn.disabled = false; btn.textContent = isUp ? 'SIGN UP' : 'SIGN IN'; }
        setMsg(res.error || 'Authentication failed.');
        return;
      }
      if (res.needsConfirmation) {
        if (btn) { btn.disabled = false; btn.textContent = 'SIGN IN'; }
        setMsg(res.message || 'Check your email to confirm, then sign in.', 'ok');
        authTab = 'signin';
        return;
      }
      const nextSt = getSyncStatus();
      // Reset in-memory state if switching from Cloud User A -> Cloud User B (prevents leak!)
      if (preSwitchUser && nextSt.userId && preSwitchUser !== nextSt.userId) {
        meta = loadMeta();
        account = signOutToGuest();
        applyAccountTheme();
      }
      if (isUp) {
        // Brand-new account: auto-sync ALL existing local Guest progress straight to cloud!
        if (uname.trim()) { account.username = uname.trim().slice(0, 18); }
        if (nextSt.userId) account.cloudUserId = nextSt.userId;
        saveAccount(account);
        const upRes = await pushFullSnapshot(getCloudSnapshot(), { silent: true });
        showToast(upRes.ok ? 'Account created & progress synced!' : 'Account created! Sync pending.');
        audio.levelUp();
        screen = 'menu';
        render();
        return;
      }
      // On sign-in: pull existing cloud save safely! NEVER overwrite cloud if pull failed!
      const pulled = await pullFullSnapshot();
      if (!pulled.ok) {
        if (btn) { btn.disabled = false; btn.textContent = 'SIGN IN'; }
        setMsg(`Signed in, but could not load saved data: ${pulled.error}`);
        return;
      }
      if (pulled.exists && pulled.snapshot) {
        applyCloudSnapshot(pulled.snapshot);
        showToast('Progress restored!');
      } else {
        // New confirmed account with empty cloud: auto-migrate ALL local Guest data!
        const st = getSyncStatus();
        if (st.userId) account.cloudUserId = st.userId;
        saveAccount(account);
        await pushFullSnapshot(getCloudSnapshot(), { silent: true });
        showToast('Signed in & progress synced!');
      }
      audio.levelUp();
      screen = 'menu';
      render();
    };
    return;
  }

  if (screen === 'menu') {
    applyAccountTheme();
    audio.setTrack('menu');
    const frameHex = (FRAME_COLORS.find((f) => f.id === (account.frameColor || 1)) || FRAME_COLORS[0]).hex;
    root.innerHTML = `
      <div class="title-screen">
        <img class="title-cover-img" src="assets/cover_art.jpg" alt="LongLast Home Screen" />
        <canvas id="coverFxCanvas" class="title-cover-fx"></canvas>
        <div class="title-top-bar" style="pointer-events:none;padding:4px;">
          <button id="btnAccount" class="title-chip-btn title-icon-btn" style="pointer-events:auto;width:54px;height:54px;min-width:54px;padding:0;display:inline-flex;align-items:center;justify-content:center;border-width:2.5px;border-color:${frameHex};box-shadow:0 0 14px ${frameHex}99,0 4px 12px rgba(0,0,0,0.72);background:rgba(10,14,24,0.98);" aria-label="Account" title="Account"><img class="acc-chip-avatar" style="margin:0;width:46px;height:46px;border-radius:4px;border:1.5px solid ${frameHex};object-fit:cover;" ${hdImgAttr(account.avatar || 'vanguard')} alt="Account" /></button>
        </div>
        <button id="btnEmbersPill" aria-label="Embers Wallet" title="Embers Wallet & Store" style="position:absolute;left:82.5%;top:1.5%;width:11.7%;height:7.2%;opacity:0;background:transparent;border:none;cursor:pointer;z-index:20;"></button>
        <button id="btnSettings" aria-label="Settings" title="Settings" style="position:absolute;left:94.5%;top:1.5%;width:4.7%;height:7.2%;opacity:0;background:transparent;border:none;cursor:pointer;z-index:20;"></button>
        <button id="btnPlay" aria-label="Play" title="Play" style="position:absolute;left:78.6%;top:88.2%;width:20.0%;height:9.0%;opacity:0;background:transparent;border:none;cursor:pointer;z-index:20;"></button>
      </div>
      <div id="modalHost"></div>
    `;
    battleRenderer = null;
    slotRenderer = null;
    const fxCv = document.getElementById('coverFxCanvas');
    coverFx = fxCv ? new CoverFx(fxCv) : null;
    if (coverFx) coverFx.resize();
    startLoop();

    document.getElementById('btnAccount').onclick = () => { audio.click(); accountTab = 'hub'; openModal('account'); };
    const embBtn = document.getElementById('btnEmbersPill');
    if (embBtn) embBtn.onclick = () => { audio.click(); openModal('ember_details'); };
    document.getElementById('btnPlay').onclick = () => {
      audio.setTrack('prep');
      audio.stopMusic();
      audio.click();
      openModal('run_select');
    };
    document.getElementById('btnSettings').onclick = () => { audio.click(); openModal('settings'); };
    renderModal();
    return;
  }

  if (screen === 'results') {
    const win = state.result === 'victory';
    root.innerHTML = `
      <div class="title-screen">
        <canvas id="battleCanvas" class="title-canvas"></canvas>
        <div class="title-overlay">
          <h1 class="title-logo">${win ? 'VICTORY' : 'DEFEAT'}</h1>
          <div class="title-card">
            <div class="muted" style="font-size:13px;font-weight:700;color:#e2e8f0;">${esc(state.resultReason)}</div>
            <div class="stat-row" style="justify-content:center;">
              <span class="stat-pill">Wave <b>${state.wave}</b></span>
              <span class="stat-pill">Spins <b>${state.stats.spins}</b></span>
              <span class="stat-pill">Matches <b>${state.stats.matches}</b></span>
              <span class="stat-pill">Evolved <b>${state.stats.evolutions}</b></span>
            </div>
            ${win && !state.endless ? `<button id="btnEndless" class="btn-fight">ENDLESS MODE</button>` : ''}
            <button id="btnRetrySame" class="btn-spin">PLAY AGAIN</button>
            <button id="btnBackMenu" class="btn-ghost">Menu</button>
          </div>
        </div>
      </div>
      <div id="modalHost"></div>
    `;
    battleRenderer = new BattleRenderer(document.getElementById('battleCanvas'));
    slotRenderer = null;
    battleRenderer.resize();
    attachResizeObserver();

    const be = document.getElementById('btnEndless');
    if (be) be.onclick = () => { state.endless = true; state.result = null; state.wave = WAVES.length + 1; state.lives = Math.max(1, state.lives); screen = 'prep'; persist(); render(); };
    document.getElementById('btnRetrySame').onclick = () => { mpState = null; newRun(state.seedLabel, state.commanderId); };
    document.getElementById('btnBackMenu').onclick = () => { screen = 'menu'; render(); };
    renderModal();
    startLoop();
    return;
  }

  // Active Game Frame
  root.innerHTML = `
    <div class="game-shell">
      <div id="hudHost" class="hud-bar"></div>
      <div class="stage-grid">
        <div class="slot-pane">
          <canvas id="slotCanvas" class="slot-canvas"></canvas>
          <div id="slotControlsHost" class="slot-controls-host"></div>
        </div>
        <div class="battle-pane">
          <div class="parch-frame-row">
            <div class="battle-wrap">
              <canvas id="battleCanvas" class="battle-canvas"></canvas>
              <div id="waveOverlay" class="overlay-top"></div>
              <div id="emoteOverlayHost"></div>
              <div id="modeBannerHost"></div>
            </div>
            <div class="side-tabs">
              ${state.mode === 'lab' ? `<button id="sideLab" title="Build Lab">Lab</button>` : ''}
              <button id="sideStats" title="Damage Stats">Stats</button>
              <button id="sideCodex" class="tab-dark" title="Codex">Book</button>
              <button id="sideShop" title="Forge Shop">Shop</button>
              <button id="sideOdds" class="tab-dark" title="Reel Odds">Odds</button>
              <button id="sideDebt" title="Fate Debt">Debt</button>
            </div>
          </div>
          <div id="armyTileHost" class="army-tile-bar"></div>
          <div id="ordersHost" class="orders-bar"></div>
        </div>
      </div>
      <div id="bottomHost" class="bottom-grid"></div>
    </div>
    <div id="modalHost"></div>
  `;

  slotRenderer = new SlotRenderer(document.getElementById('slotCanvas'));
  battleRenderer = new BattleRenderer(document.getElementById('battleCanvas'));
  slotRenderer.resize();
  battleRenderer.resize();
  attachResizeObserver();

  const sc = document.getElementById('slotCanvas');
  let leverDown = false;
  let leverStartY = 0;
  let leverPointerId = null;
  let leverUsed = false;
  const fireLeverSpin = () => {
    slotRenderer.triggerLeverBounce();
    handleSpin();
  };
  sc.onpointerdown = (e) => {
    slotRenderer.resize();
    const hit = slotRenderer.hitTestClient(e.clientX, e.clientY);
    if (!hit) { leverUsed = false; return; }
    if (hit.type === 'lever') {
      leverDown = true;
      leverUsed = true;
      leverStartY = e.clientY;
      leverPointerId = e.pointerId;
      slotRenderer.leverHot = true;
      slotRenderer.setLeverPull(0.32, true);
      try { sc.setPointerCapture?.(e.pointerId); } catch { /* ignore */ }
    } else {
      leverUsed = false;
    }
  };
  sc.onpointermove = (e) => {
    if (!leverDown) {
      const hit = slotRenderer.hitTestClient(e.clientX, e.clientY);
      slotRenderer.leverHot = Boolean(hit && hit.type === 'lever');
      return;
    }
    const delta = Math.max(0, e.clientY - leverStartY);
    slotRenderer.setLeverPull(Math.min(1, 0.32 + delta / 52), true);
  };
  const releaseLever = (e) => {
    if (!leverDown) return;
    leverDown = false;
    slotRenderer.leverHot = false;
    slotRenderer.setLeverPull(0, false);
    if (leverPointerId !== null) {
      try { sc.releasePointerCapture?.(leverPointerId); } catch { /* ignore */ }
      leverPointerId = null;
    }
    fireLeverSpin();
  };
  sc.onpointerup = releaseLever;
  sc.onpointercancel = () => {
    leverDown = false;
    leverUsed = false;
    leverPointerId = null;
    slotRenderer.leverHot = false;
    slotRenderer.setLeverPull(0, false);
  };
  sc.onpointerleave = () => { if (!leverDown) slotRenderer.leverHot = false; };
  sc.onclick = (e) => {
    if (leverUsed) { leverUsed = false; return; }
    slotRenderer.resize();
    const hit = slotRenderer.hitTestClient(e.clientX, e.clientY);
    if (!hit) return;
    if (hit.type === 'lever') fireLeverSpin();
    else if (hit.type === 'nudge') {
      if (screen !== 'prep') { showToast('Reels locked during combat.'); return; }
      if ((state.economy.nudges || 0) <= 0) { showToast('No Nudge charges left.'); return; }
      nudgeMode = true;
      handleSlotCellClick(hit.col);
    } else handleSlotCellClick(hit.index);
  };
  const sl = document.getElementById('sideLab');
  if (sl) sl.onclick = () => openModal('lab');
  document.getElementById('sideStats').onclick = () => openModal('stats');
  document.getElementById('sideCodex').onclick = () => openModal('codex');
  document.getElementById('sideShop').onclick = () => {
    if (screen !== 'prep') { showToast('Shop available between waves.'); return; }
    if (!state.shopState) {
      const rSvc = getRng();
      state.shopState = generateShopOffers(state, rSvc.stream('rewards'), {
        extraSlot: meta.unlocks?.includes('shop_slot'),
        discountMult: meta.unlocks?.includes('shop_discount') ? 0.85 : 1.0,
      });
      syncRng(rSvc);
    }
    openModal('shop');
  };
  document.getElementById('sideOdds').onclick = () => openModal('odds');
  document.getElementById('sideDebt').onclick = () => openModal('debt');
  const bc = document.getElementById('battleCanvas');
  let downCell = null;
  let movedFar = false;
  bc.onpointerdown = (e) => {
    battleRenderer.resize();
    const cell = battleRenderer.clampCoordsClient(e.clientX, e.clientY);
    downCell = cell;
    movedFar = false;
    if (screen === 'combat' && combatSim && !rallyMode) {
      const ally = combatSim.allies
        .filter((a) => a.alive)
        .sort((a, b) => Math.hypot(a.x - cell.fx, a.y - cell.fy) - Math.hypot(b.x - cell.fx, b.y - cell.fy))[0];
      if (ally && Math.hypot(ally.x - cell.fx, ally.y - cell.fy) < 0.85) {
        dragUnitUid = ally.uid;
        selectedUnitUid = ally.uid;
        dragPos = { fx: cell.fx, fy: cell.fy };
        try { bc.setPointerCapture?.(e.pointerId); } catch { /* ignore */ }
      }
    } else if (screen === 'prep' && !absorbMode) {
      const occ = state.units.find((u) => u.row === cell.row && u.col === cell.col);
      if (occ) {
        dragUnitUid = occ.uid;
        selectedUnitUid = occ.uid;
        dragPos = { fx: cell.fx, fy: cell.fy };
        try { bc.setPointerCapture?.(e.pointerId); } catch { /* ignore */ }
      }
    }
  };
  bc.onpointermove = (e) => {
    if (!dragUnitUid) return;
    const cell = battleRenderer.clampCoordsClient(e.clientX, e.clientY);
    if (downCell && Math.hypot(cell.fx - downCell.fx, cell.fy - downCell.fy) > 0.18) movedFar = true;
    dragPos = { fx: cell.fx, fy: cell.fy };
  };
  const endDrag = (e) => {
    if (!dragUnitUid) return;
    const uid = dragUnitUid;
    dragUnitUid = null;
    dragPos = null;
    if (!movedFar) return;
    const cell = battleRenderer.clampCoordsClient(e.clientX, e.clientY);
    if (screen === 'combat' && combatSim) {
      commandUnitMove(combatSim, uid, cell.fx, cell.fy);
      audio.click();
      battleRenderer.addRing(cell.fx, cell.fy, '#f6cf5e', 30, 0.45);
    } else if (screen === 'prep' && cell.col <= 2) {
      const sel = state.units.find((u) => u.uid === uid);
      if (sel && !state.units.some((u) => u.uid !== uid && u.row === cell.row && u.col === cell.col)) {
        sel.row = cell.row;
        sel.col = cell.col;
        audio.click();
        persist();
        refreshUI();
      }
    }
  };
  bc.onpointerup = endDrag;
  bc.onpointercancel = () => { dragUnitUid = null; dragPos = null; };
  bc.onclick = (e) => {
    if (movedFar) { movedFar = false; return; }
    battleRenderer.resize();
    const cell = battleRenderer.hitTestClient(e.clientX, e.clientY) || battleRenderer.clampCoordsClient(e.clientX, e.clientY);
    if (cell) handleBoardClick(cell.row, cell.col, cell.fx, cell.fy);
  };

  refreshUI();
  renderModal();
  startLoop();
}

function refreshUI() {
  if (!state || !document.getElementById('hudHost')) return;
  const cmd = getCommander();
  const waveDef = getWaveDef();
  const biome = BIOMES[waveDef.biome] || BIOMES.ashen_sanctum;
  const lockFee = state.slot.locks.filter(Boolean).length * cmd.lockCost;
  const spinCost = state.economy.spinCost + lockFee;
  const fortunePct = Math.min(100, Math.round((state.slot.fortuneCharge / FORTUNE_THRESHOLD) * 100));
  const debtScale = state.relics.includes('debt_seal') ? 0.55 : 1.0;
  const debtPct = Math.round((state.economy.overclockDebt + state.fateDebt) * debtScale * 100);
  const destinyObj = DESTINY_MODS.find((d) => d.id === state.destinyMod);
  const bonds = computeActiveBonds(state.units);

  const nextBossWave = state.mode === 'boss_rush'
    ? state.wave
    : WAVES.find((w) => w.isBoss && w.wave >= state.wave)?.wave || (Math.ceil(state.wave / 4) * 4);
  const bossDist = Math.max(0, nextBossWave - state.wave);

  const hud = document.getElementById('hudHost');
  const isMp = Boolean(mpState);
  hud.innerHTML = `
    <div class="hud-group">
      ${isMp
        ? `<span class="hud-chip wave">P${mpState.turn} · R${mpState.round}/3</span><span class="hud-chip gold">${mpState.p1Wins}-${mpState.p2Wins}</span>`
        : `<span class="hud-chip ${waveDef.isJudgment ? 'danger' : 'wave'}">W${state.wave}${state.endless ? '∞' : '/' + (state.mode === 'boss_rush' ? 5 : WAVES.length)}</span>`}
      <span class="hud-chip lives"><img src="${ICO.heart}" />${state.lives}</span>
      <span class="hud-chip gold"><img src="${ICO.coin}" />${state.economy.gold}</span>
      <span class="hud-chip" style="color:#7dd3fc;border-color:#38bdf8;" title="Astral Gems">💎${state.economy.gems || 0}</span>
      <span class="hud-chip" style="color:#fbbf24;border-color:#d97706;" title="Valor Coins">🪙${state.economy.coins || 0}</span>
      <span class="hud-chip" style="color:#86efac;border-color:#22c55e;" title="Health Bandages">🩹${state.economy.bandages || 0}</span>
      <span class="hud-chip reroll"><img src="${ICO.reroll}" />${state.economy.rerolls}</span>
      <span class="hud-chip wave">Lv${state.runLevel || 1}</span>
      <span class="hud-chip" style="color:${(state.morale || 0) >= 0 ? '#4ade80' : '#fb7185'};">${(state.morale || 0) >= 0 ? '▲' : '▼'}${state.morale || 0}</span>
      <span class="hud-chip">${state.units.length}/${state.armyCap}</span>
    </div>
    <div class="hud-group">
      <button id="btnTreasury" class="btn-xs btn-spin" style="height:24px;padding:0 6px;">Vault</button>
      <button id="btnHudStore" class="btn-xs btn-spin" style="height:24px;padding:0 6px;background:linear-gradient(180deg,#f59e0b 0%,#b45309 100%);color:#fff7e0;" title="Open Store">Store</button>
      <button id="btnWorldMap" class="btn-xs btn-sky" style="height:24px;padding:0 6px;">Map</button>
      <button id="btnSpeed" class="btn-xs" style="height:24px;padding:0 6px;">${combatSpeed}×</button>
      <button id="btnHudSfx" class="btn-xs ${audio.sfxEnabled ? 'btn-active' : 'btn-parch'}" style="height:24px;padding:0 6px;" title="Toggle SFX">SFX</button>
      <button id="btnHudMus" class="btn-xs ${audio.musicEnabled ? 'btn-active' : 'btn-parch'}" style="height:24px;padding:0 6px;" title="Toggle Music">MUS</button>
      <button id="btnPause" class="btn-xs" style="height:24px;padding:0 6px;" title="Pause">II</button>
      <button id="btnHudSettings" class="btn-xs" style="height:24px;padding:0 6px;display:inline-flex;align-items:center;justify-content:center;" title="Settings" aria-label="Settings"><svg viewBox="0 0 24 24" width="13" height="13" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="3"/><path d="M19.4 15a1.65 1.65 0 0 0 .33 1.82l.06.06a2 2 0 1 1-2.83 2.83l-.06-.06a1.65 1.65 0 0 0-1.82-.33 1.65 1.65 0 0 0-1 1.51V21a2 2 0 1 1-4 0v-.09a1.65 1.65 0 0 0-1-1.51 1.65 1.65 0 0 0-1.82.33l-.06.06a2 2 0 1 1-2.83-2.83l.06-.06a1.65 1.65 0 0 0 .33-1.82 1.65 1.65 0 0 0-1.51-1H3a2 2 0 1 1 0-4h.09a1.65 1.65 0 0 0 1.51-1 1.65 1.65 0 0 0-.33-1.82l-.06-.06a2 2 0 1 1 2.83-2.83l.06.06a1.65 1.65 0 0 0 1.82.33H9a1.65 1.65 0 0 0 1-1.51V3a2 2 0 1 1 4 0v.09a1.65 1.65 0 0 0 1 1.51 1.65 1.65 0 0 0 1.82-.33l.06-.06a2 2 0 1 1 2.83 2.83l-.06.06a1.65 1.65 0 0 0-.33 1.82V9c.26.6.85 1 1.51 1H21a2 2 0 1 1 0 4h-.09c-.66 0-1.25.4-1.51 1z"/></svg></button>
    </div>
  `;
  hud.querySelector('#btnTreasury').onclick = () => {
    if (screen !== 'prep') { showToast('Vault available between waves.'); return; }
    audio.click();
    openModal('treasury');
  };
  hud.querySelector('#btnHudStore').onclick = () => {
    audio.click();
    openModal('store');
  };
  hud.querySelector('#btnWorldMap').onclick = () => {
    if (screen !== 'prep') { showToast('Map available between waves.'); return; }
    if (!state.arenaMap) state.arenaMap = createArenaMapProgress(state.preferredBiome || waveDef.biome || 'ashen_sanctum');
    selectedMapNodeId = state.arenaMap.available[0] || state.arenaMap.currentNodeId;
    audio.click();
    openModal('world_map');
  };
  hud.querySelector('#btnSpeed').onclick = () => { combatSpeed = combatSpeed === 1 ? 2 : combatSpeed === 2 ? 3 : 1; refreshUI(); };
  hud.querySelector('#btnHudSfx').onclick = () => {
    const on = audio.toggleSfx();
    showToast(on ? 'SFX ON' : 'SFX OFF', 1100);
    refreshUI();
  };
  hud.querySelector('#btnHudMus').onclick = () => {
    const on = audio.toggleMusic();
    showToast(on ? 'Music ON' : 'Music OFF', 1100);
    refreshUI();
  };
  hud.querySelector('#btnPause').onclick = () => openModal('pause');
  hud.querySelector('#btnHudSettings').onclick = () => { audio.click(); openModal('settings'); };

  const timeline = [];
  for (let w = Math.max(1, state.wave - 1); w <= state.wave + 2; w++) {
    if (!state.endless && state.mode === 'campaign' && w > WAVES.length) break;
    const isBoss = w <= WAVES.length ? WAVES[w - 1].isBoss : w % 4 === 0;
    timeline.push(w === state.wave ? `<span class="wt-cur">${w}</span>` : `<span class="${isBoss ? 'wt-boss' : ''}">${isBoss ? '☠' : ''}${w}</span>`);
  }
  const wo = document.getElementById('waveOverlay');
  const foesLeft = screen === 'combat' && combatSim
    ? combatSim.enemies.filter((e) => e.alive).length
    : (waveDef.spawns?.length || 0);
  const pwrText = (screen === 'combat' && combatSim?.allyPower)
    ? `PWR ${combatSim.allyPower}v${combatSim.enemyPower}`
    : (() => {
        const aPwr = computeArmyPower(state.units.map((u) => computeEffectiveStats(u, state.relics)));
        const rawE = Math.round((waveDef.spawns?.length || 1) * 185 * (waveDef.scale || 1));
        const targetE = Math.round(aPwr * (0.80 + Math.min(0.45, ((state.wave || 1) - 1) * 0.04)));
        return `PWR ${aPwr}v${Math.max(rawE, targetE)}`;
      })();
  wo.innerHTML = `
    <span class="badge wave-crest ${waveDef.isBoss || waveDef.isJudgment ? 'boss' : ''}">${waveDef.isBoss ? '☠ BOSS' : `W${state.wave}`} · ${destinyObj ? destinyObj.name : biome.name}${waveDef.stepPct ? ` +${waveDef.stepPct}%` : ''}</span>
    <span class="wave-pips">${[1, 2, 3].map((p) => `<i class="${p === 3 ? 'pip-boss' : (((state.wave - 1) % 3) + 1 >= p ? 'pip-on' : '')}"></i>`).join('')}</span>
    <span class="badge" style="color:#ffd166;border-color:#d4a64a;">${pwrText}</span>
    <span class="wave-timeline">${timeline.join(' ')} <span style="margin-left:5px;color:#ffd4cc;font-size:9.5px;">${foesLeft} foes</span></span>
    <button id="btnPlayOverlay" class="overlay-play-btn ${screen === 'prep' ? '' : 'is-combat'}" title="Start Battle" ${screen !== 'prep' ? 'disabled' : ''}>▶</button>
  `;
  const bpo = wo.querySelector('#btnPlayOverlay');
  if (bpo) bpo.onclick = startCombat;

  // Restore interactive targeting Cancel Banner (Absorb / Wild / Nudge / Rotate)
  const mbh = document.getElementById('modeBannerHost');
  if (mbh) {
    let bannerText = '';
    if (absorbMode) {
      const selU = state.units.find((u) => u.uid === selectedUnitUid);
      bannerText = `Tap another unit to absorb into ${selU ? selU.name.split(' ')[0] : 'selected'}`;
    } else if (rallyMode) bannerText = 'Tap ANYWHERE on the battlefield to Rally your whole squad!';
    else if (wildConvertMode) bannerText = 'Tap a reel cell to convert to Wild';
    else if (nudgeMode) bannerText = 'Tap a column on the reels to Nudge ▼';
    else if (rotateMode) bannerText = 'Tap a reel cell to rotate 2×2';
    mbh.innerHTML = bannerText
      ? `<div class="mode-banner"><span>${bannerText}</span><button id="btnCancelMode" class="btn-xs btn-fight">Cancel</button></div>`
      : '';
    const cb = mbh.querySelector('#btnCancelMode');
    if (cb) cb.onclick = () => { absorbMode = false; rallyMode = false; wildConvertMode = false; nudgeMode = false; rotateMode = false; refreshUI(); };
  }

  // Clean Slot Controls: just SPIN, FIGHT, compact icon Relic/Core Tray & quick Tools row!
  const sc = document.getElementById('slotControlsHost');
  const trayItems = [
    ...state.cores.map((id) => ({ cls: 'core', img: pickTrayIcon('core', id), label: CORES[id].name, tip: CORES[id].desc })),
    ...state.relics.map((id) => ({ cls: 'relic', img: pickTrayIcon('relic', id), label: RELICS[id].name, tip: RELICS[id].desc })),
    ...state.inventoryEquipment.map((id) => ({ cls: 'equip', img: pickTrayIcon('equip', id), label: EQUIPMENT[id].name, tip: EQUIPMENT[id].desc, eqId: id })),
  ];
  sc.innerHTML = `
    <div class="slot-right-ctrl">
      <div class="primary-row" style="grid-template-columns:1fr;">
        <button id="btnFight" class="btn-fight" style="width:100%;" ${screen !== 'prep' ? 'disabled' : ''}>${mpState && mpState.turn === 1 ? 'P1 → P2' : 'FIGHT'}</button>
      </div>
      <div class="fortune-wrap">
        <div class="fortune-bar ${fortunePct >= 100 ? 'ready' : ''}" style="width:${fortunePct}%"></div>
        <div class="fortune-label">${fortunePct >= 100 ? 'FORTUNE READY' : `Fortune ${fortunePct}%`}</div>
      </div>
      <div class="util-row" style="grid-template-columns:repeat(3,1fr);">
        <button id="btnNudge" class="btn-xs ${nudgeMode ? 'btn-active' : ''}" ${screen !== 'prep' || (state.economy.nudges || 0) <= 0 ? 'disabled' : ''}>Nudge ${state.economy.nudges || 0}</button>
        <button id="btnRot" class="btn-xs ${rotateMode ? 'btn-active' : ''}" ${screen !== 'prep' || (state.economy.rotates || 0) <= 0 ? 'disabled' : ''}>Rotate ${state.economy.rotates || 0}</button>
        <button id="btnOC" class="btn-xs ${state.slot.overclockActive ? 'btn-active' : ''}" ${screen !== 'prep' ? 'disabled' : ''}>Boost</button>
        <button id="btnWild" class="btn-xs ${wildConvertMode ? 'btn-active' : ''}" ${screen !== 'prep' || state.economy.wildTokens <= 0 ? 'disabled' : ''}>Wild ${state.economy.wildTokens}</button>
        <button id="btnDebt" class="btn-xs" ${screen !== 'prep' ? 'disabled' : ''}>Debt</button>
        <button id="btnDestiny" class="btn-xs ${state.destinyMod ? 'btn-active' : ''}" ${screen !== 'prep' ? 'disabled' : ''}>Destiny</button>
      </div>
      <div class="crank-row">
        ${[0, 1, 2].map((c) => `<button class="btn-xs" data-rr="${c}" ${screen !== 'prep' || slotRenderer?.spinning ? 'disabled' : ''}>C${c + 1}·${state.economy.rerolls > 0 ? '1R' : state.economy.colRerollCost + 'g'}</button>`).join('')}
      </div>
      ${(nudgeMode || rotateMode || wildConvertMode) ? `<div class="slot-mode-banner">${nudgeMode ? 'Tap any reel column to NUDGE' : rotateMode ? 'Tap any reel cell to ROTATE 2×2' : 'Tap any reel cell to turn WILD'} · <span style="cursor:pointer;text-decoration:underline;" id="btnCancelSlotMode">Cancel</span></div>` : ''}
    </div>
    <div class="wood-shelf-wrap">
      <div class="artifact-prog">
        <div class="artifact-fill" style="width:${Math.min(100, Math.round(((state.stats.spins % 12) / 12) * 100))}%"></div>
        <div class="artifact-lbl">Next Artifact ${state.stats.spins % 12}/12</div>
      </div>
      <div class="wood-shelf">
        ${trayItems.slice(0, 5).map((it, idx) => `<div class="shelf-item ${it.cls}" ${it.eqId ? `data-eq="${it.eqId}"` : `data-tray="${idx}"`} title="${it.label}: ${it.tip}"><img src="${it.img}" /></div>`).join('')}
      </div>
      <div class="wood-shelf">
        ${trayItems.slice(5, 10).map((it, idx) => `<div class="shelf-item ${it.cls}" ${it.eqId ? `data-eq="${it.eqId}"` : `data-tray="${idx + 5}"`} title="${it.label}: ${it.tip}"><img src="${it.img}" /></div>`).join('')}
      </div>
    </div>
    <div class="gear-quickbar">
      <button id="btnCycleSword" class="btn-xs btn-parch" title="Switch owned Store Sword live">⚔ ${esc(getEquippedSword()?.name || 'Iron Blade')}</button>
      ${(() => {
        const ph = STORE_ITEMS.find((x) => x.type === 'character' && x.unitId && (account?.ownedItems || []).includes(x.id) && !(state.deployedStoreHeroes || []).includes(x.id));
        return ph && screen === 'prep' ? `<button id="btnQuickDeployHero" class="btn-xs btn-spin">+ Deploy ${esc(ph.name)}</button>` : '';
      })()}
    </div>
  `;
  sc.querySelectorAll('[data-rr]').forEach((b) => { b.onclick = () => handleColReroll(Number(b.getAttribute('data-rr'))); });
  sc.querySelectorAll('[data-eq]').forEach((b) => { b.onclick = () => equipOnSelected(b.getAttribute('data-eq')); });
  sc.querySelectorAll('[data-tray]').forEach((b) => {
    b.onclick = () => {
      const it = trayItems[Number(b.getAttribute('data-tray'))];
      if (it) showToast(`${it.label}: ${it.tip}`, 2400);
    };
  });
  const ownedSwords = STORE_ITEMS.filter((x) => x.type === 'sword' && (x.id === 'sword_iron' || (account?.ownedItems || []).includes(x.id)));
  const pendingHero = STORE_ITEMS.find((x) => x.type === 'character' && x.unitId && (account?.ownedItems || []).includes(x.id) && !(state.deployedStoreHeroes || []).includes(x.id));
  const bcs = sc.querySelector('#btnCycleSword');
  if (bcs) bcs.onclick = () => {
    if (ownedSwords.length <= 1) { showToast('Buy more Swords in Account → Store!'); return; }
    const idx = ownedSwords.findIndex((s) => s.id === (account?.equippedSword || 'sword_iron'));
    const nxt = ownedSwords[(idx + 1) % ownedSwords.length];
    account.equippedSword = nxt.id;
    saveAccount(account);
    if (combatSim) combatSim.swordColor = nxt.color;
    audio.equip();
    showToast(`Equipped ${nxt.name}!`, 1500);
    refreshUI();
  };
  const bqdh = sc.querySelector('#btnQuickDeployHero');
  if (bqdh && pendingHero) bqdh.onclick = () => {
    if (!state.deployedStoreHeroes) state.deployedStoreHeroes = [];
    summonUnitOrShard(pendingHero.unitId, pendingHero.name);
    state.deployedStoreHeroes.push(pendingHero.id);
    audio.evolve();
    showToast(`${pendingHero.name} joined your squad!`, 1800);
    persist(); refreshUI();
  };
  sc.querySelector('#btnFight').onclick = startCombat;
  const csm = sc.querySelector('#btnCancelSlotMode');
  if (csm) csm.onclick = () => { nudgeMode = false; rotateMode = false; wildConvertMode = false; audio.click(); refreshUI(); };
  sc.querySelector('#btnNudge').onclick = () => {
    nudgeMode = !nudgeMode; rotateMode = false; wildConvertMode = false; absorbMode = false;
    audio.click();
    showToast(nudgeMode ? 'Tap a reel column (or ▼ arrow) to Nudge!' : 'Nudge cancelled.', 1500);
    refreshUI();
  };
  sc.querySelector('#btnRot').onclick = () => {
    rotateMode = !rotateMode; nudgeMode = false; wildConvertMode = false; absorbMode = false;
    audio.click();
    showToast(rotateMode ? 'Tap any reel cell to Rotate its 2×2 block!' : 'Rotate cancelled.', 1500);
    refreshUI();
  };
  sc.querySelector('#btnOC').onclick = handleToggleOverclock;
  sc.querySelector('#btnWild').onclick = () => {
    wildConvertMode = !wildConvertMode; nudgeMode = false; rotateMode = false; absorbMode = false;
    audio.click();
    showToast(wildConvertMode ? 'Tap any non-Wild reel cell to convert!' : 'Wild cancelled.', 1500);
    refreshUI();
  };
  sc.querySelector('#btnDebt').onclick = () => { audio.click(); openModal('debt'); };
  sc.querySelector('#btnDestiny').onclick = () => { audio.click(); openModal('destiny'); };

  // Big chunky square pixel Army Tiles tucked right beneath the parchment battlefield!
  const ath = document.getElementById('armyTileHost');
  if (ath) {
    const activeSet = new Set(
      screen === 'combat' && combatSim
        ? combatSim.allies.filter((a) => a.alive).map((a) => a.uid)
        : getActiveUnits().map((u) => u.uid)
    );
    const maxSlots = Math.min(8, Math.max(state.units.length, state.armyCap));
    const unitTiles = state.units.map((u) => {
      const isFighting = activeSet.has(u.uid);
      const canEat = absorbMode && u.uid !== selectedUnitUid && !u.locked;
      const canTagIn = screen === 'combat' && !isFighting;
      const cls = [
        'army-tile',
        u.uid === selectedUnitUid ? 'sel' : '',
        !isFighting ? 'benched' : '',
        canTagIn ? 'tag-ready' : '',
        canEat ? 'absorb-target' : '',
        u.evolutionId ? 'evo' : (u.advanced ? 'adv' : ''),
      ].filter(Boolean).join(' ');
      return `<div class="${cls}" data-ut="${esc(u.uid)}" title="${esc(u.name)}${isFighting ? ' (ACTIVE)' : ' (BENCH)'}${u.locked ? ' · LOCKED' : ''}">
        <img src="${getSpriteDataUrl(u.evolutionId || u.baseId, 3)}" />
        ${u.stars > 1 ? `<span class="t-star">${'★'.repeat(u.stars)}</span>` : ''}
        ${!isFighting ? `<span class="t-bench">${canTagIn ? 'IN' : 'B'}</span>` : ''}
        ${u.locked ? `<span class="t-lock">L</span>` : ''}
      </div>`;
    }).join('');
    const emptyTiles = Array.from({ length: Math.max(0, maxSlots - state.units.length) })
      .map(() => `<div class="army-tile empty"></div>`).join('');
    ath.innerHTML = unitTiles + emptyTiles;
    ath.querySelectorAll('[data-ut]').forEach((el) => {
      el.onclick = () => {
        const uid = el.getAttribute('data-ut');
        if (screen === 'combat' && combatSim && !activeSet.has(uid)) {
          tagInReserveUnit(uid, 'swap');
          return;
        }
        if (absorbMode && selectedUnitUid && uid !== selectedUnitUid) {
          const target = state.units.find((u) => u.uid === selectedUnitUid);
          const fodder = state.units.find((u) => u.uid === uid);
          const prev = previewAbsorb(target, fodder, state.cores.includes('forge_core'));
          if (!prev.ok) { showToast(prev.reason); return; }
          modal = { type: 'absorb', targetUid: target.uid, fodderUid: fodder.uid, preview: prev };
          audio.click();
          renderModal();
          return;
        }
        selectedUnitUid = uid;
        audio.click();
        refreshUI();
      };
    });
  }

  const ord = document.getElementById('ordersHost');
  const orders = [['balanced', 'Bal'], ['aggressive', 'Agg'], ['hold', 'Hold'], ['protect', 'Def'], ['retreat', 'Ret'], ['focus', 'Foc']];
  const ledgerUnits = [
    { key: 'Q', id: 'vanguard', name: 'Van', cost: 26 },
    { key: 'W', id: 'ironclad', name: 'Irn', cost: 30 },
    { key: 'E', id: 'skirmisher', name: 'Arc', cost: 32 },
    { key: 'R', id: 'arcanist', name: 'Mag', cost: 36 },
  ];
  const surgePct = combatSim ? Math.min(100, Math.floor(combatSim.surge || 0)) : 0;
  const ownedEmotes = getOwnedEmotes(account);
  const activeUnits = getActiveUnits();
  const benchedUnits = screen === 'combat' && combatSim
    ? state.units.filter((u) => !combatSim.allies.some((a) => a.alive && a.uid === u.uid))
    : getBenchedUnits();
  const fightingCount = screen === 'combat' && combatSim
    ? combatSim.allies.filter((a) => a.alive).length
    : activeUnits.length;
  const squadPickerHtml = state.units.length >= 2
    ? (screen === 'prep'
      ? `<div class="squad-bar">
          <span class="squad-lbl">FIGHT (${fightingCount}/${state.units.length}):</span>
          ${Array.from({ length: Math.min(5, state.units.length - 1) }, (_, i) => i + 1).map((n) => `<button class="btn-xs ${state.deployLimit === n && activeUnits.length === n ? 'btn-active' : 'btn-parch'}" data-dlim="${n}">${n}</button>`).join('')}
          <button class="btn-xs ${state.deployLimit === null && activeUnits.length === state.units.length ? 'btn-active' : 'btn-parch'}" data-dlim="all">ALL (${state.units.length})</button>
        </div>`
      : `<div class="squad-bar">
          <span class="squad-lbl">SQUAD (${fightingCount} IN · ${benchedUnits.length} BENCH):</span>
          ${benchedUnits.slice(0, 4).map((bu) => `<button class="btn-xs btn-sky" data-tag-swap="${esc(bu.uid)}">⇄ ${esc(String(bu.name || '').split(' ')[0])}</button><button class="btn-xs btn-active" data-tag-dep="${esc(bu.uid)}">+</button>`).join('')}
          ${!benchedUnits.length ? `<span class="muted" style="font-size:9.5px;">All fighting</span>` : ''}
        </div>`)
    : '';
  ord.innerHTML = `
    <div class="hud-group" style="flex-wrap:wrap;">
      ${orders.map(([id, lbl]) => `<button class="btn-xs ${state.order === id ? 'btn-active' : ''}" data-ord="${id}">${lbl}</button>`).join('')}
      ${screen === 'combat' ? `
        <button id="btnRally" class="btn-xs ${rallyMode ? 'btn-active' : 'btn-sky'}">Rally</button>
        <button id="btnBandage" class="btn-xs btn-bandage ${(combatSim?.allies || []).some((a) => !a.alive) && (state.economy.bandages || 0) > 0 ? 'revive-alert' : ''}" ${(state.economy.bandages || 0) <= 0 ? 'disabled' : ''}>🩹${(combatSim?.allies || []).some((a) => !a.alive) ? 'REVIVE' : 'HEAL'} (${state.economy.bandages || 0})</button>
        <button id="btnSurge" class="btn-xs ${surgePct >= 100 ? 'btn-surge-ready' : ''}" ${surgePct < 100 ? 'disabled' : ''}>${surgePct >= 100 ? '⚡ SURGE!' : `⚡ ${surgePct}%`}</button>
      ` : `<button id="btnOdds" class="btn-xs">Odds</button>`}
      <button id="btnEmoteToggle" class="btn-xs ${emoteTrayOpen ? 'btn-active' : 'btn-parch'}">Emote</button>
      ${screen === 'prep' ? `<button id="btnForgeInline" class="btn-xs btn-sky">Hero Forge</button>` : ''}
    </div>
    ${squadPickerHtml}
    <div class="hud-group">
      ${ledgerUnits.map((lu) => `<button class="btn-xs btn-parch" data-quickbuy="${lu.id}" data-cost="${lu.cost}" ${state.economy.gold < lu.cost || state.units.length >= state.armyCap ? 'disabled' : ''}>+${lu.name} ${lu.cost}g</button>`).join('')}
    </div>
    ${screen === 'combat' ? `<div class="combat-hint">Drag/tap hero to move · Tap bench tile or ⇄ to switch live · + deploys extra</div>` : ''}
    ${emoteTrayOpen ? `<div class="emote-tray">
      ${EMOTES.map((em) => {
        const isOwned = em.cost === 0 || (account?.ownedItems || []).includes(em.id);
        return `<button class="emote-btn ${isOwned ? '' : 'locked'}" data-fire-emote="${em.id}" data-em-owned="${isOwned ? '1' : '0'}">${emoteSvg(em.glyph, em.accent)}<span>${em.label}${isOwned ? '' : ' 🔒'}</span></button>`;
      }).join('')}
      <button class="btn-xs btn-fight" id="btnEmoteClose" style="padding:0 8px;">✕</button>
    </div>` : ''}
  `;
  ord.querySelectorAll('[data-dlim]').forEach((b) => {
    b.onclick = () => {
      const v = b.getAttribute('data-dlim');
      setDeployLimit(v === 'all' ? null : Number(v));
    };
  });
  ord.querySelectorAll('[data-tag-swap]').forEach((b) => {
    b.onclick = () => tagInReserveUnit(b.getAttribute('data-tag-swap'), 'swap');
  });
  ord.querySelectorAll('[data-tag-dep]').forEach((b) => {
    b.onclick = () => tagInReserveUnit(b.getAttribute('data-tag-dep'), 'deploy');
  });
  const bet = ord.querySelector('#btnEmoteToggle');
  if (bet) bet.onclick = () => { emoteTrayOpen = !emoteTrayOpen; audio.click(); refreshUI(); };
  const bfi = ord.querySelector('#btnForgeInline');
  if (bfi) bfi.onclick = () => { audio.click(); openModal('hero_forge'); };
  const bec = ord.querySelector('#btnEmoteClose');
  if (bec) bec.onclick = () => { emoteTrayOpen = false; audio.click(); refreshUI(); };
  ord.querySelectorAll('[data-fire-emote]').forEach((btn) => {
    btn.onclick = () => {
      const em = getEmoteById(btn.getAttribute('data-fire-emote'));
      const isOwned = btn.getAttribute('data-em-owned') !== '0';
      if (!isOwned) {
        showToast(`Unlock ${em.label} in Account → Store!`);
        audio.click();
        return;
      }
      if (battleRenderer) {
        let anchor = null;
        let ex = 1.5, ey = 1;
        if (screen === 'combat' && combatSim) {
          anchor = combatSim.allies.find((a) => a.alive && a.uid === selectedUnitUid)
            || combatSim.allies.find((a) => a.alive)
            || combatSim.enemies.find((e) => e.alive);
          if (anchor) { ex = Number.isFinite(anchor.x) ? anchor.x : 1.5; ey = Number.isFinite(anchor.y) ? anchor.y : 1; }
        } else {
          anchor = state.units.find((u) => u.uid === selectedUnitUid) || state.units[0];
          if (anchor) { ex = Number.isFinite(anchor.col) ? anchor.col : 1.5; ey = Number.isFinite(anchor.row) ? anchor.row : 1; }
        }
        battleRenderer.addEmote(ex, ey, em, anchor?.uid || null);
        battleRenderer.addRing(ex, ey, em.accent, 34, 0.45);
      }
      const emHost = document.getElementById('emoteOverlayHost');
      if (emHost) {
        if (emoteBannerTimer) clearTimeout(emoteBannerTimer);
        emHost.innerHTML = `<div class="emote-float-banner" style="border-color:${safeColor(em.border)};color:${safeColor(em.bg, '#fef3c7')};">${emoteSvg(em.glyph, em.accent)}<span>${esc(em.label)}</span></div>`;
        emoteBannerTimer = setTimeout(() => { if (emHost) emHost.innerHTML = ''; emoteBannerTimer = null; }, 2300);
      }
      try { audio.emote(em.id); } catch { /* ignore */ }
      emoteTrayOpen = false;
      showToast(`Emote: ${em.label}`, 1200);
      refreshUI();
    };
  });
  const bBand = ord.querySelector('#btnBandage');
  if (bBand) {
    bBand.onclick = () => {
      if (screen !== 'combat' || !combatSim || combatSim.done) return;
      if ((state.economy.bandages || 0) <= 0) { showToast('No Health Bandages left! Collect from waves & rewards.'); return; }
      const res = useBandage(combatSim, selectedUnitUid);
      if (!res.ok) { showToast(res.reason); return; }
      spendBandages(state.economy, 1);
      if (res.mode === 'revive') {
        meta.bandagesRevived = (meta.bandagesRevived || 0) + 1;
        saveMeta(meta);
        showToast(`🩹 REVIVED ${res.hero.name} at +${res.amount} HP!`, 2000);
      } else {
        showToast(`🩹 Mended ${res.hero.name} (+${res.amount} HP)!`, 1600);
      }
      drainCombatEvents();
      persist();
      refreshUI();
    };
  }
  ord.querySelectorAll('[data-ord]').forEach((b) => {
    b.onclick = () => {
      state.order = b.getAttribute('data-ord');
      if (combatSim) combatSim.order = state.order;
      refreshUI();
    };
  });
  const br = ord.querySelector('#btnRally');
  if (br) br.onclick = () => { rallyMode = !rallyMode; audio.click(); refreshUI(); };
  const bs = ord.querySelector('#btnSurge');
  if (bs) {
    bs.onclick = () => {
      if (!combatSim) return;
      const rngSvc = getRng();
      const res = triggerForgeSurge(combatSim, rngSvc.stream('combat'));
      syncRng(rngSvc);
      if (!res.ok) showToast(res.reason);
      else refreshUI();
    };
  }
  ord.querySelectorAll('[data-quickbuy]').forEach((b) => {
    b.onclick = () => {
      const uid = b.getAttribute('data-quickbuy');
      const cost = Number(b.getAttribute('data-cost'));
      if (state.units.length >= state.armyCap) { showToast('Army cap reached!'); return; }
      if (!spendGold(state.economy, cost)) { showToast(`Need ${cost}g.`); return; }
      summonUnitOrShard(uid, 'Ledger');
      audio.match();
      persist();
      refreshUI();
    };
  });
  const bo = ord.querySelector('#btnOdds');
  if (bo) bo.onclick = () => openModal('odds');

  const unit = state.units.find((u) => u.uid === selectedUnitUid) || state.units[0];
  let insHtml = '<span class="muted">Spin to summon your army.</span>';
  if (unit) {
    const eff = computeEffectiveStats(unit, state.relics);
    const ab = getUnitAbility(unit);
    const eq = unit.equipmentId ? EQUIPMENT[unit.equipmentId] : null;
    insHtml = `
      <div class="ins-row">
        <div class="portrait"><img src="${getSpriteDataUrl(unit.evolutionId || unit.baseId, 3)}" /></div>
        <div style="flex:1;min-width:120px;">
          <div style="font-weight:800;font-size:14px;color:${getUnitColor(unit)}">${esc(unit.name)} ${unit.advanced ? `<span style="font-size:10px;padding:1px 5px;border-radius:4px;background:#0c4a6e;color:#7dd3fc;">ADV</span>` : ''} <span style="color:var(--gold)">${'★'.repeat(Math.min(5, Math.max(0, unit.stars || 1)))}</span></div>
          <div class="muted">${ab.name} — ${ab.desc}</div>
          ${(unit.trait || unit.element) ? `<div style="display:flex;gap:4px;margin-top:2px;flex-wrap:wrap;">${unit.trait ? `<span style="font-size:9.5px;padding:1px 5px;border:1px solid #f0be48;color:#f6cf5e;">${TRAITS.find((t) => t.id === unit.trait)?.name || unit.trait}</span>` : ''}${unit.element ? `<span style="font-size:9.5px;padding:1px 5px;border:1px solid ${ELEMENTS.find((x) => x.id === unit.element)?.color || '#fff'};color:${ELEMENTS.find((x) => x.id === unit.element)?.color || '#fff'};">${ELEMENTS.find((x) => x.id === unit.element)?.name || unit.element}</span>` : ''}</div>` : ''}
          ${(unit.imprints || []).length ? `<div style="display:flex;gap:4px;margin-top:3px;flex-wrap:wrap;">${unit.imprints.map((id) => { const im = IMPRINTS.find((x) => x.id === id); return im ? `<span style="font-size:9.5px;padding:1px 5px;border-radius:4px;border:1px solid ${im.color};color:${im.color};">${im.name}</span>` : ''; }).join('')}</div>` : `<div class="muted" style="font-size:10px;">Imprint slots: 0/${unit.imprintSlots || 1} (absorb to roll)</div>`}
        </div>
        <div class="hud-group">
          ${state.units.length >= 2 && screen === 'prep' ? `<button id="btnBenchU" class="btn-sm ${getActiveUnits().some((a) => a.uid === unit.uid) ? 'btn-active' : 'btn-parch'}">${getActiveUnits().some((a) => a.uid === unit.uid) ? 'FIGHT' : 'BENCH'}</button>` : ''}
          ${state.units.length >= 2 && screen === 'combat' && combatSim && !combatSim.allies.some((a) => a.alive && a.uid === unit.uid) ? `<button id="btnTagInU" class="btn-sm btn-sky">TAG IN</button>` : ''}
          <button id="btnLockU" class="btn-sm ${unit.locked ? 'btn-active' : ''}">${unit.locked ? 'Locked' : 'Lock'}</button>
          <button id="btnAbs" class="btn-sm ${absorbMode ? 'btn-active' : ''}" ${screen !== 'prep' || state.units.length < 2 ? 'disabled' : ''}>${absorbMode ? 'Cancel' : 'Absorb'}</button>
          ${unit.readyToEvolve && !unit.evolutionId ? `<button id="btnEvo" class="btn-sm btn-spin" style="min-height:32px;">Evolve</button>` : ''}
        </div>
      </div>
      <div class="stat-row">
        <span class="stat-pill">HP <b>${eff.maxHp}</b></span>
        <span class="stat-pill">ATK <b>${eff.attack}</b></span>
        <span class="stat-pill">MAG <b>${eff.magicPower}</b></span>
        <span class="stat-pill">ARM <b>${eff.armor}</b></span>
        <span class="stat-pill">SPD <b>${eff.attackSpeed}</b></span>
        <span class="stat-pill">CRIT <b>${Math.round(eff.critChance * 100)}%</b></span>
        ${eq ? `<span class="stat-pill" style="border-color:var(--violet);color:#e9d5ff;">${eq.name}</span>` : ''}
      </div>
    `;
  }

  const bottom = document.getElementById('bottomHost');
  bottom.innerHTML = `
    <div class="card-box">${insHtml}</div>
    <div class="card-box">
      <div class="loot-row">
        ${bonds.map((b) => `<span class="loot-badge" style="border-color:${b.bond.color};color:${b.bond.color};">${b.bond.name}</span>`).join('')}
        ${state.inventoryEquipment.map((id) => `<button class="btn-xs btn-sky" data-eq="${id}">Equip ${EQUIPMENT[id].name}</button>`).join('')}
        ${!bonds.length && !state.inventoryEquipment.length ? '<span class="muted">Tap tray icons for details</span>' : ''}
      </div>
      <div class="last-log">${state.logs[0] || ''}</div>
    </div>
  `;

  if (unit) {
    const bBtn = bottom.querySelector('#btnBenchU');
    if (bBtn) bBtn.onclick = () => toggleUnitBench(unit.uid);
    const tBtn = bottom.querySelector('#btnTagInU');
    if (tBtn) tBtn.onclick = () => tagInReserveUnit(unit.uid, 'swap');
    bottom.querySelector('#btnLockU').onclick = () => {
      unit.locked = !unit.locked;
      audio.lock();
      showToast(unit.locked ? `${unit.name} LOCKED (protected from Absorb)` : `${unit.name} unlocked`);
      persist();
      refreshUI();
    };
    bottom.querySelector('#btnAbs').onclick = () => {
      absorbMode = !absorbMode;
      wildConvertMode = false;
      if (absorbMode) showToast('Tap any unlocked hero tile or sprite to absorb!', 2200);
      refreshUI();
    };
    const eb = bottom.querySelector('#btnEvo');
    if (eb) eb.onclick = () => { modal = { type: 'evolve', unitUid: unit.uid }; renderModal(); };
  }
  bottom.querySelectorAll('[data-eq]').forEach((b) => { b.onclick = () => equipOnSelected(b.getAttribute('data-eq')); });
}

function renderModal() {
  const host = document.getElementById('modalHost');
  if (!host) return;
  if (!modal) { host.innerHTML = ''; return; }

  if (modal.type === 'run_select') {
    const cmdList = Object.values(COMMANDERS);
    const modes = [['campaign', 'Solo'], ['infinite', '∞ Mode'], ['mp_hotseat', '2P Duel'], ['boss_rush', 'Bosses'], ['daily', 'Daily'], ['lab', 'Lab']];
    const stages = [
      [1, 'ashen_sanctum', 'Glade W1–3', 'assets/bg_meadow.jpg'],
      [4, 'deep_cavern', 'Cavern W4–6', 'assets/bg_cavern.jpg'],
      [7, 'redrock_canyon', 'Canyon W7–9', 'assets/bg_canyon.jpg'],
      [10, 'frostveil_citadel', 'Frost W10–12', 'assets/bg_winter.jpg'],
      [1, 'sky_citadel', 'Sky Citadel', 'assets/bg_sky.jpg'],
      [4, 'sunken_sanctum', 'Sunken Sanctum', 'assets/bg_sunken.jpg'],
      [7, 'obsidian_caldera', 'Obsidian Caldera', 'assets/bg_obsidian.jpg'],
      [10, 'starlight_nexus', 'Starlight Nexus', 'assets/bg_starlight.jpg'],
    ];
    host.innerHTML = `<div class="modal-bg" id="mBg"><div class="modal-box" style="max-width:640px;">
      <h2>Start Battle</h2>
      <div class="muted" style="margin-bottom:4px;">Solo / Infinite / Multiplayer Mode</div>
      <div style="display:grid;grid-template-columns:repeat(3,1fr);gap:4px;margin-bottom:8px;">
        ${modes.map(([id, lbl]) => `<button class="btn-xs ${id === menuMode ? 'btn-active' : 'btn-parch'}" data-rmode="${id}">${lbl}</button>`).join('')}
      </div>
      <div class="muted" style="margin-bottom:4px;">Commander</div>
      <div style="display:grid;grid-template-columns:repeat(3,1fr);gap:5px;margin-bottom:8px;">
        ${cmdList.map((c) => `<button class="btn-xs ${c.id === menuCommanderId ? 'btn-active' : 'btn-parch'}" data-rcmd="${c.id}">${c.name.split(' ')[1] || c.name}</button>`).join('')}
      </div>
      <div class="muted" style="margin-bottom:4px;">Select Arena / Starting Realm (All 8 Arenas Unlocked)</div>
      <div style="display:grid;grid-template-columns:repeat(4,1fr);gap:5px;margin-bottom:10px;">
        ${stages.map(([w, bId, lbl, img]) => `<button data-rstage="${w}" data-rbiome="${bId}" style="height:auto;padding:3px;display:flex;flex-direction:column;gap:2px;border:3px solid ${menuBiome === bId ? '#f6cf5e' : '#1e181b'};background:${menuBiome === bId ? '#31446b' : '#222d44'};color:#f4eedb;">
          <img src="${img}" style="width:100%;height:42px;object-fit:cover;display:block;border:1px solid #0e131e;" />
          <span style="font-size:9px;font-weight:900;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;width:100%;">${lbl}</span>
        </button>`).join('')}
      </div>
      ${menuMode === 'mp_hotseat' ? `<p class="muted" style="margin:0 0 8px;">Local 2-Player Hotseat Duel: P1 &amp; P2 draft squads with their own slots, then clash on your chosen arena!</p>` : ''}
      <div class="modal-btns">
        <button id="btnChallengeCode" class="btn-sky">Army Code</button>
        <button id="mClose" class="btn-parch">Back</button>
        <button id="btnStartNow" class="btn-spin" style="min-width:130px;">${menuMode === 'mp_hotseat' ? 'START 2P' : 'START BATTLE'}</button>
      </div>
    </div></div>`;
    host.querySelectorAll('[data-rmode]').forEach((b) => { b.onclick = () => { menuMode = b.getAttribute('data-rmode'); audio.tab(); renderModal(); }; });
    host.querySelectorAll('[data-rcmd]').forEach((b) => { b.onclick = () => { menuCommanderId = b.getAttribute('data-rcmd'); audio.tab(); renderModal(); }; });
    host.querySelectorAll('[data-rstage]').forEach((b) => {
      b.onclick = () => {
        menuStartStage = Number(b.getAttribute('data-rstage'));
        menuBiome = b.getAttribute('data-rbiome') || STAGE_BIOMES[menuStartStage] || 'ashen_sanctum';
        audio.tab();
        renderModal();
      };
    });
    host.querySelector('#btnChallengeCode').onclick = () => { modal = { type: 'mp_code' }; renderModal(); };
    host.querySelector('#btnStartNow').onclick = () => {
      audio.setTrack('prep');
      audio.stopMusic();
      if (menuMode === 'mp_hotseat') {
        mpState = { round: 1, p1Wins: 0, p2Wins: 0, turn: 1, p1Units: null };
        newRun(undefined, menuCommanderId, 'campaign');
        state.economy.gold = 95;
        state.economy.rerolls = 3;
        showToast('2P Duel: Player 1 Draft! Tap FIGHT when ready.');
        refreshUI();
      } else {
        mpState = null;
        newRun(undefined, menuCommanderId, menuMode);
      }
    };
  } else if (modal.type === 'mp_code') {
    const savedCustom = loadCustomHeroes();
    const exportList = state?.units?.length
      ? state.units.slice(0, 6).map((u) => [u.baseId, u.row, u.col, u.stars || 1])
      : savedCustom.length
        ? savedCustom.slice(0, 4).map((h, i) => [h.baseId, i % 3, i < 2 ? 2 : 0, 2])
        : [['ironclad', 0, 2, 1], ['vanguard', 1, 2, 1], ['skirmisher', 2, 0, 1], ['arcanist', 0, 0, 1]];
    const myCode = btoa(JSON.stringify(exportList));
    const rivalMap = {
      vanguard: 'obsidian_guard', ironclad: 'obsidian_guard',
      skirmisher: 'cinder_bolt', arcanist: 'null_hexer',
      warg: 'shade_blade', wisp: 'ember_mender',
    };
    host.innerHTML = `<div class="modal-bg" id="mBg"><div class="modal-box" style="max-width:480px;">
      <h2>Async PvP Army Code</h2>
      <p class="muted">Share your squad code with a friend on Android/iOS, or paste theirs below to fight their army offline!</p>
      <div class="form-field">
        <label>Your Squad Code (${state?.units?.length ? 'Active Squad' : savedCustom.length ? 'Saved Custom Heroes' : 'Starter Preset'})</label>
        <div style="display:flex;gap:5px;">
          <input id="myArmyCode" readonly value="${myCode}" style="flex:1;" />
          <button id="btnCopyMyCode" class="btn-xs btn-sky" style="height:auto;padding:0 10px;">Copy</button>
        </div>
      </div>
      <div class="form-field">
        <label>Paste Friend's Code</label>
        <input id="oppArmyCode" placeholder="Paste Base64 army code here..." />
      </div>
      <div class="modal-btns">
        <button id="mClose" class="btn-parch">Close</button>
        <button id="btnLoadOpp" class="btn-spin">Challenge!</button>
      </div>
    </div></div>`;
    host.querySelector('#btnCopyMyCode').onclick = () => {
      try { navigator.clipboard?.writeText(myCode); } catch { /* ignore */ }
      showToast('Army code copied!');
    };
    host.querySelector('#btnLoadOpp').onclick = () => {
      try {
        const raw = host.querySelector('#oppArmyCode').value.trim();
        if (!raw || raw.length > 2048) throw new Error('bad-length');
        const arr = raw.startsWith('[') ? JSON.parse(raw) : JSON.parse(atob(raw));
        if (!Array.isArray(arr) || !arr.length) throw new Error('bad');
        const clipped = arr.slice(0, 8);
        if (!state) newRun(undefined, menuCommanderId, 'campaign');
        const avgStars = clipped.reduce((s, it) => s + Math.min(4, Math.max(1, Number(Array.isArray(it) ? it[3] : 1) || 1)), 0) / clipped.length;
        state.activeRivalWave = {
          wave: state.wave,
          biome: state.preferredBiome || 'ashen_sanctum',
          name: 'Friend Duel',
          isJudgment: false, isBoss: false, isRival: true,
          goldReward: 70, rerollReward: 2,
          scale: Number((1.0 + avgStars * 0.14).toFixed(2)),
          spawns: clipped.map((entry) => {
            const [id, r, c] = Array.isArray(entry) ? entry : [entry, 1, 1];
            const mapped = (typeof id === 'string' && Object.prototype.hasOwnProperty.call(ENEMIES, id)) ? id : (rivalMap[id] || 'obsidian_guard');
            return {
              id: mapped,
              row: Math.min(2, Math.max(0, Math.floor(Number(r) || 1))),
              col: Math.min(4, Math.max(3, 4 - Math.min(1, Math.max(0, Math.floor(Number(c) || 0))))),
            };
          }),
        };
        modal = null; screen = 'prep';
        showToast(`Friend Army Loaded (${state.activeRivalWave.spawns.length} foes)! Tap FIGHT!`);
        persist();
        render();
      } catch { showToast('Invalid challenge code.'); }
    };
  } else if (modal.type === 'treasury') {
    const eco = state?.economy || { gems: 0, coins: 0 };
    host.innerHTML = `<div class="modal-bg" id="mBg"><div class="modal-box" style="max-width:520px;">
      <h2 style="margin-bottom:6px;">Forge Vault · Gems &amp; Coins</h2>
      <div style="display:flex;gap:8px;justify-content:center;margin-bottom:10px;font-weight:900;">
        <span class="badge" style="color:#7dd3fc;border-color:#38bdf8;">Astral Gems: ${eco.gems || 0}</span>
        <span class="badge" style="color:#fbbf24;border-color:#d97706;">Valor Coins: ${eco.coins || 0}</span>
      </div>
      <div class="muted" style="font-weight:900;margin:4px 0;">Astral Gems (Bosses · Jackpots · Milestones)</div>
      <div style="display:grid;grid-template-columns:1fr 1fr;gap:6px;margin-bottom:10px;">
        <button id="trEvo" class="btn-sky" style="padding:10px 6px;font-size:11px;">EVO BOOST · 3 Gems<br/><span style="font-size:9px;opacity:.85;">Unlock Evolution on 1 hero</span></button>
        <button id="trVault" class="btn-spin" style="padding:10px 6px;font-size:11px;">VAULT CHEST · 5 Gems<br/><span style="font-size:9px;opacity:.85;">Random Core or +90g</span></button>
      </div>
      <div class="muted" style="font-weight:900;margin:4px 0;">Valor Coins (Match-3 · Wave Clears)</div>
      <div style="display:grid;grid-template-columns:repeat(2,1fr);gap:6px;margin-bottom:8px;">
        <button id="trHeal" class="btn-parch" style="padding:10px 4px;font-size:10.5px;">HEAL · 3 Coins<br/><span style="font-size:8.5px;opacity:.8;">100% HP squad</span></button>
        <button id="trBandage" class="btn-bandage" style="padding:10px 4px;font-size:10.5px;">🩹 +2 BANDAGES · 2 Coins<br/><span style="font-size:8.5px;opacity:.9;">In-fight revive stock</span></button>
        <button id="trTonic" class="btn-fight" style="padding:10px 4px;font-size:10.5px;">TONIC · 4 Coins<br/><span style="font-size:8.5px;opacity:.8;">+24 HP · +6 ATK</span></button>
        <button id="trCap" class="btn-spin" style="padding:10px 4px;font-size:10.5px;">BANNER · 8 Coins<br/><span style="font-size:8.5px;opacity:.8;">+1 Army Cap</span></button>
      </div>
      <div class="modal-btns"><button id="mClose" class="btn-spin">Done</button></div>
    </div></div>`;
    const trEvo = host.querySelector('#trEvo');
    if (trEvo) trEvo.onclick = () => {
      const cand = state.units.find((u) => !u.evolutionId && !u.readyToEvolve);
      if (!cand) { showToast('All heroes ready or evolved.'); return; }
      if (!spendGems(state.economy, 3)) { showToast('Need 3 Astral Gems.'); return; }
      cand.readyToEvolve = true; audio.evolve(); showToast(`${cand.name} ready to Evolve!`); persist(); refreshUI(); renderModal();
    };
    const trVault = host.querySelector('#trVault');
    if (trVault) trVault.onclick = () => {
      if (!spendGems(state.economy, 5)) { showToast('Need 5 Astral Gems.'); return; }
      const avail = Object.keys(CORES).filter((id) => !state.cores.includes(id));
      if (avail.length) {
        const rsvc = RngService.restore(state.rngSnap);
        const cid = rsvc.stream('rewards').pick(avail);
        state.rngSnap = rsvc.snapshot();
        state.cores.push(cid); recordDiscovery('core', cid);
        audio.chest(); showToast(`Gem Vault: ${CORES[cid].name}!`);
      } else { state.economy.gold += 90; audio.coin(); showToast('Gem Vault: +90 Gold!'); }
      persist(); refreshUI(); renderModal();
    };
    const trHeal = host.querySelector('#trHeal');
    if (trHeal) trHeal.onclick = () => {
      if (!spendCoins(state.economy, 3)) { showToast('Need 3 Valor Coins.'); return; }
      for (const u of state.units) u.currentHp = computeEffectiveStats(u, state.relics).maxHp;
      audio.heal(); showToast('Squad healed to 100% HP!'); persist(); refreshUI(); renderModal();
    };
    const trBand = host.querySelector('#trBandage');
    if (trBand) trBand.onclick = () => {
      if (!spendCoins(state.economy, 2)) { showToast('Need 2 Valor Coins.'); return; }
      addBandages(state.economy, 2);
      meta.bandagesCollected = (meta.bandagesCollected || 0) + 2;
      meta.discoveredBandage = true;
      saveMeta(meta); audio.heal(); showToast('+2 Health Bandages added!'); persist(); refreshUI(); renderModal();
    };
    const trTonic = host.querySelector('#trTonic');
    if (trTonic) trTonic.onclick = () => {
      if (!spendCoins(state.economy, 4)) { showToast('Need 4 Valor Coins.'); return; }
      for (const u of state.units) { u.bonusStats.maxHp += 24; u.bonusStats.attack += 6; u.bonusStats.magicPower += 6; u.currentHp = computeEffectiveStats(u, state.relics).maxHp; }
      audio.evolve(); showToast('War Tonic: +24 HP & +6 ATK/MAG!'); persist(); refreshUI(); renderModal();
    };
    const trCap = host.querySelector('#trCap');
    if (trCap) trCap.onclick = () => {
      if (state.armyCap >= 9) { showToast('Army Cap already max (9).'); return; }
      if (!spendCoins(state.economy, 8)) { showToast('Need 8 Valor Coins.'); return; }
      state.armyCap = Math.min(9, state.armyCap + 1); audio.jackpot(); showToast('Army Cap +1!'); persist(); refreshUI(); renderModal();
    };
  } else if (modal.type === 'ember_details') {
    const ownedIds = account.ownedItems || [];
    const ownedHeroes = STORE_ITEMS.filter((x) => x.type === 'character' && ownedIds.includes(x.id)).length;
    const totalHeroes = STORE_ITEMS.filter((x) => x.type === 'character').length;
    const ownedEmotes = STORE_ITEMS.filter((x) => x.type === 'emote' && ownedIds.includes(x.id)).length;
    const totalEmotes = STORE_ITEMS.filter((x) => x.type === 'emote').length;
    const ownedThemes = STORE_ITEMS.filter((x) => x.type === 'theme' && ownedIds.includes(x.id)).length;
    const totalThemes = STORE_ITEMS.filter((x) => x.type === 'theme').length;
    const ownedSwords = STORE_ITEMS.filter((x) => x.type === 'sword' && (x.id === 'sword_iron' || ownedIds.includes(x.id))).length;
    const totalSwords = STORE_ITEMS.filter((x) => x.type === 'sword').length;
    const skillCount = (meta.unlocks || []).length;
    const totalSkills = META_UPGRADES.length;
    host.innerHTML = `<div class="modal-bg" id="mBg"><div class="modal-box" style="max-width:480px;">
      <h2 style="margin-bottom:8px;">Embers Wallet &amp; Ledger</h2>
      <div style="background:rgba(12,18,30,0.88);border:2px solid #d4a64a;padding:12px;text-align:center;margin-bottom:10px;">
        <div style="font-size:26px;font-weight:900;color:#ffe28a;">${meta.embers || 0}◆</div>
        <div class="muted" style="font-size:10px;">Account: <b>${esc(account.username)}</b> · Earned Currency (Zero Real Money)</div>
      </div>
      <div style="display:grid;grid-template-columns:repeat(2,1fr);gap:6px;margin-bottom:10px;">
        <div class="choice-card" style="padding:7px;box-shadow:none;"><b>Skill Tree</b><span class="muted" style="font-size:10px;">${skillCount} / ${totalSkills} Perks Unlocked</span></div>
        <div class="choice-card" style="padding:7px;box-shadow:none;"><b>Store Heroes</b><span class="muted" style="font-size:10px;">${ownedHeroes} / ${totalHeroes} Owned</span></div>
        <div class="choice-card" style="padding:7px;box-shadow:none;"><b>Store Swords</b><span class="muted" style="font-size:10px;">${ownedSwords} / ${totalSwords} Owned</span></div>
        <div class="choice-card" style="padding:7px;box-shadow:none;"><b>Paid Emotes</b><span class="muted" style="font-size:10px;">${ownedEmotes} / ${totalEmotes} Owned</span></div>
        <div class="choice-card" style="padding:7px;box-shadow:none;grid-column:span 2;"><b>Dual Themes</b><span class="muted" style="font-size:10px;">${ownedThemes} / ${totalThemes} Owned</span></div>
      </div>
      <div style="background:rgba(12,18,30,0.62);border:1px solid #2b3854;padding:8px;margin-bottom:10px;font-size:10.5px;color:#dbe7f5;line-height:1.5;">
        <b>How to Earn Embers:</b><br/>
        • Campaign Victory: <b>+45 + 6/wave</b> Embers<br/>
        • Full Realm Clear: <b>+60 + 6/wave</b> Embers<br/>
        • Defeat Progress: <b>+10 + 4/wave</b> Embers<br/>
        • Vault Gem Exchange: <b>+25 Embers</b> per bonus pact
      </div>
      <div class="modal-btns">
        <button id="btnEmbTree" class="btn-sky">Skill Tree</button>
        <button id="btnEmbStore" class="btn-spin">Open Store</button>
        <button id="mClose" class="btn-parch">Close</button>
      </div>
    </div></div>`;
    host.querySelector('#btnEmbTree').onclick = () => { audio.click(); modal = { type: 'meta_tree' }; renderModal(); };
    host.querySelector('#btnEmbStore').onclick = () => { audio.click(); modal = { type: 'store' }; renderModal(); };
  } else if (modal.type === 'update') {
    const info = modal.info || { current: CURRENT_VERSION, latest: CURRENT_VERSION, url: 'https://itch.io' };
    host.innerHTML = `<div class="modal-bg" id="mBg"><div class="modal-box" style="max-width:440px;text-align:center;">
      <h2 style="color:#f6cf5e;">Update Available</h2>
      <p style="margin:8px 0 4px;">A newer version of <b>LongLast</b> is ready on itch.io.</p>
      <p class="muted" style="margin:0 0 12px;">Current: <b>v${esc(info.current)}</b> &nbsp;→&nbsp; Latest: <b style="color:#4ade80;">v${esc(info.latest)}</b></p>
      <p class="muted" style="font-size:10.5px;margin:0 0 14px;">Installing the update keeps your saved progress intact.</p>
      <div class="modal-btns" style="justify-content:center;gap:10px;">
        <button id="btnUpdateNow" class="btn-spin">Update Now</button>
        <button id="mClose" class="btn-parch">Later</button>
      </div>
    </div></div>`;
    const bu = host.querySelector('#btnUpdateNow');
    if (bu) bu.onclick = () => {
      try { window.open(info.url, '_blank', 'noopener,noreferrer'); } catch { /* ignore */ }
      audio.click();
      closeModal();
    };
  } else if (modal.type === 'settings') {
    const ownedThemes = STORE_ITEMS.filter((x) => x.type === 'theme' && (account.ownedItems || ['theme_plum']).includes(x.id));
    const prefs = account.prefs || {};
    host.innerHTML = `<div class="modal-bg" id="mBg"><div class="modal-box" style="max-width:480px;">
      <h2 style="margin-bottom:8px;">Settings</h2>
      <div class="muted" style="font-weight:900;margin-bottom:4px;">Audio Settings</div>
      <div class="form-field">
        <label>Master Volume: <b id="volLbl">${Math.round(audio.volume * 100)}%</b></label>
        <input id="volRange" type="range" min="0" max="100" value="${Math.round(audio.volume * 100)}" />
      </div>
      <div style="display:grid;grid-template-columns:1fr 1fr;gap:8px;margin-bottom:10px;">
        <button id="togSfx" class="btn-sm ${audio.sfxEnabled ? 'btn-spin' : 'btn-fight'}" style="font-weight:900;">${audio.sfxEnabled ? 'SFX: ON' : 'SFX: OFF'}</button>
        <button id="togMusic" class="btn-sm ${audio.musicEnabled ? 'btn-spin' : 'btn-fight'}" style="font-weight:900;">${audio.musicEnabled ? 'Music: ON' : 'Music: OFF'}</button>
      </div>
      <div class="muted" style="font-weight:900;margin-bottom:4px;">Gameplay Preferences</div>
      <div style="display:grid;grid-template-columns:1fr 1fr;gap:5px;margin-bottom:8px;">
        <button id="togShake" class="btn-xs ${prefs.screenShake !== false ? 'btn-active' : 'btn-parch'}">Shake: ${prefs.screenShake !== false ? 'ON' : 'OFF'}</button>
        <button id="togPopups" class="btn-xs ${prefs.showPopups !== false ? 'btn-active' : 'btn-parch'}">Popups: ${prefs.showPopups !== false ? 'ON' : 'OFF'}</button>
        <button id="togAutoSave" class="btn-xs ${prefs.autoSave !== false ? 'btn-active' : 'btn-parch'}">Auto-Save: ${prefs.autoSave !== false ? 'ON' : 'OFF'}</button>
        <button id="togDefSpd" class="btn-xs btn-sky">Speed: ${prefs.defaultSpeed || 1}×</button>
      </div>
      <div class="muted" style="font-weight:900;margin-bottom:4px;">Active Theme</div>
      <div style="display:flex;gap:4px;flex-wrap:wrap;margin-bottom:8px;">
        ${ownedThemes.map((th) => `<button class="btn-xs ${account.equippedTheme === th.id ? 'btn-active' : 'btn-parch'}" data-set-theme="${th.id}">${th.name.split(' ')[0]}</button>`).join('')}
      </div>
      <div style="display:flex;justify-content:space-between;align-items:center;gap:6px;margin-bottom:6px;">
        <span class="muted" style="font-size:10px;">Audio Engine: <b>${audio.status}</b></span>
        <button id="btnOpenLegal" class="btn-xs btn-parch">About · Legal · Report</button>
      </div>
      <div class="modal-btns"><button id="mClose" class="btn-spin">Done</button></div>
    </div></div>`;

    const vr = host.querySelector('#volRange');
    if (vr) vr.oninput = () => { audio.setVolume(vr.value / 100); host.querySelector('#volLbl').textContent = `${vr.value}%`; };
    const ts = host.querySelector('#togSfx');
    if (ts) ts.onclick = () => { const on = audio.toggleSfx(); showToast(on ? 'SFX ON' : 'SFX OFF', 1100); renderModal(); refreshUI(); };
    const tm = host.querySelector('#togMusic');
    if (tm) tm.onclick = () => { const on = audio.toggleMusic(); showToast(on ? 'Music ON' : 'Music OFF', 1100); renderModal(); refreshUI(); };
    const tShake = host.querySelector('#togShake');
    if (tShake) tShake.onclick = () => { updateAccountProfile(account, { prefs: { screenShake: prefs.screenShake === false } }); applyAccountTheme(); audio.click(); renderModal(); };
    const tPop = host.querySelector('#togPopups');
    if (tPop) tPop.onclick = () => { updateAccountProfile(account, { prefs: { showPopups: prefs.showPopups === false } }); applyAccountTheme(); audio.click(); renderModal(); };
    const tAuto = host.querySelector('#togAutoSave');
    if (tAuto) tAuto.onclick = () => { updateAccountProfile(account, { prefs: { autoSave: prefs.autoSave === false } }); audio.click(); renderModal(); };
    const tSpd = host.querySelector('#togDefSpd');
    if (tSpd) tSpd.onclick = () => { const next = (prefs.defaultSpeed || 1) === 1 ? 2 : (prefs.defaultSpeed || 1) === 2 ? 3 : 1; updateAccountProfile(account, { prefs: { defaultSpeed: next } }); combatSpeed = next; audio.click(); renderModal(); refreshUI(); };
    host.querySelectorAll('[data-set-theme]').forEach((b) => {
      b.onclick = () => { account.equippedTheme = b.getAttribute('data-set-theme'); saveAccount(account); scheduleCloudSync(getCloudSnapshot); applyAccountTheme(); audio.tab(); renderModal(); };
    });
    const ol = host.querySelector('#btnOpenLegal');
    if (ol) ol.onclick = () => { audio.click(); legalTab = 'about'; modal = { type: 'legal' }; renderModal(); };
  } else if (modal.type === 'account') {
    if (accountTab === 'settings') accountTab = 'hub';
    const needXp = xpForNextLevel(account.level || 1);
    const pct = Math.min(100, Math.round(((account.xp || 0) / needXp) * 100));
    const allReports = loadBattleReports(account.id);
    const normOut = (o) => {
      const s = String(o || '').toLowerCase();
      if (s === 'win') return 'win';
      if (s === 'lose' || s === 'loss' || s === 'defeat') return 'lose';
      return s;
    };
    const totalWinsR = allReports.filter((r) => normOut(r.outcome) === 'win').length;
    const winRate = allReports.length ? Math.round((totalWinsR / allReports.length) * 100) : 0;
    const curAvatar = AVATAR_CHOICES.find((a) => a.id === account.avatar)
      || (() => { const sh = STORE_ITEMS.find((x) => x.type === 'character' && x.sprite === account.avatar); return sh ? { id: sh.sprite, label: sh.name } : AVATAR_CHOICES[0]; })();
    const curFrame = FRAME_COLORS.find((f) => f.id === (account.frameColor || 1)) || FRAME_COLORS[0];
    const curBadge = account.titleBadge || 'Forge Knight';
    const customList = loadCustomHeroes();
    const savedAccounts = listAccounts();
    const filteredReports = reportFilter === 'all' ? allReports : allReports.filter((r) => normOut(r.outcome) === normOut(reportFilter));

    let bodyHtml = '';
    if (accountTab === 'hub') {
      const hubCards = [
        { id: 'meta_tree',  title: 'SKILL TREE',  sub: 'Unlock 12 permanent perks',   col: '#f6cf5e' },
        { id: 'hero_forge', title: 'HERO FORGE',  sub: 'Create & save custom heroes', col: '#52c7fa' },
        { id: 'codex',      title: 'COLLECTION',  sub: 'Units, bosses, cores & book', col: '#57e08a' },
        { id: 'store',      title: 'STORE',       sub: 'Heroes, emotes & 8 themes',   col: '#f58f3d' },
      ];
      bodyHtml = `
        <div class="acc-hub-banner" style="border-color:${curFrame.hex};">
          <img ${hdImgAttr(curAvatar.id)} style="width:54px;height:54px;object-fit:contain;background:#0e1524;padding:2px;border:3px solid ${curFrame.hex};box-shadow:0 0 10px ${curFrame.hex}66;flex-shrink:0;" />
          <div style="flex:1;min-width:0;">
            <div style="font-size:14px;font-weight:900;color:#fff6d1;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">${esc(account.username)}<span class="acc-title-pill" style="border-color:${curFrame.hex};color:${curFrame.hex};">${esc(curBadge)}</span></div>
            <div style="font-size:10px;color:${curFrame.hex};margin-top:2px;font-weight:700;">Lv.${account.level || 1} · ${meta.embers || 0}◆ · ${esc(account.bio || 'Forge Challenger')}</div>
            <div style="font-size:10px;color:#cbd5e1;margin-top:2px;">Best <b>W${meta.bestWave || account.stats?.bestWave || 0}</b> · Wins <b>${meta.wins || account.stats?.wins || 0}</b> · Battles <b>${allReports.length}</b> · Win Rate <b>${winRate}%</b></div>
            <div style="font-size:9.5px;color:${safeColor(getEquippedSword()?.color)};margin-top:2px;font-weight:800;">Sword: ${esc(getEquippedSword()?.name || "Knight's Broadsword")}</div>
          </div>
        </div>
        <div class="acc-hub-grid">
          ${hubCards.map((c) => `
            <button class="acc-hub-card" data-hub="${c.id}" style="border-color:${c.col};">
              <div style="min-width:0;">
                <div class="hub-title" style="color:${c.col};">${c.title}</div>
                <div class="hub-sub">${c.sub}</div>
              </div>
              <span class="hub-open">OPEN</span>
            </button>
          `).join('')}
        </div>
        ${(() => {
          const cs = getSyncStatus();
          if (!cs.signedIn) {
            return `<div style="margin-top:8px;">
              <button id="btnCloudOpenAuth" class="btn-spin" style="width:100%;height:34px;font-size:12px;font-weight:900;letter-spacing:0.4px;">Sign In / Sign Up</button>
            </div>`;
          }
          const label = (cs.status || 'SYNCED').toUpperCase();
          const cls = cs.status === 'synced' ? 'synced' : cs.status === 'error' ? 'error' : (cs.status === 'syncing' || cs.status === 'pending') ? 'syncing' : '';
          const lastDt = cs.lastSyncAt ? new Date(cs.lastSyncAt) : null;
          const lastStr = (lastDt && !Number.isNaN(lastDt.getTime())) ? `Last sync: ${lastDt.toLocaleString()}` : 'Not synced yet';
          return `<div class="cloud-sync-bar">
            <div style="min-width:0;flex:1;">
              <b style="color:#f6cf5e;">${esc(cs.email)}</b> <span class="cloud-badge ${cls}">${esc(label === 'SYNCED' ? 'AUTO-SYNC ON' : label)}</span>
              <div class="muted" style="font-size:9px;margin-top:2px;">${esc(lastStr)}</div>
            </div>
            <div style="display:flex;gap:6px;flex-wrap:wrap;">
              <button id="btnCloudSignOut" class="btn-xs btn-parch">Log Out</button>
              <button id="btnCloudDeleteReq" class="btn-xs btn-fight">Delete Account</button>
            </div>
          </div>`;
        })()}
      `;
    } else if (accountTab === 'profile') {
      bodyHtml = `
        <div style="display:flex;align-items:center;gap:10px;margin-bottom:8px;">
          <img ${hdImgAttr(curAvatar.id)} style="width:54px;height:54px;object-fit:contain;background:#141c2e;padding:2px;border:3px solid ${curFrame.hex};box-shadow:0 0 10px ${curFrame.hex}66;" />
          <div style="flex:1;min-width:0;">
            <div style="font-size:15px;font-weight:900;color:#f6cf5e;">${esc(account.username)}<span class="acc-title-pill" style="border-color:${curFrame.hex};color:${curFrame.hex};">${esc(curBadge)}</span> <span class="muted" style="font-size:10px;">${account.isGuest ? '(Guest)' : `Lv.${account.level}`}</span></div>
            <div class="muted" style="font-size:10px;">${esc(account.bio || 'Forge Challenger')} · Embers: <b>${meta.embers || 0}◆</b></div>
            <div class="xp-bar" style="margin-top:4px;"><div class="xp-fill" style="width:${pct}%"></div></div>
          </div>
        </div>
        <div style="display:grid;grid-template-columns:repeat(4,1fr);gap:4px;margin-bottom:8px;">
          <div class="choice-card" style="padding:5px;text-align:center;box-shadow:none;"><b>${account.stats?.runs || 0}</b><span class="muted" style="font-size:9px;">Runs</span></div>
          <div class="choice-card" style="padding:5px;text-align:center;box-shadow:none;"><b>${allReports.length}</b><span class="muted" style="font-size:9px;">Battles</span></div>
          <div class="choice-card" style="padding:5px;text-align:center;box-shadow:none;"><b>${winRate}%</b><span class="muted" style="font-size:9px;">Win Rate</span></div>
          <div class="choice-card" style="padding:5px;text-align:center;box-shadow:none;"><b>W${account.stats?.bestWave || meta.bestWave || 0}</b><span class="muted" style="font-size:9px;">Best</span></div>
        </div>
        <div class="form-field">
          <label>Avatar Portrait</label>
          <div class="acc-avatar-grid">${AVATAR_CHOICES.map((av) => `<button class="acc-avatar-btn ${account.avatar === av.id ? 'active' : ''}" data-pick-av="${av.id}" title="${av.label}"><img ${hdImgAttr(av.id)} alt="${av.label}" style="object-fit:contain;background:#141c2e;" /></button>`).join('')}</div>
        </div>
        <div class="form-field">
          <label>Avatar Frame Aura Color</label>
          <div class="frame-swatch-row">${FRAME_COLORS.map((f) => `<button class="frame-swatch ${(account.frameColor || 1) === f.id ? 'active' : ''}" data-pick-frame="${f.id}" title="${f.name}" style="background:${f.hex};"></button>`).join('')}</div>
        </div>
        <div class="form-field">
          <label>Player Title Badge</label>
          <div class="title-badge-grid">${TITLE_BADGES.map((tb) => `<button class="btn-xs ${curBadge === tb ? 'btn-active' : 'btn-parch'}" data-pick-badge="${tb}">${tb}</button>`).join('')}</div>
        </div>
        <div class="form-field">
          <label>Change Username</label>
          <div style="display:flex;gap:5px;">
            <input id="renameInput" type="text" maxlength="18" value="${esc(account.username)}" style="flex:1;" />
            <button id="btnRenameSave" class="btn-xs btn-spin" style="height:auto;padding:0 10px;">Save</button>
          </div>
        </div>
        <div class="form-field">
          <label>Profile Title / Bio</label>
          <div style="display:flex;gap:5px;">
            <input id="bioInput" type="text" maxlength="48" value="${esc(account.bio || '')}" placeholder="Slot Tactician" style="flex:1;" />
            <button id="btnBioSave" class="btn-xs btn-sky" style="height:auto;padding:0 10px;">Save</button>
          </div>
        </div>
        ${!isCloudSignedIn() ? `
          <div style="margin:8px 0;">
            <button id="btnProfOpenAuth" class="btn-spin" style="width:100%;height:32px;font-size:11.5px;font-weight:900;">Sign In / Sign Up</button>
          </div>
        ` : ''}
        ${savedAccounts.length ? `
          <div class="muted" style="font-size:10px;font-weight:900;margin:6px 0 3px;">Switch Account on Device</div>
          <div style="display:flex;gap:4px;flex-wrap:wrap;margin-bottom:6px;">
            ${savedAccounts.map((sa) => `<button class="btn-xs ${sa.id === account.id ? 'btn-active' : 'btn-parch'}" data-sw-acc="${esc(sa.id)}">${esc(sa.username)}</button>`).join('')}
            ${!account.isGuest ? `<button id="btnLogout" class="btn-xs btn-fight">Guest</button>` : ''}
          </div>
        ` : ''}
      `;
    } else if (accountTab === 'heroes') {
      const ownedStoreHeroes = STORE_ITEMS.filter((x) => x.type === 'character' && (account.ownedItems || []).includes(x.id));
      bodyHtml = `
        <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:6px;">
          <span class="muted">Store Heroes Owned: <b>${ownedStoreHeroes.length}</b></span>
          <button id="btnAccOpenStore" class="btn-xs btn-sky">Store</button>
        </div>
        ${!ownedStoreHeroes.length
          ? '<p class="muted" style="margin-bottom:8px;">No Store heroes unlocked yet. Unlock heroes in the Store with Embers to use them as your Avatar &amp; Starter!</p>'
          : ownedStoreHeroes.map((sh) => {
            const isStarter = account.starterHeroId === sh.id;
            const isAv = account.avatar === sh.sprite;
            return `<div class="report-card ${isStarter ? 'open' : ''}" style="display:flex;align-items:center;gap:8px;margin-bottom:4px;">
              <img ${hdImgAttr(sh.sprite)} style="width:38px;height:38px;object-fit:contain;border:2px solid ${isStarter ? '#4ade80' : '#d4a64a'};background:#141c2e;padding:2px;" />
              <div style="flex:1;min-width:0;">
                <div style="font-weight:900;font-size:12px;color:#f6cf5e;">${esc(sh.name)} ${isStarter ? '<span style="color:#4ade80;font-size:9px;">★ STARTER</span>' : ''}</div>
                <div class="muted" style="font-size:9.5px;">${esc(sh.unitId.toUpperCase())} · ${esc(sh.desc)}</div>
              </div>
              <div style="display:flex;gap:3px;flex-wrap:wrap;justify-content:flex-end;">
                <button class="btn-xs ${isAv ? 'btn-active' : 'btn-parch'}" data-sh-av="${sh.id}">${isAv ? 'Avatar ✓' : 'Avatar'}</button>
                <button class="btn-xs ${isStarter ? 'btn-active' : 'btn-spin'}" data-sh-use="${sh.id}">${isStarter ? 'Equipped' : 'Use in Game'}</button>
              </div>
            </div>`;
          }).join('')}
        <div style="display:flex;justify-content:space-between;align-items:center;margin:8px 0 6px;">
          <span class="muted">Custom Characters: <b>${customList.length}</b></span>
          <button id="btnAccNewHero" class="btn-xs btn-spin">+ Create Hero</button>
        </div>
        ${!customList.length ? '<p class="muted">No custom characters yet. Tap <b>+ Create Hero</b> to forge your own champion!</p>' : customList.map((h) => {
          const isActiveHero = account.activeCustomHeroId === h.id;
          return `<div class="report-card ${isActiveHero ? 'open' : ''}" style="display:flex;align-items:center;gap:8px;">
            <div style="width:36px;height:36px;border:2px solid ${safeColor(h.primary)};background:${safeColor(h.secondary, '#38bdf8')};display:flex;align-items:center;justify-content:center;color:#140e14;font-weight:900;font-size:16px;">${esc(h.crest || '★')}</div>
            <div style="flex:1;min-width:0;">
              <div style="font-weight:900;font-size:12px;color:#f6cf5e;">${esc(h.name)} ${isActiveHero ? '<span style="color:#4ade80;font-size:9px;">★ ACTIVE</span>' : ''}</div>
              <div class="muted" style="font-size:9.5px;">${esc(h.baseId.toUpperCase())} · ${esc(h.element || 'Steel')} · HP+${h.stats?.hp || 0} ATK+${h.stats?.atk || 0} ARM+${h.stats?.arm || 0} SPD+${h.stats?.spd || 0}</div>
            </div>
            <div style="display:flex;gap:3px;flex-wrap:wrap;justify-content:flex-end;">
              <button class="btn-xs ${isActiveHero ? 'btn-active' : 'btn-sky'}" data-acc-sw="${h.id}">${isActiveHero ? 'Active' : 'Switch'}</button>
              <button class="btn-xs btn-parch" data-acc-ed="${h.id}">Edit</button>
              <button class="btn-xs btn-fight" data-acc-dl="${h.id}">✕</button>
            </div>
          </div>`;
        }).join('')}
      `;
    } else if (accountTab === 'reports') {
      bodyHtml = `
        <div style="display:flex;gap:4px;align-items:center;justify-content:space-between;flex-wrap:wrap;margin-bottom:8px;">
          <div style="display:flex;gap:4px;">
            ${[['all', `All (${allReports.length})`], ['win', 'Wins'], ['lose', 'Losses']].map(([k, l]) => `<button class="btn-xs ${reportFilter === k ? 'btn-active' : 'btn-parch'}" data-rflt="${k}">${l}</button>`).join('')}
          </div>
          <div style="display:flex;gap:4px;">
            <button id="btnBugReportShortcut" class="btn-xs btn-sky">Bug Report</button>
            <button id="btnExportReports" class="btn-xs btn-parch">Export</button>
            <button id="btnClearReports" class="btn-xs btn-fight">Clear</button>
          </div>
        </div>
        <div style="max-height:270px;overflow-y:auto;">
          ${!filteredReports.length ? `<div class="report-empty">${allReports.length === 0 ? 'No saved battle reports yet.<br/>Play a wave and your full damage breakdown will save here automatically!' : 'No battle reports match this filter.'}</div>` : filteredReports.map((r) => {
            const isOpen = expandedReportId === r.id;
            const outNorm = normOut(r.outcome);
            const maxD = Math.max(1, ...(r.units || []).map((u) => u.damage || 0));
            return `<div class="report-card ${outNorm === 'win' ? 'win' : 'lose'} ${isOpen ? 'open' : ''}" data-rep-id="${esc(r.id)}">
              <div style="display:flex;justify-content:space-between;align-items:center;gap:6px;">
                <b style="font-size:11px;color:${outNorm === 'win' ? '#4ade80' : '#fb7185'};">${outNorm === 'win' ? 'WIN' : 'LOSS'} · W${esc(r.wave)} ${esc(r.waveName || '')}</b>
                <span class="muted" style="font-size:9.5px;">Rank <b>${esc(r.grade || 'B')}</b> · ${esc(r.duration || 0)}s ${isOpen ? '▾' : '▸'}</span>
              </div>
              <div class="muted" style="font-size:9.5px;margin-top:2px;">DMG <b>${esc(r.totalDmg || 0)}</b> · HEAL <b>+${esc(r.totalHeal || 0)}</b> · Squad ${esc(r.squadCount || 0)} · MVP <b>${esc(r.mvpName || '—')}</b></div>
              ${isOpen && (r.units || []).length ? `<div style="margin-top:6px;border-top:1px solid #2b3854;padding-top:5px;">
                ${r.units.map((u) => `<div class="dmg-bar-row" style="margin:2px 0;">
                  <span style="display:flex;align-items:center;gap:3px;font-size:10px;"><img src="${getSpriteDataUrl(u.spriteId, 2)}" style="width:16px;height:16px;image-rendering:pixelated;" />${esc(String(u.name || '').split(' ')[0])}</span>
                  <div class="dmg-track"><div class="dmg-fill" style="width:${Math.round(((u.damage || 0) / maxD) * 100)}%"></div></div>
                  <b style="text-align:right;font-size:10px;">${u.damage || 0}</b>
                </div>`).join('')}
              </div>` : (isOpen ? '<div class="muted" style="font-size:9.5px;margin-top:5px;">No unit breakdown saved.</div>' : '')}
            </div>`;
          }).join('')}
        </div>
      `;
    }

    host.innerHTML = `<div class="modal-bg" id="mBg"><div class="modal-box" style="max-width:520px;">
      <h2 style="margin-bottom:6px;">Account · ${account.isGuest ? 'Guest' : esc(account.username)}</h2>
      <div class="acc-tabs">
        ${[['hub', 'Hub'], ['profile', 'Profile'], ['heroes', 'Heroes'], ['reports', `Reports (${allReports.length})`]].map(([k, l]) => `<button class="btn-xs ${accountTab === k ? 'btn-active' : 'btn-parch'}" data-acctab="${k}">${l}</button>`).join('')}
      </div>
      ${bodyHtml}
      <div class="modal-btns"><button id="mClose" class="btn-spin">Done</button></div>
    </div></div>`;

    host.querySelectorAll('[data-acctab]').forEach((b) => {
      b.onclick = () => { accountTab = b.getAttribute('data-acctab'); audio.tab(); renderModal(); };
    });
    // Hub quick-launch handlers (Skill Tree, Hero Forge, Collection, Store)
    host.querySelectorAll('[data-hub]').forEach((b) => {
      b.onclick = () => { audio.click(); modal = { type: b.getAttribute('data-hub') }; renderModal(); };
    });
    // Supabase Cloud Logout & Delete Account Request buttons (Auto-Sync replaces manual Sync/Restore!)
    const cOut = host.querySelector('#btnCloudSignOut');
    if (cOut) cOut.onclick = async () => {
      cOut.disabled = true; cOut.textContent = 'Logging out...';
      try {
        if (isDirty()) await pushFullSnapshot(getCloudSnapshot(), { silent: true });
      } catch {}
      await cloudSignOut({ clearLocal: true });
      meta = loadMeta();
      account = signOutToGuest();
      account.cloudUserId = null;
      saveAccount(account);
      applyAccountTheme();
      showToast('Logged out.');
      if (screen === 'menu') render(); else renderModal();
    };
    const cDel = host.querySelector('#btnCloudDeleteReq');
    if (cDel) cDel.onclick = () => {
      audio.click();
      modal = { type: 'delete_account' };
      renderModal();
    };
    const pOpenAuth = host.querySelector('#btnProfOpenAuth');
    if (pOpenAuth) pOpenAuth.onclick = () => {
      audio.click(); modal = null; authTab = 'signin'; screen = 'auth'; render();
    };
    const cOpen = host.querySelector('#btnCloudOpenAuth');
    if (cOpen) cOpen.onclick = () => {
      audio.click(); modal = null; authTab = 'signin'; screen = 'auth'; render();
    };
    // Profile handlers
    host.querySelectorAll('[data-pick-av]').forEach((b) => {
      b.onclick = () => {
        updateAccountProfile(account, { avatar: b.getAttribute('data-pick-av') });
        scheduleCloudSync(getCloudSnapshot);
        audio.click(); renderModal(); if (screen === 'menu') render();
      };
    });
    host.querySelectorAll('[data-pick-frame]').forEach((b) => {
      b.onclick = () => {
        updateAccountProfile(account, { frameColor: Number(b.getAttribute('data-pick-frame')) });
        scheduleCloudSync(getCloudSnapshot);
        audio.click(); renderModal(); if (screen === 'menu') render();
      };
    });
    host.querySelectorAll('[data-pick-badge]').forEach((b) => {
      b.onclick = () => {
        updateAccountProfile(account, { titleBadge: b.getAttribute('data-pick-badge') });
        scheduleCloudSync(getCloudSnapshot);
        audio.click(); renderModal();
      };
    });
    const rBtn = host.querySelector('#btnRenameSave');
    if (rBtn) rBtn.onclick = () => {
      const res = renameAccount(account, host.querySelector('#renameInput').value);
      if (!res.ok) { showToast(res.reason); return; }
      account = res.account; scheduleCloudSync(getCloudSnapshot); audio.match(); showToast(`Username updated to ${account.username}!`); renderModal(); if (screen === 'menu') render();
    };
    const bBtn = host.querySelector('#btnBioSave');
    if (bBtn) bBtn.onclick = () => {
      updateAccountProfile(account, { bio: host.querySelector('#bioInput').value });
      scheduleCloudSync(getCloudSnapshot);
      audio.click(); showToast('Profile title saved!'); renderModal();
    };
    const pBtn = host.querySelector('#btnPwSave');
    if (pBtn) pBtn.onclick = () => {
      const res = changeAccountPassword(account, host.querySelector('#pwCur').value, host.querySelector('#pwNew').value);
      if (!res.ok) { showToast(res.reason); return; }
      audio.match(); showToast('Password updated!'); renderModal();
    };
    const tIn = host.querySelector('#tabSignIn');
    if (tIn) tIn.onclick = () => { authTab = 'signin'; renderModal(); };
    const tUp = host.querySelector('#tabSignUp');
    if (tUp) tUp.onclick = () => { authTab = 'signup'; renderModal(); };
    const authSub = host.querySelector('#btnAuthSubmit');
    if (authSub) authSub.onclick = () => {
      const u = host.querySelector('#authUser').value;
      const p = host.querySelector('#authPass').value;
      const res = authTab === 'signup' ? signUp(u, p) : signIn(u, p);
      if (!res.ok) { showToast(res.reason); return; }
      account = res.account;
      meta.embers = Math.max(0, Math.floor(Number(account.embers) || 0));
      saveMeta(meta);
      applyAccountTheme(); audio.levelUp(); showToast(`Welcome, ${account.username}!`); renderModal(); if (screen === 'menu') render();
    };
    host.querySelectorAll('[data-sw-acc]').forEach((b) => {
      b.onclick = () => {
        const res = switchAccount(b.getAttribute('data-sw-acc'));
        if (res.ok) {
          account = res.account;
          meta.embers = Math.max(0, Math.floor(Number(account.embers) || 0));
          saveMeta(meta);
          applyAccountTheme(); audio.tab(); showToast(`Switched to ${account.username}!`); renderModal(); if (screen === 'menu') render();
        }
      };
    });
    const lo = host.querySelector('#btnLogout');
    if (lo) lo.onclick = () => {
      account = signOutToGuest();
      meta.embers = Math.max(0, Math.floor(Number(account.embers) || 0));
      saveMeta(meta);
      applyAccountTheme(); showToast('Signed out to Guest.'); renderModal(); if (screen === 'menu') render();
    };

    // Heroes handlers
    const obs = host.querySelector('#btnAccOpenStore');
    if (obs) obs.onclick = () => { audio.click(); modal = { type: 'store' }; renderModal(); };
    host.querySelectorAll('[data-sh-av]').forEach((b) => {
      b.onclick = () => {
        const sh = STORE_ITEMS.find((x) => x.id === b.getAttribute('data-sh-av'));
        if (!sh) return;
        updateAccountProfile(account, { avatar: sh.sprite });
        audio.click(); showToast(`${sh.name} set as Avatar!`); renderModal(); if (screen === 'menu') render();
      };
    });
    host.querySelectorAll('[data-sh-use]').forEach((b) => {
      b.onclick = () => {
        const sh = STORE_ITEMS.find((x) => x.id === b.getAttribute('data-sh-use'));
        if (!sh) return;
        updateAccountProfile(account, { starterHeroId: sh.id, avatar: sh.sprite });
        if (state && screen === 'prep') {
          if (!state.deployedStoreHeroes) state.deployedStoreHeroes = [];
          if (!state.deployedStoreHeroes.includes(sh.id) && state.units.length < state.armyCap) {
            const free = findFreeDeployCell(sh.unitId === 'arcanist' || sh.unitId === 'skirmisher' ? 0 : 2);
            const su = createUnit(sh.unitId, free.row, free.col, { advanced: true });
            su.name = sh.name; su.storeHeroId = sh.id;
            state.units.push(su);
            state.deployedStoreHeroes.push(sh.id);
            persist(); refreshUI();
          }
        }
        audio.evolve(); showToast(`${sh.name} equipped as Starter Hero!`); renderModal(); if (screen === 'menu') render();
      };
    });
    const nh = host.querySelector('#btnAccNewHero');
    if (nh) nh.onclick = () => {
      heroDraft = { id: null, name: 'New Champion', baseId: 'vanguard', element: 'fire', trait: 'loyal', primary: '#f6cf5e', secondary: '#38bdf8', crest: '★', stats: { hp: 3, atk: 3, arm: 2, spd: 2 } };
      audio.click(); modal = { type: 'hero_forge' }; renderModal();
    };
    host.querySelectorAll('[data-acc-sw]').forEach((b) => {
      b.onclick = () => {
        const id = b.getAttribute('data-acc-sw');
        const h = customList.find((x) => x.id === id);
        if (!h) return;
        updateAccountProfile(account, { activeCustomHeroId: id, avatar: h.baseId === 'wisp' ? 'sunweaver' : h.baseId });
        if (state && screen === 'prep' && !state.units.some((u) => u.customHeroId === id) && state.units.length < state.armyCap) {
          const free = findFreeDeployCell(h.baseId === 'arcanist' || h.baseId === 'skirmisher' ? 0 : 2);
          state.units.push(buildCustomUnit(h, free.row, free.col));
          persist(); refreshUI();
        }
        audio.evolve(); showToast(`Active hero: ${h.name}!`); renderModal(); if (screen === 'menu') render();
      };
    });
    host.querySelectorAll('[data-acc-ed]').forEach((b) => {
      b.onclick = () => {
        const h = customList.find((x) => x.id === b.getAttribute('data-acc-ed'));
        if (!h) return;
        heroDraft = { ...h, stats: { ...(h.stats || { hp: 2, atk: 2, arm: 2, spd: 2 }) } };
        audio.click(); modal = { type: 'hero_forge' }; renderModal();
      };
    });
    host.querySelectorAll('[data-acc-dl]').forEach((b) => {
      b.onclick = () => {
        const id = b.getAttribute('data-acc-dl');
        deleteCustomHero(id);
        if (account.activeCustomHeroId === id) updateAccountProfile(account, { activeCustomHeroId: null });
        audio.click(); showToast('Hero deleted.'); renderModal();
      };
    });

    // Reports handlers
    host.querySelectorAll('[data-rflt]').forEach((b) => {
      b.onclick = () => { reportFilter = b.getAttribute('data-rflt'); audio.tab(); renderModal(); };
    });
    host.querySelectorAll('[data-rep-id]').forEach((el) => {
      el.onclick = () => {
        const id = el.getAttribute('data-rep-id');
        expandedReportId = expandedReportId === id ? null : id;
        audio.click(); renderModal();
      };
    });
    const bugBtn = host.querySelector('#btnBugReportShortcut');
    if (bugBtn) bugBtn.onclick = () => { audio.click(); legalTab = 'report'; modal = { type: 'legal' }; renderModal(); };
    const expBtn = host.querySelector('#btnExportReports');
    if (expBtn) expBtn.onclick = () => {
      try { navigator.clipboard?.writeText(JSON.stringify(allReports)); } catch { /* ignore */ }
      showToast(`Exported ${allReports.length} battle reports!`);
    };
    const clrBtn = host.querySelector('#btnClearReports');
    if (clrBtn) clrBtn.onclick = () => { clearBattleReports(account.id); expandedReportId = null; audio.click(); showToast('Battle reports cleared.'); renderModal(); };
  } else if (modal.type === 'store') {
    reconcileEmbers();
    const heroes = STORE_ITEMS.filter((x) => x.type === 'character');
    const swords = STORE_ITEMS.filter((x) => x.type === 'sword');
    const emotes = STORE_ITEMS.filter((x) => x.type === 'emote');
    const themes = STORE_ITEMS.filter((x) => x.type === 'theme');
    const canDeploy = Boolean(state && screen === 'prep');
    const deployedList = state?.deployedStoreHeroes || [];
    host.innerHTML = `<div class="modal-bg" id="mBg"><div class="modal-box" style="max-width:680px;">
      <h2>Store · Packs, Heroes, Swords &amp; Themes</h2>
      <p class="muted">Balance: <b style="color:#a67119;">${meta.embers || 0}◆</b> · Banked: <b>💎${account.bankedGems || 0}</b> · <b>🪙${account.bankedCoins || 0}</b></p>
      <div class="muted" style="font-weight:900;margin:6px 0 4px;">Currency Packs · Embers, Gems &amp; Valor Coins (Real-Money Checkout)</div>
      <div class="choice-grid">${CURRENCY_PACKS.map((pk) => `
        <div class="choice-card" data-pack="${pk.id}" style="align-items:center;text-align:center;border-color:${safeColor(pk.accent)};">
          <div style="font-size:9px;font-weight:900;color:${safeColor(pk.accent)};letter-spacing:0.6px;">${esc(pk.tag)}</div>
          <div class="choice-name">${esc(pk.name)}</div>
          <div class="choice-desc">${esc(pk.desc)}</div>
          <button class="btn-xs btn-spin" data-buy-pack="${pk.id}" style="margin-top:4px;padding:3px 10px;">${esc(pk.price)}</button>
        </div>`).join('')}</div>
      <div class="muted" style="font-weight:900;margin:10px 0 4px;">Collectible Characters (${heroes.length})</div>
      <div class="choice-grid">${heroes.map((item) => {
        const owned = account.ownedItems?.includes(item.id);
        const deployed = deployedList.includes(item.id);
        return `<div class="choice-card" data-store="${item.id}" style="align-items:center;text-align:center;${owned ? 'border-color:#4eb860;' : ''}">
          <img ${hdImgAttr(item.sprite)} style="width:64px;height:64px;object-fit:contain;border:2px solid #1e181b;border-radius:4px;background:#222d44;padding:2px;" />
          <div class="choice-name">${item.name}</div>
          <div class="choice-desc">${item.desc}</div>
          ${owned && canDeploy && !deployed && item.unitId
            ? `<button class="btn-xs btn-spin" data-deploy="${item.id}" style="margin-top:4px;padding:3px 8px;">DEPLOY</button>`
            : `<div style="font-size:11px;font-weight:900;color:${owned ? '#2e7d32' : '#a67119'};">${deployed ? 'DEPLOYED' : owned ? 'OWNED' : `${item.cost}◆`}</div>`}
        </div>`;
      }).join('')}</div>
      <div class="muted" style="font-weight:900;margin:10px 0 4px;">Forged Swords (${swords.length} · Equip for real squad stats &amp; blade glow!)</div>
      <div class="choice-grid">${swords.map((item) => {
        const owned = item.id === 'sword_iron' || account.ownedItems?.includes(item.id);
        const equipped = (account.equippedSword || 'sword_iron') === item.id;
        return `<div class="choice-card" data-store="${item.id}" style="align-items:center;text-align:center;${equipped ? 'border-color:#4eb860;' : ''}">
          <div class="sword-icon-box" style="border-color:${safeColor(item.color)};box-shadow:0 0 8px ${safeColor(item.glow)}55;">${swordSvg(item.color, item.glow)}</div>
          <div class="choice-name" style="color:${safeColor(item.color)};">${esc(item.name)}</div>
          <div class="choice-desc">${esc(item.desc)}</div>
          <div style="font-size:11px;font-weight:900;color:${equipped ? '#2e7d32' : '#a67119'};">${equipped ? 'EQUIPPED' : owned ? 'EQUIP' : `${item.cost}◆`}</div>
        </div>`;
      }).join('')}</div>
      <div class="muted" style="font-weight:900;margin:10px 0 4px;">Battle Emotes (${emotes.length} · 4 free starters already unlocked!)</div>
      <div class="choice-grid">${emotes.map((item) => {
        const owned = account.ownedItems?.includes(item.id);
        return `<div class="choice-card" data-store="${item.id}" style="align-items:center;text-align:center;${owned ? 'border-color:#4eb860;' : ''}">
          <div style="width:46px;height:46px;display:flex;align-items:center;justify-content:center;border:2px solid #1e181b;background:#222d44;">${emoteSvg(item.glyph, item.accent)}</div>
          <div class="choice-name">${item.name}</div>
          <div class="choice-desc">${item.desc}</div>
          <div style="font-size:11px;font-weight:900;color:${owned ? '#2e7d32' : '#a67119'};">${owned ? 'OWNED' : `${item.cost}◆`}</div>
        </div>`;
      }).join('')}</div>
      <div class="muted" style="font-weight:900;margin:10px 0 4px;">Adaptive Dual-Color Themes (${themes.length})</div>
      <div class="choice-grid">${themes.map((item) => {
        const owned = account.ownedItems?.includes(item.id);
        const equipped = account.equippedTheme === item.id;
        const [c1, c2] = item.swatch || ['#1b2740', '#d4a64a'];
        return `<div class="choice-card" data-store="${item.id}" style="${equipped ? 'border-color:#4eb860;' : ''}">
          <div class="theme-swatch" style="background:linear-gradient(125deg, ${c1} 0%, ${c2} 100%);"></div>
          <div class="choice-name">${item.name}</div>
          <div class="choice-desc">${item.desc}</div>
          <div style="font-size:11px;font-weight:900;color:${equipped ? '#2e7d32' : '#a67119'};">${equipped ? 'EQUIPPED' : owned ? 'EQUIP' : `${item.cost}◆`}</div>
        </div>`;
      }).join('')}</div>
      <div class="modal-btns"><button id="mClose" class="btn-spin">Done</button></div>
    </div></div>`;
    host.querySelectorAll('[data-buy-pack]').forEach((btn) => {
      btn.onclick = (e) => {
        e.stopPropagation();
        const pk = CURRENCY_PACKS.find((p) => p.id === btn.getAttribute('data-buy-pack'));
        if (!pk) return;
        audio.click();
        modal = { type: 'pack_checkout', packId: pk.id };
        renderModal();
      };
    });
    host.querySelectorAll('[data-deploy]').forEach((btn) => {
      btn.onclick = (e) => {
        e.stopPropagation();
        const id = btn.getAttribute('data-deploy');
        const item = STORE_ITEMS.find((x) => x.id === id);
        if (!item || !state || !item.unitId) return;
        if (!state.deployedStoreHeroes) state.deployedStoreHeroes = [];
        if (state.deployedStoreHeroes.includes(id)) return;
        summonUnitOrShard(item.unitId, item.name);
        state.deployedStoreHeroes.push(id);
        audio.evolve();
        showToast(`${item.name} joined your squad!`);
        persist();
        refreshUI();
        renderModal();
      };
    });
    host.querySelectorAll('[data-store]').forEach((el) => {
      el.onclick = () => {
        const sid = el.getAttribute('data-store');
        account.embers = Math.max(0, Math.floor(Number(meta.embers) || 0));
        const res = buyStoreItem(account, sid);
        if (!res.ok) { showToast(res.reason); return; }
        syncEmbersTo(account.embers);
        audio.coin();
        applyAccountTheme();
        const purchased = STORE_ITEMS.find((x) => x.id === sid);
        if (purchased?.type === 'sword' && combatSim && !combatSim.done) {
          combatSim.swordColor = purchased.color;
          for (const a of combatSim.allies) { if (a.alive && purchased.atk) a.attack = Math.max(a.attack, a.attack + Math.round(purchased.atk * 0.5)); }
        }
        if (purchased?.type === 'character' && state && screen === 'combat') {
          showToast(`${purchased.name} unlocked! Deploy after battle.`);
        } else {
          showToast(res.bought ? `Purchased ${purchased?.name || 'item'}!` : `Equipped ${purchased?.name || 'item'}!`);
        }
        if (state) persist();
        refreshUI();
        renderModal();
      };
    });
  } else if (modal.type === 'hero_forge') {
    const saved = loadCustomHeroes();
    const st = heroDraft.stats;
    const used = st.hp + st.atk + st.arm + st.spd;
    const left = MAX_STAT_POINTS - used;
    const canDeploy = Boolean(state && screen === 'prep');
    const baseStats = (UNITS[heroDraft.baseId] || UNITS.vanguard).stats;
    const liveHp = Math.round(baseStats.maxHp + st.hp * 28);
    const liveAtk = Math.round(Math.max(baseStats.attack, baseStats.magicPower) + st.atk * 5);
    const liveArm = Math.round(baseStats.armor + st.arm * 4);
    const liveSpd = (baseStats.attackSpeed + st.spd * 0.05).toFixed(2);
    host.innerHTML = `<div class="modal-bg" id="mBg"><div class="modal-box" style="max-width:620px;">
      <h2>Hero Forge · Create Your Character</h2>
      <div class="hf-preview" style="background:linear-gradient(125deg, ${safeColor(heroDraft.primary)}33 0%, ${safeColor(heroDraft.secondary, '#38bdf8')}33 100%), #141c2e;border-color:${safeColor(heroDraft.primary)};">
        <div class="hf-avatar" style="border-color:${safeColor(heroDraft.primary)};box-shadow:0 0 0 2px ${safeColor(heroDraft.secondary, '#38bdf8')};">
          <img ${hdImgAttr(heroDraft.baseId)} style="object-fit:contain;background:#141c2e;" />
          <span class="hf-crest" style="color:${safeColor(heroDraft.primary)};">${esc(heroDraft.crest)}</span>
        </div>
        <div style="flex:1;min-width:0;">
          <div style="font-size:15px;font-weight:900;color:#fff4c2;">${esc(heroDraft.name || 'Unnamed Hero')}</div>
          <div style="font-size:10.5px;color:#cbd5e1;">${CUSTOM_CLASSES.find((c) => c.id === heroDraft.baseId)?.label || 'Vanguard'} · ${CUSTOM_ELEMENTS.find((e) => e.id === heroDraft.element)?.label || 'Steel'} · ${CUSTOM_TRAITS.find((t) => t.id === heroDraft.trait)?.label || 'Loyal'}</div>
          <div style="display:flex;flex-wrap:wrap;gap:4px;margin-top:4px;font-size:9.5px;font-weight:900;">
            <span style="background:#0f172a;border:1px solid #4ade80;color:#86efac;padding:1px 5px;">HP ${liveHp}</span>
            <span style="background:#0f172a;border:1px solid #fb7185;color:#fecdd3;padding:1px 5px;">ATK ${liveAtk}</span>
            <span style="background:#0f172a;border:1px solid #38bdf8;color:#bae6fd;padding:1px 5px;">ARM ${liveArm}</span>
            <span style="background:#0f172a;border:1px solid #f6cf5e;color:#fef08a;padding:1px 5px;">SPD ${liveSpd}</span>
          </div>
          <div style="font-size:9.5px;color:${left === 0 ? '#4ade80' : '#f6cf5e'};margin-top:3px;">Stat Points Left: <b>${left}/${MAX_STAT_POINTS}</b></div>
        </div>
      </div>
      <div class="form-field">
        <label>Hero Name</label>
        <input id="hfName" maxlength="18" value="${esc(heroDraft.name)}" placeholder="Enter custom hero name..." />
      </div>
      <div class="muted" style="font-size:10px;margin:4px 0 3px;">Class</div>
      <div style="display:grid;grid-template-columns:repeat(3,1fr);gap:4px;margin-bottom:6px;">
        ${CUSTOM_CLASSES.map((c) => `<button class="btn-xs ${heroDraft.baseId === c.id ? 'btn-active' : 'btn-parch'}" data-hfc="${c.id}">${c.label}</button>`).join('')}
      </div>
      <div class="muted" style="font-size:10px;margin:4px 0 3px;">Element</div>
      <div style="display:grid;grid-template-columns:repeat(4,1fr);gap:4px;margin-bottom:6px;">
        ${CUSTOM_ELEMENTS.map((el) => `<button class="btn-xs ${heroDraft.element === el.id ? 'btn-active' : 'btn-parch'}" data-hfe="${el.id}">${el.label}</button>`).join('')}
      </div>
      <div class="muted" style="font-size:10px;margin:4px 0 3px;">Trait</div>
      <div style="display:grid;grid-template-columns:repeat(3,1fr);gap:4px;margin-bottom:6px;">
        ${CUSTOM_TRAITS.map((tr) => `<button class="btn-xs ${heroDraft.trait === tr.id ? 'btn-active' : 'btn-parch'}" data-hft="${tr.id}">${tr.label}</button>`).join('')}
      </div>
      <div style="display:grid;grid-template-columns:1fr 1fr;gap:8px;margin-bottom:6px;">
        <div>
          <div class="muted" style="font-size:10px;margin-bottom:3px;">Primary Aura</div>
          <div class="hf-swatches">${CUSTOM_COLORS.map((c) => `<button class="hf-swatch ${heroDraft.primary === c ? 'sel' : ''}" style="background:${c};" data-hfp="${c}"></button>`).join('')}</div>
        </div>
        <div>
          <div class="muted" style="font-size:10px;margin-bottom:3px;">Secondary Aura</div>
          <div class="hf-swatches">${CUSTOM_COLORS.map((c) => `<button class="hf-swatch ${heroDraft.secondary === c ? 'sel' : ''}" style="background:${c};" data-hfs="${c}"></button>`).join('')}</div>
        </div>
      </div>
      <div class="muted" style="font-size:10px;margin:4px 0 3px;">Crest</div>
      <div style="display:flex;gap:5px;margin-bottom:8px;">
        ${CUSTOM_CRESTS.map((cr) => `<button class="btn-xs ${heroDraft.crest === cr ? 'btn-active' : 'btn-parch'}" data-hfcr="${cr}" style="font-size:13px;">${cr}</button>`).join('')}
      </div>
      <div class="muted" style="font-size:10px;margin:4px 0 4px;">Allocate Stats (${left} pts left)</div>
      ${[['hp', 'HP', '+28'], ['atk', 'ATK/MAG', '+5'], ['arm', 'Armor', '+4'], ['spd', 'Speed', '+.05']].map(([k, lbl]) => `
        <div class="hf-stat-row">
          <b>${lbl}</b>
          <div class="hf-bar"><div class="hf-bar-fill" style="width:${(st[k] / MAX_STAT_POINTS) * 100}%"></div></div>
          <b>${st[k]}</b>
          <button class="btn-xs btn-parch" data-hfdec="${k}" ${st[k] <= 0 ? 'disabled' : ''}>−</button>
          <button class="btn-xs btn-sky" data-hfinc="${k}" ${left <= 0 ? 'disabled' : ''}>+</button>
        </div>`).join('')}
      <div class="modal-btns" style="margin-top:10px;">
        <button id="btnNewHero" class="btn-sky">+ New Hero</button>
        <button id="mClose" class="btn-parch">Close</button>
        <button id="btnSaveHero" class="btn-spin">SAVE HERO</button>
      </div>
      ${saved.length ? `
        <div class="muted" style="font-weight:900;margin:12px 0 5px;border-top:2px solid #c7b585;padding-top:8px;">Your Saved Heroes (${saved.length})</div>
        <div class="choice-grid">${saved.map((h) => `
          <div class="choice-card" style="padding:8px;border-color:${safeColor(h.primary)};">
            <div style="display:flex;align-items:center;gap:6px;">
              <img ${hdImgAttr(h.baseId)} style="width:38px;height:38px;object-fit:contain;border:2px solid ${safeColor(h.primary)};background:#141c2e;" />
              <div style="min-width:0;flex:1;">
                <div class="choice-name">${esc(h.crest)} ${esc(h.name)}</div>
                <div class="choice-desc">${esc(h.baseId)} · ${esc(h.element || 'steel')} · ${esc(h.trait)}</div>
              </div>
            </div>
            <div style="display:flex;gap:4px;margin-top:5px;">
              <button class="btn-xs btn-parch" data-hfedit="${h.id}">Edit</button>
              ${canDeploy ? `<button class="btn-xs btn-spin" style="height:26px;font-size:9.5px;flex:1;" data-hfdeploy="${h.id}">DEPLOY</button>` : ''}
              <button class="btn-xs btn-fight" style="height:26px;font-size:9.5px;" data-hfdel="${h.id}">Del</button>
            </div>
          </div>`).join('')}</div>` : ''}
    </div></div>`;
    host.querySelector('#hfName').oninput = (e) => { heroDraft.name = e.target.value; };
    host.querySelector('#btnNewHero').onclick = () => {
      heroDraft = { id: null, name: 'New Champion', baseId: 'vanguard', element: 'fire', trait: 'loyal', primary: '#f6cf5e', secondary: '#38bdf8', crest: '★', stats: { hp: 3, atk: 3, arm: 2, spd: 2 } };
      audio.click();
      renderModal();
    };
    host.querySelectorAll('[data-hfc]').forEach((b) => { b.onclick = () => { heroDraft.baseId = b.getAttribute('data-hfc'); audio.tab(); renderModal(); }; });
    host.querySelectorAll('[data-hfe]').forEach((b) => { b.onclick = () => { heroDraft.element = b.getAttribute('data-hfe'); audio.tab(); renderModal(); }; });
    host.querySelectorAll('[data-hft]').forEach((b) => { b.onclick = () => { heroDraft.trait = b.getAttribute('data-hft'); audio.tab(); renderModal(); }; });
    host.querySelectorAll('[data-hfp]').forEach((b) => { b.onclick = () => { heroDraft.primary = b.getAttribute('data-hfp'); audio.click(); renderModal(); }; });
    host.querySelectorAll('[data-hfs]').forEach((b) => { b.onclick = () => { heroDraft.secondary = b.getAttribute('data-hfs'); audio.click(); renderModal(); }; });
    host.querySelectorAll('[data-hfcr]').forEach((b) => { b.onclick = () => { heroDraft.crest = b.getAttribute('data-hfcr'); audio.click(); renderModal(); }; });
    host.querySelectorAll('[data-hfinc]').forEach((b) => { b.onclick = () => { const k = b.getAttribute('data-hfinc'); if (left > 0) { st[k]++; audio.click(); renderModal(); } }; });
    host.querySelectorAll('[data-hfdec]').forEach((b) => { b.onclick = () => { const k = b.getAttribute('data-hfdec'); if (st[k] > 0) { st[k]--; audio.click(); renderModal(); } }; });
    host.querySelector('#btnSaveHero').onclick = () => {
      const liveName = host.querySelector('#hfName')?.value;
      if (typeof liveName === 'string') heroDraft.name = liveName;
      const res = saveCustomHero(heroDraft);
      if (res?.ok) scheduleCloudSync(getCloudSnapshot);
      if (!res.ok) { showToast(res.reason); return; }
      heroDraft = { ...heroDraft, id: res.hero.id };
      // Sync live stats & HP if this custom hero is already deployed in your active squad!
      if (state) {
        const existing = state.units.find((u) => u.customHeroId === res.hero.id);
        if (existing) {
          const updated = buildCustomUnit(res.hero, existing.row, existing.col);
          existing.baseId = updated.baseId;
          existing.name = updated.name;
          existing.role = updated.role;
          existing.element = updated.element;
          existing.trait = updated.trait;
          existing.customColors = updated.customColors;
          existing.customCrest = updated.customCrest;
          existing.bonusStats = updated.bonusStats;
          existing.currentHp = computeEffectiveStats(existing, state.relics).maxHp;
          persist();
          refreshUI();
        }
      }
      audio.evolve();
      showToast(`Saved ${res.hero.name}!`);
      renderModal();
    };
    host.querySelectorAll('[data-hfedit]').forEach((b) => {
      b.onclick = () => {
        const found = saved.find((x) => x.id === b.getAttribute('data-hfedit'));
        if (found) { heroDraft = { ...found, stats: { ...found.stats } }; renderModal(); }
      };
    });
    host.querySelectorAll('[data-hfdel]').forEach((b) => {
      b.onclick = () => { deleteCustomHero(b.getAttribute('data-hfdel')); scheduleCloudSync(getCloudSnapshot); audio.click(); renderModal(); };
    });
    host.querySelectorAll('[data-hfdeploy]').forEach((b) => {
      b.onclick = () => {
        const found = saved.find((x) => x.id === b.getAttribute('data-hfdeploy'));
        if (!found || !state) return;
        if (state.units.length >= state.armyCap) { showToast('Army cap reached!'); return; }
        const free = findFreeDeployCell(found.baseId === 'arcanist' || found.baseId === 'skirmisher' ? 0 : 2);
        const unit = buildCustomUnit(found, free.row, free.col);
        state.units.push(unit);
        selectedUnitUid = unit.uid;
        audio.evolve();
        showToast(`${found.name} deployed!`);
        persist();
        closeModal();
        refreshUI();
      };
    });
  } else if (modal.type === 'lab') {
    host.innerHTML = `<div class="modal-bg" id="mBg"><div class="modal-box">
      <h2>Build Laboratory</h2>
      <p class="muted">Add any unit, toggle Cores, or jump to any Wave/Boss.</p>
      <div class="muted" style="font-weight:800;margin-top:6px;">Spawn Unit</div>
      <div style="display:grid;grid-template-columns:repeat(3,1fr);gap:5px;margin:4px 0 8px;">
        ${Object.values(UNITS).map((u) => `<button class="btn-xs btn-parch" data-labunit="${u.id}">+ ${u.name}</button>`).join('')}
      </div>
      <div class="muted" style="font-weight:800;">Toggle Cores</div>
      <div style="display:grid;grid-template-columns:repeat(3,1fr);gap:5px;margin:4px 0 8px;">
        ${Object.values(CORES).map((c) => `<button class="btn-xs ${state.cores.includes(c.id) ? 'btn-active' : 'btn-parch'}" data-labcore="${c.id}">${c.name.replace(' Core', '')}</button>`).join('')}
      </div>
      <div class="muted" style="font-weight:800;">Target Encounter</div>
      <div style="display:grid;grid-template-columns:repeat(5,1fr);gap:4px;margin:4px 0 8px;">
        ${[1, 3, 6, 9, 12].map((w) => `<button class="btn-xs ${state.wave === w ? 'btn-active' : 'btn-parch'}" data-labwave="${w}">W${w}${WAVES[w - 1].isBoss ? '★' : ''}</button>`).join('')}
      </div>
      <div class="modal-btns"><button id="mClose" class="btn-spin">Done</button></div>
    </div></div>`;
    host.querySelectorAll('[data-labunit]').forEach((b) => {
      b.onclick = () => { summonUnitOrShard(b.getAttribute('data-labunit'), 'Lab', true); refreshUI(); };
    });
    host.querySelectorAll('[data-labcore]').forEach((b) => {
      b.onclick = () => {
        const id = b.getAttribute('data-labcore');
        if (state.cores.includes(id)) state.cores = state.cores.filter((x) => x !== id);
        else state.cores.push(id);
        renderModal(); refreshUI();
      };
    });
    host.querySelectorAll('[data-labwave]').forEach((b) => {
      b.onclick = () => {
        const w = Number(b.getAttribute('data-labwave'));
        state.wave = w;
        state.activeMapWave = null;
        state.preferredBiome = WAVES[Math.min(WAVES.length - 1, Math.max(0, w - 1))].biome;
        renderModal(); refreshUI();
      };
    });
  } else if (modal.type === 'legal') {
    const ctxInfo = { wave: state?.wave, mode: state?.mode || menuMode, screen };
    host.innerHTML = `<div class="modal-bg" id="mBg"><div class="legal-modal">
      <div class="legal-head">
        <h2 style="margin:0;border:none;color:#f6cf5e;font-size:16px;">LongLast · Info &amp; Legal</h2>
        <button id="mClose" class="btn-xs btn-parch">Close</button>
      </div>
      <div class="legal-tabs">
        ${LEGAL_TABS.map((t) => `<button data-ltab="${t.id}" class="${legalTab === t.id ? 'active' : ''}">${t.label}</button>`).join('')}
      </div>
      <div class="legal-body">${getLegalHtml(legalTab, ctxInfo)}</div>
    </div></div>`;
    host.querySelectorAll('[data-ltab]').forEach((b) => {
      b.onclick = () => { legalTab = b.getAttribute('data-ltab'); audio.tab(); renderModal(); };
    });
    const copyEmailBtn = host.querySelector('#btnCopyEmail');
    if (copyEmailBtn) {
      copyEmailBtn.onclick = () => {
        try { navigator.clipboard?.writeText(SUPPORT_EMAIL); } catch { /* ignore */ }
        showToast(`Email: ${SUPPORT_EMAIL}`);
      };
    }
    const copyDiagBtn = host.querySelector('#btnCopyDiag');
    if (copyDiagBtn) {
      copyDiagBtn.onclick = () => {
        const desc = host.querySelector('#repDesc')?.value?.trim() || '(no description)';
        const cat = host.querySelector('#repCat')?.value || 'bug';
        const txt = `[LongLast] [${cat}] Wave:${ctxInfo.wave || 'Menu'} Mode:${ctxInfo.mode} Screen:${ctxInfo.screen} — ${desc}`;
        try { navigator.clipboard?.writeText(txt); } catch { /* ignore */ }
        showToast('Diagnostics copied!');
      };
    }
    const submitBtn = host.querySelector('#btnSubmitReport');
    if (submitBtn) {
      submitBtn.onclick = () => {
        const cat = host.querySelector('#repCat')?.value || 'bug';
        const desc = host.querySelector('#repDesc')?.value || '';
        const diag = `Wave:${ctxInfo.wave || 'Menu'} | Mode:${ctxInfo.mode} | Screen:${ctxInfo.screen}`;
        const res = saveBugReport(cat, desc, diag);
        scheduleCloudSync(getCloudSnapshot);
        if (!res.ok) { showToast(res.reason); return; }
        audio.coin();
        showToast(`Report saved locally (#${res.count}).`);
        renderModal();
      };
    }
  } else if (modal.type === 'pack_checkout') {
    const pk = CURRENCY_PACKS.find((p) => p.id === modal.packId);
    if (!pk) { modal = { type: 'store' }; renderModal(); return; }
    const signedIn = isCloudSignedIn();
    host.innerHTML = `<div class="modal-bg" id="mBg"><div class="modal-box" style="max-width:420px;text-align:center;">
      <h2 style="margin-bottom:6px;">Tebex Checkout</h2>
      <div style="background:rgba(12,18,30,0.88);border:2px solid ${safeColor(pk.accent)};padding:12px;margin-bottom:10px;">
        <div style="font-size:15px;font-weight:900;color:#fff4c2;">${esc(pk.name)}</div>
        <div style="font-size:11px;color:#cbd5e1;margin:4px 0;">${esc(pk.desc)}</div>
        <div style="font-size:20px;font-weight:900;color:${safeColor(pk.accent)};">${esc(pk.price)}</div>
      </div>
      <p class="muted" style="font-size:10px;margin:0 0 10px;">Payment is processed securely by Tebex. LongLast adds your rewards only after the server verifies your payment.</p>
      ${signedIn ? '' : '<p style="color:#fbbf24;font-size:11px;">Sign in to your LongLast account before purchasing.</p>'}
      <div class="modal-btns" style="justify-content:center;">
        <button id="btnPackCancel" class="btn-parch">Back</button>
        <button id="btnPackConfirm" class="btn-spin" ${signedIn && !packCheckoutBusy ? '' : 'disabled'}>Continue · ${esc(pk.price)}</button>
      </div>
    </div></div>`;
    host.querySelector('#btnPackCancel').onclick = () => { audio.click(); modal = { type: 'store' }; renderModal(); };
    host.querySelector('#btnPackConfirm').onclick = async () => {
      if (!isCloudSignedIn()) { showToast('Sign in to your LongLast account first.'); return; }
      if (packCheckoutBusy) return;
      packCheckoutBusy = true;
      const btn = host.querySelector('#btnPackConfirm');
      if (btn) { btn.disabled = true; btn.textContent = 'Connecting to Tebex…'; }
      let paymentWindow = null;
      try {
        // Open a blank tab synchronously during the user gesture to reduce popup blocking.
        try {
          if (typeof window !== 'undefined' && typeof window.open === 'function') {
            paymentWindow = window.open('about:blank', '_blank');
          }
        } catch { paymentWindow = null; }

        const checkout = await createTebexCheckout(pk.id);
        modal = {
          type: 'pack_pending',
          packId: pk.id,
          orderId: checkout.orderId,
          checkoutUrl: checkout.checkoutUrl,
        };
        renderModal();
        if (paymentWindow && !paymentWindow.closed) {
          try {
            paymentWindow.opener = null;
            paymentWindow.location.href = checkout.checkoutUrl;
          } catch { /* the checkout link remains available in the modal */ }
        }
        showToast('Tebex checkout created. Complete payment in the checkout window.', 3200);
      } catch (error) {
        try { paymentWindow?.close?.(); } catch { /* ignore */ }
        const message = String(error?.message || 'Could not start checkout.').slice(0, 180);
        showToast(message);
        if (modal?.type === 'pack_checkout') renderModal();
      } finally {
        packCheckoutBusy = false;
      }
    };
  } else if (modal.type === 'pack_pending') {
    const pk = CURRENCY_PACKS.find((p) => p.id === modal.packId);
    if (!pk || !modal.orderId) { modal = { type: 'store' }; renderModal(); return; }
    const checkoutUrl = String(modal.checkoutUrl || '');
    host.innerHTML = `<div class="modal-bg" id="mBg"><div class="modal-box" style="max-width:440px;text-align:center;">
      <h2 style="margin-bottom:6px;">Payment Verification</h2>
      <div style="background:rgba(12,18,30,0.88);border:1px solid ${safeColor(pk.accent)};padding:12px;margin-bottom:10px;">
        <div style="font-size:15px;font-weight:900;color:#fff4c2;">${esc(pk.name)}</div>
        <div style="font-size:20px;font-weight:900;color:${safeColor(pk.accent)};">${esc(pk.price)}</div>
        <div style="font-size:10px;color:#cbd5e1;margin-top:6px;">Order: ${esc(String(modal.orderId).slice(0, 8))}…</div>
      </div>
      <p class="muted" style="font-size:10px;margin:0 0 10px;">Complete payment in Tebex. Then tap Verify Payment. Closing the checkout page does not cancel a completed payment.</p>
      ${checkoutUrl ? `<a href="${esc(checkoutUrl)}" target="_blank" rel="noopener noreferrer" class="btn-spin" style="display:inline-block;text-decoration:none;margin-bottom:10px;">Open Tebex Checkout</a>` : ''}
      <div class="modal-btns" style="justify-content:center;">
        <button id="btnPackBack" class="btn-parch">Back to Store</button>
        <button id="btnCheckPackPayment" class="btn-spin">Verify Payment</button>
      </div>
      <p id="packPaymentMessage" class="muted" style="font-size:10px;margin-top:9px;">Rewards are delivered only after Tebex confirms payment.</p>
    </div></div>`;
    host.querySelector('#btnPackBack').onclick = () => { modal = { type: 'store' }; renderModal(); };
    host.querySelector('#btnCheckPackPayment').onclick = async () => {
      const checkBtn = host.querySelector('#btnCheckPackPayment');
      const message = host.querySelector('#packPaymentMessage');
      if (checkBtn) { checkBtn.disabled = true; checkBtn.textContent = 'Checking…'; }
      try {
        const order = await getTebexOrderStatus(modal.orderId);
        if (order.status === 'fulfilled') {
          const pulled = await pullFullSnapshot();
          if (!pulled.ok || !pulled.snapshot) {
            if (message) message.textContent = 'Payment is verified. Your balance refresh failed. Tap Verify Payment again shortly.';
            showToast('Payment verified. Balance refresh is pending.');
            return;
          }
          applyCloudSnapshot(pulled.snapshot);
          audio.jackpot();
          showToast(`Payment confirmed. ${pk.name} rewards delivered!`, 3000);
          modal = { type: 'store' };
          renderModal();
          refreshUI();
          return;
        }
        if (order.status === 'refunded' || order.status === 'disputed' || order.status === 'review') {
          if (message) message.textContent = 'This payment needs support review. No additional rewards were issued.';
          showToast('Payment requires review. Contact support.');
        } else if (order.status === 'failed' || order.status === 'cancelled') {
          if (message) message.textContent = 'This checkout did not complete. You can return to the store and try again.';
          showToast('Payment was not completed.');
        } else {
          if (message) message.textContent = 'No confirmed payment yet. Complete checkout and check again.';
          showToast('Payment confirmation is still pending.');
        }
      } catch (error) {
        const msg = String(error?.message || 'Could not check payment status.').slice(0, 160);
        if (message) message.textContent = msg;
        showToast(msg);
      } finally {
        if (checkBtn && modal?.type === 'pack_pending') {
          checkBtn.disabled = false;
          checkBtn.textContent = 'Verify Payment';
        }
      }
    };
  } else if (modal.type === 'meta_tree') {
    reconcileEmbers();
    if (!Array.isArray(meta.unlocks)) meta.unlocks = [];
    const iconFor = {
      start_gold: ICO.coin, start_essence: ICO.gem, shop_slot: ICO.scroll, lucky_dividend: ICO.coin,
      combat_might: ICO.sword, combat_iron: ICO.shield, combat_crit: ICO.flame, combat_surge: ICO.wild,
      start_nudge: ICO.reroll, shop_discount: ICO.scroll, tactics_cap: ICO.shield, stage_frostveil: ICO.gem,
    };
    const skSvg = (id, col) => {
      const s = {
        start_gold: `<circle cx="12" cy="12" r="8" fill="${col}" opacity="0.25"/><circle cx="12" cy="12" r="6" fill="none" stroke="${col}" stroke-width="2"/><path d="M12 8v8M9.5 10.5c0-1 1-1.5 2.5-1.5s2.5.6 2.5 1.5-1 1.4-2.5 1.5-2.5.6-2.5 1.5 1 1.5 2.5 1.5 2.5-.6 2.5-1.5" stroke="${col}" stroke-width="1.6" fill="none" stroke-linecap="round"/>`,
        start_essence: `<path d="M9 3h6M10 3v5l-4.5 9a2 2 0 0 0 1.8 3h9.4a2 2 0 0 0 1.8-3L14 8V3" stroke="${col}" stroke-width="2" fill="none" stroke-linejoin="round"/><path d="M7.5 14h9l1.4 3H6.1z" fill="${col}" opacity="0.65"/>`,
        shop_slot: `<path d="M4 9l1.5-4h13L20 9M5 9v10h14V9M9 19v-5h6v5" stroke="${col}" stroke-width="2" fill="none" stroke-linejoin="round"/>`,
        lucky_dividend: `<path d="M12 3l2.6 5.5L20.5 9l-4.3 4.1 1.1 6-5.3-2.9L6.7 19l1.1-6L3.5 9l5.9-.5z" fill="${col}" opacity="0.85"/>`,
        combat_might: `<path d="M19 4L9 14M6 12l6 6M4 20l4-4" stroke="${col}" stroke-width="2.2" stroke-linecap="round" fill="none"/><path d="M19 4l-4 0.8L18.2 8z" fill="${col}"/>`,
        combat_iron: `<path d="M12 3l7 3v5.5c0 4.5-3 7.8-7 9.5-4-1.7-7-5-7-9.5V6l7-3z" fill="${col}" opacity="0.28" stroke="${col}" stroke-width="2" stroke-linejoin="round"/>`,
        combat_crit: `<path d="M12 3l2.2 6.5L21 12l-6.8 2.5L12 21l-2.2-6.5L3 12l6.8-2.5z" fill="${col}"/>`,
        combat_surge: `<path d="M13 2L4 14h7l-1 8 10-12h-7l0-8z" fill="${col}"/>`,
        start_nudge: `<path d="M4 12a8 8 0 0 1 13.7-5.6L20 8.5M20 4v4.5h-4.5M20 12a8 8 0 0 1-13.7 5.6L4 15.5M4 20v-4.5h4.5" stroke="${col}" stroke-width="2" fill="none" stroke-linecap="round" stroke-linejoin="round"/>`,
        shop_discount: `<path d="M20.5 11.5l-9-9H4v7.5l9 9 7.5-7.5z" stroke="${col}" stroke-width="2" fill="${col}" fill-opacity="0.2" stroke-linejoin="round"/><circle cx="8" cy="8" r="1.5" fill="${col}"/>`,
        tactics_cap: `<path d="M6 3v18M6 4h11l-2.5 4L17 12H6" stroke="${col}" stroke-width="2" fill="${col}" fill-opacity="0.35" stroke-linejoin="round"/>`,
        stage_frostveil: `<path d="M12 2v20M2 12h20M5 5l14 14M19 5L5 19" stroke="${col}" stroke-width="2" stroke-linecap="round"/><circle cx="12" cy="12" r="3" fill="${col}"/>`,
      };
      return `<svg viewBox="0 0 24 24" width="22" height="22" aria-hidden="true">${s[id] || s.combat_crit}</svg>`;
    };
    const branchColor = { economy: '#facc15', combat: '#fb7185', tactics: '#38bdf8' };
    const unlocked = meta.unlocks || [];
    const curDef = META_UPGRADES.find((x) => x.id === selectedMetaNode) || META_UPGRADES[0];
    const isOwned = unlocked.includes(curDef.id);
    const reqMet = !curDef.req || unlocked.includes(curDef.req);
    const lines = META_UPGRADES.filter((n) => n.req).map((n) => {
      const p = META_UPGRADES.find((o) => o.id === n.req);
      if (!p) return '';
      const learned = unlocked.includes(n.id);
      const avail = unlocked.includes(p.id);
      const mx = ((p.x + n.x) / 2).toFixed(1);
      const d = `M ${p.x} ${p.y} C ${mx} ${p.y}, ${mx} ${n.y}, ${n.x} ${n.y}`;
      const col = learned ? '#4ade80' : avail ? branchColor[n.branch] : '#475569';
      return `<path d="${d}" fill="none" stroke="${col}" stroke-opacity="${learned ? 0.34 : avail ? 0.28 : 0.14}" stroke-width="8" stroke-linecap="round" vector-effect="non-scaling-stroke"/>
              <path d="${d}" fill="none" stroke="${col}" stroke-width="${learned ? 3 : 2.2}" ${!learned && avail ? 'class="sk-line-anim"' : ''} stroke-linecap="round" vector-effect="non-scaling-stroke"/>`;
    }).join('');
    const activeBonuses = META_UPGRADES.filter((u) => unlocked.includes(u.id));
    host.innerHTML = `<div class="modal-bg" id="mBg"><div class="skill-tree-modal">
      <div class="sk-head">
        <div>
          <h2 style="margin:0;border:none;color:#fde68a;font-size:18px;padding:0;letter-spacing:1.2px;">CONSTELLATION SKILL TREE</h2>
          <div style="font-size:10px;color:#94a3b8;">Permanent account mastery · <b style="color:#4ade80;">${unlocked.length}/${META_UPGRADES.length} Unlocked</b></div>
        </div>
        <span class="sk-ember-pill">◆ <b>${meta.embers || 0}</b> Embers</span>
      </div>
      <div class="sk-branch-row">
        <span class="sk-br-chip" style="color:#facc15;">◆ ECONOMY</span>
        <span class="sk-br-chip" style="color:#fb7185;">⚔ COMBAT</span>
        <span class="sk-br-chip" style="color:#38bdf8;">◈ TACTICS</span>
      </div>
      <div class="sk-layout">
        <div class="sk-canvas">
          <svg class="sk-lines" viewBox="0 0 100 100" preserveAspectRatio="none">${lines}</svg>
          ${META_UPGRADES.map((n) => {
            const own = unlocked.includes(n.id);
            const ok = !n.req || unlocked.includes(n.req);
            const col = own ? '#4ade80' : ok ? branchColor[n.branch] : '#64748b';
            const cls = `sk-node br-${n.branch} ${own ? 'learned' : ok ? 'available' : ''} ${n.id === curDef.id ? 'selected' : ''}`;
            return `<div class="sk-node-wrap" style="left:${n.x}%;top:${n.y}%;">
              <button class="${cls}" title="${n.name}" data-sk="${n.id}">${skSvg(n.id, col)}</button>
              <div class="sk-node-tag ${own ? 'on' : ''}"><span>${n.short || n.name.split(' ')[0]}</span> <b>${own ? '✓' : n.cost}</b></div>
            </div>`;
          }).join('')}
        </div>
        <div class="sk-inspector" style="border-color:${isOwned ? '#4ade80' : branchColor[curDef.branch]};">
          <div class="sk-ins-hero">
            <div class="sk-ins-medallion" style="border-color:${isOwned ? '#4ade80' : branchColor[curDef.branch]};box-shadow:0 0 14px ${isOwned ? 'rgba(74,222,128,0.4)' : branchColor[curDef.branch] + '55'};">
              ${skSvg(curDef.id, isOwned ? '#4ade80' : branchColor[curDef.branch])}
            </div>
            <div style="min-width:0;">
              <div style="font-size:9px;text-transform:uppercase;color:${branchColor[curDef.branch]};font-weight:900;letter-spacing:0.8px;">${curDef.branch} Branch</div>
              <div style="font-size:14px;font-weight:900;color:#fff7d6;line-height:1.15;">${curDef.name}</div>
            </div>
          </div>
          <div style="font-size:10px;font-weight:800;color:${isOwned ? '#4ade80' : reqMet ? '#facc15' : '#94a3b8'};">${isOwned ? '✓ LEARNED & ACTIVE' : reqMet ? '● AVAILABLE TO UNLOCK' : `🔒 REQUIRES: ${META_UPGRADES.find((x) => x.id === curDef.req)?.name || ''}`}</div>
          <div style="font-size:11.5px;color:#e2e8f0;line-height:1.45;">${curDef.desc}</div>
          <div class="sk-bonus-pill">${curDef.bonusShort}</div>
          <div style="margin-top:auto;display:flex;flex-direction:column;gap:6px;">
            <div style="display:flex;justify-content:space-between;font-size:10.5px;color:#cbd5e1;padding:4px 8px;background:rgba(7,11,21,0.7);border:1px solid rgba(148,163,184,0.22);">
              <span>Unlock Cost</span><b style="color:#facc15;">${curDef.cost} ◆</b>
            </div>
            <button id="btnBuyNode" class="${isOwned ? 'btn-parch' : (reqMet && (meta.embers || 0) >= curDef.cost ? 'btn-spin' : 'btn-parch')}" style="height:36px;font-weight:900;letter-spacing:0.6px;${!isOwned && (!reqMet || (meta.embers || 0) < curDef.cost) ? 'opacity:0.78;' : ''}">${isOwned ? '✓ ACTIVE' : !reqMet ? 'LOCKED' : `UNLOCK · ${curDef.cost} ◆`}</button>
          </div>
        </div>
      </div>
      <div class="sk-summary">
        <b>Active Perks:</b> ${activeBonuses.length ? activeBonuses.map((b) => `<span>${b.bonusShort}</span>`).join(' ') : '<i style="color:#94a3b8;">Unlock nodes above to empower every run &amp; battle!</i>'}
      </div>
      <div class="sk-legend">
        <span class="lg-l">Locked</span>
        <span class="lg-a">Available</span>
        <span class="lg-g">Learned</span>
        <button id="mClose" class="btn-xs btn-parch" style="margin-left:auto;padding:0 12px;">Close</button>
      </div>
    </div></div>`;
    host.querySelectorAll('[data-sk]').forEach((el) => {
      el.onclick = () => { selectedMetaNode = el.getAttribute('data-sk'); audio.click(); renderModal(); };
    });
    host.querySelector('#btnBuyNode').onclick = () => {
      reconcileEmbers();
      if (isOwned) { showToast(`${curDef.name} is already learned & active!`); return; }
      if (!reqMet) {
        const pName = META_UPGRADES.find((x) => x.id === curDef.req)?.name || 'previous perk';
        showToast(`Unlock "${pName}" first!`);
        audio.click();
        return;
      }
      if ((meta.embers || 0) < curDef.cost) {
        showToast(`Need ${curDef.cost} Embers (have ${meta.embers || 0}◆).`);
        audio.click();
        return;
      }
      syncEmbersTo(Math.max(0, (meta.embers || 0) - curDef.cost));
      meta.unlocks = [...unlocked, curDef.id];
      if (state) {
        if (curDef.id === 'tactics_cap') state.armyCap = Math.min(9, state.armyCap + 1);
        if (curDef.id === 'start_gold') state.economy.gold += 22;
        if (curDef.id === 'start_essence') state.economy.essence = (state.economy.essence || 0) + 2;
        if (curDef.id === 'start_nudge') { state.economy.nudges = (state.economy.nudges || 0) + 1; state.economy.rotates = (state.economy.rotates || 0) + 1; }
        if (curDef.id === 'stage_frostveil') state.economy.wildTokens = (state.economy.wildTokens || 0) + 1;
        if (curDef.id === 'shop_discount' && state.shopState?.offers) {
          state.shopState.offers = state.shopState.offers.map((o) => (o.bought ? o : { ...o, cost: Math.max(15, Math.round(o.cost * 0.85)) }));
          if (state.shopState.contract && !state.shopState.contract.accepted) {
            state.shopState.contract.cost = Math.max(28, Math.round(state.shopState.contract.cost * 0.85));
          }
        }
        if (curDef.id === 'shop_slot' && state.shopState?.offers && state.shopState.offers.length < 4) {
          const rs = getRng();
          const refreshed = generateShopOffers(state, rs.stream('rewards'), {
            extraSlot: true,
            discountMult: meta.unlocks.includes('shop_discount') ? 0.85 : 1.0,
          });
          syncRng(rs);
          const extra = refreshed.offers.find((o) => !state.shopState.offers.some((ex) => ex.id === o.id));
          if (extra) state.shopState.offers.push(extra);
        }
        if (combatSim && !combatSim.done) {
          if (curDef.id === 'combat_might') {
            for (const a of combatSim.allies) { if (a.alive) { a.attack = Math.round(a.attack * 1.15); a.magicPower = Math.round(a.magicPower * 1.15); } }
          } else if (curDef.id === 'combat_iron') {
            for (const a of combatSim.allies) { if (a.alive) { a.maxHp = Math.round(a.maxHp * 1.15); a.hp = Math.round(a.hp * 1.15); a.armor += 10; } }
          } else if (curDef.id === 'combat_crit') {
            for (const a of combatSim.allies) { if (a.alive) { a.critChance = Math.min(0.95, a.critChance + 0.10); a.critDamage += 0.25; } }
          } else if (curDef.id === 'combat_surge') {
            combatSim.surge = Math.max(combatSim.surge || 0, 50);
            combatSim.surgeMult = 1.3;
            for (const a of combatSim.allies) { if (a.alive) { a.energyMult = 1.3; a.energy = Math.min(a.energyMax, a.energy + 25); } }
          }
        }
        persist();
      }
      saveMeta(meta);
      audio.evolve();
      showToast(`Learned ${curDef.name} (${curDef.bonusShort})!`);
      renderModal();
      refreshUI();
    };
  } else if (modal.type === 'shop') {
    const sh = state.shopState;
    const activeContract = state.pendingContract || sh.contract;
    host.innerHTML = `<div class="modal-bg" id="mBg"><div class="modal-box">
      <h2>Forge Shop</h2>
      <canvas id="shopCanvas" class="shop-canvas"></canvas>
      <p class="muted">Gold: <b style="color:#a67119">${state.economy.gold}g</b> · Essence: <b style="color:#205c85;">${state.economy.essence || 0}◆</b></p>
      <div class="choice-grid">${sh.offers.map((o, i) => `
        <div class="choice-card" data-buy="${i}" style="${o.bought ? 'opacity:0.4;pointer-events:none;' : ''}">
          <div class="muted" style="font-size:10px;font-weight:800;">${o.type.toUpperCase()}</div>
          <div class="choice-name">${o.name}</div>
          <div class="choice-desc">${o.desc}</div>
          <div style="font-weight:900;color:#a67119;font-size:12px;">${o.bought ? 'SOLD' : `${o.cost}g`}</div>
        </div>`).join('')}
      </div>
      ${activeContract && !activeContract.accepted ? `
        <div class="choice-card" style="flex-direction:row;align-items:center;justify-content:space-between;gap:10px;">
          <div>
            <div class="choice-name">${activeContract.name}</div>
            <div class="choice-desc">${activeContract.desc}</div>
          </div>
          <div style="display:flex;gap:6px;flex-shrink:0;">
            <button id="btnContractBuy" class="btn-xs btn-spin" style="min-height:28px;">${activeContract.cost}g</button>
            <button id="btnContractLater" class="btn-xs btn-parch">Later</button>
          </div>
        </div>` : ''}
      <div class="modal-btns">
        <button id="btnShopReroll" class="btn-sky" ${(state.economy.essence || 0) < 1 ? 'disabled' : ''}>Reroll (1◆)</button>
        <button id="mClose" class="btn-spin">Close</button>
      </div>
    </div></div>`;
    drawShopScene(host.querySelector('#shopCanvas'));
    host.querySelectorAll('[data-buy]').forEach((el) => {
      el.onclick = () => {
        const idx = Number(el.getAttribute('data-buy'));
        const o = sh.offers[idx];
        if (!o || o.bought) return;
        if (!spendGold(state.economy, o.cost)) { showToast(`Need ${o.cost}g.`); return; }
        o.bought = true;
        if (o.type === 'core') { if (!state.cores.includes(o.id)) state.cores.push(o.id); recordDiscovery('core', o.id); }
        else if (o.type === 'relic') { if (!state.relics.includes(o.id)) state.relics.push(o.id); if (o.id === 'brass_clock') state.economy.rerolls += 1; }
        else if (o.type === 'equipment') state.inventoryEquipment.push(o.id);
        else if (o.type === 'nudge') state.economy.nudges = (state.economy.nudges || 0) + 2;
        else if (o.type === 'bandage') {
          addBandages(state.economy, 2);
          meta.bandagesCollected = (meta.bandagesCollected || 0) + 2;
          meta.discoveredBandage = true;
          saveMeta(meta);
        }
        else if (o.type === 'wild') state.economy.wildTokens += 1;
        audio.match();
        showToast(`Purchased ${o.name}!`);
        persist();
        refreshUI();
        renderModal();
      };
    });
    const cb = host.querySelector('#btnContractBuy');
    if (cb) cb.onclick = () => {
      if (!spendGold(state.economy, activeContract.cost)) { showToast(`Need ${activeContract.cost}g.`); return; }
      activeContract.accepted = true;
      state.pendingContract = null;
      summonUnitOrShard(activeContract.unitId, 'Contract', true); // Guaranteed Advanced!
      audio.evolve();
      persist();
      refreshUI();
      renderModal();
    };
    const cl = host.querySelector('#btnContractLater');
    if (cl) cl.onclick = () => {
      state.pendingContract = activeContract;
      sh.contract = null;
      showToast('Contract saved for later.');
      persist();
      renderModal();
    };
    host.querySelector('#btnShopReroll').onclick = () => {
      if ((state.economy.essence || 0) < 1) { showToast('Need 1 Essence.'); return; }
      state.economy.essence -= 1;
      const rSvc = getRng();
      state.shopState = generateShopOffers(state, rSvc.stream('rewards'), {
        extraSlot: meta.unlocks?.includes('shop_slot'),
        discountMult: meta.unlocks?.includes('shop_discount') ? 0.85 : 1.0,
      });
      syncRng(rSvc);
      audio.spin();
      persist();
      refreshUI();
      renderModal();
    };
  } else if (modal.type === 'odds') {
    const tbl = getProbabilityTable(state.slot, state.relics.includes('lucky_gear'));
    host.innerHTML = `<div class="modal-bg" id="mBg"><div class="modal-box">
      <h2>Reel Odds</h2>
      <p class="muted">Match chance per line (8 lines/spin): <b style="color:var(--gold)">${tbl.singleLineWinPct.toFixed(1)}%</b></p>
      <table class="odds-tbl"><thead><tr><th>Symbol</th><th>Type</th><th>Chance</th></tr></thead><tbody>
        ${tbl.entries.map((e) => `<tr><td style="color:${e.color};font-weight:700;">${e.name}</td><td>${e.category}</td><td>${e.pct.toFixed(1)}%</td></tr>`).join('')}
      </tbody></table>
      <div class="modal-btns"><button id="mClose" class="btn-spin">Done</button></div>
    </div></div>`;
  } else if (modal.type === 'debt') {
    host.innerHTML = `<div class="modal-bg" id="mBg"><div class="modal-box">
      <h2>Fate Debt</h2>
      <p class="muted">Current debt: <b style="color:#fb7185;">${Math.round(state.fateDebt * 100)}%</b> · At 30%+ an extra hunter spawns.</p>
      <div class="choice-grid">${DEBT_PACTS.map((p) => `
        <div class="choice-card" data-debt="${p.id}">
          <div class="choice-name" style="color:#fda4af;">${p.name}</div>
          <div class="choice-desc">${p.desc}</div>
        </div>`).join('')}
      </div>
      <div class="modal-btns"><button id="mClose" class="btn-ghost">Close</button></div>
    </div></div>`;
    host.querySelectorAll('[data-debt]').forEach((el) => { el.onclick = () => handleDebtPact(el.getAttribute('data-debt')); });
  } else if (modal.type === 'destiny') {
    const cur = DESTINY_MODS.find((d) => d.id === state.destinyMod);
    host.innerHTML = `<div class="modal-bg" id="mBg"><div class="modal-box">
      <h2>Destiny Engine</h2>
      <p class="muted">${cur ? `Active: <b style="color:${cur.color}">${cur.name}</b>` : 'Roll one wave modifier for 15g.'}</p>
      <div class="choice-grid">${DESTINY_MODS.map((m) => `
        <div class="choice-card" style="cursor:default;${m.id === state.destinyMod ? 'border-color:var(--gold);' : ''}">
          <div class="choice-name" style="color:${m.color}">${m.name}</div>
          <div class="choice-desc">${m.desc}</div>
        </div>`).join('')}
      </div>
      <div class="modal-btns">
        <button id="mClose" class="btn-ghost">Close</button>
        <button id="mRollDst" class="btn-spin" ${state.destinyRolledThisWave || state.economy.gold < 15 ? 'disabled' : ''}>Roll · 15g</button>
      </div>
    </div></div>`;
    const rb = host.querySelector('#mRollDst');
    if (rb) rb.onclick = handleDestinyRoll;
  } else if (modal.type === 'world_map') {
    const prog = state.arenaMap || createArenaMapProgress(state.preferredBiome || getWaveDef().biome || 'ashen_sanctum');
    state.arenaMap = prog;
    const amap = ARENA_MAPS[prog.biomeId] || ARENA_MAPS.ashen_sanctum;
    const arenaDone = isArenaCleared(prog);
    const nextBiome = getNextArenaBiome(amap.id);
    const curSelId = selectedMapNodeId && amap.nodes.some((n) => n.id === selectedMapNodeId)
      ? selectedMapNodeId
      : (prog.available[0] || prog.currentNodeId || amap.nodes[0].id);
    const curNode = amap.nodes.find((n) => n.id === curSelId) || amap.nodes[0];
    const isCleared = prog.cleared.includes(curNode.id);
    const isAvail = prog.available.includes(curNode.id);
    const isCurrent = prog.currentNodeId === curNode.id;
    const nStyle = NODE_STYLE[curNode.type] || NODE_STYLE.battle;
    const pctDone = Math.round((prog.cleared.length / amap.nodes.length) * 100);

    // Open serpentine cubic-Bézier SVG route paths styled with biome-matched color (NO black border!)
    const svgLines = amap.nodes.flatMap((n) => n.next.map((tid) => {
      const t = amap.nodes.find((x) => x.id === tid);
      if (!t) return '';
      const midY = ((n.y + t.y) / 2).toFixed(1);
      const d = `M ${n.x} ${n.y} C ${n.x} ${midY}, ${t.x} ${midY}, ${t.x} ${t.y}`;
      const bothDone = prog.cleared.includes(n.id) && prog.cleared.includes(tid);
      const active = (prog.currentNodeId === n.id || prog.cleared.includes(n.id)) && prog.available.includes(tid);
      const col = bothDone ? '#86efac' : active ? '#fef08a' : amap.accent;
      const haloOpacity = bothDone ? 0.42 : active ? 0.48 : 0.24;
      const lineOpacity = bothDone ? 0.96 : active ? 1.0 : 0.68;
      return `
        <path d="${d}" fill="none" stroke="${amap.accent}" stroke-opacity="${haloOpacity}" stroke-width="7.5" stroke-linecap="round" vector-effect="non-scaling-stroke" />
        <path d="${d}" fill="none" stroke="${col}" stroke-opacity="${lineOpacity}" stroke-width="${active ? 3.6 : 2.8}" ${bothDone || active ? '' : 'stroke-dasharray="7,6"'} stroke-linecap="round" vector-effect="non-scaling-stroke" />
      `;
    })).join('');

    host.innerHTML = `<div class="modal-bg" id="mBg"><div class="world-map-modal">
      <div style="display:flex;justify-content:space-between;align-items:center;gap:8px;flex-wrap:wrap;">
        <div>
          <h2 style="margin:0;border:none;color:${amap.accent};font-size:16px;padding:0;">${amap.name} · Atlas Map</h2>
          <div style="font-size:9.5px;color:#94a3b8;">Rule: <b style="color:#e2e8f0;">${amap.rule}</b></div>
        </div>
        <button id="mClose" class="btn-xs btn-parch">Close</button>
      </div>
      <div class="wm-realm-strip">
        ${ARENA_ORDER.map((bid, idx) => {
          const r = ARENA_MAPS[bid];
          const done = (prog.completedArenas || []).includes(bid);
          const act = bid === prog.biomeId;
          const canJump = act || done || idx === 0;
          return `<div class="wm-realm-pill ${act ? 'active' : done ? 'done' : ''}" ${canJump ? `data-wm-realm="${bid}" style="cursor:pointer;"` : ''}>${done ? '✓ ' : ''}${r.short}</div>`;
        }).join('')}
      </div>
      <div class="wm-progress-bar">
        <div class="wm-progress-fill" style="width:${pctDone}%;background:linear-gradient(90deg, ${amap.accent}, #f6cf5e);"></div>
        <div class="wm-progress-lbl">${arenaDone ? 'ARENA CONQUERED!' : `${prog.cleared.length}/${amap.nodes.length} Nodes Cleared (${pctDone}%)`}</div>
      </div>
      <div class="wm-board" style="background-image:url('${amap.bg}');">
        <div class="wm-veil"></div>
        <svg class="wm-lines" viewBox="0 0 100 100" preserveAspectRatio="none">${svgLines}</svg>
        ${amap.nodes.map((n) => {
          const st = NODE_STYLE[n.type] || NODE_STYLE.battle;
          const nClr = prog.cleared.includes(n.id);
          const nAv = prog.available.includes(n.id);
          const nCur = prog.currentNodeId === n.id;
          const cls = `wm-node ${n.type === 'boss' ? 'boss-node' : ''} ${nClr ? 'cleared' : nAv ? 'available' : 'locked'} ${nCur ? 'current-pos' : ''} ${n.id === curNode.id ? 'selected' : ''}`;
          const tCls = `wm-tag ${nClr ? 'cleared' : nAv ? 'available' : ''}`;
          return `<div class="wm-node-wrap" style="left:${n.x}%;top:${n.y}%;">
            <button class="${cls}" data-wm="${n.id}" style="background:${st.bg};" title="${n.name}">${mapNodeSvg(st.glyph, nClr ? '#86efac' : st.color, n.type === 'boss' ? 24 : 19)}</button>
            <span class="${tCls}">${nCur ? 'HERE · ' : ''}${n.short}</span>
          </div>`;
        }).join('')}
      </div>
      <div class="wm-legend">
        <span style="color:#4ade80;">● Cleared</span>
        <span style="color:#f6cf5e;">● Next Route</span>
        <span style="color:#38bdf8;">● You Are Here</span>
        <span style="color:#64748b;">● Locked</span>
      </div>
      <div class="wm-inspector">
        <div style="display:flex;align-items:center;gap:9px;min-width:170px;flex:1;">
          <div style="width:40px;height:40px;display:flex;align-items:center;justify-content:center;background:${nStyle.bg};border:2px solid ${nStyle.color};flex-shrink:0;">
            ${mapNodeSvg(nStyle.glyph, nStyle.color, 22)}
          </div>
          <div style="min-width:0;flex:1;">
            <div style="font-size:9.5px;font-weight:900;color:${nStyle.color};">
              ${nStyle.label}${curNode.threat ? ` · ${'★'.repeat(curNode.threat)}` : ''} ${isCleared ? '· CLEARED' : isAvail ? '· READY' : '· LOCKED'}
            </div>
            <div style="font-size:13.5px;font-weight:900;color:#fff4c2;">${curNode.name}</div>
            <div style="font-size:10.5px;color:#cbd5e1;">${curNode.desc}</div>
            <div style="margin-top:3px;"><span class="wm-chip">${curNode.reward}</span></div>
          </div>
        </div>
        <div style="display:flex;gap:6px;flex-shrink:0;">
          ${arenaDone && nextBiome
            ? `<button id="btnNextArena" class="btn-spin">NEXT: ${ARENA_MAPS[nextBiome].short.toUpperCase()} →</button>`
            : `<button id="btnTravelNode" class="btn-spin" ${!isAvail ? 'disabled' : ''}>${isCleared ? 'CLEARED' : !isAvail ? 'LOCKED' : nStyle.cta}</button>`}
        </div>
      </div>
    </div></div>`;
    host.querySelectorAll('[data-wm-realm]').forEach((el) => {
      el.onclick = () => {
        const bid = el.getAttribute('data-wm-realm');
        if (!bid || bid === prog.biomeId) return;
        const doneList = [...new Set(prog.completedArenas || [])];
        state.preferredBiome = bid;
        state.arenaMap = { ...createArenaMapProgress(bid), completedArenas: doneList };
        state.activeMapNodeId = null;
        state.activeMapWave = null;
        selectedMapNodeId = state.arenaMap.available[0];
        audio.click();
        showToast(`Switched to ${ARENA_MAPS[bid].name}!`, 1600);
        persist(); refreshUI(); renderModal();
      };
    });
    host.querySelectorAll('[data-wm]').forEach((b) => {
      b.onclick = () => {
        const id = b.getAttribute('data-wm');
        if (id === curNode.id && isAvail) {
          const bt = host.querySelector('#btnTravelNode');
          if (bt) bt.click();
          return;
        }
        selectedMapNodeId = id;
        audio.click();
        renderModal();
      };
    });
    const bna = host.querySelector('#btnNextArena');
    if (bna && nextBiome) {
      bna.onclick = () => {
        const doneList = [...new Set([...(prog.completedArenas || []), amap.id])];
        state.preferredBiome = nextBiome;
        state.arenaMap = { ...createArenaMapProgress(nextBiome), completedArenas: doneList };
        state.activeMapNodeId = null;
        state.activeMapWave = null;
        state.wave = ARENA_MAPS[nextBiome].startWave;
        state.economy.gold += 40;
        syncEmbersTo((meta.embers || 0) + 25);
        selectedMapNodeId = state.arenaMap.available[0];
        audio.victory();
        showToast(`Entered ${ARENA_MAPS[nextBiome].name}! +40g · +25◆`, 2600);
        persist(); refreshUI(); renderModal();
      };
    }
    const btnTravel = host.querySelector('#btnTravelNode');
    if (btnTravel) {
      btnTravel.onclick = () => {
        if (!isAvail) return;
        if (curNode.type === 'shop') {
          markMapNodeCleared(prog, curNode.id);
          const rSvc = getRng();
          state.shopState = generateShopOffers(state, rSvc.stream('rewards'), {
            extraSlot: meta.unlocks?.includes('shop_slot'),
            discountMult: meta.unlocks?.includes('shop_discount') ? 0.85 : 1.0,
          });
          syncRng(rSvc);
          audio.coin();
          modal = { type: 'shop', returnToMap: true };
          persist(); renderModal();
          return;
        }
        if (curNode.type === 'shrine') {
          markMapNodeCleared(prog, curNode.id);
          for (const u of state.units) {
            u.bonusStats.maxHp += 15;
            u.currentHp = computeEffectiveStats(u, state.relics).maxHp;
          }
          state.morale = Math.min(24, (state.morale || 0) + 6);
          addBandages(state.economy, 1);
          meta.bandagesCollected = (meta.bandagesCollected || 0) + 1;
          meta.discoveredBandage = true;
          saveMeta(meta);
          audio.heal();
          showToast(`${curNode.name}: Full Heal, +15 HP, +6 Morale & +1 Bandage!`, 2400);
          selectedMapNodeId = prog.available[0] || curNode.id;
          persist(); refreshUI(); renderModal();
          return;
        }
        if (curNode.type === 'treasure') {
          markMapNodeCleared(prog, curNode.id);
          state.economy.gold += 55;
          state.economy.wildTokens += 1;
          state.economy.essence = (state.economy.essence || 0) + 1;
          addBandages(state.economy, 2);
          meta.bandagesCollected = (meta.bandagesCollected || 0) + 2;
          meta.discoveredBandage = true;
          saveMeta(meta);
          chestLoot = [
            { name: '+55 Gold', rarity: 'rare', img: ICO.coin },
            { name: '+1 Wild', rarity: 'epic', img: ICO.wild },
            { name: '+1 Essence', rarity: 'legendary', img: ICO.gem },
            { name: '+2 Bandages', rarity: 'common', img: ICO.heart },
          ];
          audio.chest();
          modal = { type: 'chest', returnToPrep: true, returnToMap: true };
          persist(); refreshUI(); renderModal();
          return;
        }
        // Real custom Battle / Elite / exact Arena Boss wave!
        state.activeMapNodeId = curNode.id;
        state.activeMapWave = buildMapNodeWave(amap.id, curNode);
        state.wave = state.activeMapWave.wave;
        modal = null;
        audio.bossHorn();
        showToast(`${curNode.name} — Engaging!`, 2000);
        persist(); refreshUI(); startCombat();
      };
    }
  } else if (modal.type === 'map') {
    host.innerHTML = `<div class="modal-bg"><div class="modal-box">
      <h2>Choose Your Path</h2>
      <p class="muted">Next: Wave ${state.wave} — ${getWaveDef().name}</p>
      <div class="choice-grid">${state.mapChoices.map((n) => `
        <div class="choice-card" data-map="${n.id}">
          <div class="muted" style="color:${n.color};font-weight:800;font-size:10px;">${n.tag}</div>
          <div class="choice-name" style="color:${n.color};">${n.name}</div>
          <div class="choice-desc">${n.desc}</div>
        </div>`).join('')}
      </div>
    </div></div>`;
    host.querySelectorAll('[data-map]').forEach((el) => { el.onclick = () => handleMapChoice(el.getAttribute('data-map')); });
  } else if (modal.type === 'absorb') {
    const t = state.units.find((u) => u.uid === modal.targetUid);
    const f = state.units.find((u) => u.uid === modal.fodderUid);
    const g = modal.preview.gain;
    host.innerHTML = `<div class="modal-bg" id="mBg"><div class="modal-box">
      <h2>Absorb ${f.name} into ${t.name}</h2>
      <p class="muted">Choose how to consume ${f.name}:</p>
      <div class="choice-grid">
        <div class="choice-card" data-amode="stats"><div class="choice-name">1. Pure Stats</div><div class="choice-desc">+55% bonus stats (+${Math.round(g.maxHp * 1.55)} HP, +${Math.round(g.attack * 1.55)} ATK).</div></div>
        <div class="choice-card" data-amode="imprint"><div class="choice-name">2. Imprint Trait</div><div class="choice-desc">Roll a passive Imprint (Common–Legendary) + base stats.</div></div>
        <div class="choice-card" data-amode="element"><div class="choice-name">3. Element Affinity</div><div class="choice-desc">Imbue Fire (Burn), Frost (Chill), or Venom (Poison).</div></div>
        <div class="choice-card" data-amode="evolve"><div class="choice-name">4. Evolution Path</div><div class="choice-desc">Unlock branching Evolution immediately!</div></div>
      </div>
      <div class="modal-btns"><button id="mClose" class="btn-parch">Cancel</button></div>
    </div></div>`;
    host.querySelectorAll('[data-amode]').forEach((el) => {
      el.onclick = () => commitAbsorb(modal.targetUid, modal.fodderUid, el.getAttribute('data-amode'));
    });
  } else if (modal.type === 'evolve') {
    const u = state.units.find((x) => x.uid === modal.unitUid);
    const branches = UNITS[u.baseId].evolutions.map((id) => EVOLUTIONS[id]);
    host.innerHTML = `<div class="modal-bg" id="mBg"><div class="modal-box">
      <h2>Evolve ${esc(u.name)}</h2>
      <div class="choice-grid">${branches.map((b) => `
        <div class="choice-card" data-ev="${b.id}">
          <img src="${getSpriteDataUrl(b.id, 3)}" />
          <div class="choice-name" style="color:${b.color}">${b.name}</div>
          <div class="muted">${b.branch}</div>
          <div class="choice-desc"><b>${b.ability.name}:</b> ${b.ability.desc}</div>
        </div>`).join('')}
      </div>
      <div class="modal-btns"><button id="mClose" class="btn-ghost">Later</button></div>
    </div></div>`;
    host.querySelectorAll('[data-ev]').forEach((el) => { el.onclick = () => commitEvolution(modal.unitUid, el.getAttribute('data-ev')); });
  } else if (modal.type === 'chest') {
    // Shot #4: Treasure Chest Bonus Reveal Wheel!
    const orbs = chestLoot || [];
    host.innerHTML = `<div class="modal-bg"><div class="chest-modal">
      <div class="chest-title">Bonus!</div>
      <div class="loot-arc">${orbs.map((o) => `
        <div class="loot-orb">
          <div class="orb-ring ${o.rarity}"><img src="${o.img}" /></div>
          <div style="font-size:10px;font-weight:900;">${o.name}</div>
          <div style="font-size:8.5px;color:#94a3b8;">[ ${o.rarity.toUpperCase()} ]</div>
        </div>`).join('')}
      </div>
      <div class="chest-sun"><div class="chest-pixel"></div></div>
      <button id="btnChestClose" class="btn-spin" style="width:140px;">Continue</button>
    </div></div>`;
    host.querySelector('#btnChestClose').onclick = () => {
      const goMap = Boolean(modal?.returnToMap && state?.arenaMap);
      const goPrep = modal?.returnToPrep;
      if (goMap) {
        selectedMapNodeId = state.arenaMap.available[0] || state.arenaMap.currentNodeId;
        modal = { type: 'world_map' };
      } else {
        modal = goPrep ? null : { type: 'reward' };
      }
      audio.click();
      renderModal();
    };
  } else if (modal.type === 'reward') {
    // Shot #3: Sleek Dark-Gold 3-Card Level-Up / Reward Modal!
    host.innerHTML = `<div class="modal-bg"><div class="reward-dark-box">
      <h2>Wave ${state.wave} Cleared · Rank <span style="color:${state.lastGrade === 'S' ? '#facc15' : state.lastGrade === 'A' ? '#4ade80' : '#cbd5e1'};">${state.lastGrade || 'B'}</span></h2>
      <div style="font-size:11px;color:#7dd3fc;margin:-6px 0 8px;">${state.lastBonusText || ''}</div>
      <div class="reward-dark-grid">${state.rewardChoices.map((c, i) => `
        <div class="reward-dark-card" data-rw="${i}">
          <div class="reward-art-frame"><img src="${c.type === 'unit_recruit' ? getSpriteDataUrl(c.id, 3) : c.type === 'core' ? ICO.gem : c.type === 'relic' ? ICO.coin : ICO.sword}" /></div>
          <div style="font-weight:900;font-size:13px;color:${c.color};">${c.name}</div>
          <div style="font-size:10.5px;color:#d6ccd2;line-height:1.35;">${c.desc}</div>
          <div style="font-size:9px;color:#bfb2b6;margin-top:auto;">[ ${c.rarity.toUpperCase()} ]</div>
        </div>`).join('')}
      </div>
      <button id="mSkip" class="btn-skip-pill">SKIP (+20g)</button>
    </div></div>`;
    host.querySelectorAll('[data-rw]').forEach((el) => { el.onclick = () => chooseReward(state.rewardChoices[Number(el.getAttribute('data-rw'))]); });
    host.querySelector('#mSkip').onclick = () => { state.economy.gold += 20; advanceAfterReward(); };
  } else if (modal.type === 'stats') {
    const saved = loadBattleReports(account.id);
    const maxDmg = Math.max(1, ...lastBattleReport.map((r) => r.damage));
    host.innerHTML = `<div class="modal-bg" id="mBg"><div class="modal-box" style="max-width:480px;">
      <h2>Last Battle Report</h2>
      ${lastBattleReport.length === 0 ? '<p class="muted">Fight a wave to record unit damage and healing.</p>' : lastBattleReport.map((r) => `
        <div class="dmg-bar-row">
          <span style="display:flex;align-items:center;gap:4px;"><img src="${getSpriteDataUrl(r.spriteId, 2)}" style="width:20px;height:20px;image-rendering:pixelated;" />${r.name.split(' ')[0]}</span>
          <div class="dmg-track"><div class="dmg-fill" style="width:${Math.round((r.damage / maxDmg) * 100)}%"></div></div>
          <b style="text-align:right;">${r.damage}</b>
        </div>
        ${r.healing > 0 ? `<div class="dmg-bar-row"><span class="muted">Heal</span><div class="dmg-track"><div class="dmg-fill heal" style="width:${Math.round((r.healing / maxDmg) * 100)}%"></div></div><span style="text-align:right;">+${r.healing}</span></div>` : ''}
      `).join('')}
      <div class="muted" style="margin-top:8px;font-size:10px;">Total Saved Reports: <b>${saved.length}</b></div>
      <div class="modal-btns">
        <button id="btnAllReports" class="btn-sky">All Saved Reports</button>
        <button id="mClose" class="btn-spin">Close</button>
      </div>
    </div></div>`;
    const ar = host.querySelector('#btnAllReports');
    if (ar) ar.onclick = () => { accountTab = 'reports'; modal = { type: 'account' }; audio.tab(); renderModal(); };
  } else if (modal.type === 'codex') {
    const tabs = [['units', 'Units'], ['bosses', 'Bosses'], ['cores', 'Cores'], ['rivals', 'Rivals'], ['trophies', 'Trophies']];
    const discUnits = new Set(meta.discoveredUnits || []);
    const discEvos = new Set(meta.discoveredEvolutions || []);
    const discBosses = new Set(meta.discoveredBosses || []);
    const discCores = new Set(meta.discoveredCores || []);
    const discRelics = new Set(meta.discoveredRelics || []);
    const discEquip = new Set(meta.discoveredEquipment || []);
    const totalItems = Object.keys(UNITS).length + Object.keys(BOSSES).length + Object.keys(CORES).length + Object.keys(RELICS).length + Object.keys(EQUIPMENT).length;
    const totalFound = discUnits.size + discBosses.size + discCores.size + discRelics.size + discEquip.size;
    const colPct = Math.min(100, Math.round((totalFound / Math.max(1, totalItems)) * 100));
    let leftHtml = '';
    let rightHtml = '';
    if (codexTab === 'units') {
      const list = Object.values(UNITS);
      if (!UNITS[codexSelectedId]) codexSelectedId = list[0].id;
      const sel = UNITS[codexSelectedId];
      leftHtml = `<div class="muted" style="font-size:10px;margin-bottom:4px;">Found ${discUnits.size}/${list.length} Units · ${discEvos.size} Evolutions</div><div class="book-grid">${list.map((u) => `
        <div class="book-slot ${u.id === sel.id ? 'active' : ''}" data-csel="${u.id}" style="${discUnits.has(u.id) ? 'border-color:#4ade80;' : 'opacity:0.65;'}">
          <img src="${getSpriteDataUrl(u.id, 2)}" />
          <span>${discUnits.has(u.id) ? '✓ ' : ''}${u.name}</span>
        </div>`).join('')}</div>`;
      rightHtml = `
        <div style="display:flex;align-items:center;gap:10px;">
          <img src="${getSpriteDataUrl(sel.id, 3)}" style="width:48px;height:48px;image-rendering:pixelated;border:2px solid var(--ink);background:#f5ecd0;" />
          <div><div style="font-weight:900;font-size:15px;">${sel.name} ${discUnits.has(sel.id) ? '✓' : ''}</div><div class="muted">${sel.role.toUpperCase()} · ${sel.faction}</div></div>
        </div>
        <div style="display:flex;flex-wrap:wrap;gap:4px;margin:8px 0;font-size:10.5px;">
          <span class="choice-card" style="padding:3px 6px;box-shadow:none;">HP ${sel.stats.maxHp}</span>
          <span class="choice-card" style="padding:3px 6px;box-shadow:none;">ATK ${sel.stats.attack}</span>
          <span class="choice-card" style="padding:3px 6px;box-shadow:none;">SPD ${sel.stats.attackSpeed}</span>
          <span class="choice-card" style="padding:3px 6px;box-shadow:none;">ARM ${sel.stats.armor}</span>
        </div>
        <div class="muted" style="margin-bottom:8px;"><b>${sel.ability.name}:</b> ${sel.ability.desc}</div>
        <div class="muted"><b>Evolutions:</b><br/>${sel.evolutions.map((eid) => `${discEvos.has(eid) ? '✓ ' : '○ '}${EVOLUTIONS[eid].name} (${EVOLUTIONS[eid].branch})`).join('<br/>')}</div>
      `;
    } else if (codexTab === 'bosses') {
      const list = Object.values(BOSSES);
      if (!BOSSES[codexSelectedId]) codexSelectedId = list[0].id;
      const sel = BOSSES[codexSelectedId];
      leftHtml = `<div class="muted" style="font-size:10px;margin-bottom:4px;">Defeated ${discBosses.size}/${list.length} Bosses</div><div class="book-grid">${list.map((b) => `
        <div class="book-slot ${b.id === sel.id ? 'active' : ''}" data-csel="${b.id}" style="${discBosses.has(b.id) ? 'border-color:#4ade80;' : 'opacity:0.7;'}">
          <img src="${getSpriteDataUrl(b.id, 2)}" />
          <span>${discBosses.has(b.id) ? '✓ ' : ''}${b.name.split(' ')[1] || b.name}</span>
        </div>`).join('')}</div>`;
      rightHtml = `
        <div style="display:flex;align-items:center;gap:10px;">
          <img src="${getSpriteDataUrl(sel.id, 2)}" style="width:52px;height:52px;image-rendering:pixelated;border:2px solid var(--ink);background:#f5ecd0;" />
          <div><div style="font-weight:900;font-size:15px;">${sel.name} ${discBosses.has(sel.id) ? '✓' : ''}</div><div class="muted">${sel.title}</div></div>
        </div>
        <p class="muted" style="margin-top:8px;">HP ${sel.stats.maxHp} · ATK ${sel.stats.attack}</p>
        <p class="muted">${sel.desc}</p>
      `;
    } else if (codexTab === 'cores') {
      leftHtml = `<div class="muted" style="font-size:10px;margin-bottom:4px;">Cores ${discCores.size}/${Object.keys(CORES).length} · Relics ${discRelics.size}/${Object.keys(RELICS).length} · Gear ${discEquip.size}/${Object.keys(EQUIPMENT).length}</div>`
        + Object.values(CORES).map((c) => `<div style="padding:4px 0;border-bottom:1px solid var(--parch-shade);font-size:11px;">${discCores.has(c.id) ? '✓ ' : '○ '}<b>${c.name}</b> — ${c.desc}</div>`).join('')
        + `<div style="margin-top:6px;font-weight:900;font-size:11px;">Relics &amp; Gear</div>`
        + Object.values(RELICS).map((r) => `<div style="padding:3px 0;font-size:10.5px;">${discRelics.has(r.id) ? '✓ ' : '○ '}<b>${r.name}</b></div>`).join('')
        + Object.values(EQUIPMENT).map((eq) => `<div style="padding:3px 0;font-size:10.5px;">${discEquip.has(eq.id) ? '✓ ' : '○ '}<b>${eq.name}</b></div>`).join('')
        + `<div class="bandage-codex-card"><b>🩹 Health Bandage</b> ${meta.discoveredBandage !== false ? '✓' : '○'}<br/>Stock: <b>${state?.economy?.bandages ?? 0}</b> · Collected: <b>${meta.bandagesCollected || 0}</b> · Revives: <b>${meta.bandagesRevived || 0}</b><br/><span class="muted">Revives a fallen hero mid-fight at 60% HP (or heals +45% HP). Earn from Wave Clears, Bosses, Reward Packs, Jackpots, Coins×3, Shrines, Treasure Chests, Forge Shop &amp; Vault!</span></div>`;
      rightHtml = `<div style="font-size:10.5px;max-height:280px;overflow-y:auto;"><b>Synergies (${SYNERGIES.length})</b>${SYNERGIES.map((s) => `<div style="padding:4px 0;border-bottom:1px solid var(--parch-shade);"><b>${s.name}</b><br/><span class="muted">${s.parts}</span> — ${s.effect}</div>`).join('')}</div>`;
    } else if (codexTab === 'rivals') {
      leftHtml = RIVALS.slice(0, 3).map((r) => `<div style="padding:6px 0;border-bottom:1px solid var(--parch-shade);font-size:11px;"><b>${r.name}</b> (${r.theme})<br/><span class="muted">${r.desc}</span></div>`).join('');
      rightHtml = RIVALS.slice(3).map((r) => `<div style="padding:6px 0;border-bottom:1px solid var(--parch-shade);font-size:11px;"><b>${r.name}</b> (${r.theme})<br/><span class="muted">${r.desc}</span></div>`).join('');
    } else {
      const owned = new Set(meta.achievements || []);
      leftHtml = `<div class="muted" style="font-size:10px;margin-bottom:4px;">Trophies ${owned.size}/${ACHIEVEMENTS.length}</div>` + ACHIEVEMENTS.slice(0, 4).map((a) => `<div style="padding:5px 0;border-bottom:1px solid var(--parch-shade);font-size:11px;">${owned.has(a.id) ? '★' : '○'} <b>${a.name}</b><br/><span class="muted">${a.desc}</span></div>`).join('');
      rightHtml = ACHIEVEMENTS.slice(4).map((a) => `<div style="padding:5px 0;border-bottom:1px solid var(--parch-shade);font-size:11px;">${owned.has(a.id) ? '★' : '○'} <b>${a.name}</b><br/><span class="muted">${a.desc}</span></div>`).join('');
    }
    host.innerHTML = `<div class="modal-bg" id="mBg"><div class="modal-box" style="max-width:680px;">
      <div style="display:flex;justify-content:space-between;align-items:center;gap:6px;flex-wrap:wrap;margin-bottom:6px;">
        <h2 style="margin:0;border:none;padding:0;">Collection (${totalFound}/${totalItems} · ${colPct}%)</h2>
        <div style="display:flex;gap:4px;">${tabs.map(([id, lbl]) => `<button class="btn-xs ${codexTab === id ? 'btn-active' : 'btn-parch'}" data-ctab="${id}">${lbl}</button>`).join('')}</div>
      </div>
      <div class="xp-bar" style="margin-bottom:8px;height:10px;"><div class="xp-fill" style="width:${colPct}%"></div></div>
      <div class="spellbook">
        <div class="book-page book-left">${leftHtml}</div>
        <div class="book-page">${rightHtml}</div>
      </div>
      <div class="modal-btns"><button id="mClose" class="btn-spin">Close</button></div>
    </div></div>`;
    host.querySelectorAll('[data-ctab]').forEach((b) => { b.onclick = () => { codexTab = b.getAttribute('data-ctab'); audio.click(); renderModal(); }; });
    host.querySelectorAll('[data-csel]').forEach((b) => { b.onclick = () => { codexSelectedId = b.getAttribute('data-csel'); audio.click(); renderModal(); }; });
  } else if (modal.type === 'delete_account') {
    const cs = getSyncStatus();
    host.innerHTML = `<div class="modal" style="max-width:460px;">
      <h3 style="color:#ff6b6b;">DELETE ACCOUNT REQUEST</h3>
      <div class="muted" style="font-size:11px;margin-bottom:8px;">Submit a request to permanently delete <b>${esc(account.username)}</b> (${esc(cs.email || '')}) and its saved cloud data.</div>
      <label class="muted" style="font-size:10px;display:block;margin-bottom:3px;">Reason</label>
      <select id="delReasonSel" class="acc-input" style="width:100%;margin-bottom:8px;">
        <option value="privacy">Privacy / Data removal</option>
        <option value="switching_account">Switching to another account</option>
        <option value="taking_break">Taking a break</option>
        <option value="bugs">Bugs / technical issues</option>
        <option value="other">Other</option>
      </select>
      <label class="muted" style="font-size:10px;display:block;margin-bottom:3px;">Details (optional)</label>
      <textarea id="delDetailsInp" class="acc-input" rows="3" maxlength="1000" placeholder="Add any note..." style="width:100%;margin-bottom:8px;"></textarea>
      <label class="muted" style="font-size:10px;display:block;margin-bottom:3px;">Type <b>DELETE</b> to confirm</label>
      <input id="delConfirmInp" class="acc-input" type="text" maxlength="16" placeholder="DELETE" style="width:100%;margin-bottom:8px;" />
      <div id="delStatusMsg" style="font-size:11px;min-height:16px;margin-bottom:8px;"></div>
      <div style="display:flex;gap:8px;justify-content:space-between;">
        <button id="delBackBtn" class="btn-xs btn-parch">Back</button>
        <button id="delSubmitBtn" class="btn-xs btn-fight">Submit Delete Request</button>
      </div>
    </div>`;
    host.querySelector('#delBackBtn').onclick = () => { modal = { type: 'account' }; renderModal(); };
    const subBtn = host.querySelector('#delSubmitBtn');
    const msgEl = host.querySelector('#delStatusMsg');
    subBtn.onclick = async () => {
      const cf = (host.querySelector('#delConfirmInp').value || '').trim().toUpperCase();
      if (cf !== 'DELETE') {
        msgEl.style.color = '#ff6b6b';
        msgEl.textContent = 'Please type DELETE to confirm.';
        return;
      }
      subBtn.disabled = true; subBtn.textContent = 'Submitting...';
      msgEl.style.color = '#f6cf5e'; msgEl.textContent = 'Sending request...';
      const r = await submitDeletionRequest(
        host.querySelector('#delReasonSel').value,
        host.querySelector('#delDetailsInp').value,
        account.username
      );
      if (r.ok) {
        msgEl.style.color = '#42d88a';
        msgEl.textContent = 'Request submitted! It is now recorded in Supabase.';
        subBtn.textContent = 'Request Sent';
        showToast('Deletion request submitted!');
      } else {
        msgEl.style.color = '#ff6b6b';
        msgEl.textContent = r.error || 'Could not submit request.';
        subBtn.disabled = false; subBtn.textContent = 'Submit Delete Request';
      }
    };
  } else if (modal.type === 'pause') {
    host.innerHTML = `<div class="modal-bg" id="mBg"><div class="modal-box" style="max-width:320px;">
      <h2>Paused</h2>
      <div style="display:flex;flex-direction:column;gap:8px;margin-top:10px;">
        <button id="mClose" class="btn-spin">Resume</button>
        <button id="mSave" class="btn-sky">Save & Menu</button>
        <button id="mGiveUp" class="btn-fight">Forfeit Run</button>
      </div>
    </div></div>`;
    host.querySelector('#mSave').onclick = () => { persist(); paused = false; modal = null; screen = 'menu'; render(); };
    host.querySelector('#mGiveUp').onclick = () => {
      meta.runsPlayed++; meta.bestWave = Math.max(meta.bestWave, state.wave); saveMeta(meta);
      clearRun(); paused = false; state.result = 'defeat'; state.resultReason = 'Run forfeited.'; modal = null; screen = 'results'; render();
    };
  }

  const mc = host.querySelector('#mClose');
  if (mc) mc.onclick = closeModal;
  const mb = host.querySelector('#mBg');
  if (mb) mb.onclick = (e) => { if (e.target === mb) closeModal(); };
}

window.addEventListener('pointerdown', () => { audio.unlock(); }, { once: true });
window.addEventListener('resize', () => {
  if (coverFx) coverFx.resize();
  if (battleRenderer) battleRenderer.resize();
  if (slotRenderer) slotRenderer.resize();
});

window.addEventListener('keydown', (e) => {
  if (e.target && ['INPUT', 'TEXTAREA', 'SELECT'].includes(e.target.tagName)) return;
  if (screen === 'menu' || screen === 'results') return;
  const k = e.key.toLowerCase();
  if (k === 'escape') {
    if (modal) closeModal();
    else { absorbMode = false; rallyMode = false; wildConvertMode = false; nudgeMode = false; rotateMode = false; refreshUI(); }
  } else if (k === ' ' && !modal && screen === 'combat' && combatSim) {
    e.preventDefault();
    const rngSvc = getRng();
    const res = triggerForgeSurge(combatSim, rngSvc.stream('combat'));
    syncRng(rngSvc);
    if (res.ok) refreshUI();
  } else if (['arrowleft', 'arrowright', 'arrowup', 'arrowdown'].includes(k) && !modal && screen === 'combat' && combatSim) {
    e.preventDefault();
    const mover = combatSim.allies.find((a) => a.alive && a.uid === selectedUnitUid) || combatSim.allies.find((a) => a.alive);
    if (mover) {
      selectedUnitUid = mover.uid;
      const dx = k === 'arrowleft' ? -0.75 : k === 'arrowright' ? 0.75 : 0;
      const dy = k === 'arrowup' ? -0.65 : k === 'arrowdown' ? 0.65 : 0;
      commandUnitMove(combatSim, mover.uid, mover.x + dx, mover.y + dy);
    }
  } else if (k === ' ' && !modal && screen === 'prep') { e.preventDefault(); handleSpin(); }
  else if (k === 'enter' && !modal && screen === 'prep') { e.preventDefault(); startCombat(); }
  else if (['q', 'w', 'e', 'r'].includes(k) && !modal && state) {
    const map = { q: ['vanguard', 26], w: ['ironclad', 30], e: ['skirmisher', 32], r: ['arcanist', 36] };
    const [uid, cost] = map[k];
    if (state.units.length >= state.armyCap) showToast('Army cap reached!');
    else if (!spendGold(state.economy, cost)) showToast(`Need ${cost}g.`);
    else { summonUnitOrShard(uid, 'Ledger'); audio.match(); persist(); refreshUI(); }
  }
  else if (k === '1' && !modal) handleColReroll(0);
  else if (k === '2' && !modal) handleColReroll(1);
  else if (k === '3' && !modal) handleColReroll(2);
  else if (k === 'p') { modal ? closeModal() : openModal('pause'); }
  else if (k === 'c') openModal('codex');
  else if (k === 's' && screen === 'prep') {
    if (!state.shopState) {
      const rSvc = getRng();
      state.shopState = generateShopOffers(state, rSvc.stream('rewards'), {
        extraSlot: meta.unlocks?.includes('shop_slot'),
        discountMult: meta.unlocks?.includes('shop_discount') ? 0.85 : 1.0,
      });
      syncRng(rSvc);
    }
    openModal('shop');
  }
});

render();
// Non-blocking startup update check (4s timeout, silent offline fail)
checkForUpdate().then((info) => {
  if (info && screen === 'menu' && !modal) {
    modal = { type: 'update', info };
    renderModal();
  }
}).catch(() => {});
