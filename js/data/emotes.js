/**
 * FATEFORGE — Battle Emote Catalog & Crisp Vector-Badge Renderer.
 * Uses clean inline SVG icons with bold outlines (zero broken emoji tofu on older Android WebViews).
 * 4 Free Starters + 6 Purchasable Emotes (earned Embers — zero real money).
 */

export const EMOTES = [
  // Free Starters
  { id: 'emote_gg',     label: 'GG!',     cost: 0,  bg: '#fef3c7', border: '#d97706', accent: '#f59e0b', glyph: 'star',   desc: 'Respectful match salute.' },
  { id: 'emote_charge', label: 'CHARGE!', cost: 0,  bg: '#fee2e2', border: '#b91c1c', accent: '#ef4444', glyph: 'sword',  desc: 'Rally your squad forward!' },
  { id: 'emote_hold',   label: 'HOLD!',   cost: 0,  bg: '#dbeafe', border: '#1d4ed8', accent: '#3b82f6', glyph: 'shield', desc: 'Brace the frontline.' },
  { id: 'emote_nice',   label: 'NICE!',   cost: 0,  bg: '#dcfce7', border: '#15803d', accent: '#22c55e', glyph: 'spark',  desc: 'Celebrate a huge crit!' },
  // Purchasable Store Emotes
  { id: 'emote_crown',  label: 'KING!',   cost: 25, bg: '#fef9c3', border: '#a16207', accent: '#eab308', glyph: 'crown',  desc: 'Royal golden victory taunt.' },
  { id: 'emote_laugh',  label: 'HAHA!',   cost: 25, bg: '#ffedd5', border: '#c2410c', accent: '#f97316', glyph: 'grin',   desc: 'Playful outplay grin.' },
  { id: 'emote_boom',   label: 'BOOM!',   cost: 30, bg: '#ffe4e6', border: '#be123c', accent: '#fb7185', glyph: 'burst',  desc: 'Explosive combo reaction.' },
  { id: 'emote_ez',     label: 'EZ!',     cost: 30, bg: '#f3e8ff', border: '#7e22ce', accent: '#a855f7', glyph: 'gem',    desc: 'Effortless wave clear.' },
  { id: 'emote_cold',   label: 'COLD!',   cost: 35, bg: '#e0f2fe', border: '#0369a1', accent: '#38bdf8', glyph: 'ice',    desc: 'Frosty precision callout.' },
  { id: 'emote_rip',    label: 'RIP!',    cost: 40, bg: '#e2e8f0', border: '#334155', accent: '#64748b', glyph: 'skull',  desc: 'Classic iron-skull taunt.' },
];

export const FREE_EMOTE_IDS = EMOTES.filter((e) => e.cost === 0).map((e) => e.id);

export function getEmoteById(id) {
  return EMOTES.find((e) => e.id === id) || EMOTES[0];
}

export function getOwnedEmotes(account) {
  const owned = new Set([...FREE_EMOTE_IDS, ...(account?.ownedItems || [])]);
  return EMOTES.filter((e) => owned.has(e.id));
}

export function emoteSvg(glyph, color = '#1e181b') {
  const paths = {
    star:   `<polygon points="12,2 15,9 22,9.5 16.5,14 18.2,21 12,17.2 5.8,21 7.5,14 2,9.5 9,9" fill="${color}" stroke="#140e14" stroke-width="1.6"/>`,
    sword:  `<path d="M19 3L11 11M11 11L7 15M7 15L4 12M7 15L10 18M7 15L3 19M19 3L15 3M19 3L19 7" stroke="#140e14" stroke-width="2.6" stroke-linecap="round"/><path d="M19 3L8 14" stroke="${color}" stroke-width="1.5" stroke-linecap="round"/>`,
    shield: `<path d="M12 2L20 5.5V11.5C20 16.5 16.5 20.5 12 22C7.5 20.5 4 16.5 4 11.5V5.5L12 2Z" fill="${color}" stroke="#140e14" stroke-width="1.8"/>`,
    spark:  `<path d="M12 2L14.5 9.5L22 12L14.5 14.5L12 22L9.5 14.5L2 12L9.5 9.5Z" fill="${color}" stroke="#140e14" stroke-width="1.6"/>`,
    crown:  `<path d="M3 18L4.5 7L9.5 12L12 5L14.5 12L19.5 7L21 18H3Z" fill="${color}" stroke="#140e14" stroke-width="1.7"/>`,
    grin:   `<circle cx="12" cy="12" r="9" fill="${color}" stroke="#140e14" stroke-width="1.8"/><circle cx="9" cy="10" r="1.4" fill="#140e14"/><circle cx="15" cy="10" r="1.4" fill="#140e14"/><path d="M7.5 14C9 17 15 17 16.5 14" fill="none" stroke="#140e14" stroke-width="2" stroke-linecap="round"/>`,
    burst:  `<polygon points="12,1 14.8,8.2 22.5,5.5 17.5,11.8 23,17.5 15.2,16.8 12,23 8.8,16.8 1,17.5 6.5,11.8 1.5,5.5 9.2,8.2" fill="${color}" stroke="#140e14" stroke-width="1.5"/>`,
    gem:    `<polygon points="12,2 21,9 12,22 3,9" fill="${color}" stroke="#140e14" stroke-width="1.8"/><line x1="3" y1="9" x2="21" y2="9" stroke="#fff" stroke-width="1.4"/>`,
    ice:    `<path d="M12 2V22M2 12H22M5 5L19 19M19 5L5 19" stroke="#140e14" stroke-width="3.2" stroke-linecap="round"/><path d="M12 2V22M2 12H22M5 5L19 19M19 5L5 19" stroke="${color}" stroke-width="1.8" stroke-linecap="round"/>`,
    skull:  `<path d="M6 15V10C6 6 8.6 3 12 3C15.4 3 18 6 18 10V15L16 17V20H8V17L6 15Z" fill="${color}" stroke="#140e14" stroke-width="1.7"/><circle cx="9.5" cy="11" r="1.8" fill="#140e14"/><circle cx="14.5" cy="11" r="1.8" fill="#140e14"/>`,
  };
  return `<svg viewBox="0 0 24 24" width="22" height="22" aria-hidden="true">${paths[glyph] || paths.star}</svg>`;
}
