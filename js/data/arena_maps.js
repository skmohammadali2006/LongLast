/**
 * LongLast — Full 10-Node Branching World Maps & Encounter Generator for ALL 4 Arenas.
 * Every arena guarantees its own biome theme, exact Boss, curved SVG routes,
 * crisp inline SVG node icons, short mobile-safe labels, and real working rewards.
 */
import { BOSSES } from './content.js';

export const ARENA_ORDER = ['ashen_sanctum', 'deep_cavern', 'redrock_canyon', 'frostveil_citadel', 'sky_citadel', 'sunken_sanctum', 'obsidian_caldera', 'starlight_nexus'];

export const ARENA_MAPS = {
  ashen_sanctum: {
    id: 'ashen_sanctum',
    name: 'Sunlit Glade',
    short: 'Glade',
    bg: 'assets/bg_meadow.jpg',
    accent: '#4ade80',
    rule: '+10% Heal Potency',
    startWave: 1,
    baseScale: 1.15,
    enemies: ['ash_crawler', 'obsidian_guard', 'cinder_bolt'],
    bossId: 'gatebreaker',
    nodes: [
      { id: 'g1',  row: 0, x: 50, y: 90, type: 'battle',   name: 'Oak Crossing',    short: 'Oak Cross',  next: ['g2', 'g3'], threat: 1, reward: '+40g',                 desc: 'Scout vanguard along the sunlit road.' },
      { id: 'g2',  row: 1, x: 25, y: 73, type: 'treasure', name: 'Millbrook Cache', short: 'Mill Cache', next: ['g4'],       threat: 0, reward: '+55g · +1 Wild · +1◆', desc: 'Open a hidden merchant supply chest.' },
      { id: 'g3',  row: 1, x: 75, y: 73, type: 'elite',    name: 'Goblin Bridge',   short: 'Bridge',     next: ['g4', 'g5'], threat: 2, reward: '+65g · +1R · +1◆',     desc: 'Tough ambush defending the stone bridge.' },
      { id: 'g4',  row: 2, x: 27, y: 55, type: 'shop',     name: 'Meadow Merchant', short: 'Merchant',   next: ['g6'],       threat: 0, reward: 'Forge Shop',           desc: 'Spend Gold & Essence on gear and cores.' },
      { id: 'g5',  row: 2, x: 73, y: 55, type: 'shrine',   name: 'Sunlit Shrine',   short: 'Shrine',     next: ['g6', 'g7'], threat: 0, reward: 'Full Heal · +15 HP',   desc: 'Restore squad HP, +15 Max HP & +6 Morale.' },
      { id: 'g6',  row: 3, x: 24, y: 38, type: 'battle',   name: 'Bramble Outpost', short: 'Outpost',    next: ['g8'],       threat: 2, reward: '+50g',                 desc: 'Crossbow scouts hold the bramble wall.' },
      { id: 'g7',  row: 3, x: 76, y: 38, type: 'treasure', name: 'Ranger Stash',    short: 'Stash',      next: ['g8', 'g9'], threat: 0, reward: '+55g · +1 Wild · +1◆', desc: 'Claim a forgotten ranger cache.' },
      { id: 'g8',  row: 4, x: 32, y: 22, type: 'elite',    name: 'Iron Watch',      short: 'Iron Watch', next: ['g10'],      threat: 3, reward: '+65g · +1R · +1◆',     desc: 'Armored orc shield wall guarding the keep.' },
      { id: 'g9',  row: 4, x: 68, y: 22, type: 'shrine',   name: 'Dawn Fountain',   short: 'Fountain',   next: ['g10'],      threat: 0, reward: 'Full Heal · +15 HP',   desc: 'Final blessing before the Gatebreaker siege.' },
      { id: 'g10', row: 5, x: 50, y: 9,  type: 'boss',     name: 'Gatebreaker Keep',short: 'Gatebreaker',next: [],           threat: 4, reward: '+95g · +25◆ · Next',   bossId: 'gatebreaker', desc: 'BOSS: Defeat The Gatebreaker!' },
    ],
  },
  deep_cavern: {
    id: 'deep_cavern',
    name: 'Deep Cavern',
    short: 'Cavern',
    bg: 'assets/bg_cavern.jpg',
    accent: '#38bdf8',
    rule: '+10% MAG & Spirit',
    startWave: 4,
    baseScale: 1.60,
    enemies: ['ash_crawler', 'null_hexer', 'shade_blade', 'obsidian_guard'],
    bossId: 'mirror_queen',
    nodes: [
      { id: 'c1',  row: 0, x: 50, y: 90, type: 'battle',   name: 'Sunken Stairs',    short: 'Stairs',     next: ['c2', 'c3'], threat: 2, reward: '+50g',                 desc: 'Descent into the echoing slate vaults.' },
      { id: 'c2',  row: 1, x: 25, y: 73, type: 'shrine',   name: 'Echo Spring',      short: 'Spring',     next: ['c4'],       threat: 0, reward: 'Full Heal · +15 HP',   desc: 'Luminous cave spring restores your squad.' },
      { id: 'c3',  row: 1, x: 75, y: 73, type: 'battle',   name: 'Hexer Gallery',    short: 'Gallery',    next: ['c4', 'c5'], threat: 2, reward: '+55g',                 desc: 'Arcane disruptors guard the gallery.' },
      { id: 'c4',  row: 2, x: 27, y: 55, type: 'elite',    name: 'Crystal Vein',     short: 'Crystals',   next: ['c6'],       threat: 3, reward: '+65g · +1R · +1◆',     desc: 'Elite cavern ambush · big loot payout.' },
      { id: 'c5',  row: 2, x: 73, y: 55, type: 'shop',     name: 'Underground Stall',short: 'Stall',      next: ['c7'],       threat: 0, reward: 'Forge Shop',           desc: 'Rare cores & enchanted vault gear.' },
      { id: 'c6',  row: 3, x: 24, y: 38, type: 'treasure', name: 'Mimic Hoard',      short: 'Hoard',      next: ['c8'],       threat: 0, reward: '+55g · +1 Wild · +1◆', desc: 'Unlock a gleaming underground vault chest.' },
      { id: 'c7',  row: 3, x: 76, y: 38, type: 'elite',    name: 'Shadow Pit',       short: 'Shadow Pit', next: ['c8', 'c9'], threat: 3, reward: '+65g · +1R · +1◆',     desc: 'Void assassins strike from the dark.' },
      { id: 'c8',  row: 4, x: 32, y: 22, type: 'shrine',   name: 'Lantern Altar',    short: 'Altar',      next: ['c10'],      threat: 0, reward: 'Full Heal · +15 HP',   desc: 'Full Heal & +15 Max HP before the boss.' },
      { id: 'c9',  row: 4, x: 68, y: 22, type: 'shop',     name: 'Relic Smith',      short: 'Smith',      next: ['c10'],      threat: 0, reward: 'Forge Shop',           desc: 'Final upgrades before Mirror Vault.' },
      { id: 'c10', row: 5, x: 50, y: 9,  type: 'boss',     name: 'Mirror Vault',     short: 'Mirror Queen',next: [],          threat: 4, reward: '+95g · +25◆ · Next',   bossId: 'mirror_queen', desc: 'BOSS: Defeat The Mirror Queen!' },
    ],
  },
  redrock_canyon: {
    id: 'redrock_canyon',
    name: 'Redrock Canyon',
    short: 'Canyon',
    bg: 'assets/bg_canyon.jpg',
    accent: '#fb923c',
    rule: 'Enhanced Burn DoT',
    startWave: 7,
    baseScale: 2.10,
    enemies: ['obsidian_guard', 'cinder_bolt', 'ember_mender', 'shard_mimic'],
    bossId: 'ash_colossus',
    nodes: [
      { id: 'r1',  row: 0, x: 50, y: 90, type: 'battle',   name: 'Dust Trail',       short: 'Dust Trail', next: ['r2', 'r3'], threat: 3, reward: '+60g',                 desc: 'Raiders strike along the redrock trail.' },
      { id: 'r2',  row: 1, x: 25, y: 73, type: 'shop',     name: 'Caravan Tent',     short: 'Caravan',    next: ['r4'],       threat: 0, reward: 'Forge Shop',           desc: 'Desert merchant with forged steel wares.' },
      { id: 'r3',  row: 1, x: 75, y: 73, type: 'treasure', name: 'Fossil Cache',     short: 'Fossils',    next: ['r4', 'r5'], threat: 0, reward: '+55g · +1 Wild · +1◆', desc: 'Buried chest beside ancient giant ribs.' },
      { id: 'r4',  row: 2, x: 27, y: 55, type: 'elite',    name: 'Canyon Ambush',    short: 'Ambush',     next: ['r6'],       threat: 4, reward: '+65g · +1R · +1◆',     desc: 'Scorched veterans · generous bonus loot.' },
      { id: 'r5',  row: 2, x: 73, y: 55, type: 'shrine',   name: 'Mirage Oasis',     short: 'Oasis',      next: ['r7'],       threat: 0, reward: 'Full Heal · +15 HP',   desc: 'Full Heal, +15 Max HP & +6 Morale.' },
      { id: 'r6',  row: 3, x: 24, y: 38, type: 'battle',   name: 'Mesa Pass',        short: 'Mesa Pass',  next: ['r8'],       threat: 3, reward: '+65g',                 desc: 'Hold the sunlit sandstone ridge.' },
      { id: 'r7',  row: 3, x: 76, y: 38, type: 'elite',    name: 'Bone Gorge',       short: 'Bone Gorge', next: ['r8', 'r9'], threat: 4, reward: '+65g · +1R · +1◆',     desc: 'Elite ambush with treasure hoard.' },
      { id: 'r8',  row: 4, x: 32, y: 22, type: 'treasure', name: 'Sun Vault',        short: 'Sun Vault',  next: ['r10'],      threat: 0, reward: '+55g · +1 Wild · +1◆', desc: 'Ancient ember chest sealed in stone.' },
      { id: 'r9',  row: 4, x: 68, y: 22, type: 'shrine',   name: 'Forge Idol',       short: 'Forge Idol', next: ['r10'],      threat: 0, reward: 'Full Heal · +15 HP',   desc: 'Power up before the crater boss.' },
      { id: 'r10', row: 5, x: 50, y: 9,  type: 'boss',     name: 'Colossus Crater',  short: 'Ash Colossus',next: [],          threat: 5, reward: '+95g · +25◆ · Next',   bossId: 'ash_colossus', desc: 'BOSS: Defeat The Ash Colossus!' },
    ],
  },
  frostveil_citadel: {
    id: 'frostveil_citadel',
    name: 'Frostveil Citadel',
    short: 'Frostveil',
    bg: 'assets/bg_winter.jpg',
    accent: '#7dd3fc',
    rule: 'Enemy Chill -10% SPD',
    startWave: 10,
    baseScale: 2.65,
    enemies: ['obsidian_guard', 'rift_caller', 'null_hexer', 'shade_blade'],
    bossId: 'time_warden',
    nodes: [
      { id: 'f1',  row: 0, x: 50, y: 90, type: 'battle',   name: 'Snowline Gate',    short: 'Snow Gate',  next: ['f2', 'f3'], threat: 3, reward: '+70g',                 desc: 'Break through the winter outer guard.' },
      { id: 'f2',  row: 1, x: 25, y: 73, type: 'shrine',   name: 'Hearth Camp',      short: 'Hearth',     next: ['f4'],       threat: 0, reward: 'Full Heal · +15 HP',   desc: 'Warm campfire restores your entire squad.' },
      { id: 'f3',  row: 1, x: 75, y: 73, type: 'elite',    name: 'Frozen Watch',     short: 'Frost Watch',next: ['f4', 'f5'], threat: 4, reward: '+65g · +1R · +1◆',     desc: 'Elite frost guards hold the cliffside.' },
      { id: 'f4',  row: 2, x: 27, y: 55, type: 'treasure', name: 'Glacier Vault',    short: 'Ice Vault',  next: ['f6'],       threat: 0, reward: '+55g · +1 Wild · +1◆', desc: 'Claim frozen relics from the vault.' },
      { id: 'f5',  row: 2, x: 73, y: 55, type: 'shop',     name: 'Summit Trader',    short: 'Trader',     next: ['f7'],       threat: 0, reward: 'Forge Shop',           desc: 'Final market before the high spire.' },
      { id: 'f6',  row: 3, x: 24, y: 38, type: 'battle',   name: 'Pine Approach',    short: 'Pine Ridge', next: ['f8'],       threat: 4, reward: '+75g',                 desc: 'Snow-laden ambush along the pines.' },
      { id: 'f7',  row: 3, x: 76, y: 38, type: 'elite',    name: 'Frost Bridge',     short: 'Ice Bridge', next: ['f8', 'f9'], threat: 4, reward: '+65g · +1R · +1◆',     desc: 'Hold the icy crossing under heavy fire!' },
      { id: 'f8',  row: 4, x: 32, y: 22, type: 'shop',     name: 'Armory Alcove',    short: 'Armory',     next: ['f10'],      threat: 0, reward: 'Forge Shop',           desc: 'Stock up before climbing Time Spire.' },
      { id: 'f9',  row: 4, x: 68, y: 22, type: 'shrine',   name: 'Aether Brazier',   short: 'Brazier',    next: ['f10'],      threat: 0, reward: 'Full Heal · +15 HP',   desc: 'Full Heal & +15 Max HP before finale.' },
      { id: 'f10', row: 5, x: 50, y: 9,  type: 'boss',     name: 'Time Spire',       short: 'Time Warden',next: [],           threat: 5, reward: 'Campaign Victory!',    bossId: 'time_warden', desc: 'FINAL BOSS: Defeat The Time Warden!' },
    ],
  },
  sky_citadel: {
    id: 'sky_citadel', name: 'Sky Citadel', short: 'Sky', bg: 'assets/bg_sky.jpg', accent: '#fde047',
    rule: '+10% SPD & +12% Crit', startWave: 1, baseScale: 1.35, enemies: ['cinder_bolt', 'obsidian_guard', 'ash_crawler'], bossId: 'gatebreaker',
    nodes: [
      { id: 's1', row: 0, x: 50, y: 90, type: 'battle', name: 'Cloud Terrace', short: 'Terrace', next: ['s2', 's3'], threat: 2, reward: '+50g', desc: 'Wind-swept marble approach.' },
      { id: 's2', row: 1, x: 25, y: 73, type: 'treasure', name: 'Gilded Reliquary', short: 'Reliquary', next: ['s4'], threat: 0, reward: '+60g · +1 Wild', desc: 'Open a golden sky chest.' },
      { id: 's3', row: 1, x: 75, y: 73, type: 'elite', name: 'Gale Archway', short: 'Gale Arch', next: ['s4', 's5'], threat: 3, reward: '+70g · +1R · +1◆', desc: 'Airborne crossbow ambush.' },
      { id: 's4', row: 2, x: 27, y: 55, type: 'shop', name: 'Cloud Bazaar', short: 'Bazaar', next: ['s6'], threat: 0, reward: 'Forge Shop', desc: 'High-altitude wares & cores.' },
      { id: 's5', row: 2, x: 73, y: 55, type: 'shrine', name: 'Sun Altar', short: 'Sun Altar', next: ['s6', 's7'], threat: 0, reward: 'Full Heal · +15 HP', desc: 'Warm rays renew your squad.' },
      { id: 's6', row: 3, x: 24, y: 38, type: 'battle', name: 'Bridge of Dawn', short: 'Dawn Span', next: ['s8'], threat: 3, reward: '+60g', desc: 'Defend the marble walkway.' },
      { id: 's7', row: 3, x: 76, y: 38, type: 'treasure', name: 'Banner Cache', short: 'Cache', next: ['s8', 's9'], threat: 0, reward: '+60g · +1 Wild', desc: 'Silk-wrapped supply crate.' },
      { id: 's8', row: 4, x: 32, y: 22, type: 'elite', name: 'Spire Guard', short: 'Spire Guard', next: ['s10'], threat: 4, reward: '+75g · +1R · +1◆', desc: 'Vanguard protecting the keep.' },
      { id: 's9', row: 4, x: 68, y: 22, type: 'shrine', name: 'Zephyr Font', short: 'Font', next: ['s10'], threat: 0, reward: 'Full Heal · +15 HP', desc: 'Final sky blessing.' },
      { id: 's10', row: 5, x: 50, y: 9, type: 'boss', name: 'Golden Keep', short: 'Sky Boss', next: [], threat: 5, reward: '+110g · +25◆', bossId: 'gatebreaker', desc: 'BOSS: Conquer the Sky Citadel!' },
    ],
  },
  sunken_sanctum: {
    id: 'sunken_sanctum', name: 'Sunken Sanctum', short: 'Sunken', bg: 'assets/bg_sunken.jpg', accent: '#2dd4bf',
    rule: 'Tidal Mend & +15% MAG', startWave: 4, baseScale: 1.75, enemies: ['null_hexer', 'ember_mender', 'obsidian_guard', 'shade_blade'], bossId: 'mirror_queen',
    nodes: [
      { id: 'u1', row: 0, x: 50, y: 90, type: 'battle', name: 'Flooded Gate', short: 'Flood Gate', next: ['u2', 'u3'], threat: 2, reward: '+55g', desc: 'Mossy steps beside turquoise water.' },
      { id: 'u2', row: 1, x: 25, y: 73, type: 'shrine', name: 'Coral Spring', short: 'Coral', next: ['u4'], threat: 0, reward: 'Full Heal · +15 HP', desc: 'Glowing coral mends wounds.' },
      { id: 'u3', row: 1, x: 75, y: 73, type: 'battle', name: 'Aqueduct Walk', short: 'Aqueduct', next: ['u4', 'u5'], threat: 3, reward: '+60g', desc: 'Cascading waterfall crossing.' },
      { id: 'u4', row: 2, x: 27, y: 55, type: 'elite', name: 'Statue Hall', short: 'Statues', next: ['u6'], threat: 3, reward: '+75g · +1R · +1◆', desc: 'Ancient stone guardians awake.' },
      { id: 'u5', row: 2, x: 73, y: 55, type: 'shop', name: 'Pearl Diver', short: 'Diver', next: ['u7'], threat: 0, reward: 'Forge Shop', desc: 'Rare sunken relics.' },
      { id: 'u6', row: 3, x: 24, y: 38, type: 'treasure', name: 'Jade Chest', short: 'Jade Chest', next: ['u8'], threat: 0, reward: '+65g · +1 Wild', desc: 'Sealed chest behind the falls.' },
      { id: 'u7', row: 3, x: 76, y: 38, type: 'elite', name: 'Tide Basin', short: 'Basin', next: ['u8', 'u9'], threat: 4, reward: '+75g · +1R · +1◆', desc: 'Elite ambush in the mist.' },
      { id: 'u8', row: 4, x: 32, y: 22, type: 'shrine', name: 'Lagoon Altar', short: 'Altar', next: ['u10'], threat: 0, reward: 'Full Heal · +15 HP', desc: 'Rest before the sanctum boss.' },
      { id: 'u9', row: 4, x: 68, y: 22, type: 'shop', name: 'Relic Grotto', short: 'Grotto', next: ['u10'], threat: 0, reward: 'Forge Shop', desc: 'Final supply stop.' },
      { id: 'u10', row: 5, x: 50, y: 9, type: 'boss', name: 'Abyssal Throne', short: 'Mirror Queen', next: [], threat: 5, reward: '+115g · +25◆', bossId: 'mirror_queen', desc: 'BOSS: Defeat the Sanctum Sovereign!' },
    ],
  },
  obsidian_caldera: {
    id: 'obsidian_caldera', name: 'Obsidian Caldera', short: 'Caldera', bg: 'assets/bg_obsidian.jpg', accent: '#f97316',
    rule: 'Magma Forge +40% Burn', startWave: 7, baseScale: 2.35, enemies: ['obsidian_guard', 'cinder_bolt', 'rift_caller', 'shard_mimic'], bossId: 'ash_colossus',
    nodes: [
      { id: 'o1', row: 0, x: 50, y: 90, type: 'battle', name: 'Basalt Span', short: 'Basalt', next: ['o2', 'o3'], threat: 3, reward: '+65g', desc: 'Cross the molten iron bridge.' },
      { id: 'o2', row: 1, x: 25, y: 73, type: 'shop', name: 'Cinder Smith', short: 'Smith', next: ['o4'], threat: 0, reward: 'Forge Shop', desc: 'Fire-tempered weapons.' },
      { id: 'o3', row: 1, x: 75, y: 73, type: 'treasure', name: 'Magma Vault', short: 'Vault', next: ['o4', 'o5'], threat: 0, reward: '+70g · +1 Wild', desc: 'Forged bronze chest.' },
      { id: 'o4', row: 2, x: 27, y: 55, type: 'elite', name: 'Chain Pillar', short: 'Pillars', next: ['o6'], threat: 4, reward: '+80g · +1R · +1◆', desc: 'Brutal caldera veterans.' },
      { id: 'o5', row: 2, x: 73, y: 55, type: 'shrine', name: 'Ember Brazier', short: 'Brazier', next: ['o7'], threat: 0, reward: 'Full Heal · +15 HP', desc: 'Warmth restores vitality.' },
      { id: 'o6', row: 3, x: 24, y: 38, type: 'battle', name: 'Lava Falls', short: 'Lava Falls', next: ['o8'], threat: 4, reward: '+70g', desc: 'Fight beside falling magma.' },
      { id: 'o7', row: 3, x: 76, y: 38, type: 'elite', name: 'Slag Rampart', short: 'Rampart', next: ['o8', 'o9'], threat: 4, reward: '+80g · +1R · +1◆', desc: 'Heavy iron vanguard.' },
      { id: 'o8', row: 4, x: 32, y: 22, type: 'treasure', name: 'Pyre Hoard', short: 'Hoard', next: ['o10'], threat: 0, reward: '+70g · +1 Wild', desc: 'Gleaming gold amid ash.' },
      { id: 'o9', row: 4, x: 68, y: 22, type: 'shrine', name: 'Anvil Shrine', short: 'Anvil', next: ['o10'], threat: 0, reward: 'Full Heal · +15 HP', desc: 'Final tempering.' },
      { id: 'o10', row: 5, x: 50, y: 9, type: 'boss', name: 'Caldera Heart', short: 'Ash Colossus', next: [], threat: 5, reward: '+125g · +25◆', bossId: 'ash_colossus', desc: 'BOSS: Shatter the Ash Colossus!' },
    ],
  },
  starlight_nexus: {
    id: 'starlight_nexus', name: 'Starlight Nexus', short: 'Starlight', bg: 'assets/bg_starlight.jpg', accent: '#c084fc',
    rule: '+25% Energy & Astral Crits', startWave: 10, baseScale: 2.85, enemies: ['null_hexer', 'rift_caller', 'shade_blade', 'shard_mimic'], bossId: 'reel_eater',
    nodes: [
      { id: 'n1', row: 0, x: 50, y: 90, type: 'battle', name: 'Star Slab', short: 'Star Slab', next: ['n2', 'n3'], threat: 4, reward: '+75g', desc: 'Constellation platform awaits.' },
      { id: 'n2', row: 1, x: 25, y: 73, type: 'shrine', name: 'Astral Lens', short: 'Lens', next: ['n4'], threat: 0, reward: 'Full Heal · +15 HP', desc: 'Starlight charges every hero.' },
      { id: 'n3', row: 1, x: 75, y: 73, type: 'elite', name: 'Crystal Arch', short: 'Archway', next: ['n4', 'n5'], threat: 4, reward: '+85g · +1R · +1◆', desc: 'Amethyst wardens attack.' },
      { id: 'n4', row: 2, x: 27, y: 55, type: 'treasure', name: 'Nebula Chest', short: 'Nebula', next: ['n6'], threat: 0, reward: '+75g · +1 Wild', desc: 'Shimmering cosmic spoils.' },
      { id: 'n5', row: 2, x: 73, y: 55, type: 'shop', name: 'Astrolabe Stall', short: 'Stall', next: ['n7'], threat: 0, reward: 'Forge Shop', desc: 'Rare astral cores.' },
      { id: 'n6', row: 3, x: 24, y: 38, type: 'battle', name: 'Rune Ring', short: 'Rune Ring', next: ['n8'], threat: 4, reward: '+80g', desc: 'Beneath brass orbital rings.' },
      { id: 'n7', row: 3, x: 76, y: 38, type: 'elite', name: 'Comet Crest', short: 'Comet', next: ['n8', 'n9'], threat: 5, reward: '+85g · +1R · +1◆', desc: 'Relentless void strike team.' },
      { id: 'n8', row: 4, x: 32, y: 22, type: 'shop', name: 'Star Merchant', short: 'Merchant', next: ['n10'], threat: 0, reward: 'Forge Shop', desc: 'Final cosmic upgrades.' },
      { id: 'n9', row: 4, x: 68, y: 22, type: 'shrine', name: 'Zenith Beacon', short: 'Beacon', next: ['n10'], threat: 0, reward: 'Full Heal · +15 HP', desc: 'Prepare for the Nexus core.' },
      { id: 'n10', row: 5, x: 50, y: 9, type: 'boss', name: 'Nexus Sovereign', short: 'Reel Eater', next: [], threat: 5, reward: 'Nexus Victory!', bossId: 'reel_eater', desc: 'BOSS: Vanquish The Reel Eater!' },
    ],
  },
};

export const NODE_STYLE = {
  battle:   { glyph: 'sword',  color: '#e2e8f0', bg: '#1f2b42', label: 'BATTLE', cta: 'FIGHT' },
  elite:    { glyph: 'star',   color: '#fb7185', bg: '#471d2a', label: 'ELITE',  cta: 'CHALLENGE' },
  shop:     { glyph: 'bag',    color: '#f6cf5e', bg: '#3e3015', label: 'SHOP',   cta: 'ENTER SHOP' },
  shrine:   { glyph: 'cross',  color: '#4ade80', bg: '#143826', label: 'SHRINE', cta: 'REST & HEAL' },
  treasure: { glyph: 'chest',  color: '#38bdf8', bg: '#13354a', label: 'CHEST',  cta: 'OPEN CHEST' },
  boss:     { glyph: 'crown',  color: '#fca5a5', bg: '#5c141c', label: 'BOSS',   cta: 'BOSS FIGHT' },
};

export function mapNodeSvg(glyph, color = '#f4eedb', size = 20) {
  const shapes = {
    sword: `<path d="M19 4L10 13M10 13L7 16M7 16L4 13M7 16L10 19M7 16L4 20M19 4L14 4M19 4L19 9" stroke="${color}" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" fill="none"/>`,
    star:  `<polygon points="12,2 15,9 22,9.5 16.5,14 18.2,21 12,17.2 5.8,21 7.5,14 2,9.5 9,9" fill="${color}" stroke="#0e131e" stroke-width="1.3"/>`,
    bag:   `<path d="M8 6L10 3H14L16 6M6 8C4.5 12 4.5 19 8 20H16C19.5 19 19.5 12 18 8H6Z" fill="${color}" stroke="#0e131e" stroke-width="1.4"/><circle cx="12" cy="14" r="2.2" fill="#0e131e"/>`,
    cross: `<path d="M9 3H15V9H21V15H15V21H9V15H3V9H9V3Z" fill="${color}" stroke="#0e131e" stroke-width="1.4"/>`,
    chest: `<rect x="3" y="8" width="18" height="12" rx="1.5" fill="${color}" stroke="#0e131e" stroke-width="1.5"/><path d="M3 12H21" stroke="#0e131e" stroke-width="1.8"/><rect x="10" y="10.5" width="4" height="4" fill="#fef08a" stroke="#0e131e" stroke-width="1"/>`,
    crown: `<path d="M3 18L4.5 7L9.5 12L12 5L14.5 12L19.5 7L21 18H3Z" fill="${color}" stroke="#0e131e" stroke-width="1.5"/>`,
  };
  return `<svg viewBox="0 0 24 24" width="${size}" height="${size}" aria-hidden="true">${shapes[glyph] || shapes.sword}</svg>`;
}

export function getNextArenaBiome(biomeId) {
  const idx = ARENA_ORDER.indexOf(biomeId);
  if (idx < 0 || idx >= ARENA_ORDER.length - 1) return null;
  return ARENA_ORDER[idx + 1];
}

export function createArenaMapProgress(biomeId) {
  const m = ARENA_MAPS[biomeId] || ARENA_MAPS.ashen_sanctum;
  return {
    biomeId: m.id,
    currentNodeId: null,
    cleared: [],
    available: [m.nodes[0].id],
    completedArenas: [],
  };
}

export function getMapNode(biomeId, nodeId) {
  const m = ARENA_MAPS[biomeId] || ARENA_MAPS.ashen_sanctum;
  return m.nodes.find((n) => n.id === nodeId) || null;
}

export function markMapNodeCleared(progress, nodeId) {
  if (!progress) return progress;
  const m = ARENA_MAPS[progress.biomeId] || ARENA_MAPS.ashen_sanctum;
  const node = m.nodes.find((n) => n.id === nodeId);
  if (!node) return progress;
  if (!progress.cleared.includes(nodeId)) progress.cleared.push(nodeId);
  progress.currentNodeId = nodeId;
  // Build next reachable frontier strictly from cleared nodes (no deadlocks!)
  const nextSet = new Set(node.next.filter((id) => !progress.cleared.includes(id)));
  progress.available = [...nextSet];
  if (node.type === 'boss') {
    progress.available = [];
    if (!Array.isArray(progress.completedArenas)) progress.completedArenas = [];
    if (!progress.completedArenas.includes(m.id)) progress.completedArenas.push(m.id);
  }
  return progress;
}

export function isArenaCleared(progress) {
  if (!progress) return false;
  const m = ARENA_MAPS[progress.biomeId] || ARENA_MAPS.ashen_sanctum;
  const bossNode = m.nodes.find((n) => n.type === 'boss');
  return Boolean(bossNode && progress.cleared.includes(bossNode.id));
}

/** Builds a real deterministic encounter wave for ANY battle, elite, or boss map node! */
export function buildMapNodeWave(biomeId, node) {
  const amap = ARENA_MAPS[biomeId] || ARENA_MAPS.ashen_sanctum;
  const rowMult = 1 + (node.row || 0) * 0.14;
  const pool = amap.enemies;

  if (node.type === 'boss') {
    const bossId = node.bossId || amap.bossId || 'gatebreaker';
    const bDef = BOSSES[bossId] || BOSSES.gatebreaker;
    return {
      wave: amap.startWave + 2,
      biome: amap.id,
      name: `${bDef.name} — ${node.name}`,
      isJudgment: true,
      isBoss: true,
      goldReward: 95,
      rerollReward: 2,
      scale: Number((amap.baseScale * 1.15).toFixed(2)),
      spawns: [
        { id: bossId, row: 1, col: 4, isBoss: true },
        { id: pool[0] || 'obsidian_guard', row: 0, col: 4 },
        { id: pool[1] || 'cinder_bolt', row: 2, col: 4 },
      ],
    };
  }

  const isElite = node.type === 'elite';
  const count = isElite ? 5 : 3 + (node.row >= 3 ? 1 : 0);
  const spawns = Array.from({ length: count }, (_, i) => ({
    id: pool[(i + node.row) % pool.length],
    row: i % 3,
    col: i < 2 ? 3 : 4,
  }));

  return {
    wave: amap.startWave + Math.min(2, Math.floor((node.row || 0) / 2)),
    biome: amap.id,
    name: `${isElite ? 'ELITE: ' : ''}${node.name}`,
    isJudgment: isElite,
    isBoss: false,
    goldReward: isElite ? 65 : 40 + (node.row || 0) * 6,
    rerollReward: isElite ? 1 : 0,
    scale: Number((amap.baseScale * rowMult * (isElite ? 1.24 : 1.0)).toFixed(2)),
    spawns,
  };
}
