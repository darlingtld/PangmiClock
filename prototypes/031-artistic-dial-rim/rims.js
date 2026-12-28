// PROTOTYPE 031 · Three structurally distinct Artistic & Dynamic Dial Rim treatments (A / B / C)

const RIM_VARIANTS = [
  { key: 'A', label: 'A (Astrolabe + 5-Style Halo · 浑天仪流光)' },
  { key: 'B', label: 'B (Living 24-Term Wreath · 节气生态环)' },
  { key: 'C', label: 'C (Kinetic Guilloché & Orrery · 拉丝浑仪)' },
];

const TERMS_8 = ['冬至', '立春', '春分', '立夏', '夏至', '立秋', '秋分', '立冬'];

function angDiff(a, b) {
  return Math.abs(((a - b + 540) % 360) - 180);
}

// ============================================================================
// VARIANT A · Celestial Astrolabe Halo + Style-Matched Artistic Rim (0.928R..1.11R)
// ============================================================================
function drawVariantAOuter(ctx, C, R, th, st) {
  const { t, secDeg, alt, rising, style, scrubPulse, scrubAngle, halo } = st;
  const sunDeg = alt >= 0 ? (rising ? -55 : 48) : 145;
  const breath = 0.85 + 0.15 * Math.sin(t * 1.1);

  if (!halo) return;
  ctx.save();

  if (style === 'observatory') {
    // 1. Soft atmospheric corona / aurora halo outside 0.985R, strongest on the sun/moon azimuth
    const warm = alt >= -4;
    const baseHueA = warm ? (alt < 12 ? 'rgba(244,158,92,' : 'rgba(232,204,132,') : 'rgba(92,158,238,';
    const baseHueB = warm ? 'rgba(218,176,98,' : 'rgba(136,216,232,';

    const corona = ctx.createRadialGradient(C.x, C.y, R * 0.975, C.x, C.y, R * 1.115);
    corona.addColorStop(0, baseHueA + (0.42 * breath) + ')');
    corona.addColorStop(0.45, baseHueB + (0.16 * breath) + ')');
    corona.addColorStop(1, 'rgba(0,0,0,0)');
    ctx.fillStyle = corona;
    ctx.beginPath(); ctx.arc(C.x, C.y, R * 1.115, 0, Math.PI * 2); ctx.fill();

    // Directional solar flare / nocturnal aurora ribbons gliding slowly
    const layers = warm ? 2 : 3;
    for (let k = 0; k < layers; k++) {
      const centerDeg = sunDeg + Math.sin(t * (0.28 + k * 0.12) + k * 2.1) * 18 + (k === 1 ? 180 : 0);
      const span = warm ? (58 + k * 14) : (72 + k * 18);
      const a0 = (centerDeg - span / 2 - 90) * Math.PI / 180;
      const a1 = (centerDeg + span / 2 - 90) * Math.PI / 180;
      const rArc = R * (1.008 + k * 0.017 + 0.004 * Math.sin(t * 1.6 + k));
      ctx.save();
      ctx.strokeStyle = k === 0 ? (warm ? 'rgba(255,212,138,0.68)' : 'rgba(135,224,255,0.58)')
                                : (warm ? 'rgba(220,175,105,0.34)' : 'rgba(155,130,245,0.36)');
      ctx.lineWidth = R * (0.012 - k * 0.0025);
      ctx.lineCap = 'round';
      ctx.shadowColor = warm ? '#F2B863' : '#7DD3FC';
      ctx.shadowBlur = R * 0.04;
      ctx.beginPath(); ctx.arc(C.x, C.y, rArc, a0, a1); ctx.stroke();
      ctx.restore();
    }

    // Fine outer astrolabe orbit ring + 12 tiny starlight nodes
    ctx.strokeStyle = warm ? 'rgba(214,184,122,0.26)' : 'rgba(165,205,245,0.24)';
    ctx.lineWidth = Math.max(0.8, R * 0.0026);
    ctx.beginPath(); ctx.arc(C.x, C.y, R * 1.032, 0, Math.PI * 2); ctx.stroke();
    for (let i = 0; i < 12; i++) {
      const deg = i * 30 + scrubAngle * 0.35;
      const p = polar(C, R, 1.032, deg);
      const nearSec = Math.max(0, 1 - angDiff(deg, secDeg) / 28);
      ctx.fillStyle = warm ? `rgba(248,220,148,${0.32 + 0.65 * nearSec})` : `rgba(205,236,255,${0.28 + 0.70 * nearSec})`;
      ctx.beginPath(); ctx.arc(p.x, p.y, R * (0.0055 + 0.005 * nearSec), 0, Math.PI * 2); ctx.fill();
    }
  } else if (style === 'inkBrush') {
    // Ink Brush: flowing indigo-celadon shan-shui ink wash breathing around the dial + vermilion seal comet
    for (let k = 0; k < 5; k++) {
      const drift = (t * (8 + k * 2.5) + k * 72) % 360;
      const a0 = (drift - 90) * Math.PI / 180;
      const a1 = (drift + 55 + 15 * Math.sin(t + k)) * Math.PI / 180;
      ctx.save();
      ctx.strokeStyle = k % 2 === 0 ? 'rgba(84,154,156,0.34)' : 'rgba(154,198,186,0.22)';
      ctx.lineWidth = R * (0.030 - k * 0.003);
      ctx.lineCap = 'round';
      ctx.shadowColor = 'rgba(72,148,152,0.55)';
      ctx.shadowBlur = R * 0.05;
      ctx.beginPath(); ctx.arc(C.x, C.y, R * (1.018 + 0.012 * Math.sin(t * 0.8 + k)), a0, a1); ctx.stroke();
      ctx.restore();
    }
    // Single vermilion chop-seal dot riding silently outside the second hand
    const seal = polar(C, R, 1.030, secDeg);
    ctx.save();
    ctx.fillStyle = VERMILION;
    ctx.shadowColor = VERMILION; ctx.shadowBlur = R * 0.03;
    ctx.beginPath(); ctx.roundRect(seal.x - R * 0.015, seal.y - R * 0.015, R * 0.030, R * 0.030, R * 0.006); ctx.fill();
    ctx.restore();
  } else if (style === 'oilPainting') {
    // Oil Painting: Van Gogh Starry-Night swirling impasto dashes orbiting the rim
    const night = alt < -3;
    const cols = night ? ['#2D5DA8', '#4F89D8', '#E9C46A', '#90C4F0'] : ['#E9B45A', '#D97B48', '#5E92B8', '#F2D898'];
    const count = 48;
    for (let i = 0; i < count; i++) {
      const deg = (i * (360 / count) + t * 5.5) % 360;
      const wave = Math.sin(i * 0.8 + t * 2.2);
      const r0 = 1.008 + 0.022 * ((i % 3) / 2) + 0.006 * wave;
      const a0 = (deg - 90) * Math.PI / 180;
      const a1 = (deg + 5.2 - 90) * Math.PI / 180;
      const near = Math.max(0, 1 - angDiff(deg, secDeg) / 35);
      ctx.strokeStyle = cols[i % cols.length];
      ctx.globalAlpha = 0.42 + 0.48 * near;
      ctx.lineWidth = R * (0.011 + 0.005 * near);
      ctx.lineCap = 'round';
      ctx.beginPath(); ctx.arc(C.x, C.y, R * r0, a0, a1); ctx.stroke();
    }
  } else if (style === 'artDeco') {
    // Art Deco: architectural stepped gold sunburst rays softly breathing & rotating
    const rays = 36;
    for (let i = 0; i < rays; i++) {
      const deg = i * 10 + t * 1.6 + scrubAngle * 0.5;
      const major = i % 3 === 0;
      const near = Math.max(0, 1 - angDiff(deg, secDeg) / 26);
      const len = (major ? 0.068 : 0.036) + 0.022 * near;
      const p0 = polar(C, R, 0.992, deg), p1 = polar(C, R, 0.992 + len, deg);
      ctx.strokeStyle = major ? `rgba(228,192,108,${0.50 + 0.45 * near})` : `rgba(196,161,90,${0.26 + 0.40 * near})`;
      ctx.lineWidth = Math.max(1, R * (major ? 0.007 : 0.0032));
      ctx.beginPath(); ctx.moveTo(p0.x, p0.y); ctx.lineTo(p1.x, p1.y); ctx.stroke();
    }
    ctx.strokeStyle = 'rgba(196,161,90,0.45)';
    ctx.lineWidth = Math.max(1, R * 0.0035);
    ctx.beginPath(); ctx.arc(C.x, C.y, R * 1.030, 0, Math.PI * 2); ctx.stroke();
  } else if (style === 'bauhaus') {
    // Bauhaus: orbiting primary-color architectural arcs (cobalt, vermilion, ochre) + crisp dot
    const arcs = [
      { col: COBALT,    deg: (t * 9) % 360,         span: 68, r: 1.022 },
      { col: VERMILION, deg: (secDeg - 18) % 360,   span: 36, r: 1.022 },
      { col: '#E8B838', deg: (180 - t * 6) % 360,   span: 52, r: 1.044 },
    ];
    for (const a of arcs) {
      ctx.strokeStyle = a.col;
      ctx.lineWidth = R * 0.012;
      ctx.lineCap = 'butt';
      ctx.beginPath();
      ctx.arc(C.x, C.y, R * a.r, (a.deg - 90) * Math.PI / 180, (a.deg + a.span - 90) * Math.PI / 180);
      ctx.stroke();
    }
    const dot = polar(C, R, 1.044, secDeg);
    ctx.fillStyle = '#F4EFE6';
    ctx.beginPath(); ctx.arc(dot.x, dot.y, R * 0.012, 0, Math.PI * 2); ctx.fill();
  }

  // Interactive Time-Scrubbing bezel feedback glow
  if (scrubPulse > 0.02) {
    ctx.strokeStyle = `rgba(244,210,130,${0.65 * scrubPulse})`;
    ctx.lineWidth = R * 0.010;
    ctx.beginPath(); ctx.arc(C.x, C.y, R * 0.996, 0, Math.PI * 2); ctx.stroke();
  }
  ctx.restore();
}

function drawVariantARehautOverlay(ctx, C, R, th, st) {
  const { secDeg, scrubAngle, scrubPulse } = st;
  ctx.save();
  // Engraved 72 fine astrolabe bezel ticks inside Rehaut (0.935R..0.980R)
  for (let i = 0; i < 72; i++) {
    const deg = i * 5 + scrubAngle;
    const major = i % 6 === 0;
    const p0 = polar(C, R, major ? 0.936 : 0.952, deg);
    const p1 = polar(C, R, 0.978, deg);
    const near = Math.max(0, 1 - angDiff(deg, secDeg) / 18);
    ctx.strokeStyle = near > 0.2 ? `rgba(232,196,112,${0.35 + 0.65 * near})` : (th.isDark ? 'rgba(210,224,244,0.22)' : 'rgba(31,36,45,0.20)');
    ctx.lineWidth = Math.max(0.7, R * (major ? 0.004 : 0.002));
    ctx.beginPath(); ctx.moveTo(p0.x, p0.y); ctx.lineTo(p1.x, p1.y); ctx.stroke();
  }
  // Subtle 8 cardinal Solar Terms engraved on the Rehaut (between major ticks)
  ctx.font = `500 ${Math.max(7, R * 0.025)}px "Songti SC", Georgia, serif`;
  ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
  for (let i = 0; i < 8; i++) {
    const deg = i * 45 + 22.5 + scrubAngle;
    const p = polar(C, R, 0.956, deg);
    ctx.save();
    ctx.translate(p.x, p.y);
    ctx.rotate(deg * Math.PI / 180);
    ctx.fillStyle = th.isDark ? 'rgba(216,192,138,0.52)' : 'rgba(72,62,48,0.55)';
    ctx.fillText(TERMS_8[i], 0, 0);
    ctx.restore();
  }
  // Luminous gliding second-hand vernier jewel inside the Rehaut
  const vp = polar(C, R, 0.956, secDeg);
  ctx.fillStyle = scrubPulse > 0.1 ? '#FFE49E' : GOLD;
  ctx.shadowColor = GOLD; ctx.shadowBlur = R * 0.03;
  ctx.beginPath(); ctx.arc(vp.x, vp.y, R * 0.011, 0, Math.PI * 2); ctx.fill();
  ctx.restore();
}

// ============================================================================
// VARIANT B · Living 24-Solar-Term Seasonal Wreath (0.94R..1.11R)
// ============================================================================
function drawVariantBOuter(ctx, C, R, th, st) {
  const { t, secDeg, season, wind, wx, halo } = st;
  if (!halo) return;
  ctx.save();

  const pal = {
    spring: { glow: 'rgba(240,178,198,0.22)', stem: '#6E8F6B', a: '#F7C6D4', b: '#FCE4EC', c: '#8BB37E' },
    summer: { glow: 'rgba(110,192,136,0.22)', stem: '#4B7B58', a: '#68A86C', b: '#A6D496', c: '#FFE484' },
    autumn: { glow: 'rgba(222,126,64,0.24)',  stem: '#7C5338', a: '#D95D39', b: '#E8A848', c: '#B8432A' },
    winter: { glow: 'rgba(148,198,248,0.26)', stem: '#7A9AC0', a: '#DCEEFF', b: '#9CC8EE', c: '#FFFFFF' },
  }[season];

  // Soft seasonal atmospheric aura around outer rim
  const g = ctx.createRadialGradient(C.x, C.y, R * 0.97, C.x, C.y, R * 1.12);
  g.addColorStop(0, pal.glow); g.addColorStop(1, 'rgba(0,0,0,0)');
  ctx.fillStyle = g;
  ctx.beginPath(); ctx.arc(C.x, C.y, R * 1.12, 0, Math.PI * 2); ctx.fill();

  // Delicate intertwined botanical / crystal vine ring
  ctx.strokeStyle = pal.stem;
  ctx.globalAlpha = 0.55;
  ctx.lineWidth = Math.max(1.2, R * 0.005);
  ctx.beginPath(); ctx.arc(C.x, C.y, R * 1.008, 0, Math.PI * 2); ctx.stroke();
  ctx.globalAlpha = 1;

  // 36 living seasonal elements that sway with wind & ripple when the second hand sweeps past!
  const windAmp = 0.08 + Math.min(0.45, wind / 65);
  const windFreq = 1.6 + wind * 0.07;
  const count = 36;
  for (let i = 0; i < count; i++) {
    const baseDeg = i * (360 / count);
    const wake = Math.max(0, 1 - angDiff(baseDeg, secDeg) / 28);
    const sway = Math.sin(t * windFreq + i * 0.7) * windAmp + wake * 0.35 * Math.sin(t * 9 + i);
    const r = 1.012 + (i % 2 === 0 ? 0.022 : 0.008) + wake * 0.012;
    const pt = polar(C, R, r, baseDeg);
    ctx.save();
    ctx.translate(pt.x, pt.y);
    ctx.rotate((baseDeg + 20) * Math.PI / 180 + sway);
    const s = R * (0.020 + (i % 3) * 0.004 + wake * 0.006);

    if (season === 'winter') {
      ctx.strokeStyle = i % 2 === 0 ? pal.a : pal.b;
      ctx.lineWidth = Math.max(0.9, s * 0.14);
      ctx.shadowColor = '#9CC8EE'; ctx.shadowBlur = wake * 12;
      for (let k = 0; k < 3; k++) {
        const a = k * Math.PI / 3;
        ctx.beginPath();
        ctx.moveTo(-s * Math.cos(a), -s * Math.sin(a));
        ctx.lineTo(s * Math.cos(a), s * Math.sin(a));
        ctx.stroke();
      }
    } else if (season === 'spring' && i % 3 === 0) {
      // 5-petal blossom
      ctx.fillStyle = i % 6 === 0 ? pal.a : pal.b;
      ctx.shadowColor = pal.a; ctx.shadowBlur = wake * 10;
      for (let k = 0; k < 5; k++) {
        const a = k * Math.PI * 2 / 5;
        ctx.beginPath(); ctx.ellipse(Math.cos(a) * s * 0.45, Math.sin(a) * s * 0.45, s * 0.36, s * 0.24, a, 0, Math.PI * 2); ctx.fill();
      }
      ctx.fillStyle = '#F5D06C'; ctx.beginPath(); ctx.arc(0, 0, s * 0.20, 0, Math.PI * 2); ctx.fill();
    } else {
      // Crisp leaf / ginkgo / maple silhouette
      ctx.fillStyle = i % 3 === 0 ? pal.a : i % 3 === 1 ? pal.b : pal.c;
      ctx.shadowColor = pal.b; ctx.shadowBlur = wake * 10;
      ctx.beginPath();
      ctx.moveTo(-s, 0);
      ctx.quadraticCurveTo(0, -s * 0.72, s, 0);
      ctx.quadraticCurveTo(0, s * 0.72, -s, 0);
      ctx.fill();
    }
    ctx.restore();
  }

  // Summer fireflies or Rain falling beads along outer rim
  if (season === 'summer' || wx === 'rain') {
    for (let k = 0; k < 8; k++) {
      const deg = (k * 45 + t * (wx === 'rain' ? 14 : 9) + 12 * Math.sin(t + k)) % 360;
      const p = polar(C, R, 1.055 + 0.018 * Math.sin(t * 2.2 + k * 1.7), deg);
      ctx.fillStyle = wx === 'rain' ? 'rgba(110,178,248,0.85)' : `rgba(255,232,135,${0.4 + 0.6 * Math.abs(Math.sin(t * 3 + k))})`;
      ctx.beginPath(); ctx.arc(p.x, p.y, R * 0.0085, 0, Math.PI * 2); ctx.fill();
    }
  }
  ctx.restore();
}

// ============================================================================
// VARIANT C · Kinetic Guilloché Bezel & Dual-Track Brass Orrery (0.928R..1.10R)
// ============================================================================
function drawVariantCOuter(ctx, C, R, th, st) {
  const { t, secDeg, alt, rising, tiltX, tiltY, halo } = st;
  if (!halo) return;
  ctx.save();
  const sunDeg = alt >= 0 ? (rising ? -55 : 48) : 145;
  const moonDeg = (sunDeg + 155) % 360;

  // Dual fine horological brass/titanium outer tracks
  for (const [r, col, lw] of [[1.015, 'rgba(196,161,90,0.45)', 0.0035], [1.052, 'rgba(160,178,204,0.28)', 0.0024]]) {
    ctx.strokeStyle = col; ctx.lineWidth = Math.max(0.8, R * lw);
    ctx.beginPath(); ctx.arc(C.x, C.y, R * r, 0, Math.PI * 2); ctx.stroke();
  }

  // Sweeping tilt-responsive metallic sheen highlight around the bezel edge
  const sheenDeg = (Math.atan2(tiltY, tiltX) * 180 / Math.PI + 90 + t * 12) % 360;
  for (const off of [0, 180]) {
    const a0 = (sheenDeg + off - 28 - 90) * Math.PI / 180;
    const a1 = (sheenDeg + off + 28 - 90) * Math.PI / 180;
    ctx.strokeStyle = 'rgba(255,244,218,0.42)';
    ctx.lineWidth = R * 0.010;
    ctx.lineCap = 'round';
    ctx.beginPath(); ctx.arc(C.x, C.y, R * 0.990, a0, a1); ctx.stroke();
  }

  // Orbiting Sun azimuth gold jewel & Moon azimuth pearl jewel on outer orrery tracks
  const sp = polar(C, R, 1.052, sunDeg);
  ctx.fillStyle = '#F5CF76'; ctx.shadowColor = '#F5CF76'; ctx.shadowBlur = R * 0.04;
  ctx.beginPath(); ctx.arc(sp.x, sp.y, R * 0.016, 0, Math.PI * 2); ctx.fill();

  const mp = polar(C, R, 1.052, moonDeg);
  ctx.fillStyle = '#DCEEFF'; ctx.shadowColor = '#9CC8EE'; ctx.shadowBlur = R * 0.03;
  ctx.beginPath(); ctx.arc(mp.x, mp.y, R * 0.013, 0, Math.PI * 2); ctx.fill();

  // Pulsing live second-hand vernier triangle riding the 1.015R brass track
  const tp = polar(C, R, 1.015, secDeg);
  ctx.save();
  ctx.translate(tp.x, tp.y); ctx.rotate(secDeg * Math.PI / 180);
  ctx.fillStyle = VERMILION; ctx.shadowBlur = 0;
  ctx.beginPath(); ctx.moveTo(0, -R * 0.014); ctx.lineTo(-R * 0.011, R * 0.012); ctx.lineTo(R * 0.011, R * 0.012); ctx.closePath();
  ctx.fill();
  ctx.restore();
  ctx.restore();
}

function drawVariantCRehautOverlay(ctx, C, R, th, st) {
  const { t, tiltX, tiltY } = st;
  ctx.save();
  // Engine-turned barleycorn guilloché wave pattern inside Rehaut (0.930R..0.982R)
  const waves = 60;
  ctx.strokeStyle = th.isDark ? 'rgba(210,224,244,0.18)' : 'rgba(40,48,60,0.16)';
  ctx.lineWidth = Math.max(0.7, R * 0.0022);
  ctx.beginPath();
  for (let i = 0; i <= 360; i++) {
    const rad = (i - 90) * Math.PI / 180;
    const rr = R * (0.956 + 0.018 * Math.sin(i * waves * Math.PI / 180));
    const x = C.x + rr * Math.cos(rad), y = C.y + rr * Math.sin(rad);
    i === 0 ? ctx.moveTo(x, y) : ctx.lineTo(x, y);
  }
  ctx.stroke();

  // Conic-style dual specular sheen reacting to pointer tilt
  const sheenDeg = (Math.atan2(tiltY, tiltX) * 180 / Math.PI + 90 + t * 12) % 360;
  for (const off of [0, 180]) {
    const a0 = (sheenDeg + off - 22 - 90) * Math.PI / 180;
    const a1 = (sheenDeg + off + 22 - 90) * Math.PI / 180;
    ctx.strokeStyle = th.isDark ? 'rgba(235,242,255,0.22)' : 'rgba(255,255,255,0.45)';
    ctx.lineWidth = R * 0.042;
    ctx.beginPath(); ctx.arc(C.x, C.y, R * 0.956, a0, a1); ctx.stroke();
  }
  ctx.restore();
}
