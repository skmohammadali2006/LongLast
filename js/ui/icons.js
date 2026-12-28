/**
 * FATEFORGE — Original crisp SVG emblems for symbols, units, enemies & boss.
 */

export function symbolIcon(id, size = 32) {
  const s = size;
  switch (id) {
    case 'vanguard':
    case 'bulwark_paladin':
    case 'rift_berserker':
      return `<svg width="${s}" height="${s}" viewBox="0 0 36 36" fill="none">
        <path d="M18 4L28 11V19L18 32L8 19V11L18 4Z" fill="#3a1f1b" stroke="#e07a5f" stroke-width="2"/>
        <path d="M18 8V26M11 16H25" stroke="#f3c969" stroke-width="2.6" stroke-linecap="round"/>
        <circle cx="18" cy="16" r="2.6" fill="#fef3c7"/>
      </svg>`;
    case 'ironclad':
    case 'aegis_sentinel':
    case 'thorn_bastion':
      return `<svg width="${s}" height="${s}" viewBox="0 0 36 36" fill="none">
        <path d="M7 9L18 5L29 9V18C29 25 18 31 18 31C18 31 7 25 7 18V9Z" fill="#17253d" stroke="#60a5fa" stroke-width="2.2"/>
        <path d="M18 10V26M11 15L18 12L25 15" stroke="#bae6fd" stroke-width="2.2" stroke-linecap="round"/>
      </svg>`;
    case 'skirmisher':
    case 'storm_archer':
    case 'venom_stalker':
      return `<svg width="${s}" height="${s}" viewBox="0 0 36 36" fill="none">
        <path d="M11 6C21 10 21 26 11 30" stroke="#4ade80" stroke-width="2.8" stroke-linecap="round"/>
        <path d="M11 6V30" stroke="#86efac" stroke-width="1.4" stroke-dasharray="3 2"/>
        <path d="M8 18H28M23 13L29 18L23 23" stroke="#f3c969" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>
      </svg>`;
    case 'arcanist':
    case 'sunweaver':
    case 'pyromancer':
      return `<svg width="${s}" height="${s}" viewBox="0 0 36 36" fill="none">
        <polygon points="18,4 23,14 33,18 23,22 18,32 13,22 3,18 13,14" fill="#2e1747" stroke="#c084fc" stroke-width="2"/>
        <circle cx="18" cy="18" r="4.5" fill="#f5d0fe"/>
      </svg>`;
    case 'treasure':
      return `<svg width="${s}" height="${s}" viewBox="0 0 36 36" fill="none">
        <circle cx="18" cy="18" r="13" fill="#422c0c" stroke="#f3c969" stroke-width="2.5"/>
        <circle cx="18" cy="18" r="8.5" stroke="#fbbf24" stroke-width="1.5" stroke-dasharray="3 2"/>
        <path d="M18 11V25M14 15H22M14 21H22" stroke="#fef3c7" stroke-width="2" stroke-linecap="round"/>
      </svg>`;
    case 'slag':
      return `<svg width="${s}" height="${s}" viewBox="0 0 36 36" fill="none">
        <path d="M10 24L8 15L16 9L26 12L28 22L20 28L10 24Z" fill="#1e293b" stroke="#64748b" stroke-width="2" stroke-linejoin="round"/>
        <path d="M14 17L21 20M15 22L22 15" stroke="#475569" stroke-width="2" stroke-linecap="round"/>
      </svg>`;
    case 'wild':
      return `<svg width="${s}" height="${s}" viewBox="0 0 36 36" fill="none">
        <rect x="7" y="7" width="22" height="22" rx="4" transform="rotate(45 18 18)" fill="#0d2f3f" stroke="#4cc9f0" stroke-width="2.4"/>
        <circle cx="18" cy="18" r="5" fill="#e0f2fe"/>
        <path d="M18 5V10M18 26V31M5 18H10M26 18H31" stroke="#f3c969" stroke-width="2.2" stroke-linecap="round"/>
      </svg>`;
    case 'ash_crawler':
      return `<svg width="${s}" height="${s}" viewBox="0 0 36 36" fill="none">
        <path d="M9 24L13 13L18 18L23 11L27 24L18 28L9 24Z" fill="#3f131f" stroke="#fb7185" stroke-width="2.2" stroke-linejoin="round"/>
        <circle cx="14" cy="21" r="1.8" fill="#fef08a"/>
        <circle cx="22" cy="21" r="1.8" fill="#fef08a"/>
      </svg>`;
    case 'obsidian_guard':
      return `<svg width="${s}" height="${s}" viewBox="0 0 36 36" fill="none">
        <rect x="8" y="6" width="20" height="24" rx="4" fill="#1e293b" stroke="#94a3b8" stroke-width="2.5"/>
        <path d="M12 14H24M18 10V26" stroke="#e2e8f0" stroke-width="2.2" stroke-linecap="round"/>
      </svg>`;
    case 'cinder_bolt':
      return `<svg width="${s}" height="${s}" viewBox="0 0 36 36" fill="none">
        <path d="M27 8L9 18L27 28L22 18L27 8Z" fill="#431407" stroke="#fb923c" stroke-width="2.2" stroke-linejoin="round"/>
        <circle cx="15" cy="18" r="2.2" fill="#fde047"/>
      </svg>`;
    case 'gatebreaker':
      return `<svg width="${s}" height="${s}" viewBox="0 0 36 36" fill="none">
        <path d="M6 12L12 5L18 10L24 5L30 12V25L18 32L6 25V12Z" fill="#450a0a" stroke="#ef4444" stroke-width="2.4" stroke-linejoin="round"/>
        <path d="M12 18H16M20 18H24" stroke="#fde047" stroke-width="2.8" stroke-linecap="round"/>
        <path d="M13 24L18 27L23 24" stroke="#fca5a5" stroke-width="2" stroke-linecap="round"/>
      </svg>`;
    default:
      return `<svg width="${s}" height="${s}" viewBox="0 0 36 36"><circle cx="18" cy="18" r="12" fill="#334155" stroke="#f3c969" stroke-width="2"/></svg>`;
  }
}

export function badgeIcon(type) {
  switch (type) {
    case 'core': return '◈';
    case 'relic': return '✦';
    case 'equipment': return '⚔';
    case 'bundle': return '⬡';
    case 'unit_recruit': return '▲';
    default: return '•';
  }
}
