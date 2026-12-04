// Rank tiers preview (Nir's idea, Orel 12-04): Common, Rare, Elite, Legendary. Each class keeps its colour; the tier lives on the
// set / weapon you wear. Three takes on how the climb reads:
//  A Glow:   same gear, the glow grows (none, soft edge, strong + sparks, full + gold trim + aura)
//  B Gear:   the set itself grows: fewer pieces in plain dull metal at Common, full polished set at Elite, gold trim at Legendary
//  C Aura:   same gear, the ground and air around you grow (nothing, a rune ring, rising motes, a pillar with a gold halo)
// Roblox mapping: palette swaps = SurfaceAppearance/Color per tier, glow = Neon parts + Highlight, aura = ParticleEmitter + Beam + a ring MeshPart.
export const TIERS = [['רגיל', 'Common'], ['נדיר', 'Rare'], ['עילית', 'Elite'], ['אגדי', 'Legendary']];
export const TITLES = {
  warrior: [['Squire', 'נושא כלים'], ['Warrior', 'לוחם'], ['Champion', 'אלוף'], ['Warlord', 'אדון מלחמה']],
  tank: [['Guard', 'שומר'], ['Defender', 'מגן'], ['Juggernaut', 'ענק'], ['Titan', 'טיטאן']],
  mage: [['Apprentice', 'שוליה'], ['Mage', 'מכשף'], ['Archmage', 'ארכי-מכשף'], ['Arcane Legend', 'אגדת הקסם']],
  archer: [['Scout', 'סייר'], ['Archer', 'קשת'], ['Ranger', 'צייד'], ['Starshot', 'יורה כוכבים']],
  assassin: [['Rogue', 'נוכל'], ['Assassin', 'מתנקש'], ['Shadow', 'צל'], ['Phantom', 'רוח רפאים']],
};
export const TAKES = {
  A: ['זוהר', 'אותו ציוד, והזוהר גדל: בלי זוהר, שוליים רכים, זוהר חזק עם ניצוצות, ובאגדי זוהר מלא, עיטור זהב והילה.'],
  B: ['ציוד', 'הסט עצמו גדל: ברגיל מעט חלקים במתכת עמומה, בנדיר עוד חלקים בצבע, בעילית סט מלא ומבריק, ובאגדי עיטורי זהב.'],
  C: ['הילה', 'אותו ציוד, והאוויר סביב הדמות גדל: כלום, מעגל רונות על הרצפה, נקודות אור עולות, ועמוד אור עם הילת זהב מעל הראש.'],
};
const TANK_ITEMS = [['Boot', 'Forearm', 'Hip'], ['Boot', 'Forearm', 'Hip', 'Chest', 'Shin', 'Knee', 'Thigh']];
const GOLD = '#d9a93a', GOLD_D = '#7a5a1a';
const mix = (a, b, k) => { const p = h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16)); const A = p(a), B = p(b); return '#' + A.map((v, i) => Math.round(v + (B[i] - v) * k).toString(16).padStart(2, '0')).join('') };
const grey = (h, k) => { const v = [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16)); const g = Math.round(v[0] * .3 + v[1] * .59 + v[2] * .11); return mix(h, '#' + [g, g, g].map(x => x.toString(16).padStart(2, '0')).join(''), k) };
// cells: shell, accent dark, accent, glow trim, metal
export function look(take, tier, way, tiers3, cls) {
  const c = way.cells, glow = way.glow || c[3];
  const items = take === 'B' && tier < 2 ? (cls === 'tank' ? TANK_ITEMS[tier] : tiers3[String(tier + 1)]) : null;
  if (take === 'A') return { items, glow, cells: tier === 0 ? [c[0], grey(c[1], .7), grey(c[2], .6), grey(c[1], .7), c[4]] : tier === 3 ? [c[0], c[1], c[2], mix(c[3], '#ffffff', .3), GOLD] : c,
    intensity: [0, 1.5, 2.5, 3.4][tier], metal: [.3, .35, .45, .6][tier], weapon: [0, .5, 1.2, 2.2][tier] };
  if (take === 'B') return { items, glow, cells: [[grey(c[0], .6), grey(c[1], .85), grey(c[2], .8), grey(c[2], .85), '#55555a'], [c[0], c[1], grey(c[2], .15), c[3], '#8a8e98'], [c[0], c[1], c[2], c[3], '#c8ccd6'], [c[0], GOLD_D, c[2], mix(c[3], GOLD, .35), GOLD]][tier],
    intensity: [0, .45, .9, 1.4][tier], metal: [.15, .45, .7, .8][tier], rough: [.75, .5, .3, .25][tier], weapon: [0, .3, .8, 1.4][tier] };
  return { items, glow, cells: tier === 0 ? [c[0], c[1], c[2], grey(c[2], .4), c[4]] : c, intensity: [0, .7, .9, 1.1][tier], weapon: [0, .3, .5, .8][tier] };
}
// per-frame tier FX around the hero (E = engine API, col = class glow colour)
export function tierFx(E, take, tier, t, col) {
  const { V, P, C, TAU } = E; const gold = C(GOLD), white = C('#ffffff');
  for (const w of E.hero.weapons) w.glow = 0;
  if (take === 'A') {
    if (tier >= 2) { const r = E.rng(31); for (let i = 0; i < (tier === 3 ? 12 : 6); i++) { const ph = r() * 5, k = ((t * (.6 + r() * .6) + ph) % 1.4) / 1.4; if (k > 1) continue; const p = V((r() - .5) * 1.6, .6 + r() * 4.4, (r() - .5) * .9);
      P.star.add(p, .45 * Math.sin(Math.PI * k), i % 3 ? col : white, .9, Math.min(15, Math.floor(k * 16)), 0); E.addParts(1) } }
    if (tier === 3) { P.glow.add(V(0, 2.8, 0), 6.5, col, .16); for (let i = 0; i < 8; i++) { const an = t * .8 + i / 8 * TAU, y = .4 + ((t * .3 + i * .29) % 1) * 4.6; P.glow.add(V(Math.cos(an) * 1.5, y, Math.sin(an) * 1.5), .35, i % 2 ? gold : col, .6 * Math.sin(Math.PI * ((t * .3 + i * .29) % 1))) } E.addParts(9) }
  } else if (take === 'B') {
    if (tier === 3) { const r = E.rng(7); for (let i = 0; i < 6; i++) { const k = ((t * .7 + r() * 3) % 1.6) / 1.6; if (k > 1) continue; P.star.add(V((r() - .5) * 1.5, 1 + r() * 4, (r() - .5) * .8), .4 * Math.sin(Math.PI * k), gold, .9, Math.min(15, Math.floor(k * 16)), 0) } E.addParts(6) }
  } else {
    if (tier >= 1) { E.decal(tier === 3 ? 'starsigil' : 'runecircle', V(0, .04, 0), [0, 1.8, 2.2, 2.6][tier], tier === 3 ? gold : col, [0, .55, .8, 1][tier], 1, t * .25); E.ring(V(0, .06, 0), [0, 1.9, 2.3, 2.7][tier], col, .5 + .2 * Math.sin(t * 3), .06) }
    if (tier >= 2) { for (let i = 0; i < (tier === 3 ? 14 : 8); i++) { const an = i / 7 * TAU + t * .5, k = (t * .45 + i * .37) % 1; P.glow.add(V(Math.cos(an) * 1.7 * (1 - k * .3), .2 + k * 5, Math.sin(an) * 1.7 * (1 - k * .3)), .3, i % 3 || tier < 3 ? col : gold, .8 * Math.sin(Math.PI * k)) } E.addParts(14) }
    if (tier === 3) { E.pillar(V(0, 0, 0), 2.3, 7, col, .07); E.ring(V(0, 6.1, 0), .6, gold, .9, .08); P.glow.add(V(0, 6.1, 0), 1.4, gold, .35);
      for (let i = 0; i < 4; i++) { const an = t * 1.6 + i / 4 * TAU; P.flash.add(V(Math.cos(an) * 2.2, 3 + Math.sin(t * 2 + i) * .6, Math.sin(an) * 2.2), .4, white, .8, 0) } E.addParts(6) }
  }
}
