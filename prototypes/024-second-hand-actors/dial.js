// PROTOTYPE 024 · Observatory Dial plate, hands, Keeper, and theme (ported from DialTheme/DialLayout/HandPainter)

const GOLD = '#C4A15A', VERMILION = '#C84B31', COBALT = '#4A8FE7', LUME = '#D5F3FF';

function smoothstep(e0, e1, x) {
  const t = Math.min(1, Math.max(0, (x - e0) / (e1 - e0)));
  return t * t * (3 - 2 * t);
}
function hexRGB(h) { return [(h >> 16) & 255, (h >> 8) & 255, h & 255]; }
function mixRGB(a, b, k) { return [a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k]; }
function cssRGB(c, a = 1) { return `rgba(${c[0] | 0},${c[1] | 0},${c[2] | 0},${a})`; }

function themeFor(alt, rising, wx) {
  const cooling = wx === 'storm' ? 0.30 : (wx === 'overcast' || wx === 'rain' || wx === 'mist') ? 0.18 : 0;
  let top = hexRGB(0xF6F1E8), bot = hexRGB(0xEAE3D5);
  let ink = hexRGB(0x1F242D), muted = hexRGB(0x5E6673);
  let rOut = hexRGB(0xDBD4C6), rIn = hexRGB(0xC4BCB0);
  let dark = 0, lume = 0;

  if (alt >= 12) {
    if (cooling > 0) { top = mixRGB(top, hexRGB(0xCFD8E4), cooling); bot = mixRGB(bot, hexRGB(0xBFC9D6), cooling); }
  } else if (alt >= 0) {
    const k = 1 - alt / 12;
    top = mixRGB(top, hexRGB(rising ? 0xF0D5CE : 0xE7C59E), k * 0.72);
    bot = mixRGB(bot, hexRGB(rising ? 0xDCC8C4 : 0xD3AF89), k * 0.65);
  } else if (alt >= -6) {
    const k = -alt / 6;
    dark = smoothstep(0.38, 0.62, k);
    const flip = smoothstep(0.36, 0.52, k);
    lume = smoothstep(0.42, 0.80, k);
    top = mixRGB(hexRGB(rising ? 0xE8C5BE : 0xDFB98E), hexRGB(0x24304B), smoothstep(0.08, 0.92, k));
    bot = mixRGB(hexRGB(rising ? 0xD2B9B7 : 0xC8A37D), hexRGB(0x141C30), smoothstep(0.12, 0.95, k));
    ink = mixRGB(hexRGB(0x1A2029), hexRGB(0xEDF2F9), flip);
    muted = mixRGB(hexRGB(0x535C6A), hexRGB(0xAAB6C8), flip);
    rOut = mixRGB(rOut, hexRGB(0x283040), dark);
    rIn = mixRGB(rIn, hexRGB(0x1A202D), dark);
  } else if (alt >= -12) {
    const k = (-alt - 6) / 6;
    dark = 1; lume = 1;
    top = mixRGB(hexRGB(0x24304B), hexRGB(0x0E1526), k);
    bot = mixRGB(hexRGB(0x141C30), hexRGB(0x090D18), k);
    ink = hexRGB(0xEAF0F8); muted = hexRGB(0x96A3B8);
    rOut = mixRGB(hexRGB(0x283040), hexRGB(0x1B212E), k);
    rIn = mixRGB(hexRGB(0x1A202D), hexRGB(0x10141D), k);
  } else {
    dark = 1; lume = 1;
    top = hexRGB(0x0B101D); bot = hexRGB(0x060911);
    ink = hexRGB(0xEAF0F8); muted = hexRGB(0x8C99AE);
    rOut = hexRGB(0x191E29); rIn = hexRGB(0x0E121A);
  }
  const isDark = dark > 0.5;
  return {
    plateTop: cssRGB(top), plateBot: cssRGB(bot), ink: cssRGB(ink), inkMuted: cssRGB(muted),
    rehautOut: cssRGB(rOut), rehautIn: cssRGB(rIn), dark, lume, isDark,
    handA: isDark ? '#D4DDE8' : '#1E395B', handB: isDark ? '#8E9CAE' : '#4E7299',
    shadow: isDark ? 'rgba(0,0,0,0.48)' : 'rgba(22,30,45,0.20)',
    rimLight: isDark ? 'rgba(214,226,245,0.72)' : 'rgba(31,36,45,0.22)',
  };
}

function polar(C, R, r, deg) {
  const a = (deg - 90) * Math.PI / 180;
  return { x: C.x + R * r * Math.cos(a), y: C.y + R * r * Math.sin(a) };
}

function secondAccent(wx, isDark) {
  if (wx === 'clear') return GOLD;
  if (wx === 'rain') return COBALT;
  if (wx === 'storm') return VERMILION;
  if (wx === 'snow') return isDark ? '#DCEEFF' : '#5F8FBF';
  if (wx === 'mist') return isDark ? '#A6B6C9' : '#7E8D9E';
  return isDark ? '#BCC7D6' : '#6A7688';
}

function drawDialBase(ctx, C, R, th, opts) {
  ctx.save();
  ctx.beginPath();
  ctx.arc(C.x, C.y, R * 0.985, 0, Math.PI * 2);
  ctx.clip();

  // Plate gradient
  const g = ctx.createLinearGradient(C.x, C.y - R, C.x, C.y + R);
  g.addColorStop(0, th.plateTop);
  g.addColorStop(1, th.plateBot);
  ctx.fillStyle = g;
  ctx.fillRect(C.x - R, C.y - R, R * 2, R * 2);

  // Horizon hairline + Sun/Moon at 0.58R
  ctx.strokeStyle = th.isDark ? 'rgba(196,161,90,0.24)' : 'rgba(196,161,90,0.30)';
  ctx.lineWidth = Math.max(1, R * 0.0026);
  ctx.beginPath();
  ctx.moveTo(C.x - R * 0.72, C.y);
  ctx.lineTo(C.x + R * 0.72, C.y);
  ctx.stroke();

  const sunDeg = opts.alt >= 0 ? (opts.rising ? -55 : 48) : 145;
  const sun = polar(C, R, 0.58, sunDeg);
  ctx.save();
  ctx.globalAlpha = opts.alt > -0.833 ? 0.92 : 0.22;
  const sg = ctx.createRadialGradient(sun.x, sun.y, R * 0.01, sun.x, sun.y, R * 0.105);
  sg.addColorStop(0, 'rgba(242,206,125,0.32)');
  sg.addColorStop(1, 'rgba(242,206,125,0)');
  ctx.fillStyle = sg;
  ctx.beginPath(); ctx.arc(sun.x, sun.y, R * 0.105, 0, Math.PI * 2); ctx.fill();
  ctx.fillStyle = '#E8C56E';
  ctx.beginPath(); ctx.arc(sun.x, sun.y, R * 0.042, 0, Math.PI * 2); ctx.fill();
  ctx.restore();

  const moon = polar(C, R, 0.58, sunDeg + 155);
  ctx.save();
  ctx.globalAlpha = opts.alt < 0 ? 0.92 : 0.28;
  ctx.fillStyle = th.isDark ? '#2E374B' : '#58647A';
  ctx.beginPath(); ctx.arc(moon.x, moon.y, R * 0.042, 0, Math.PI * 2); ctx.fill();
  ctx.fillStyle = th.isDark ? '#E4ECF7' : '#F3F6FA';
  ctx.beginPath();
  ctx.arc(moon.x, moon.y, R * 0.042, -Math.PI / 2, Math.PI / 2);
  ctx.ellipse(moon.x, moon.y, Math.abs(1 - 2 * opts.moon) * R * 0.042, R * 0.042, 0, Math.PI / 2, -Math.PI / 2, opts.moon > 0.5);
  ctx.fill();
  ctx.restore();

  // Rehaut ring
  const rg = ctx.createRadialGradient(C.x, C.y, R * 0.928, C.x, C.y, R * 0.985);
  rg.addColorStop(0, th.rehautIn);
  rg.addColorStop(1, th.rehautOut);
  ctx.strokeStyle = rg;
  ctx.lineWidth = R * 0.057;
  ctx.beginPath(); ctx.arc(C.x, C.y, R * 0.9565, 0, Math.PI * 2); ctx.stroke();

  // Railroad track + minute ticks
  ctx.strokeStyle = th.inkMuted;
  ctx.globalAlpha = 0.45;
  ctx.lineWidth = Math.max(0.7, R * 0.0028);
  for (const rr of [0.892, 0.922]) {
    ctx.beginPath(); ctx.arc(C.x, C.y, R * rr, 0, Math.PI * 2); ctx.stroke();
  }
  for (let i = 0; i < 60; i++) {
    const a = (i * 6 - 90) * Math.PI / 180;
    const inner = i % 5 === 0 ? 0.876 : 0.892;
    ctx.lineWidth = i % 5 === 0 ? Math.max(1, R * 0.0055) : Math.max(0.6, R * 0.0025);
    ctx.beginPath();
    ctx.moveTo(C.x + R * inner * Math.cos(a), C.y + R * inner * Math.sin(a));
    ctx.lineTo(C.x + R * 0.922 * Math.cos(a), C.y + R * 0.922 * Math.sin(a));
    ctx.stroke();
  }
  ctx.globalAlpha = 1;

  // Applied hour batons & 5-minute numerals
  for (let h = 0; h < 12; h++) {
    const degs = h === 0 ? [-1.55, 1.55] : [h * 30];
    for (const d of degs) {
      ctx.save();
      ctx.translate(C.x, C.y);
      ctx.rotate(d * Math.PI / 180);
      const bw = R * 0.0145, y0 = -R * 0.872, bh = R * 0.087;
      ctx.fillStyle = th.handA;
      ctx.fillRect(-bw / 2, y0, bw, bh);
      if (th.lume > 0.1) {
        ctx.fillStyle = LUME;
        ctx.globalAlpha = th.lume * 0.85;
        ctx.fillRect(-bw * 0.22, y0 + bh * 0.12, bw * 0.44, bh * 0.76);
        ctx.globalAlpha = 1;
      }
      ctx.restore();
    }
    const np = polar(C, R, 0.735, h * 30);
    ctx.fillStyle = th.inkMuted;
    ctx.font = `500 ${Math.max(7, R * 0.026)}px -apple-system, sans-serif`;
    ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
    ctx.fillText(String(h === 0 ? 60 : h * 5).padStart(2, '0'), np.x, np.y);
  }

  // Optional stage-band guides (0.58R..0.89R)
  if (opts.guides) {
    ctx.save();
    ctx.setLineDash([4, 4]);
    ctx.strokeStyle = th.isDark ? 'rgba(213,243,255,0.22)' : 'rgba(200,75,49,0.24)';
    ctx.lineWidth = 1;
    for (const rr of [0.58, 0.89]) {
      ctx.beginPath(); ctx.arc(C.x, C.y, R * rr, 0, Math.PI * 2); ctx.stroke();
    }
    ctx.restore();
  }

  // Frameless Dial Printing (moves to 12h if 6h is crowded)
  const lowCrowded = (opts.hourDeg > 135 && opts.hourDeg < 225) || (opts.minDeg > 140 && opts.minDeg < 220);
  const py = lowCrowded ? C.y - R * 0.44 : C.y + R * 0.445;
  const festLabel = { newyear: '正月初一 · 春节', lantern: '正月十五 · 元宵', midautumn: '八月十五 · 中秋', solstice: '冬月十九 · 冬至' }[opts.fest] || '冬月十九 · 冬至';
  ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
  ctx.fillStyle = th.ink;
  ctx.font = `500 ${Math.max(9, R * 0.036)}px -apple-system, "PingFang SC", sans-serif`;
  ctx.fillText('周日 · 12月28日', C.x, py - R * 0.055);
  ctx.fillStyle = GOLD;
  ctx.beginPath(); ctx.arc(C.x, py, Math.max(1.5, R * 0.0045), 0, Math.PI * 2); ctx.fill();
  ctx.font = `500 ${Math.max(10, R * 0.044)}px "Songti SC", Georgia, serif`;
  ctx.fillStyle = th.ink;
  ctx.fillText(festLabel.split(' · ')[0] + ' · ', C.x - R * 0.06, py + R * 0.06);
  ctx.fillStyle = GOLD;
  ctx.fillText(festLabel.split(' · ')[1], C.x + R * 0.13, py + R * 0.06);

  return { printingCenter: { x: C.x, y: py }, printingR: R * 0.14 };
}

function drawMainHand(ctx, C, R, th, style, kind, deg) {
  const len = (kind === 'hour' ? 0.52 : 0.76) * R;
  const tail = 0.10 * R;
  const wMap = { observatory: [0.064, 0.048], oilPainting: [0.078, 0.060], bauhaus: [0.070, 0.052], inkBrush: [0.084, 0.064], artDeco: [0.072, 0.054] };
  const w = (wMap[style] || wMap.observatory)[kind === 'hour' ? 0 : 1] * R;
  ctx.save();
  ctx.translate(C.x, C.y);
  ctx.rotate(deg * Math.PI / 180);

  const trace = () => {
    ctx.beginPath();
    if (style === 'bauhaus') {
      ctx.rect(-w * 0.5, -len, w, len + tail);
      if (kind === 'hour') { ctx.moveTo(w * 0.95, -len * 0.84); ctx.arc(0, -len * 0.84, w * 0.95, 0, Math.PI * 2); }
    } else if (style === 'oilPainting') {
      ctx.moveTo(-w * 0.55, tail);
      ctx.bezierCurveTo(-w * 1.1, -len * 0.25, -w * 0.45, -len * 0.6, -w * 0.7, -len * 0.82);
      ctx.quadraticCurveTo(0, -len * 1.04, w * 0.7, -len * 0.82);
      ctx.bezierCurveTo(w * 0.45, -len * 0.55, w * 1.1, -len * 0.3, w * 0.55, tail);
      ctx.closePath();
    } else if (style === 'inkBrush') {
      ctx.moveTo(-w * 0.35, tail);
      ctx.bezierCurveTo(-w * 1.2, -len * 0.18, -w * 0.55, -len * 0.7, -w * 0.1, -len * 0.96);
      ctx.lineTo(0, -len);
      ctx.bezierCurveTo(w * 0.55, -len * 0.65, w * 1.05, -len * 0.2, w * 0.35, tail);
      ctx.closePath();
    } else if (style === 'artDeco') {
      ctx.moveTo(-w * 0.45, tail); ctx.lineTo(-w * 0.9, -len * 0.25); ctx.lineTo(-w * 0.55, -len * 0.25);
      ctx.lineTo(-w * 0.55, -len * 0.72); ctx.lineTo(0, -len);
      ctx.lineTo(w * 0.55, -len * 0.72); ctx.lineTo(w * 0.55, -len * 0.25); ctx.lineTo(w * 0.9, -len * 0.25); ctx.lineTo(w * 0.45, tail);
      ctx.closePath();
    } else {
      ctx.moveTo(0, tail); ctx.lineTo(-w, -len * 0.18); ctx.lineTo(0, -len); ctx.lineTo(w, -len * 0.18); ctx.closePath();
    }
  };
  ctx.save(); ctx.translate(R * 0.01, R * 0.015); trace(); ctx.fillStyle = th.shadow; ctx.fill(); ctx.restore();
  trace();
  ctx.fillStyle = style === 'artDeco' ? '#C7A252' : style === 'oilPainting' ? '#5E4230' : th.handA;
  ctx.fill();
  // Thermal Spine inlay (mild champagne)
  ctx.fillStyle = '#D7C49E';
  ctx.fillRect(-w * 0.18, -len * 0.78, w * 0.36, len * 0.62);
  ctx.restore();
}

function drawSecondHand(ctx, C, R, th, style, wx, deg) {
  const col = secondAccent(wx, th.isDark);
  const len = 0.82 * R, tail = 0.22 * R;
  const w = (style === 'bauhaus' ? 0.016 : (style === 'oilPainting' || style === 'inkBrush') ? 0.015 : 0.012) * R;
  ctx.save();
  ctx.translate(C.x, C.y);
  ctx.rotate(deg * Math.PI / 180);
  ctx.fillStyle = th.shadow;
  ctx.fillRect(-w / 2 + R * 0.006, -len + R * 0.01, w, len + tail * 0.8);
  ctx.fillStyle = col;
  ctx.beginPath();
  ctx.roundRect(-w / 2, -len, w, len + tail * 0.8, w / 2);
  ctx.fill();
  // Tip ornament & counterweight ring
  ctx.beginPath();
  ctx.arc(0, -len * 0.86, 0.016 * R, 0, Math.PI * 2);
  ctx.fill();
  ctx.strokeStyle = col;
  ctx.lineWidth = Math.max(1.2, 0.009 * R);
  ctx.beginPath();
  ctx.arc(0, tail * 0.86, 0.036 * R, 0, Math.PI * 2);
  ctx.stroke();
  ctx.restore();
}

function drawKeeper(ctx, C, R, th, hourDeg) {
  const anchor = polar(C, R, 0.47, hourDeg);
  const s = R * (R >= 330 ? 0.17 : 0.105);
  ctx.save();
  ctx.translate(anchor.x, anchor.y - s * 0.48);
  // Subtle shadow + simple upright Content Keeper silhouette
  ctx.fillStyle = th.shadow;
  ctx.beginPath(); ctx.ellipse(0, s * 0.48, s * 0.34, s * 0.12, 0, 0, Math.PI * 2); ctx.fill();
  ctx.fillStyle = '#5F846B'; // sage vest
  ctx.beginPath(); ctx.roundRect(-s * 0.24, -s * 0.08, s * 0.48, s * 0.46, s * 0.14); ctx.fill();
  ctx.fillStyle = '#F2D6B8'; // head
  ctx.beginPath(); ctx.arc(0, -s * 0.24, s * 0.20, 0, Math.PI * 2); ctx.fill();
  ctx.fillStyle = '#C9BA9E'; // linen cap
  ctx.beginPath(); ctx.arc(0, -s * 0.30, s * 0.21, Math.PI, 0); ctx.fill();
  ctx.fillStyle = th.ink;
  ctx.font = `600 ${Math.max(8, s * 0.24)}px -apple-system, sans-serif`;
  ctx.textAlign = 'center';
  ctx.fillText('18°', 0, s * 0.72);
  ctx.restore();
  return { center: { x: anchor.x, y: anchor.y - s * 0.45 }, radius: s * 0.75 };
}

function drawPinion(ctx, C, R, th) {
  ctx.fillStyle = th.isDark ? '#CBD4E0' : '#2E3A4D';
  ctx.beginPath(); ctx.arc(C.x, C.y, R * 0.042, 0, Math.PI * 2); ctx.fill();
  ctx.fillStyle = '#D7C49E';
  ctx.beginPath(); ctx.arc(C.x, C.y, R * 0.019, 0, Math.PI * 2); ctx.fill();
}
