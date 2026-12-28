/**
 * FATEFORGE — Hand-authored original pixel-art sprite matrices & cache.
 * Every sprite uses warm dark outlines, layered shading, and rim highlights.
 * Rendered crisply with imageSmoothingEnabled = false.
 */

const PAL = {
  '.': null,
  // Outlines & neutrals
  'k': '#181118', // deep plum-black outline
  'd': '#2d252e', // dark iron
  's': '#564d59', // slate shadow
  'i': '#8a8594', // steel mid
  'l': '#c8c6d4', // steel light
  'w': '#f7f3e8', // warm white highlight
  // Skin & wood
  'f': '#e8be96', // skin
  'F': '#b8825e', // skin shadow
  'b': '#5c3824', // dark wood/leather
  'B': '#8f5b34', // light wood/leather
  // Brass & gold
  'g': '#b8842c', // brass shadow
  'G': '#f0c456', // bright gold
  'y': '#fff1a8', // pale gold gleam
  // Reds & ember
  'r': '#8f2222', // dark crimson
  'R': '#de4538', // bright ember red
  'o': '#f08232', // flame orange
  // Greens & nature
  'e': '#255c32', // dark forest green
  'E': '#4eb058', // bright leaf green
  'v': '#8be67c', // pale lime glow
  // Blues & aether
  'u': '#1c4270', // deep blue
  'U': '#3f86d6', // bright steel blue
  'c': '#48c8f0', // aether cyan
  'C': '#bff0ff', // ice white
  // Purples & venom
  'p': '#4b226b', // deep violet
  'P': '#9e52e0', // bright arcane purple
  'm': '#e2a8ff', // lavender glow
  // Ash & obsidian
  'n': '#292229', // ash dark
  'N': '#473c47', // ash mid
  't': '#2a9d8f', // teal thorn
  'T': '#64e3cc', // bright teal
};

// 14x14 crisp chunky fantasy sprites
const RAW_SPRITES = {
  // ---------------- ALLIED UNITS (RICH DETAILED 18x18 INDIE FANTASY SPRITES!) ----------------
  vanguard: [
    '.......kRRk.......',
    '......kRRRRk......',
    '.....kllwwwlk.....',
    '....kllwGGwllk....',
    '....kiiddddiiK....'.replace('K', 'k'),
    '....kifkfFfkiK....'.replace('K', 'k'),
    '....kiFbbbbFiK....'.replace('K', 'k'),
    '...k.kiUUUUiK.k...',
    '..kGkkilwllikkkw..',
    '.kGGukilUUliklwk..',
    '.kGGukilUUliklwk..',
    '.kGyukiBBBBiklwk..',
    '.kGGukisssik.kk...',
    '..kkk.ki..ik......',
    '......ks..sk......',
    '.....kbb..bbk.....',
    '.....kkk..kkk.....',
    '..................',
  ].map((r) => r.replace(/K/g, 'k')),

  ironclad: [
    '......kGGGGk......',
    '.....kGyyyyGk.....',
    '....kGidGGdiGk....',
    '....kGiddddiGk....',
    '...kkkiUyyUikkk...',
    '..kGGkilwwwlikGG..',
    '.kGGUkilUUGlikGyk.',
    '.kGyUkilUGGlikGGk.',
    '.kGGUkilUUGlikGGk.',
    '.kGGUkilssslikGGk.',
    '.kGGUkidsssdik.kk.',
    '..kkk.kiUUik......',
    '......ks..sk......',
    '.....kdd..ddk.....',
    '.....kbb..bbk.....',
    '.....kkk..kkk.....',
    '..................',
    '..................',
  ],

  skirmisher: [
    '......keeeeK......'.replace('K', 'k'),
    '.....keEEEEek.....',
    '....keEeeeeEek....',
    '....keEffffeek.k..',
    '....kefkffkfk.kBk.',
    '...k..kFfffk..kBk.',
    '..kBkkeBBBBek.kBk.',
    '.kBwkkeEEEEekkwBwk',
    '.kBkkkeBbbBek.kBk.',
    '..k..keEEEEek.kBk.',
    '.....kee..eek..k..',
    '.....ke....ek.....',
    '....kbb....bbk....',
    '....kkk....kkk....',
    '..................',
    '..................',
    '..................',
    '..................',
  ].map((r) => r.replace(/K/g, 'k')),

  arcanist: [
    '......koRRok......',
    '.....koRoooRk.....',
    '....koRffffRok..k.',
    '....koRfkfkfok.kyk',
    '....korFfffrok.kGo',
    '...kkorRRRRrokkGoR',
    '..kykoRyyyyRoRk.k.',
    '..kGoRRoRRRoRRk...',
    '..k.koRGGGGroRk...',
    '....koRRrrRRoRk...',
    '...koRRr..rRRoRk..',
    '...koRr....rRoRk..',
    '...kbbk....kbbk...',
    '...kkkk....kkkk...',
    '..................',
    '..................',
    '..................',
    '..................',
  ],

  bulwark_paladin: [
    '....y.GG.y....',
    '...kGyyyyGk...',
    '...kGwwwwGk...',
    '..kGGlddlGGk..',
    '..k.kffffk.k..',
    '..kykGGGGkyk..',
    '.kGGkGwwGkGyw.',
    '.kGykGGGGkGyl.',
    '.kGGkGyyGkGyw.',
    '..k.kGGGGk.k..',
    '...kGl..lGk...',
    '...kgg..ggk...',
    '..kbbk..kbbk..',
    '..............',
  ],

  rift_berserker: [
    '..k..rrrr..k..',
    '.kwkRRRRRRkwk.',
    '..kddRRRRddk..',
    '..k.kffffk.k..',
    '.korkddddkrok.',
    '.koRkRRddkRor.',
    'kwRrkRRRRkrRwk',
    '.kddkbbbbkddk.',
    '..k.kdRRdk.k..',
    '...kdk..kdk...',
    '...kdd..ddk...',
    '..kbbk..kbbk..',
    '..............',
    '..............',
  ],

  aegis_sentinel: [
    '....kcccck....',
    '...kCwwwwCk...',
    '..kcUllllUck..',
    '..k.kdCCdk.k..',
    '.kCCkUllUkCCk.',
    'kCwwkUwwUkwwCk',
    'kCUckUllUkUcCk',
    'kCUckUGGUkUcCk',
    '.kUUkUssUkUUk.',
    '..k.kUk.kUk...',
    '...kUUk.kUUk..',
    '..kddk...kddk.',
    '..............',
    '..............',
  ],

  thorn_bastion: [
    '..k..kTTk..k..',
    '.kTk.kttK.kTk.',
    '..kttillittk..',
    '...kdsTTdsk...',
    '.kTtkttttktTk.',
    'kTwwktlltkwwTk',
    'kTttkttttkttTk',
    '.kttktGGtkttk.',
    '..k.ktsskt.k..',
    '...ksk..ksk...',
    '...kdd..ddk...',
    '..kbbk..kbbk..',
    '..............',
    '..............',
  ].map((r) => r.replace(/K/g, 'k')),

  storm_archer: [
    '....kvvvvk....',
    '...kvEEEEvk.k.',
    '..kEEfwwfEk.ck',
    '...kefkfkEk.ck',
    '....kffffk.kwk',
    '..k.kEvvvk.kck',
    '.kckkEEEEkkwck',
    '.kckkEbbbEk.ck',
    '.kck.kEEvk..ck',
    '..k..ke.ek..k.',
    '....ke...ek...',
    '...kbb...bbk..',
    '..............',
    '..............',
  ],

  venom_stalker: [
    '.....kpppk....',
    '....kpPPPpk...',
    '...kPpmmmpk.k.',
    '...kpvkvkpk.vk',
    '....kPPPPk..vk',
    '..k.kpvvpk.kwk',
    '.kdkkPPPPkkvvk',
    '.kpk.pbbbp..vk',
    '.kdk.kpPpk..k.',
    '.....kb.bk....',
    '....kd...dk...',
    '...kdd...ddk..',
    '..............',
    '..............',
  ],

  sunweaver: [
    '....kGyyGk....',
    '...kyyyyyyk...',
    '..kGwGGGGwGk.k',
    '...kGffffGk.ky',
    '....kfkfk..kyw',
    '...kGGwwGGk.ky',
    '..kwkGGGGwk.Bk',
    '..kykGGGGyk.Bk',
    '...k.GGGGk..Bk',
    '....kG..Gk..Bk',
    '...kgg..ggk...',
    '..kbbk..kbbk..',
    '..............',
    '..............',
  ],

  pyromancer: [
    '......kRk.....',
    '.....kRoRk....',
    '....kRRyRRk...',
    '...kRrrrrRRk.k',
    '....kdyydk..ko',
    '....krrrrk.koy',
    '...krRRRRrk.Ro',
    '..kRkrRooRk.Bk',
    '...k.rRRrr..Bk',
    '...k.rRRrr..Bk',
    '....kr...rk.Bk',
    '...kdd...ddk..',
    '..............',
    '..............',
  ],

  warg: [
    '..............',
    '..k..k........',
    '.kBk.kBk......',
    '.kBbkBbbk.....',
    '.kBykBbybk.kk.',
    '.kBBBBBBBBkBBk',
    '..kBwwBBBBBBk.',
    '...kbbbbBBBBk.',
    '...kBk..kBbk..',
    '..kBk....kBk..',
    '..kdd....kdd..',
    '..............',
    '..............',
    '..............',
  ],

  fang_stalker: [
    '..k..k........',
    '.kok.kok......',
    '.koBkRobk.....',
    '.koykoRybk.kk.',
    '.koRRRRRRokRRk',
    '..kRwwRRRRRRk.',
    '...krrrrRRRRk.',
    '...kRk..kRrk..',
    '..kRk....kRk..',
    '..kdd....kdd..',
    '..kww....kww..',
    '..............',
    '..............',
    '..............',
  ],

  alpha_dire: [
    '.k...k...k....',
    '.kGk.kGk.kGk..',
    '.kGokGGokGGk..',
    '.kGykGoRGbGk..',
    'kGGGGGGGGGGkk.',
    'kGGwwGGGGGGGGk',
    '.kGbbGGGGGGbGk',
    '..kGk...kGGk..',
    '..kBk...kBBk..',
    '.kddk...kddk..',
    '..............',
    '..............',
    '..............',
    '..............',
  ],

  wisp: [
    '......kc......',
    '.....kCCk.....',
    '....kCwwCk....',
    '...kcCwwCck...',
    '..kCCywwyCCk..',
    '..kCCwwwwCCk..',
    '..kcCCCCCCck..',
    '...ktCCCCtk...',
    '....kttttk....',
    '.....kTTk.....',
    '......kt......',
    '.....ktk......',
    '..............',
    '..............',
  ],

  astral_guide: [
    '....k.GG.k....',
    '...kGkCCkGk...',
    '..kGGwwwwGGk..',
    '..kcCwwwwCck..',
    '.kCCywwwwyCCk.',
    '.kCCwwwwwwCCk.',
    '..kCCCCCCCCk..',
    '...kTTwwTTk...',
    '....kTTTTk....',
    '.....kCCk.....',
    '....kC..Ck....',
    '.....k..k.....',
    '..............',
    '..............',
  ],

  soul_reaver: [
    '.....kmmk.....',
    '...kpmPPmpk...',
    '..kPPmwwmPPk..',
    '.kPPdRyyRdPPk.',
    '.kPPddddddPPk.',
    '.kppmPPPPmppk.',
    '..kpppPPpppk..',
    '...kpPppPpk...',
    '..kpk.kp.kpk..',
    '..kk..kk..kk..',
    '..............',
    '..............',
    '..............',
    '..............',
  ],

  // ---------------- ENEMIES ----------------
  ash_crawler: [
    '..............',
    '..............',
    '..k..k..k..k..',
    '.kRkknnNnnkRk.',
    '..kNnnnnnnNk..',
    '.knynNnnNnynk.',
    '.kNnnRRRRnnNk.',
    'kNnkNnnnnNknnK',
    'kRk.kN..Nk.kRk',
    '....kdk.kdk...',
    '...kdd...ddk..',
    '..............',
    '..............',
    '..............',
  ].map((r) => r.replace(/K/g, 'k')),

  obsidian_guard: [
    '..kk..kk..kk..',
    '.ksskksskkssk.',
    '.ksNddddddNsk.',
    '.ksdRRRRRRdsk.',
    'kssddddddddssk',
    'ksikddNNddkisk',
    'ksikddddddkisk',
    'ksikdRRRRdkisk',
    'ksikddddddkisk',
    '.ksdksssskdsk.',
    '..kdk.kk.kdk..',
    '..kddk..kddk..',
    '..............',
    '..............',
  ],

  cinder_bolt: [
    '.....krrrk....',
    '....kRNNNRk...',
    '...kRnyyynRk..',
    '...kRNNnnNRk..',
    '.k..kddddk....',
    'korkodbbdok...',
    'kwRoodNNdok...',
    'korkodbbdok...',
    '.k..kNNNNk....',
    '....kn..nk....',
    '...kdd..ddk...',
    '..............',
    '..............',
    '..............',
  ],

  shade_blade: [
    '.....kpppk....',
    '....kpPPPpk...',
    '...kPppppPPk..',
    '...kpckkcpk...',
    '..k.kddddk.k..',
    '.kwkdpPPpdkwk.',
    '.kskpPddPpksk.',
    '..k.kppppk.k..',
    '....kd..dk....',
    '...kdd..ddk...',
    '..............',
    '..............',
    '..............',
    '..............',
  ],

  ember_mender: [
    '.....kEEEk....',
    '....kEeeeEk...',
    '...kEefffeEk..',
    '...kefkfkfek..',
    '....kffffk..k.',
    '...kEEEEEEk.kv',
    '..kEkEwwEEkkvE',
    '...k.EeeeE..Bk',
    '....ke..ek..Bk',
    '...kbb..bbk...',
    '..............',
    '..............',
    '..............',
    '..............',
  ],

  rift_caller: [
    '.....kccck....',
    '....kcCCCck...',
    '...kcukkkuck..',
    '...kcuyyyuck..',
    '....kddddk..k.',
    '..kkcUUUUckkCc',
    '..kCkuuuuk.kwC',
    '...k.uUUuu..Bk',
    '....ku..uk..Bk',
    '...kdd..ddk...',
    '..............',
    '..............',
    '..............',
    '..............',
  ],

  null_hexer: [
    '.....kpppk....',
    '....kpPPPpk...',
    '...kpmRRmpk...',
    '...kpkRRkpk...',
    '....kddddk..k.',
    '..kkpPPPPpkkPm',
    '..kmkppppk.kwm',
    '...k.pPPpp..Bk',
    '....kp..pk..Bk',
    '...kdd..ddk...',
    '..............',
    '..............',
    '..............',
    '..............',
  ],

  shard_mimic: [
    '..............',
    '..kkkkkkkkkk..',
    '.kGGGGGGGGGGk.',
    'kGyGGkGGkGGyGk',
    'kGyykGyykGyyGk',
    'kGkkkkkkkkkkGk',
    'kGkRwwRRwwRkGk',
    'kGkkkkkkkkkkGk',
    'kGGyyyyyyyyGGk',
    '.kGggggggggGk.',
    '..kgg....ggk..',
    '..kbb....bbk..',
    '..............',
    '..............',
  ],

  // ---------------- SLOT SYMBOLS ----------------
  treasure: [
    '..............',
    '....kGGGGk....',
    '..kGGyyyyGGk..',
    '.kGGyGGGGyGGk.',
    '.kGyGGwwGGyGk.',
    'kGyGGgGGgGGyGk',
    'kGyGGgGGgGGyGk',
    'kGyGGgGGgGGyGk',
    '.kGyGGggGGyGk.',
    '.kGGyGGGGyGGk.',
    '..kGGggggGGk..',
    '...kggggggk...',
    '..............',
    '..............',
  ],

  slag: [
    '..............',
    '.....kNNk.....',
    '...kNNssNNk...',
    '..kNssssssNk..',
    '.kNsNddddNsNk.',
    '.kNsddNNddsNk.',
    '.kNsdNsNddsNk.',
    '.kNndddddnnNk.',
    '..kNnnnnnnNk..',
    '...kNddddNk...',
    '....kddddk....',
    '..............',
    '..............',
    '..............',
  ],

  wild: [
    '......kc......',
    '.....kCCk.....',
    '....kcwwck....',
    '...kcCwwCck...',
    '..kcCCwwCCck..',
    '.kcCCyyyyCCck.',
    'kCCyywwwwyyCCk',
    '.kcCCyyyyCCck.',
    '..kcCCwwCCck..',
    '...kcCwwCck...',
    '....kcwwck....',
    '.....kCCk.....',
    '......kc......',
    '..............',
  ],
};

// 20x20 Boss Sprite: THE GATEBREAKER
const RAW_BOSS = [
  '..k...kk....kk...k..',
  '.kwk.ksskkkkssk.kwk.',
  '..kskkddddddddkksk..',
  '...ksdRRRRRRRRdsk...',
  '...ksdRyyyyyyRdsk...',
  '..kssddddddddddssk..',
  '.kssikddGGGGddkissk.',
  'kGGsikdGooooGdkisGGk',
  'kGGsikdGoOOoGdkisGGk',
  'kRRsikdGoyyoGdkisRRk',
  'kGGsikdGooooGdkisGGk',
  'kddskkddGGGGddkksddk',
  '.kddkssddddddsskkdk.',
  '.k..kdsdRRRRdsdk..k.',
  '..kk.kdsddddsdk.kk..',
  '.kss..ksk..ksk..ssk.',
  'kssok.kdk..kdk.kossk',
  'kRork.kdd..kdd.kroRk',
  '.kkk..kdd..kdd..kkk.',
  '.....kbbk..kbbk.....',
].map((r) => r.replace(/O/g, 'R'));

// 20x20 Boss Sprite: THE REEL EATER (Void Maw Boss)
const RAW_REEL_EATER = [
  '..k.kp..k..k..pk.k..',
  '.kpkpPkkPkkPkkPpkpk.',
  '..kPPPPmmmmmmPPPPk..',
  '.kPPppddddddddppPPk.',
  'kPPpddCCCCCCCCddpPPk',
  'kPpdCCkddddddkCCdpPk',
  'kPpdCkdRRRRRRdkCdpPk',
  'kPpdCkRywyywyRkCdpPk',
  '.kpdCkRRkkkkRRkCdpk.',
  '.kppdCCCCCCCCCCdppk.',
  '..kppddddddddddppk..',
  '..kPPpddGGGGddpPPk..',
  '.kPmpdGmyyyymGdpPmk.',
  'kPm.kdGmGGGGmGdk.mPk',
  'kpk..kddddddddk..kpk',
  '.k..kPpk.kk.kpPk..k.',
  '...kPpk..kpk.kpPk...',
  '...kpk...kPk..kpk...',
  '....k....kpk...k....',
  '..........k.........',
];

// Mini 10x10 HUD icons
const RAW_ICONS = {
  coin: [
    '..kGGGGk..',
    '.kGyGGyGk.',
    'kGyGwwGyGk',
    'kGyGggGyGk',
    'kGyGggGyGk',
    'kGyGGGGyGk',
    '.kGggggGk.',
    '..kggggk..',
  ],
  heart: [
    '.kRRkkRRk.',
    'kRwoRRRoRk',
    'kRRRRRRRRk',
    'kRRRRRRRRk',
    '.kRRRRRRk.',
    '..kRRRRk..',
    '...kRRk...',
    '....kk....',
  ],
  reroll: [
    '..kcccck..',
    '.kcCwwCck.',
    'kcCk..kcck',
    'kck....kck',
    'kcCk..kCck',
    '.kcck.kck.',
    '..kcccck..',
    '..........',
  ],
  lock: [
    '..kllllk..',
    '.klk..klk.',
    '.klk..klk.',
    'kGGGGGGGGk',
    'kGyykkyyGk',
    'kGggkkggGk',
    'kGGGGGGGGk',
    '.kggggggk.',
  ],
  wild_pip: [
    '...kCCk...',
    '..kcwwck..',
    '.kcCyyCck.',
    'kCCyyyyCCk',
    '.kcCyyCck.',
    '..kcwwck..',
    '...kCCk...',
    '..........',
  ],
  sword: [
    '......kwwk',
    '.....kwlwk',
    '....kwlwk.',
    '..kkwlwk..',
    '.kGGllk...',
    '..kGGk....',
    '.kbbk.....',
    'kbbk......',
  ],
  skull: [
    '..kwwwwk..',
    '.kwllllwk.',
    'kwkklkklwk',
    'kwkklkklwk',
    '.kwllllwk.',
    '..kskksk..',
    '..kwwwwk..',
    '...kkkk...',
  ],
  shield: [
    '.kllllllk.',
    'klUwwwwUlk',
    'klUCCCCUlk',
    'klUUUUUUlk',
    '.klUGGUlk.',
    '..klUUlk..',
    '...kllk...',
    '....kk....',
  ],
  gem: [
    '...kkkk...',
    '..kcccck..',
    '.kcCwwCck.',
    'kCCwwwwCCk',
    '.kcCCCCck.',
    '..kcccck..',
    '...kuuk...',
    '....kk....',
  ],
  potion: [
    '...kBBk...',
    '...kwwk...',
    '..kcccck..',
    '.kRRwwRRk.',
    'kRRRRooRRk',
    'kRRRRRRRRk',
    '.krrrrrrk.',
    '..kkkkkk..',
  ],
  flame: [
    '....kr....',
    '...kRRk...',
    '..kRoooRk.',
    '.kRooooRk.',
    '.kRyyyyRk.',
    'kRRoyyoRRk',
    '.kRRooRRk.',
    '..kkkkkk..',
  ],
  flame_0: [
    '....kk....',
    '...kRRk...',
    '..kRooRk..',
    '.kRoGooRk.',
    '.kRoGyoRk.',
    '.kRryyoRk.',
    '..kRrrRk..',
    '...kkkk...',
  ],
  flame_1: [
    '...kk.....',
    '..kRRk.k..',
    '..kRoRkRk.',
    '.kRoGooRk.',
    '.kRoGyoRk.',
    '.kRyyyoRk.',
    '..kRrrRk..',
    '...kkkk...',
  ],
  flame_2: [
    '.....kk...',
    '..k.kRRk..',
    '.kRkoRoRk.',
    '.kRooGoRk.',
    '.kRoGyoRk.',
    '.kRryyoRk.',
    '..kRrrRk..',
    '...kkkk...',
  ],
  scroll: [
    '.kBBkkBBk.',
    'kBwywwywBk',
    '.kwwwwwwk.',
    '.kwkkkwkk.',
    '.kwwwwwwk.',
    '.kwkkkkwk.',
    'kBwywwywBk',
    '.kBBkkBBk.',
  ],
};

const spriteCache = new Map();
const hdSpriteCache = new Map();
const hdDataUrlCache = new Map();
const hdListeners = [];

export function onHdSpritesReady(cb) {
  if (typeof cb === 'function') hdListeners.push(cb);
}

// Studio pixel-art assets loaded & chroma-keyed (magenta #FF00FF -> transparent alpha!) cleanly in-browser
const HD_ASSETS = {
  vanguard: 'assets/vanguard.jpg',
  bulwark_paladin: 'assets/vanguard.jpg',
  rift_berserker: 'assets/vanguard.jpg',
  ironclad: 'assets/ironclad.jpg',
  aegis_sentinel: 'assets/ironclad.jpg',
  thorn_bastion: 'assets/ironclad.jpg',
  skirmisher: 'assets/skirmisher.jpg',
  storm_archer: 'assets/skirmisher.jpg',
  venom_stalker: 'assets/skirmisher.jpg',
  arcanist: 'assets/arcanist.jpg',
  pyromancer: 'assets/arcanist.jpg',
  wisp: 'assets/sunweaver.jpg',
  sunweaver: 'assets/sunweaver.jpg',
  astral_guide: 'assets/sunweaver.jpg',
  warg: 'assets/warg.jpg',
  fang_stalker: 'assets/warg.jpg',
  alpha_dire: 'assets/warg.jpg',
  alchemist: 'assets/alchemist.jpg',
  mire_apothecar: 'assets/alchemist.jpg',
  ember_chemist: 'assets/alchemist.jpg',
  sentinel: 'assets/sentinel.jpg',
  bastion_titan: 'assets/sentinel.jpg',
  spellbreaker: 'assets/sentinel.jpg',
  knight: 'assets/knight.jpg',
  dragon_rider: 'assets/knight.jpg',
  sky_champion: 'assets/knight.jpg',
  bombardier: 'assets/bombardier.jpg',
  siege_master: 'assets/bombardier.jpg',
  flare_gunner: 'assets/bombardier.jpg',
  treasure: 'assets/coin.jpg',
  coin: 'assets/coin.jpg',
  wild: 'assets/wild.jpg',
  wild_pip: 'assets/wild.jpg',
  // Every single enemy archetype & ALL 5 bosses rendered crisp at HD 320px!
  obsidian_guard: 'assets/orc.jpg',
  ash_crawler: 'assets/orc.jpg',
  cinder_bolt: 'assets/skirmisher.jpg',
  null_hexer: 'assets/arcanist.jpg',
  shade_blade: 'assets/warg.jpg',
  ember_mender: 'assets/sunweaver.jpg',
  rift_caller: 'assets/arcanist.jpg',
  shard_mimic: 'assets/sentinel.jpg',
  gatebreaker: 'assets/gatebreaker.jpg',
  mirror_queen: 'assets/mirror_queen.jpg',
  ash_colossus: 'assets/gatebreaker.jpg',
  time_warden: 'assets/time_warden.jpg',
  reel_eater: 'assets/reel_eater.jpg',
};

let hdInitStarted = false;
function chromaKeyToCanvas(img, flipX = false, size = 320) {
  const sw = Math.min(512, img.naturalWidth || 512);
  const sh = Math.min(512, img.naturalHeight || 512);
  const tmp = document.createElement('canvas');
  tmp.width = sw;
  tmp.height = sh;
  const tctx = tmp.getContext('2d');
  tctx.imageSmoothingEnabled = true;
  tctx.imageSmoothingQuality = 'high';
  tctx.drawImage(img, 0, 0, sw, sh);

  const id = tctx.getImageData(0, 0, sw, sh);
  const d = id.data;
  let minX = sw, minY = sh, maxX = 0, maxY = 0;

  for (let y = 0; y < sh; y++) {
    for (let x = 0; x < sw; x++) {
      const i = (y * sw + x) * 4;
      const r = d[i], g = d[i + 1], b = d[i + 2];
      // Clean crisp magenta removal + purple halo defringe (zero blurry fringe!)
      const isMag = (r > 155 && b > 155 && g < 118 && Math.abs(r - b) < 92)
        || (r > 125 && b > 125 && g < 85 && (r - g) > 65 && (b - g) > 65);
      if (isMag) {
        d[i + 3] = 0;
        continue;
      }
      // Neutralize subtle magenta JPEG bleed on silhouette border pixels
      if (r > g + 35 && b > g + 35 && r > 90 && b > 90) {
        d[i] = Math.round((r + g) * 0.5);
        d[i + 2] = Math.round((b + g) * 0.5);
      }
      if (d[i + 3] > 20) {
        if (x < minX) minX = x;
        if (y < minY) minY = y;
        if (x > maxX) maxX = x;
        if (y > maxY) maxY = y;
      }
    }
  }
  tctx.putImageData(id, 0, 0);

  // Tightly crop empty magenta margins so heroes render BIG & razor-sharp!
  if (maxX <= minX || maxY <= minY) { minX = 0; minY = 0; maxX = sw - 1; maxY = sh - 1; }
  const cw = maxX - minX + 1;
  const ch = maxY - minY + 1;
  const scale = (size * 0.94) / Math.max(cw, ch);
  const dw = Math.round(cw * scale);
  const dh = Math.round(ch * scale);

  const cv = document.createElement('canvas');
  cv.width = size;
  cv.height = size;
  const ctx = cv.getContext('2d');
  ctx.imageSmoothingEnabled = true;
  ctx.imageSmoothingQuality = 'high';
  if (flipX) {
    ctx.translate(size, 0);
    ctx.scale(-1, 1);
  }
  ctx.drawImage(tmp, minX, minY, cw, ch, Math.round((size - dw) / 2), Math.round(size - dh - size * 0.03), dw, dh);
  return cv;
}

export function initHdSprites() {
  if (hdInitStarted || typeof Image === 'undefined') return;
  hdInitStarted = true;
  const uniqueUrls = [...new Set(Object.values(HD_ASSETS))];
  const urlToIds = new Map();
  for (const [id, u] of Object.entries(HD_ASSETS)) {
    if (!urlToIds.has(u)) urlToIds.set(u, []);
    urlToIds.get(u).push(id);
  }
  uniqueUrls.forEach((url, idx) => {
    setTimeout(() => {
      const img = new Image();
      img.onload = () => {
        try {
          // Key each unique studio JPG EXACTLY ONCE (not per alias!) so WebView stays silky-smooth!
          const cv0 = chromaKeyToCanvas(img, false, 240);
          const cv1 = chromaKeyToCanvas(img, true, 240);
          for (const id of (urlToIds.get(url) || [])) {
            hdSpriteCache.set(`${id}_0`, cv0);
            hdSpriteCache.set(`${id}_1`, cv1);
            hdDataUrlCache.delete(id);
            spriteCache.delete(`${id}_0_0_`);
            spriteCache.delete(`${id}_1_0_`);
            for (const cb of hdListeners) {
              try { cb(id); } catch { /* ignore */ }
            }
          }
        } catch { /* fallback to procedural matrix */ }
      };
      img.src = url;
    }, 30 + idx * 25);
  });
}

export function getHdSprite(id, flipX = false) {
  return hdSpriteCache.get(`${id}_${flipX ? 1 : 0}`) || null;
}

/** Transparent chroma-keyed HD portrait data URL (never shows raw magenta JPG!). */
export function getHdSpriteDataUrl(id, fallbackScale = 3) {
  if (hdDataUrlCache.has(id)) return hdDataUrlCache.get(id);
  const cv = hdSpriteCache.get(`${id}_0`);
  if (cv && typeof cv.toDataURL === 'function') {
    try {
      const out = document.createElement('canvas');
      out.width = 96;
      out.height = 96;
      const ctx = out.getContext('2d');
      ctx.imageSmoothingEnabled = true;
      ctx.imageSmoothingQuality = 'high';
      ctx.drawImage(cv, 0, 0, 96, 96);
      const url = out.toDataURL('image/png');
      hdDataUrlCache.set(id, url);
      return url;
    } catch { /* ignore */ }
  }
  return getSpriteDataUrl(id, fallbackScale);
}

const BOSS_PALETTE_SWAPS = {
  ash_colossus: { 'R': 'o', 'r': 'b', 'y': 'G', 'G': 'i', 'g': 's' },
  time_warden: { 'R': 'c', 'r': 'u', 'y': 'C', 'G': 'c', 'g': 'U', 'o': 'U' },
  mirror_queen: { 'P': 'c', 'p': 'u', 'm': 'C', 'R': 'P', 'r': 'p', 'G': 'C', 'g': 'c' },
};

function buildCanvas(rows, flipX = false, whiteFlash = false, outline = null, swap = null) {
  const h = rows.length;
  const w = rows[0].length;
  const pad = outline ? 1 : 0;
  const cv = document.createElement('canvas');
  cv.width = w + pad * 2;
  cv.height = h + pad * 2;
  const ctx = cv.getContext('2d');

  // Optional crisp 1px silhouette outline (replaces chunky rectangle glow!)
  if (outline) {
    ctx.fillStyle = outline;
    const isSolid = (cx, cy) => {
      if (cx < 0 || cy < 0 || cx >= w || cy >= h) return false;
      const ch = rows[cy][flipX ? w - 1 - cx : cx];
      return Boolean(PAL[swap?.[ch] || ch]);
    };
    for (let y = 0; y < h; y++) {
      for (let x = 0; x < w; x++) {
        if (isSolid(x, y)) continue;
        if (isSolid(x - 1, y) || isSolid(x + 1, y) || isSolid(x, y - 1) || isSolid(x, y + 1)) {
          ctx.fillRect(x + pad, y + pad, 1, 1);
        }
      }
    }
  }

  for (let y = 0; y < h; y++) {
    const row = rows[y];
    for (let x = 0; x < w; x++) {
      const rawCh = row[flipX ? w - 1 - x : x];
      const ch = swap?.[rawCh] || rawCh;
      const color = PAL[ch];
      if (!color) continue;
      ctx.fillStyle = whiteFlash ? '#fff6e0' : color;
      ctx.fillRect(x + pad, y + pad, 1, 1);
    }
  }
  return cv;
}

export function getSprite(id, opts = {}) {
  const { flipX = false, flash = false, outline = null } = opts;
  const key = `${id}_${flipX ? 1 : 0}_${flash ? 1 : 0}_${outline || ''}`;
  if (spriteCache.has(key)) return spriteCache.get(key);
  const rows = (id === 'gatebreaker' || id === 'ash_colossus' || id === 'time_warden')
    ? RAW_BOSS
    : (id === 'reel_eater' || id === 'mirror_queen')
      ? RAW_REEL_EATER
      : RAW_SPRITES[id] || RAW_ICONS[id] || RAW_SPRITES.vanguard;
  const cv = buildCanvas(rows, flipX, flash, outline, BOSS_PALETTE_SWAPS[id] || null);
  spriteCache.set(key, cv);
  return cv;
}

export function getSpriteDataUrl(id, scale = 3) {
  const src = getSprite(id);
  const cv = document.createElement('canvas');
  cv.width = src.width * scale;
  cv.height = src.height * scale;
  const ctx = cv.getContext('2d');
  ctx.imageSmoothingEnabled = false;
  ctx.drawImage(src, 0, 0, cv.width, cv.height);
  return cv.toDataURL();
}
