/**
 * FATEFORGE — Original Pixel-Art Shop Interior & Blacksmith NPC Renderer.
 * Clean-room original character: "The Forgekeeper" (brass-visored automaton smith).
 */

const SMITH_PAL = {
  '.': null,
  'k': '#201820', // dark plum outline
  'b': '#5c3c2e', // dark hood/leather
  'B': '#855840', // warm leather mid
  'l': '#c8b6a0', // cream apron/cloth
  'L': '#e8dcc8', // highlight cloth
  's': '#4a3d47', // dark iron plate
  'i': '#7c7382', // steel mid
  'g': '#c89232', // brass trim
  'G': '#f6cf5e', // glowing amber visor
  'y': '#fff3b8', // bright glint
  'r': '#8f2c2c', // ember sleeve
};

// 24x22 original Forgemaster Blacksmith bust sprite
const SMITH_ROWS = [
  '........kkkkkkkk........',
  '......kkbbbbbbbbkk......',
  '.....kbbbbBBBBbbbbk.....',
  '....kbbbBbbbbbbBbbbk....',
  '...kbbBkksssssskkBbbk...',
  '...kbbkssiiiiiiisskbbk..',
  '..kbbksskkkkkkkksskbbk..',
  '..kbbkskGGGGGGGGkskbbk..',
  '..kbbkskGyGkkGyGkskbbk..',
  '..kbbkskGGGGGGGGkskbbk..',
  '..kbbksskkkkkkkksskbbk..',
  '...kbbkssiiiiiiisskbbk..',
  '...kbbkkggGGGGggkkbbk...',
  '..kbbkLLLggggggLLLkbbk..',
  '.krrkLLLLLggggLLLLLkrrk.',
  '.krkBllllLLLLLLllllBkrk.',
  'krrkBlllllLggLlllllBkrrk',
  'krrkBlllllLggLlllllBkrrk',
  'kbbkBlllllLLLLlllllBkbbk',
  'kbbkBBllllLLLLllllBBkbbk',
  '.kkkBBBBllLLLLllBBBBkkk.',
  '....kkkkkkkkkkkkkkkk....',
];

let smithCanvas = null;
function getSmithSprite() {
  if (smithCanvas) return smithCanvas;
  const cv = document.createElement('canvas');
  cv.width = SMITH_ROWS[0].length;
  cv.height = SMITH_ROWS.length;
  const ctx = cv.getContext('2d');
  for (let y = 0; y < SMITH_ROWS.length; y++) {
    for (let x = 0; x < SMITH_ROWS[y].length; x++) {
      const c = SMITH_PAL[SMITH_ROWS[y][x]];
      if (!c) continue;
      ctx.fillStyle = c;
      ctx.fillRect(x, y, 1, 1);
    }
  }
  smithCanvas = cv;
  return cv;
}

/** Draws the cozy pixel-art Forge Shop interior onto a canvas element. */
export function drawShopScene(canvas) {
  if (!canvas) return;
  const w = 520;
  const h = 152;
  canvas.width = w;
  canvas.height = h;
  const ctx = canvas.getContext('2d');
  ctx.imageSmoothingEnabled = false;

  // Warm plank timber wall background
  ctx.fillStyle = '#33252a';
  ctx.fillRect(0, 0, w, h);
  for (let x = 0; x < w; x += 26) {
    ctx.fillStyle = x % 52 === 0 ? '#3d2c31' : '#302227';
    ctx.fillRect(x, 0, 24, h);
  }

  // Background wall shelves with jars & scrolls
  for (const sy of [34, 72]) {
    ctx.fillStyle = '#201820';
    ctx.fillRect(14, sy, w - 28, 10);
    ctx.fillStyle = '#634230';
    ctx.fillRect(16, sy + 2, w - 32, 6);
    // Decorative props
    const propX = [36, 68, 102, 340, 382, 424, 462];
    const propC = ['#55b9e8', '#4eb860', '#dfd4aa', '#f0be48', '#b070e8', '#d94646', '#dfd4aa'];
    propX.forEach((px, i) => {
      if (sy === 34 && i % 2 === 0) return;
      ctx.fillStyle = '#201820';
      ctx.fillRect(px - 1, sy - 19, 14, 20);
      ctx.fillStyle = propC[(i + sy) % propC.length];
      ctx.fillRect(px + 1, sy - 17, 10, 16);
      ctx.fillStyle = '#fff5d6';
      ctx.fillRect(px + 2, sy - 15, 3, 4);
    });
  }

  // Glowing hanging brass lantern
  ctx.fillStyle = '#6c5a63';
  ctx.fillRect(280, 0, 4, 24);
  ctx.fillStyle = 'rgba(246, 207, 94, 0.22)';
  ctx.fillRect(256, 16, 52, 52);
  ctx.fillStyle = '#201820';
  ctx.fillRect(272, 22, 20, 22);
  ctx.fillStyle = '#f6cf5e';
  ctx.fillRect(275, 25, 14, 16);
  ctx.fillStyle = '#fff8cf';
  ctx.fillRect(279, 28, 6, 8);

  // Original Forgekeeper NPC behind counter
  const smith = getSmithSprite();
  ctx.drawImage(smith, 128, 30, smith.width * 4.5, smith.height * 4.5);

  // Heavy wooden shop sign
  ctx.fillStyle = '#201820';
  ctx.fillRect(322, 34, 134, 42);
  ctx.fillStyle = '#dfd4aa';
  ctx.fillRect(326, 38, 126, 34);
  ctx.fillStyle = '#201820';
  ctx.font = 'bold 20px monospace';
  ctx.textAlign = 'center';
  ctx.fillText('SHOP', 389, 62);

  // Wooden counter slab across foreground
  ctx.fillStyle = '#201820';
  ctx.fillRect(0, 118, w, 34);
  ctx.fillStyle = '#755038';
  ctx.fillRect(0, 122, w, 10);
  ctx.fillStyle = '#543828';
  ctx.fillRect(0, 132, w, 20);
}
