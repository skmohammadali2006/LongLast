/**
 * FATEFORGE — Content Registry & Startup Data Validator.
 */
import * as Content from '../data/content.js?v=45';

export function validateContent(content = Content) {
  const errors = [];

  // Check symbols point to valid units
  for (const [id, sym] of Object.entries(content.SYMBOLS)) {
    if (sym.id !== id) errors.push(`Symbol key mismatch: ${id} !== ${sym.id}`);
    if (sym.weight <= 0) errors.push(`Symbol ${id} has non-positive weight ${sym.weight}`);
    if (sym.category === 'unit' && !content.UNITS[sym.unitId]) {
      errors.push(`Symbol ${id} references missing unit ${sym.unitId}`);
    }
  }

  // Check units & evolutions cross-reference
  for (const [id, unit] of Object.entries(content.UNITS)) {
    if (unit.id !== id) errors.push(`Unit key mismatch: ${id}`);
    if (!Array.isArray(unit.evolutions) || unit.evolutions.length < 1) {
      errors.push(`Unit ${id} has no evolutions`);
    } else {
      for (const evoId of unit.evolutions) {
        const evo = content.EVOLUTIONS[evoId];
        if (!evo) errors.push(`Unit ${id} references missing evolution ${evoId}`);
        else if (evo.baseId !== id) {
          errors.push(`Evolution ${evoId} baseId ${evo.baseId} does not match ${id}`);
        }
      }
    }
  }

  // Check paylines cover valid 0..8 cells
  const seenPaylines = new Set();
  for (const line of content.PAYLINES) {
    if (seenPaylines.has(line.id)) errors.push(`Duplicate payline ${line.id}`);
    seenPaylines.add(line.id);
    if (!Array.isArray(line.cells) || line.cells.length !== 3) {
      errors.push(`Payline ${line.id} must have exactly 3 cells`);
    } else {
      for (const c of line.cells) {
        if (c < 0 || c > 8) errors.push(`Payline ${line.id} cell ${c} out of range`);
      }
    }
  }

  // Check waves reference valid enemies / boss
  for (const wave of content.WAVES) {
    for (const sp of wave.spawns) {
      const exists = sp.isBoss ? Boolean(content.BOSSES[sp.id]) : Boolean(content.ENEMIES[sp.id]);
      if (!exists) errors.push(`Wave ${wave.wave} references missing enemy ${sp.id}`);
      if (sp.row < 0 || sp.row > 2 || sp.col < 0 || sp.col > 4) {
        errors.push(`Wave ${wave.wave} spawn out of 5x3 bounds: (${sp.row},${sp.col})`);
      }
    }
  }

  return { ok: errors.length === 0, errors };
}

export { Content };
