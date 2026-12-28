// PROTOTYPE (046), throwaway. Never ship.
// Renders: 5 Hour-Hand Residents (with snow-sculpture variants & ear-clearing hats),
// 4 new personified moods (true pre-blade peekBehind + gripping paws, sing ♪♫, daytime boredSleep Zzz, readBook),
// dial-wide rain umbrellas (animated resident umbrella splashes + 5 bespoke Second-Hand Actor umbrellas),
// and Minute-Hand Living Props (sunny gravity-hanging laundry, glass wind-chime, dusk lantern, rain beads).

const DIAL_LIFE_VARIANTS = {
  A: {
    name: 'A · Storybook Horology (推荐)',
    propScale: 1.0,
    earScale: 1.0,
    noteAlpha: 0.92,
    desc: 'Balanced miniature horology: 0.068R sunny laundry on 0.26R..0.52R, crisp animal ears, clear pre-blade peekBehind paws.',
  },
  B: {
    name: 'B · Delicate Engraving',
    propScale: 0.78,
    earScale: 0.86,
    noteAlpha: 0.72,
    desc: 'Ultra-restrained watchmaker engraving scale: smaller muted linen garments and subtler mood bubbles.',
  },
  C: {
    name: 'C · Cozy Bold',
    propScale: 1.24,
    earScale: 1.15,
    noteAlpha: 1.0,
    desc: 'Chunky nightstand visibility: larger playful garments and oversized expressive ears (tests printing clearance).',
  },
};

const SCENES = {
  sunnyLaundry:  { sunAlt: 36, temp: 22, feels: 22, cat: 'clear',        outfit: 'content', prop: 'none',      band: '#7FA98C', wind: 14 },
  rainUmbrellas: { sunAlt: 22, temp: 11, feels: 10, cat: 'rain',         outfit: 'bundled', prop: 'umbrella',  band: '#7AAFD9', wind: 16 },
  breezeChime:   { sunAlt: 26, temp: 17, feels: 16, cat: 'cloudy',       outfit: 'content', prop: 'none',      band: '#7FA98C', wind: 20 },
  duskLantern:   { sunAlt: -10, temp: 14, feels: 13, cat: 'clear',       outfit: 'content', prop: 'none',      band: '#7AAFD9', wind: 6  },
  snowSculpture: { sunAlt: 14, temp: -6, feels: -7, cat: 'snow',         outfit: 'snowman', prop: 'snowDust',  band: '#5C98D9', wind: 8  },
  summerSun:     { sunAlt: 44, temp: 35, feels: 36, cat: 'clear',        outfit: 'melting', prop: 'sunglasses',band: '#DE663F', wind: 10 },
};

function deg2rad(d) { return d * Math.PI / 180; }
function polarPt(C, R, frac, deg) {
  const a = deg2rad(deg - 90);
  return { x: C.x + R * frac * Math.cos(a), y: C.y + R * frac * Math.sin(a) };
}
function smoothstep(a, b, x) {
  const t = Math.max(0, Math.min(1, (x - a) / (b - a)));
  return t * t * (3 - 2 * t);
}
function shortestDelta(a, b) {
  let d = (b - a) % 360;
  if (d > 180) d -= 360;
  if (d < -180) d += 360;
  return Math.abs(d);
}

function makeTheme(sunAlt, cat) {
  const darkness = sunAlt >= 8 ? 0 : sunAlt <= -8 ? 1 : (8 - sunAlt) / 16;
  const isDark = darkness > 0.5;
  const cloudy = cat === 'rain' || cat === 'cloudy';
  return {
    isDark, darkness, lume: Math.max(0, (darkness - 0.35) / 0.65),
    plateTop: isDark ? '#111827' : (cloudy ? '#E4E7EC' : '#F6F0E4'),
    plateBottom: isDark ? '#090D16' : (cloudy ? '#D4DAE3' : '#EAE0CE'),
    ink: isDark ? '#E8EDF5' : '#1E2530',
    inkMuted: isDark ? '#98A4B8' : '#657082',
    handA: isDark ? '#D6DFEC' : '#264266',
    handB: isDark ? '#9AA7BA' : '#162942',
    shadow: isDark ? 'rgba(0,0,0,0.52)' : 'rgba(15,24,40,0.22)',
    gold: '#C9A45A',
    lumeColor: '#7BE8D0',
  };
}

function drawDialBase(ctx, C, R, theme, scene, t) {
  ctx.save();
  ctx.beginPath();
  ctx.arc(C.x, C.y, R * 0.985, 0, Math.PI * 2);
  ctx.clip();

  const pg = ctx.createLinearGradient(C.x, C.y - R, C.x, C.y + R);
  pg.addColorStop(0, theme.plateTop);
  pg.addColorStop(1, theme.plateBottom);
  ctx.fillStyle = pg;
  ctx.fillRect(C.x - R, C.y - R, R * 2, R * 2);

  // Warm sun glow on clear sunny days
  if (!theme.isDark && scene.cat === 'clear') {
    const sg = ctx.createRadialGradient(C.x + R * 0.18, C.y - R * 0.56, 2, C.x + R * 0.18, C.y - R * 0.56, R * 0.65);
    sg.addColorStop(0, 'rgba(255,216,120,0.45)');
    sg.addColorStop(1, 'rgba(255,216,120,0)');
    ctx.fillStyle = sg;
    ctx.fillRect(C.x - R, C.y - R, R * 2, R * 2);
    ctx.fillStyle = '#E6B84C';
    ctx.beginPath(); ctx.arc(C.x + R * 0.18, C.y - R * 0.56, R * 0.042, 0, Math.PI * 2); ctx.fill();
  }

  // Soft rain streaks in rainy scene
  if (scene.cat === 'rain') {
    ctx.strokeStyle = theme.isDark ? 'rgba(140,196,245,0.22)' : 'rgba(65,120,185,0.18)';
    ctx.lineWidth = 1.1;
    for (let i = 0; i < 24; i++) {
      const rx = C.x + ((i * 83) % 440) - 220;
      const ry = C.y - R + (((i * 97 + t * 210) % (R * 2)));
      ctx.beginPath(); ctx.moveTo(rx, ry); ctx.lineTo(rx - 4, ry + 18); ctx.stroke();
    }
  }

  // Rehaut
  ctx.beginPath();
  ctx.arc(C.x, C.y, R * 0.985, 0, Math.PI * 2);
  ctx.arc(C.x, C.y, R * 0.928, 0, Math.PI * 2, true);
  ctx.fillStyle = theme.isDark ? '#1A202D' : '#D9D0C0';
  ctx.fill('evenodd');

  // Batons & numerals
  for (let h = 0; h < 12; h++) {
    const deg = h * 30;
    const spread = h === 0 ? [-1.55, 1.55] : [0];
    for (const d of spread) {
      const a = deg2rad(deg + d - 90);
      ctx.strokeStyle = theme.ink;
      ctx.lineWidth = R * 0.014;
      ctx.lineCap = 'round';
      ctx.beginPath();
      ctx.moveTo(C.x + R * 0.785 * Math.cos(a), C.y + R * 0.785 * Math.sin(a));
      ctx.lineTo(C.x + R * 0.868 * Math.cos(a), C.y + R * 0.868 * Math.sin(a));
      ctx.stroke();
    }
    const a = deg2rad(deg - 90);
    const num = h === 0 ? '60' : String(h * 5).padStart(2, '0');
    ctx.fillStyle = theme.inkMuted;
    ctx.font = `500 ${Math.round(R * 0.032)}px ui-monospace, Menlo, monospace`;
    ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
    ctx.fillText(num, C.x + R * 0.735 * Math.cos(a), C.y + R * 0.735 * Math.sin(a));
  }

  // Dial Printing (to verify clearance with laundry!)
  ctx.fillStyle = theme.ink;
  ctx.globalAlpha = 0.72;
  ctx.font = `500 ${Math.round(R * 0.036)}px -apple-system, sans-serif`;
  ctx.textAlign = 'center';
  ctx.fillText('MON · DEC 28', C.x, C.y + R * 0.42);
  ctx.font = `500 ${Math.round(R * 0.042)}px "Songti SC", Georgia, serif`;
  ctx.fillText('冬月十九', C.x, C.y + R * 0.50);
  ctx.globalAlpha = 1;
  ctx.restore();
}

function drawHandBlade(ctx, C, R, kind, deg, theme, band) {
  const len = kind === 'hour' ? 0.56 : 0.76;
  const w = kind === 'hour' ? 0.064 : 0.048;
  const tail = 0.10;
  ctx.save();
  ctx.translate(C.x, C.y);
  ctx.rotate(deg2rad(deg));

  // Shadow
  ctx.save();
  ctx.translate(R * 0.010, R * 0.016);
  ctx.filter = `blur(${Math.max(1.5, R * 0.009)}px)`;
  ctx.beginPath();
  ctx.moveTo(0, tail * R); ctx.lineTo(-w * R, -len * 0.18 * R);
  ctx.lineTo(0, -len * R); ctx.lineTo(w * R, -len * 0.18 * R); ctx.closePath();
  ctx.fillStyle = theme.shadow; ctx.fill();
  ctx.restore();

  const g = ctx.createLinearGradient(-w * R, 0, w * R, 0);
  g.addColorStop(0, theme.handA);
  g.addColorStop(0.5, theme.isDark ? '#F0F5FC' : '#3E6594');
  g.addColorStop(1, theme.handB);
  ctx.beginPath();
  ctx.moveTo(0, tail * R); ctx.lineTo(-w * R, -len * 0.18 * R);
  ctx.lineTo(0, -len * R); ctx.lineTo(w * R, -len * 0.18 * R); ctx.closePath();
  ctx.fillStyle = g; ctx.fill();
  ctx.strokeStyle = 'rgba(0,0,0,0.28)'; ctx.lineWidth = R * 0.003; ctx.stroke();

  ctx.strokeStyle = band;
  ctx.lineWidth = w * R * 0.52;
  ctx.lineCap = 'round';
  ctx.beginPath(); ctx.moveTo(0, -len * 0.15 * R); ctx.lineTo(0, -len * 0.80 * R); ctx.stroke();
  ctx.restore();
}

// MARK: Carriage (Variant A Tourbillon Gimbal)
function drawCarriageRear(ctx, anchor, size, hourDeg, theme, band) {
  const rOuter = size * 0.58;
  const seatY = size * 0.06;
  ctx.save();
  ctx.translate(anchor.x, anchor.y);
  ctx.rotate(deg2rad(hourDeg));
  ctx.strokeStyle = theme.isDark ? '#DDE5F0' : '#2E4C73';
  ctx.lineWidth = size * 0.075;
  ctx.lineCap = 'round';
  ctx.beginPath();
  ctx.moveTo(-size * 0.17, size * 0.34); ctx.quadraticCurveTo(-size * 0.21, 0, -size * 0.08, -size * 0.42);
  ctx.moveTo(size * 0.17, size * 0.34);  ctx.quadraticCurveTo(size * 0.21, 0, size * 0.08, -size * 0.42);
  ctx.stroke();
  ctx.restore();

  ctx.save();
  ctx.translate(anchor.x, anchor.y);
  ctx.fillStyle = theme.isDark ? 'rgba(20,28,44,0.88)' : 'rgba(244,239,230,0.86)';
  ctx.beginPath(); ctx.ellipse(0, seatY + size * 0.06, rOuter * 0.86, size * 0.22, 0, 0, Math.PI * 2); ctx.fill();
  ctx.strokeStyle = theme.isDark ? '#DDE5F0' : '#2E4C73';
  ctx.lineWidth = size * 0.062; ctx.lineCap = 'round';
  ctx.beginPath(); ctx.arc(0, -size * 0.14, rOuter, -0.18 * Math.PI, 1.18 * Math.PI); ctx.stroke();
  ctx.fillStyle = theme.isDark ? 'rgba(0,0,0,0.45)' : 'rgba(15,24,40,0.24)';
  ctx.beginPath(); ctx.ellipse(0, seatY + size * 0.06, rOuter * 0.56, size * 0.11, 0, 0, Math.PI * 2); ctx.fill();
  ctx.restore();
}

function drawCarriageFront(ctx, anchor, size, theme, scene) {
  const rOuter = size * 0.58;
  const lipY = size * 0.08;
  ctx.save();
  ctx.translate(anchor.x, anchor.y);
  ctx.strokeStyle = theme.isDark ? '#DDE5F0' : '#2E4C73';
  ctx.lineWidth = size * 0.095; ctx.lineCap = 'round';
  ctx.beginPath();
  ctx.moveTo(-rOuter * 0.90, lipY - size * 0.03);
  ctx.quadraticCurveTo(0, lipY + size * 0.18, rOuter * 0.90, lipY - size * 0.03);
  ctx.stroke();
  ctx.fillStyle = theme.lume > 0.2 ? theme.lumeColor : scene.band;
  ctx.beginPath(); ctx.arc(0, lipY + size * 0.075, size * 0.044, 0, Math.PI * 2); ctx.fill();

  // Lower temperature plaque
  const pw = size * 0.78, ph = size * 0.30, cy = lipY + size * 0.31;
  ctx.fillStyle = theme.isDark ? '#182235' : '#213654';
  ctx.strokeStyle = theme.isDark ? '#B9C7DA' : '#C9A45A';
  ctx.lineWidth = Math.max(1, size * 0.028);
  ctx.beginPath(); ctx.roundRect(-pw / 2, cy - ph / 2, pw, ph, ph * 0.45); ctx.fill(); ctx.stroke();
  ctx.fillStyle = '#F4EFE6';
  ctx.font = `600 ${Math.round(size * 0.23)}px ui-monospace, Menlo, monospace`;
  ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
  ctx.fillText(`${scene.temp}°`, 0, cy + size * 0.01);
  ctx.restore();
}

// MARK: 5 Hour-Hand Residents + 4 New Moods + Upgraded Rain Umbrella
function residentPalette(res, isSnow) {
  if (isSnow) {
    return { light: '#FFFFFF', dark: '#D6E4F5', earOut: '#E8F2FC', earIn: '#B6D0EC', muzzle: '#FFFFFF', nose: '#D97A2B' };
  }
  switch (res) {
    case 'pangmiCat':    return { light: '#F8BE74', dark: '#E28F3B', earOut: '#E28F3B', earIn: '#F7B4B8', muzzle: '#FFF4E2', nose: '#E87E8B', tail: '#E28F3B' };
    case 'littleBear':   return { light: '#B07B54', dark: '#8A5A38', earOut: '#8A5A38', earIn: '#D8B292', muzzle: '#F0DEC6', nose: '#3B2518' };
    case 'littleFox':    return { light: '#E67D42', dark: '#C65722', earOut: '#C65722', earIn: '#F6E8D5', muzzle: '#FAF2E6', nose: '#1F1E24', tail: '#D9642A' };
    case 'littleRabbit': return { light: '#FFFBF4', dark: '#E8DFD2', earOut: '#EFE7DC', earIn: '#F5B8C0', muzzle: '#FFFFFF', nose: '#E88592' };
    default:             return { light: '#F4D9BC', dark: '#E0B28C', earOut: null, earIn: null, muzzle: null, nose: null };
  }
}

function drawResidentEars(ctx, res, size, pal, earScale, droop) {
  const es = earScale;
  if (res === 'pangmiCat') {
    for (const s of [-1, 1]) {
      ctx.fillStyle = pal.earOut;
      ctx.beginPath();
      ctx.moveTo(s * 0.11 * size, -0.34 * size);
      ctx.lineTo(s * 0.27 * es * size, -0.54 * es * size);
      ctx.lineTo(s * 0.26 * size, -0.22 * size);
      ctx.closePath(); ctx.fill(); ctx.stroke();
      ctx.fillStyle = pal.earIn;
      ctx.beginPath();
      ctx.moveTo(s * 0.15 * size, -0.34 * size);
      ctx.lineTo(s * 0.24 * es * size, -0.46 * es * size);
      ctx.lineTo(s * 0.23 * size, -0.26 * size);
      ctx.closePath(); ctx.fill();
    }
  } else if (res === 'littleBear') {
    for (const s of [-1, 1]) {
      ctx.fillStyle = pal.earOut;
      ctx.beginPath(); ctx.arc(s * 0.22 * size, -0.36 * size, 0.105 * es * size, 0, Math.PI * 2); ctx.fill(); ctx.stroke();
      ctx.fillStyle = pal.earIn;
      ctx.beginPath(); ctx.arc(s * 0.22 * size, -0.36 * size, 0.055 * es * size, 0, Math.PI * 2); ctx.fill();
    }
  } else if (res === 'littleFox') {
    for (const s of [-1, 1]) {
      ctx.fillStyle = pal.earOut;
      ctx.beginPath();
      ctx.moveTo(s * 0.09 * size, -0.34 * size);
      ctx.lineTo(s * 0.30 * es * size, -0.60 * es * size);
      ctx.lineTo(s * 0.26 * size, -0.20 * size);
      ctx.closePath(); ctx.fill(); ctx.stroke();
      // Cream ear tip
      ctx.fillStyle = pal.earIn;
      ctx.beginPath();
      ctx.moveTo(s * 0.22 * es * size, -0.50 * es * size);
      ctx.lineTo(s * 0.30 * es * size, -0.60 * es * size);
      ctx.lineTo(s * 0.28 * es * size, -0.44 * es * size);
      ctx.closePath(); ctx.fill();
    }
  } else if (res === 'littleRabbit') {
    for (const s of [-1, 1]) {
      ctx.save();
      ctx.translate(s * 0.14 * size, -0.36 * size);
      ctx.rotate(s * (0.20 + droop * 0.32));
      ctx.fillStyle = pal.earOut;
      ctx.beginPath(); ctx.ellipse(0, -0.20 * es * size, 0.075 * es * size, 0.23 * es * size, 0, 0, Math.PI * 2); ctx.fill(); ctx.stroke();
      ctx.fillStyle = pal.earIn;
      ctx.beginPath(); ctx.ellipse(0, -0.19 * es * size, 0.036 * es * size, 0.15 * es * size, 0, 0, Math.PI * 2); ctx.fill();
      ctx.restore();
    }
  }
}

function drawResidentFaceDetails(ctx, res, size, pal, mood, t, isSnow) {
  const nod = mood === 'boredSleep' ? 0.08 : 0;
  // Muzzle / whiskers / forehead stripes
  if (!isSnow && res === 'pangmiCat') {
    ctx.strokeStyle = '#9C5519'; ctx.lineWidth = size * 0.022; ctx.lineCap = 'round';
    for (const sx of [-0.07, 0, 0.07]) {
      ctx.beginPath(); ctx.moveTo(sx * size, (-0.37 + nod) * size); ctx.lineTo(sx * 0.8 * size, (-0.31 + nod) * size); ctx.stroke();
    }
    // Whiskers
    ctx.strokeStyle = 'rgba(70,40,18,0.65)'; ctx.lineWidth = size * 0.015;
    for (const s of [-1, 1]) {
      ctx.beginPath();
      ctx.moveTo(s * 0.18 * size, (-0.12 + nod) * size); ctx.lineTo(s * 0.33 * size, (-0.15 + nod) * size);
      ctx.moveTo(s * 0.18 * size, (-0.08 + nod) * size); ctx.lineTo(s * 0.32 * size, (-0.07 + nod) * size);
      ctx.stroke();
    }
  }
  if (!isSnow && pal.muzzle) {
    ctx.fillStyle = pal.muzzle;
    ctx.beginPath(); ctx.ellipse(0, (-0.09 + nod) * size, 0.11 * size, 0.075 * size, 0, 0, Math.PI * 2); ctx.fill();
  }
  if (pal.nose) {
    ctx.fillStyle = pal.nose;
    ctx.beginPath();
    if (isSnow && res === 'keeper') {
      ctx.moveTo(0, (-0.17 + nod) * size); ctx.lineTo(0.20 * size, (-0.13 + nod) * size); ctx.lineTo(0, (-0.10 + nod) * size);
    } else {
      ctx.arc(0, (-0.11 + nod) * size, 0.036 * size, 0, Math.PI * 2);
    }
    ctx.fill();
  }

  // Eyes (mood-reactive!)
  const dart = mood === 'peekBehind' ? Math.sin(t * 2.4) * 0.032 : 0;
  ctx.strokeStyle = '#181C24'; ctx.fillStyle = '#181C24';
  ctx.lineWidth = size * 0.026; ctx.lineCap = 'round';
  for (const ex of [-0.095, 0.095]) {
    ctx.beginPath();
    if (mood === 'boredSleep') {
      ctx.arc(ex * size, (-0.18 + nod) * size, 0.044 * size, 0.12 * Math.PI, 0.88 * Math.PI);
      ctx.stroke();
    } else if (mood === 'sing') {
      ctx.arc(ex * size, (-0.19 + nod) * size, 0.046 * size, 1.15 * Math.PI, 1.85 * Math.PI);
      ctx.stroke();
    } else if (mood === 'peekBehind') {
      ctx.fillStyle = '#FFFFFF';
      ctx.arc(ex * size, (-0.19 + nod) * size, 0.052 * size, 0, Math.PI * 2); ctx.fill(); ctx.stroke();
      ctx.fillStyle = '#141820';
      ctx.beginPath(); ctx.arc((ex + dart) * size, (-0.19 + nod) * size, 0.026 * size, 0, Math.PI * 2); ctx.fill();
    } else {
      ctx.arc(ex * size, (-0.19 + nod) * size, 0.032 * size, 0, Math.PI * 2); ctx.fill();
    }
  }

  // Mouth (open oval when singing or yawning!)
  if (mood === 'sing') {
    ctx.fillStyle = '#C94E52';
    ctx.beginPath(); ctx.ellipse(0, (-0.08 + nod) * size, 0.042 * size, 0.052 * size * (0.7 + 0.3 * Math.abs(Math.sin(t * 7))), 0, 0, Math.PI * 2); ctx.fill();
  } else if (mood === 'boredSleep' && (t % 6) < 1.5) {
    // Yawn!
    ctx.fillStyle = '#C96A6E';
    ctx.beginPath(); ctx.ellipse(0, (-0.07 + nod) * size, 0.045 * size, 0.058 * size, 0, 0, Math.PI * 2); ctx.fill();
  } else if (mood !== 'peekBehind') {
    ctx.beginPath(); ctx.arc(0, (-0.09 + nod) * size, 0.05 * size, 0.15 * Math.PI, 0.85 * Math.PI); ctx.stroke();
  }
}

function drawResident(ctx, anchor, size, state, theme, scene, pass) {
  // pass: 'preBlade' (for peekBehind hidden body!), 'cradled' (normal body inside Carriage), 'paws' (foreground gripping paws in peekBehind!)
  const V = DIAL_LIFE_VARIANTS[state.variant];
  const isSnow = scene.outfit === 'snowman';
  const canPeek = state.mood === 'peekBehind' && !isSnow && scene.prop !== 'umbrella';
  const res = state.resident;
  const pal = residentPalette(res, isSnow);
  const t = state.t;

  // Determine lateral peek offset cleanly away from the Hour Hand tip!
  const tipX = Math.sin(deg2rad(state.hourDeg));
  const peekSide = tipX >= 0 ? -1 : 1;

  if (pass === 'preBlade') {
    if (!canPeek) return;
    ctx.save();
    ctx.translate(anchor.x, anchor.y);
    // Shift behind the blade & carriage, peeking crown + ears + darting eyes out the upper side!
    const bob = Math.sin(t * 1.9) * 0.04;
    ctx.translate(peekSide * size * 0.24, -size * (0.28 + bob));
    ctx.rotate(peekSide * 0.16);
    ctx.strokeStyle = theme.isDark ? 'rgba(255,255,255,0.28)' : 'rgba(20,28,40,0.32)';
    ctx.lineWidth = size * 0.025;
    drawResidentEars(ctx, res, size, pal, V.earScale, 0.2);
    const g = ctx.createRadialGradient(-0.08 * size, -0.24 * size, 0.04 * size, 0, -0.16 * size, 0.25 * size);
    g.addColorStop(0, pal.light); g.addColorStop(1, pal.dark);
    ctx.fillStyle = g;
    ctx.beginPath(); ctx.arc(0, -0.16 * size, 0.25 * size, 0, Math.PI * 2); ctx.fill(); ctx.stroke();
    drawResidentFaceDetails(ctx, res, size, pal, 'peekBehind', t, false);
    // Perched hat
    ctx.fillStyle = '#A8946A';
    ctx.beginPath(); ctx.ellipse(0, -0.40 * size, 0.22 * size, 0.09 * size, 0, Math.PI, 2 * Math.PI); ctx.fill(); ctx.stroke();
    ctx.restore();
    return;
  }

  if (pass === 'paws') {
    if (!canPeek) return;
    // Two adorable little paws gripping the foreground Carriage rim while hiding behind!
    ctx.save();
    ctx.translate(anchor.x, anchor.y);
    ctx.strokeStyle = theme.isDark ? 'rgba(255,255,255,0.35)' : 'rgba(20,28,40,0.35)';
    ctx.lineWidth = size * 0.024;
    for (const px of [peekSide * 0.12 - 0.12, peekSide * 0.12 + 0.12]) {
      ctx.fillStyle = pal.light;
      ctx.beginPath(); ctx.ellipse(px * size, 0.04 * size, 0.075 * size, 0.055 * size, 0, 0, Math.PI * 2); ctx.fill(); ctx.stroke();
    }
    ctx.restore();
    return;
  }

  if (canPeek) return; // Resident is currently hidden behind the blade!

  // Regular 'cradled' pass inside the Carriage
  const hop = state.wakeBounce > 0 ? Math.sin(state.wakeBounce * Math.PI) * 0.22 : 0;
  const sway = state.mood === 'sing' ? 0.11 * Math.sin(t * 5.2) : 0.025 * Math.sin(t * 1.8);
  const nodDrop = state.mood === 'boredSleep' ? 0.06 : 0;

  ctx.save();
  ctx.translate(anchor.x, anchor.y);
  ctx.rotate(sway);
  ctx.translate(0, size * (-0.46 - hop + nodDrop));
  ctx.strokeStyle = theme.isDark ? 'rgba(255,255,255,0.25)' : 'rgba(20,28,40,0.26)';
  ctx.lineWidth = size * 0.024;

  // Tail peeking beside the Carriage for Pangmi Cat & Little Fox!
  if (!isSnow && (res === 'pangmiCat' || res === 'littleFox')) {
    const wag = Math.sin(t * 3.4) * 0.16;
    ctx.strokeStyle = pal.tail;
    ctx.lineWidth = size * (res === 'littleFox' ? 0.13 : 0.09);
    ctx.lineCap = 'round';
    ctx.beginPath();
    ctx.moveTo(-0.20 * size, 0.44 * size);
    ctx.quadraticCurveTo((-0.44 - wag) * size, 0.34 * size, (-0.38 - wag) * size, 0.12 * size);
    ctx.stroke();
    if (res === 'littleFox') {
      ctx.fillStyle = '#FAF2E6';
      ctx.beginPath(); ctx.arc((-0.38 - wag) * size, 0.12 * size, 0.065 * size, 0, Math.PI * 2); ctx.fill();
    }
    ctx.strokeStyle = theme.isDark ? 'rgba(255,255,255,0.25)' : 'rgba(20,28,40,0.26)';
    ctx.lineWidth = size * 0.024;
  }

  // Body (Snow-sculpture vs Feels-like outfit!)
  if (isSnow) {
    ctx.fillStyle = '#F2F7FF';
    ctx.beginPath(); ctx.arc(0, 0.24 * size, 0.33 * size, 0, Math.PI * 2); ctx.fill(); ctx.stroke();
    // Red winter scarf
    ctx.fillStyle = '#D94E3E';
    ctx.fillRect(-0.20 * size, -0.02 * size, 0.40 * size, 0.09 * size);
  } else {
    const coatMap = { parka: '#C8453A', bundled: '#5D9CE6', content: '#7FA98C', summer: '#F4C542', melting: '#F2F0E4' };
    const coat = coatMap[scene.outfit] || '#7FA98C';
    ctx.fillStyle = coat;
    ctx.beginPath();
    ctx.moveTo(-0.22 * size, 0.06 * size); ctx.lineTo(-0.20 * size, 0.56 * size);
    ctx.lineTo(0.20 * size, 0.56 * size);  ctx.lineTo(0.22 * size, 0.06 * size);
    ctx.closePath(); ctx.fill(); ctx.stroke();

    // Arms
    ctx.strokeStyle = coat; ctx.lineWidth = size * 0.09; ctx.lineCap = 'round';
    const armLift = state.mood === 'sing' ? -0.18 * Math.abs(Math.sin(t * 5.2)) : 0;
    ctx.beginPath();
    ctx.moveTo(-0.22 * size, 0.16 * size); ctx.lineTo(-0.34 * size, (0.42 + armLift) * size);
    ctx.moveTo(0.22 * size, 0.16 * size);  ctx.lineTo(0.34 * size, (scene.prop === 'umbrella' ? 0.16 : 0.42 + armLift) * size);
    ctx.stroke();
    ctx.strokeStyle = theme.isDark ? 'rgba(255,255,255,0.25)' : 'rgba(20,28,40,0.26)';
    ctx.lineWidth = size * 0.024;
  }

  // Ears BEHIND/AROUND hat
  drawResidentEars(ctx, res, size, pal, V.earScale, state.mood === 'boredSleep' ? 0.7 : 0);

  // Head
  const g = ctx.createRadialGradient(-0.08 * size, -0.24 * size, 0.04 * size, 0, -0.16 * size, 0.25 * size);
  g.addColorStop(0, pal.light); g.addColorStop(1, pal.dark);
  ctx.fillStyle = g;
  ctx.beginPath(); ctx.arc(0, -0.16 * size, 0.25 * size, 0, Math.PI * 2); ctx.fill(); ctx.stroke();
  drawResidentFaceDetails(ctx, res, size, pal, state.mood, t, isSnow);

  // Outfit Hat (perched cleanly between animal ears!)
  if (isSnow) {
    ctx.fillStyle = '#1B212C';
    ctx.fillRect(-0.15 * size, -0.45 * size, 0.30 * size, 0.05 * size);
    ctx.fillRect(-0.10 * size, -0.66 * size, 0.20 * size, 0.21 * size);
    ctx.fillStyle = '#D94E3E'; ctx.fillRect(-0.10 * size, -0.49 * size, 0.20 * size, 0.04 * size);
  } else if (scene.outfit === 'melting') {
    ctx.fillStyle = '#E7C97A';
    ctx.beginPath(); ctx.ellipse(0, -0.41 * size, 0.42 * size, 0.12 * size, -0.08, 0, Math.PI * 2); ctx.fill(); ctx.stroke();
    ctx.fillStyle = '#D4B465';
    ctx.beginPath(); ctx.arc(0, -0.40 * size, 0.20 * size, Math.PI, 2 * Math.PI); ctx.fill(); ctx.stroke();
  } else if (scene.outfit === 'bundled') {
    ctx.fillStyle = '#3B74BF';
    ctx.beginPath(); ctx.arc(0, -0.35 * size, 0.19 * size, Math.PI, 2 * Math.PI); ctx.fill(); ctx.stroke();
    ctx.fillStyle = '#FFFFFF';
    ctx.beginPath(); ctx.arc(0, -0.56 * size, 0.06 * size, 0, Math.PI * 2); ctx.fill();
  } else {
    ctx.fillStyle = '#A8946A';
    ctx.beginPath(); ctx.ellipse(0, -0.38 * size, 0.20 * size, 0.09 * size, 0, Math.PI, 2 * Math.PI); ctx.fill(); ctx.stroke();
  }

  // Sunglasses prop
  if (scene.prop === 'sunglasses') {
    ctx.fillStyle = '#141820';
    ctx.fillRect(-0.17 * size, -0.24 * size, 0.14 * size, 0.08 * size);
    ctx.fillRect(0.03 * size, -0.24 * size, 0.14 * size, 0.08 * size);
    ctx.fillRect(-0.03 * size, -0.22 * size, 0.06 * size, 0.025 * size);
  }

  // Micro-props for readBook, sing ♪♫, boredSleep Zzz!
  if (state.mood === 'readBook') {
    ctx.fillStyle = '#C95A42';
    ctx.beginPath(); ctx.roundRect(-0.22 * size, 0.12 * size, 0.44 * size, 0.24 * size, 0.03 * size); ctx.fill(); ctx.stroke();
    ctx.fillStyle = '#FAF5EA';
    ctx.fillRect(-0.19 * size, 0.14 * size, 0.18 * size, 0.19 * size);
    ctx.fillRect(0.01 * size, 0.14 * size, 0.18 * size, 0.19 * size);
    // Turning page flutter!
    const flip = Math.sin(t * 2.2);
    if (flip > 0.4) {
      ctx.fillStyle = '#FFFDF7';
      ctx.fillRect(-0.02 * size, 0.14 * size, 0.14 * (flip - 0.4) * size, 0.19 * size);
    }
  } else if (state.mood === 'sing') {
    const noteCol = theme.isDark ? '#F5D27B' : '#B57B1C';
    ctx.fillStyle = noteCol;
    for (let k = 0; k < 3; k++) {
      const p = ((t * 0.55 + k * 0.33) % 1);
      const nx = (0.34 + 0.18 * Math.sin(p * 5 + k)) * size;
      const ny = (-0.34 - p * 0.62) * size;
      ctx.globalAlpha = Math.sin(p * Math.PI) * V.noteAlpha;
      ctx.font = `700 ${Math.round(size * (0.24 + 0.06 * k))}px -apple-system, sans-serif`;
      ctx.fillText(k % 2 === 0 ? '♪' : '♫', nx, ny);
    }
    ctx.globalAlpha = 1;
  } else if (state.mood === 'boredSleep') {
    const zCol = theme.isDark ? '#B7D4F5' : '#4C6482';
    ctx.fillStyle = zCol;
    for (let k = 0; k < 2; k++) {
      const p = ((t * 0.38 + k * 0.5) % 1);
      const zx = (0.28 + p * 0.22) * size;
      const zy = (-0.30 - p * 0.55) * size;
      ctx.globalAlpha = Math.sin(p * Math.PI) * V.noteAlpha;
      ctx.font = `700 ${Math.round(size * (0.18 + p * 0.14))}px ui-monospace, sans-serif`;
      ctx.fillText(p > 0.55 ? 'Z' : 'z', zx, zy);
    }
    ctx.globalAlpha = 1;
  }

  // Upgraded Animated Rain Umbrella (wind-tilted canopy + splash glints + periodic shake!)
  if (scene.prop === 'umbrella') {
    const shake = (t % 7) > 6.2 ? Math.sin(t * 42) * 0.12 : 0;
    const tilt = -0.10 - (state.wind / 32) * 0.14 + shake;
    ctx.save();
    ctx.translate(0.24 * size, 0.14 * size);
    ctx.rotate(tilt);
    ctx.strokeStyle = theme.isDark ? '#C8D1DC' : '#2A303B';
    ctx.lineWidth = size * 0.036;
    ctx.beginPath(); ctx.moveTo(0, -1.05 * size); ctx.lineTo(0, 0.04 * size); ctx.stroke();
    ctx.fillStyle = '#3D6FB6';
    ctx.beginPath(); ctx.arc(0, -0.88 * size, 0.56 * size, Math.PI, 2 * Math.PI); ctx.closePath(); ctx.fill(); ctx.stroke();
    // Rhythmic water-splash glints on the umbrella crown!
    for (let s = 0; s < 2; s++) {
      const sp = ((t * 1.1 + s * 0.52) % 1);
      if (sp < 0.35) {
        const k = sp / 0.35;
        const sx = (s === 0 ? -0.22 : 0.20) * size;
        const sy = (-1.34 - k * 0.18) * size;
        ctx.fillStyle = `rgba(190,230,255,${1 - k})`;
        ctx.beginPath(); ctx.arc(sx - k * 4, sy, size * 0.045, 0, Math.PI * 2); ctx.fill();
        ctx.beginPath(); ctx.arc(sx + k * 4, sy, size * 0.035, 0, Math.PI * 2); ctx.fill();
      }
    }
    ctx.restore();
  }

  ctx.restore();
}

// MARK: Minute-Hand Living Props (Sunny Laundry, Wind-Chime, Dusk Lantern, Rain Beads)
function activeMinuteProp(scene, wind) {
  if (scene.cat === 'snow' || scene.cat === 'storm') return null;
  if (scene.cat === 'rain') return 'rainBeads';
  if ((scene.cat === 'clear' || scene.cat === 'partlyCloudy') && scene.sunAlt > 8 && scene.feels >= 8) return 'laundry';
  if (wind >= 12 && scene.sunAlt > 4) return 'windChime';
  if (scene.sunAlt < 4) return 'duskLantern';
  return null;
}

function minuteBladeBottomOffset(R, frac, minDeg) {
  // Exact vertical clearance below the tapered Dauphine minute blade (half-width 0.048R at 0.18*len tapering to 0 at 0.76R).
  const len = 0.76;
  const w = 0.048;
  const t = Math.max(0, Math.min(1, (frac - len * 0.18) / (len * 0.82)));
  const localHalfW = w * (1 - t) * R;
  return localHalfW * Math.abs(Math.sin(deg2rad(minDeg))) + R * 0.004;
}

function drawMinuteLivingProp(ctx, C, R, state, theme, scene) {
  const prop = activeMinuteProp(scene, state.wind);
  if (!prop) return { prop: null, alpha: 0, center: null };

  // Non-vertical angle envelope: |sin(minDeg)| fades smoothly 0.55..0.68!
  const h = Math.abs(Math.sin(deg2rad(state.minDeg)));
  const angleFade = smoothstep(0.55, 0.68, h);
  // Hour-hand crossing avoidance: fades across 18°..28°!
  const sep = shortestDelta(state.hourDeg, state.minDeg);
  const crossFade = smoothstep(18, 28, sep);
  const alpha = angleFade * crossFade;
  const center = polarPt(C, R, 0.39, state.minDeg);
  if (alpha < 0.01) return { prop, alpha: 0, center };

  const V = DIAL_LIFE_VARIANTS[state.variant];
  const gScale = R * 0.068 * V.propScale;
  const windRad = deg2rad(4 + (state.wind / 32) * 14);
  const t = state.t;

  ctx.save();
  ctx.globalAlpha = alpha;

  if (prop === 'laundry') {
    const items = [
      { frac: 0.27, kind: 'tee',   col: '#E8735A', accent: '#FFF4E6' },
      { frac: 0.40, kind: 'sock',  col: '#5B9BD5', accent: '#F4D058' },
      { frac: 0.53, kind: 'towel', col: '#F5E7C4', accent: '#6CA67B' },
    ];
    for (let i = 0; i < items.length; i++) {
      const it = items[i];
      const pin = polarPt(C, R, it.frac, state.minDeg);
      const dy = minuteBladeBottomOffset(R, it.frac, state.minDeg);
      const sway = Math.sin(t * (2.2 + state.wind * 0.09) + i * 1.35) * windRad;

      ctx.save();
      ctx.translate(pin.x, pin.y + dy);

      // Gravity-vertical hanging garment swaying from the pin!
      ctx.rotate(sway);
      ctx.strokeStyle = theme.isDark ? 'rgba(255,255,255,0.45)' : 'rgba(30,36,48,0.42)';
      ctx.lineWidth = Math.max(0.8, gScale * 0.055);
      if (it.kind === 'tee') {
        ctx.fillStyle = it.col;
        ctx.beginPath();
        ctx.moveTo(-gScale * 0.38, gScale * 0.06);
        ctx.lineTo(-gScale * 0.68, gScale * 0.34);
        ctx.lineTo(-gScale * 0.48, gScale * 0.50);
        ctx.lineTo(-gScale * 0.34, gScale * 0.36);
        ctx.lineTo(-gScale * 0.36, gScale * 1.02);
        ctx.lineTo(gScale * 0.36, gScale * 1.02);
        ctx.lineTo(gScale * 0.34, gScale * 0.36);
        ctx.lineTo(gScale * 0.48, gScale * 0.50);
        ctx.lineTo(gScale * 0.68, gScale * 0.34);
        ctx.lineTo(gScale * 0.38, gScale * 0.06);
        ctx.closePath(); ctx.fill(); ctx.stroke();
        // Cute collar notch
        ctx.fillStyle = it.accent;
        ctx.beginPath(); ctx.arc(0, gScale * 0.06, gScale * 0.16, 0, Math.PI); ctx.fill();
      } else if (it.kind === 'sock') {
        ctx.fillStyle = it.col;
        ctx.beginPath();
        ctx.moveTo(-gScale * 0.18, gScale * 0.06);
        ctx.lineTo(-gScale * 0.18, gScale * 0.72);
        ctx.quadraticCurveTo(-gScale * 0.18, gScale * 1.02, gScale * 0.28, gScale * 0.96);
        ctx.quadraticCurveTo(gScale * 0.48, gScale * 0.88, gScale * 0.34, gScale * 0.70);
        ctx.lineTo(gScale * 0.18, gScale * 0.66);
        ctx.lineTo(gScale * 0.18, gScale * 0.06);
        ctx.closePath(); ctx.fill(); ctx.stroke();
        ctx.fillStyle = it.accent;
        ctx.fillRect(-gScale * 0.18, gScale * 0.26, gScale * 0.36, gScale * 0.13);
      } else {
        // Folded checkered towel
        ctx.fillStyle = it.col;
        ctx.beginPath(); ctx.roundRect(-gScale * 0.34, gScale * 0.06, gScale * 0.68, gScale * 0.92, gScale * 0.06); ctx.fill(); ctx.stroke();
        ctx.fillStyle = it.accent;
        ctx.fillRect(-gScale * 0.34, gScale * 0.66, gScale * 0.68, gScale * 0.14);
      }
      ctx.restore();
    }
  } else if (prop === 'windChime') {
    const pin = polarPt(C, R, 0.42, state.minDeg);
    const dy = minuteBladeBottomOffset(R, 0.42, state.minDeg);
    const sway = Math.sin(t * (2.8 + state.wind * 0.08)) * windRad * 1.15;
    ctx.save();
    ctx.translate(pin.x, pin.y + dy);
    ctx.rotate(sway);
    // Cord
    ctx.strokeStyle = theme.inkMuted; ctx.lineWidth = 1;
    ctx.beginPath(); ctx.moveTo(0, 0); ctx.lineTo(0, gScale * 0.25); ctx.stroke();
    // Celadon glass bell
    ctx.fillStyle = 'rgba(130,210,206,0.72)';
    ctx.strokeStyle = '#3B7E82'; ctx.lineWidth = 1.2;
    ctx.beginPath(); ctx.arc(0, gScale * 0.48, gScale * 0.34, Math.PI * 0.88, Math.PI * 2.12); ctx.closePath(); ctx.fill(); ctx.stroke();
    // Fluttering paper strip (tanzaku)
    ctx.rotate(sway * 0.8);
    ctx.fillStyle = '#F7EFE2'; ctx.strokeStyle = '#D14B3F'; ctx.lineWidth = 1;
    ctx.fillRect(-gScale * 0.12, gScale * 0.65, gScale * 0.24, gScale * 0.86);
    ctx.strokeRect(-gScale * 0.12, gScale * 0.65, gScale * 0.24, gScale * 0.86);
    ctx.fillStyle = '#D14B3F'; ctx.fillRect(-gScale * 0.12, gScale * 0.65, gScale * 0.24, gScale * 0.16);
    ctx.restore();
  } else if (prop === 'duskLantern') {
    const pin = polarPt(C, R, 0.44, state.minDeg);
    const dy = minuteBladeBottomOffset(R, 0.44, state.minDeg);
    const sway = Math.sin(t * 2.0) * deg2rad(6);
    ctx.save();
    ctx.translate(pin.x, pin.y + dy);
    ctx.rotate(sway);
    // Warm soft halo
    const hg = ctx.createRadialGradient(0, gScale * 0.62, 2, 0, gScale * 0.62, gScale * 1.35);
    hg.addColorStop(0, 'rgba(255,196,92,0.58)'); hg.addColorStop(1, 'rgba(255,196,92,0)');
    ctx.fillStyle = hg; ctx.beginPath(); ctx.arc(0, gScale * 0.62, gScale * 1.35, 0, Math.PI * 2); ctx.fill();
    // Cord + caps + glowing warm paper lantern
    ctx.strokeStyle = '#C9A45A'; ctx.lineWidth = 1;
    ctx.beginPath(); ctx.moveTo(0, 0); ctx.lineTo(0, gScale * 0.25); ctx.stroke();
    ctx.fillStyle = '#F7B455'; ctx.strokeStyle = '#9C5818'; ctx.lineWidth = 1.1;
    ctx.beginPath(); ctx.ellipse(0, gScale * 0.62, gScale * 0.34, gScale * 0.42, 0, 0, Math.PI * 2); ctx.fill(); ctx.stroke();
    ctx.fillStyle = '#3A281A';
    ctx.fillRect(-gScale * 0.18, gScale * 0.19, gScale * 0.36, gScale * 0.08);
    ctx.fillRect(-gScale * 0.15, gScale * 1.00, gScale * 0.30, gScale * 0.08);
    ctx.restore();
  } else if (prop === 'rainBeads') {
    for (let i = 0; i < 3; i++) {
      const p = ((t * 0.42 + i * 0.34) % 1);
      const pin = polarPt(C, R, 0.29 + i * 0.13, state.minDeg);
      const dropY = p < 0.72 ? 0 : Math.pow((p - 0.72) / 0.28, 2) * gScale * 1.6;
      const beadR = gScale * (0.12 + 0.11 * Math.min(1, p / 0.72));
      ctx.globalAlpha = alpha * (p < 0.85 ? 0.88 : (1 - (p - 0.85) / 0.15));
      ctx.fillStyle = theme.isDark ? '#87CEFA' : '#3E8ED8';
      ctx.beginPath(); ctx.arc(pin.x, pin.y + R * 0.02 + dropY, beadR, 0, Math.PI * 2); ctx.fill();
      ctx.fillStyle = 'rgba(255,255,255,0.75)';
      ctx.beginPath(); ctx.arc(pin.x - beadR * 0.3, pin.y + R * 0.02 + dropY - beadR * 0.3, beadR * 0.35, 0, Math.PI * 2); ctx.fill();
    }
  }

  ctx.restore();
  return { prop, alpha, center };
}

// MARK: Rainy Second-Hand Actor with Bespoke Mini Umbrella!
function drawSecondHandWithRainActor(ctx, C, R, state, theme, scene) {
  const secDeg = (state.t * 6) % 360;
  const a = deg2rad(secDeg - 90);
  ctx.strokeStyle = theme.gold; ctx.lineWidth = Math.max(1.2, R * 0.005);
  ctx.beginPath();
  ctx.moveTo(C.x - R * 0.16 * Math.cos(a), C.y - R * 0.16 * Math.sin(a));
  ctx.lineTo(C.x + R * 0.86 * Math.cos(a), C.y + R * 0.86 * Math.sin(a));
  ctx.stroke();

  const pt = polarPt(C, R, 0.72, secDeg);
  const u = R * 0.062;
  ctx.save();
  ctx.translate(pt.x, pt.y);
  // Actor core silhouette
  ctx.fillStyle = state.rainActor === 'ghost' ? 'rgba(235,244,255,0.88)'
    : state.rainActor === 'scarab' ? '#36587C'
    : state.rainActor === 'ants' ? '#3A2820'
    : state.rainActor === 'acrobat' ? '#D65A46' : '#A69E92';
  ctx.beginPath(); ctx.ellipse(0, 0, u * 0.55, u * 0.38, 0, 0, Math.PI * 2); ctx.fill();

  // Bespoke mini rain umbrella ONLY when raining!
  if (scene.cat === 'rain') {
    const colMap = {
      mouse: '#4FA866',    // lotus leaf umbrella
      ants: '#5EB254',     // clover rain canopy
      acrobat: '#E04C3C',  // red-and-white circus parasol
      ghost: '#79C4F2',    // translucent sky-blue mini umbrella
      scarab: '#D9443A',   // red mushroom umbrella
    };
    ctx.strokeStyle = theme.isDark ? '#DCE4F0' : '#2C3440';
    ctx.lineWidth = Math.max(1, u * 0.08);
    ctx.beginPath(); ctx.moveTo(0, 0); ctx.lineTo(0, -u * 1.05); ctx.stroke();
    ctx.fillStyle = colMap[state.rainActor] || '#4FA866';
    ctx.beginPath(); ctx.arc(0, -u * 0.92, u * 0.72, Math.PI, 2 * Math.PI); ctx.closePath(); ctx.fill();
    if (state.rainActor === 'scarab' || state.rainActor === 'acrobat') {
      ctx.fillStyle = '#FFFFFF';
      for (const sx of [-0.30, 0, 0.30]) {
        ctx.beginPath(); ctx.arc(sx * u, -u * 1.18, u * 0.11, 0, Math.PI * 2); ctx.fill();
      }
    }
  }
  ctx.restore();
}

function renderDialLife(ctx, C, R, state) {
  const scene = SCENES[state.scene];
  const theme = makeTheme(scene.sunAlt, scene.cat);
  drawDialBase(ctx, C, R, theme, scene, state.t);

  const anchor = polarPt(C, R, 0.38, state.hourDeg);
  const keeperSize = R * 0.175;

  // 1. PRE-BLADE PASS for peekBehind (true physical occlusion BEHIND the Hour Hand blade & Carriage!)
  drawResident(ctx, anchor, keeperSize, state, theme, scene, 'preBlade');

  // 2. Hour Hand blade -> Carriage rear -> Cradled Resident -> Carriage front + plaque -> peekBehind gripping paws!
  drawHandBlade(ctx, C, R, 'hour', state.hourDeg, theme, scene.band);
  drawCarriageRear(ctx, anchor, keeperSize, state.hourDeg, theme, scene.band);
  drawResident(ctx, anchor, keeperSize, state, theme, scene, 'cradled');
  drawCarriageFront(ctx, anchor, keeperSize, theme, scene);
  drawResident(ctx, anchor, keeperSize, state, theme, scene, 'paws');

  // 3. Minute-Hand Living Prop hanging cleanly from the lower edge of the Minute Hand blade + clothespins on top!
  const propInfo = drawMinuteLivingProp(ctx, C, R, state, theme, scene);
  drawHandBlade(ctx, C, R, 'minute', state.minDeg, theme, scene.band);
  if (propInfo.prop === 'laundry' && propInfo.alpha > 0.01) {
    const V = DIAL_LIFE_VARIANTS[state.variant];
    const gScale = R * 0.068 * V.propScale;
    ctx.save();
    ctx.globalAlpha = propInfo.alpha;
    for (const frac of [0.27, 0.40, 0.53]) {
      const pin = polarPt(C, R, frac, state.minDeg);
      const dy = minuteBladeBottomOffset(R, frac, state.minDeg);
      ctx.fillStyle = '#C99552';
      ctx.strokeStyle = '#6E4A1E';
      ctx.lineWidth = Math.max(0.7, gScale * 0.045);
      ctx.fillRect(pin.x - gScale * 0.10, pin.y + dy - gScale * 0.24, gScale * 0.20, gScale * 0.34);
      ctx.strokeRect(pin.x - gScale * 0.10, pin.y + dy - gScale * 0.24, gScale * 0.20, gScale * 0.34);
    }
    ctx.restore();
  }

  // 4. Weather Second Hand + Rainy Mini-Umbrella Actor
  drawSecondHandWithRainActor(ctx, C, R, state, theme, scene);

  // Center pinion cap
  const cap = R * 0.042;
  ctx.fillStyle = theme.isDark ? '#CBD4E0' : '#2E3A4D';
  ctx.beginPath(); ctx.arc(C.x, C.y, cap, 0, Math.PI * 2); ctx.fill();
  ctx.fillStyle = scene.band;
  ctx.beginPath(); ctx.arc(C.x, C.y, cap * 0.45, 0, Math.PI * 2); ctx.fill();

  return { anchor, keeperSize, propInfo };
}
