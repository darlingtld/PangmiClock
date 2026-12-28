// PROTOTYPE (041), throwaway. Never ship.
// Renders all 5 HandStyle Hour Hands, 3 Keeper Carriage structural variants (A/B/C),
// legacy detached baseline, 5-style Keeper brushwork assimilation, over-lip sitSwing legs,
// frost/heat continuity, and integrated lower temperature plaque.

const CARRIAGE_VARIANTS = {
  A: {
    name: 'A · Tourbillon Gimbal (推荐)',
    desc: 'Open airy double-track / style-native carriage at 0.38R with exposed 0.56R pointer tip, crisp front lip occlusion, and cast lower plaque.',
  },
  B: {
    name: 'B · Recessed Gallery Niche',
    desc: 'Deeper semi-enclosed horological alcove cradling the Keeper shoulders with side bolsters and architectural lower cartouche.',
  },
  C: {
    name: 'C · Flush Saddle & Clasp',
    desc: 'Ultra-slim low-profile saddle seated flush on the blade with minimal twin clasps and tight lower plaque bar.',
  },
};

const OUTFIT_META = {
  snowman: { temp: -6, band: '#5C98D9', frost: 1.0, heat: 0.0, coat: '#F2F7FF' },
  parka:   { temp: -1, band: '#66A3E0', frost: 0.72, heat: 0.0, coat: '#C8453A' },
  bundled: { temp: 7,  band: '#7AAFD9', frost: 0.22, heat: 0.0, coat: '#5D9CE6' },
  content: { temp: 18, band: '#7FA98C', frost: 0.0,  heat: 0.0, coat: '#7FA98C' },
  summer:  { temp: 27, band: '#E69F4E', frost: 0.0,  heat: 0.45, coat: '#F4C542' },
  melting: { temp: 36, band: '#DE663F', frost: 0.0,  heat: 1.0,  coat: '#F2F0E4' },
  offline: { temp: null, band: '#8A93A3', frost: 0.0, heat: 0.0, coat: '#8A93A3' },
};

function deg2rad(d) { return d * Math.PI / 180; }
function polarPt(C, R, frac, deg) {
  const a = deg2rad(deg - 90);
  return { x: C.x + R * frac * Math.cos(a), y: C.y + R * frac * Math.sin(a) };
}

function makeTheme(sunAlt, mono) {
  if (mono) {
    return {
      isDark: true, darkness: 1, lume: 1, mono: true,
      plateTop: '#000000', plateBottom: '#000000',
      ink: '#FFFFFF', inkMuted: '#CCCCCC',
      handA: '#FFFFFF', handB: '#FFFFFF',
      shadow: 'rgba(0,0,0,0)', gold: '#FFFFFF', lumeColor: '#FFFFFF',
    };
  }
  const darkness = sunAlt >= 8 ? 0 : sunAlt <= -8 ? 1 : (8 - sunAlt) / 16;
  const isDark = darkness > 0.5;
  const dawn = Math.max(0, 1 - Math.abs(sunAlt - 1.5) / 8);
  return {
    isDark, darkness, lume: Math.max(0, (darkness - 0.35) / 0.65), mono: false,
    plateTop: isDark ? '#111827' : (dawn > 0.4 ? '#E8D9C7' : '#F4EFE6'),
    plateBottom: isDark ? '#090D16' : (dawn > 0.4 ? '#D6C2AF' : '#E8E0D2'),
    ink: isDark ? '#E8EDF5' : '#1E2530',
    inkMuted: isDark ? '#98A4B8' : '#657082',
    handA: isDark ? '#D4DCE8' : '#264266',
    handB: isDark ? '#98A5B8' : '#162942',
    shadow: isDark ? 'rgba(0,0,0,0.52)' : 'rgba(15,24,40,0.22)',
    gold: '#C9A45A',
    lumeColor: '#7BE8D0',
  };
}

function drawDialBackdrop(ctx, C, R, theme, state) {
  ctx.save();
  ctx.beginPath();
  ctx.arc(C.x, C.y, R * 0.985, 0, Math.PI * 2);
  ctx.clip();

  // Plate
  const pg = ctx.createLinearGradient(C.x, C.y - R, C.x, C.y + R);
  pg.addColorStop(0, theme.plateTop);
  pg.addColorStop(1, theme.plateBottom);
  ctx.fillStyle = pg;
  ctx.fillRect(C.x - R, C.y - R, R * 2, R * 2);

  // Subtle horizon line + solar/lunar cue
  if (!theme.mono) {
    ctx.strokeStyle = theme.isDark ? 'rgba(201,164,90,0.22)' : 'rgba(196,155,78,0.26)';
    ctx.lineWidth = Math.max(1, R * 0.003);
    ctx.beginPath();
    ctx.moveTo(C.x - R * 0.72, C.y);
    ctx.lineTo(C.x + R * 0.72, C.y);
    ctx.stroke();

    // Rehaut bevel
    ctx.beginPath();
    ctx.arc(C.x, C.y, R * 0.985, 0, Math.PI * 2);
    ctx.arc(C.x, C.y, R * 0.928, 0, Math.PI * 2, true);
    ctx.fillStyle = theme.isDark ? '#1A202D' : '#D9D0C0';
    ctx.fill('evenodd');
  } else {
    ctx.strokeStyle = '#FFFFFF';
    ctx.lineWidth = Math.max(1.2, R * 0.006);
    ctx.beginPath();
    ctx.arc(C.x, C.y, R * 0.96, 0, Math.PI * 2);
    ctx.stroke();
  }

  // Chapter ring minute ticks & 12 hour batons + numerals
  for (let i = 0; i < 60; i++) {
    const a = deg2rad(i * 6 - 90);
    const major = i % 5 === 0;
    const r0 = R * (major ? 0.876 : 0.896);
    const r1 = R * 0.922;
    ctx.strokeStyle = theme.mono ? '#FFFFFF' : (major ? theme.ink : theme.inkMuted);
    ctx.globalAlpha = major ? 0.78 : 0.35;
    ctx.lineWidth = R * (major ? 0.006 : 0.003);
    ctx.beginPath();
    ctx.moveTo(C.x + r0 * Math.cos(a), C.y + r0 * Math.sin(a));
    ctx.lineTo(C.x + r1 * Math.cos(a), C.y + r1 * Math.sin(a));
    ctx.stroke();
  }
  ctx.globalAlpha = 1;

  for (let h = 0; h < 12; h++) {
    const deg = h * 30;
    const spread = h === 0 ? [-1.55, 1.55] : [0];
    for (const d of spread) {
      const a = deg2rad(deg + d - 90);
      const p0 = { x: C.x + R * 0.785 * Math.cos(a), y: C.y + R * 0.785 * Math.sin(a) };
      const p1 = { x: C.x + R * 0.868 * Math.cos(a), y: C.y + R * 0.868 * Math.sin(a) };
      ctx.strokeStyle = theme.mono ? '#FFFFFF' : theme.ink;
      ctx.lineWidth = R * 0.0145;
      ctx.lineCap = 'round';
      ctx.beginPath(); ctx.moveTo(p0.x, p0.y); ctx.lineTo(p1.x, p1.y); ctx.stroke();
      if (!theme.mono && theme.lume > 0.15) {
        ctx.strokeStyle = theme.lumeColor;
        ctx.globalAlpha = theme.lume * 0.72;
        ctx.lineWidth = R * 0.0055;
        ctx.beginPath(); ctx.moveTo(p0.x, p0.y); ctx.lineTo(p1.x, p1.y); ctx.stroke();
        ctx.globalAlpha = 1;
      }
    }
    if (state.surface !== 'compact') {
      const a = deg2rad(deg - 90);
      const num = h === 0 ? '60' : String(h * 5).padStart(2, '0');
      ctx.fillStyle = theme.inkMuted;
      ctx.font = `500 ${Math.round(R * 0.032)}px ui-monospace, Menlo, monospace`;
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillText(num, C.x + R * 0.735 * Math.cos(a), C.y + R * 0.735 * Math.sin(a));
    }
  }

  // Subtle dial printing at bottom (to check clearance)
  if (state.surface !== 'compact') {
    ctx.fillStyle = theme.ink;
    ctx.globalAlpha = 0.75;
    ctx.font = `500 ${Math.round(R * 0.038)}px -apple-system, sans-serif`;
    ctx.textAlign = 'center';
    ctx.fillText('MON · DEC 28', C.x, C.y + R * 0.39);
    ctx.fillStyle = theme.gold;
    ctx.beginPath(); ctx.arc(C.x, C.y + R * 0.445, R * 0.005, 0, Math.PI * 2); ctx.fill();
    ctx.fillStyle = theme.ink;
    ctx.font = `500 ${Math.round(R * 0.044)}px "Songti SC", Georgia, serif`;
    ctx.fillText('冬月十九', C.x, C.y + R * 0.505);
    ctx.globalAlpha = 1;
  }

  ctx.restore();
}

function handWidth(kind, style) {
  switch (style) {
    case 'observatory': return kind === 'hour' ? 0.064 : 0.048;
    case 'oilPainting': return kind === 'hour' ? 0.078 : 0.060;
    case 'bauhaus':     return kind === 'hour' ? 0.070 : 0.052;
    case 'inkBrush':    return kind === 'hour' ? 0.084 : 0.064;
    case 'artDeco':     return kind === 'hour' ? 0.072 : 0.054;
  }
}

function traceHandPath(ctx, kind, style, R, len, w, fused) {
  const tail = 0.10;
  ctx.beginPath();
  if (style === 'observatory') {
    ctx.moveTo(0, tail * R);
    ctx.lineTo(-w * R, -len * 0.18 * R);
    ctx.lineTo(0, -len * R);
    ctx.lineTo(w * R, -len * 0.18 * R);
    ctx.closePath();
  } else if (style === 'oilPainting') {
    ctx.moveTo(-w * 0.55 * R, tail * R);
    ctx.bezierCurveTo(-w * 1.15 * R, -len * 0.25 * R, -w * 0.45 * R, -len * 0.6 * R, -w * 0.72 * R, -len * 0.84 * R);
    ctx.quadraticCurveTo(0, -len * 1.05 * R, w * 0.72 * R, -len * 0.84 * R);
    ctx.bezierCurveTo(w * 0.5 * R, -len * 0.55 * R, w * 1.2 * R, -len * 0.3 * R, w * 0.55 * R, tail * R);
    ctx.quadraticCurveTo(0, (tail + w * 0.6) * R, -w * 0.55 * R, tail * R);
  } else if (style === 'bauhaus') {
    const half = w * 0.48;
    ctx.rect(-half * R, -len * R, half * 2 * R, (len + tail) * R);
    if (!fused && kind === 'hour') {
      ctx.moveTo(w * 0.95 * R, -(len * 0.84) * R);
      ctx.arc(0, -(len * 0.84) * R, w * 0.95 * R, 0, Math.PI * 2);
    }
  } else if (style === 'inkBrush') {
    ctx.moveTo(-w * 0.35 * R, tail * R);
    ctx.bezierCurveTo(-w * 1.25 * R, -len * 0.18 * R, -w * 0.55 * R, -len * 0.72 * R, -w * 0.10 * R, -len * 0.96 * R);
    ctx.lineTo(0.004 * R, -len * R);
    ctx.bezierCurveTo(w * 0.42 * R, -len * 0.62 * R, w * 1.05 * R, -len * 0.20 * R, w * 0.50 * R, tail * 0.4 * R);
    ctx.quadraticCurveTo(w * 0.1 * R, (tail + w * 0.5) * R, -w * 0.35 * R, tail * R);
  } else {
    // artDeco stepped skyscraper
    const pts = [
      [-0.6, tail], [-1.0, 0.02], [-1.0, -0.30 * len], [-0.78, -0.30 * len],
      [-0.78, -0.58 * len], [-0.52, -0.58 * len], [-0.52, -0.82 * len],
    ];
    ctx.moveTo(pts[0][0] * w * R, pts[0][1] * R);
    for (let i = 1; i < pts.length; i++) ctx.lineTo(pts[i][0] * w * R, pts[i][1] * R);
    ctx.lineTo(0, -len * R);
    for (let i = pts.length - 1; i >= 0; i--) ctx.lineTo(-pts[i][0] * w * R, pts[i][1] * R);
    ctx.closePath();
  }
}

function drawHandBlade(ctx, C, R, kind, deg, style, theme, meta, fused, compact) {
  const len = kind === 'hour' ? (fused ? (compact ? 0.60 : 0.56) : 0.52) : 0.76;
  const w = handWidth(kind, style);

  ctx.save();
  ctx.translate(C.x, C.y);
  ctx.rotate(deg2rad(deg));

  // Drop shadow (on minute hand, casts crisp horological depth over hour hand + Keeper!)
  if (!theme.mono) {
    ctx.save();
    ctx.translate(R * (kind === 'minute' ? 0.013 : 0.009), R * (kind === 'minute' ? 0.020 : 0.014));
    ctx.filter = `blur(${Math.max(1.5, R * 0.010)}px)`;
    traceHandPath(ctx, kind, style, R, len, w, fused);
    ctx.fillStyle = theme.shadow;
    ctx.fill();
    ctx.restore();
  }

  // Heat aura
  if (!theme.mono && meta.heat > 0.08) {
    ctx.save();
    ctx.filter = `blur(${Math.max(2, R * 0.022)}px)`;
    traceHandPath(ctx, kind, style, R, len, w, fused);
    ctx.fillStyle = `rgba(224,118,58,${0.55 * meta.heat})`;
    ctx.fill();
    ctx.restore();
  }

  traceHandPath(ctx, kind, style, R, len, w, fused);
  if (theme.mono) {
    ctx.fillStyle = '#FFFFFF';
    ctx.fill();
    ctx.restore();
    return;
  }

  if (style === 'observatory') {
    const g = ctx.createLinearGradient(-w * R, 0, w * R, 0);
    g.addColorStop(0, theme.handA);
    g.addColorStop(0.5, theme.isDark ? '#EFF4FC' : '#3C6291');
    g.addColorStop(1, theme.handB);
    ctx.fillStyle = g;
    ctx.fill();
    ctx.strokeStyle = 'rgba(0,0,0,0.28)';
    ctx.lineWidth = R * 0.003;
    ctx.stroke();
    // Thermal spine
    ctx.strokeStyle = meta.band;
    ctx.lineWidth = w * R * 0.56;
    ctx.lineCap = 'round';
    ctx.beginPath();
    ctx.moveTo(0, -len * 0.14 * R);
    ctx.lineTo(0, -len * 0.80 * R);
    ctx.stroke();
  } else if (style === 'inkBrush') {
    ctx.fillStyle = theme.isDark ? '#E9E4D8' : '#161311';
    ctx.fill();
    ctx.save();
    ctx.clip();
    for (let k = 0; k < 4; k++) {
      const x = (-0.45 + 0.3 * k) * w * R;
      ctx.strokeStyle = theme.isDark ? 'rgba(0,0,0,0.30)' : 'rgba(255,255,255,0.34)';
      ctx.lineWidth = w * R * 0.09;
      ctx.beginPath();
      ctx.moveTo(x, -len * 0.52 * R);
      ctx.quadraticCurveTo(x * 0.7, -len * 0.76 * R, x * 0.25, -len * 0.96 * R);
      ctx.stroke();
    }
    ctx.restore();
    // Seal near pinion
    const seal = w * 0.58 * R;
    ctx.fillStyle = meta.band;
    ctx.fillRect(-seal / 2, -len * 0.24 * R - seal / 2, seal, seal);
  } else if (style === 'oilPainting') {
    const g = ctx.createLinearGradient(-w * R, 0, w * R, 0);
    g.addColorStop(0, theme.isDark ? '#664530' : '#3A291F');
    g.addColorStop(0.5, theme.isDark ? '#C99560' : '#8A5B37');
    g.addColorStop(1, theme.isDark ? '#5A3C28' : '#2E2018');
    ctx.fillStyle = g;
    ctx.fill();
    ctx.strokeStyle = meta.band;
    ctx.lineWidth = w * R * 0.45;
    ctx.lineCap = 'round';
    ctx.beginPath();
    ctx.moveTo(0, -len * 0.18 * R);
    ctx.quadraticCurveTo(-w * 0.22 * R, -len * 0.52 * R, 0, -len * 0.80 * R);
    ctx.stroke();
    ctx.strokeStyle = 'rgba(0,0,0,0.42)';
    ctx.lineWidth = R * 0.0045;
    traceHandPath(ctx, kind, style, R, len, w, fused);
    ctx.stroke();
  } else if (style === 'artDeco') {
    const g = ctx.createLinearGradient(-w * R, 0, w * R, 0);
    g.addColorStop(0, '#8A6A2E');
    g.addColorStop(0.32, '#F3DA94');
    g.addColorStop(0.55, '#B8913F');
    g.addColorStop(0.8, '#F7E6B0');
    g.addColorStop(1, '#8A6A2E');
    ctx.fillStyle = g;
    ctx.fill();
    ctx.strokeStyle = '#5C4318';
    ctx.lineWidth = R * 0.004;
    ctx.stroke();
    // Enamel inlay
    ctx.fillStyle = meta.band;
    ctx.beginPath();
    ctx.moveTo(-w * 0.34 * R, -len * 0.12 * R);
    ctx.lineTo(-w * 0.34 * R, -len * 0.65 * R);
    ctx.lineTo(0, -len * 0.82 * R);
    ctx.lineTo(w * 0.34 * R, -len * 0.65 * R);
    ctx.lineTo(w * 0.34 * R, -len * 0.12 * R);
    ctx.closePath();
    ctx.fill();
  } else {
    // Bauhaus
    ctx.fillStyle = theme.isDark ? '#F2EEE4' : '#161616';
    ctx.fill();
    ctx.fillStyle = meta.band;
    const half = w * 0.48;
    if (kind === 'minute') {
      ctx.fillRect(-half * R, -len * R, half * 2 * R, len * 0.18 * R);
    } else if (!fused) {
      ctx.beginPath();
      ctx.arc(0, -(len * 0.84) * R, w * 0.78 * R, 0, Math.PI * 2);
      ctx.fill();
    } else {
      // Exposed tip cap carries a crisp primary accent tip
      ctx.fillRect(-half * R, -len * R, half * 2 * R, len * 0.11 * R);
    }
    ctx.strokeStyle = theme.isDark ? '#000000' : 'rgba(255,255,255,0.45)';
    ctx.lineWidth = R * 0.0038;
    traceHandPath(ctx, kind, style, R, len, w, fused);
    ctx.stroke();
  }

  // Frost rime on blade
  if (meta.frost > 0.08) {
    traceHandPath(ctx, kind, style, R, len, w, fused);
    ctx.fillStyle = `rgba(230,241,252,${0.25 * meta.frost})`;
    ctx.fill();
    ctx.strokeStyle = `rgba(255,255,255,${0.72 * meta.frost})`;
    ctx.lineWidth = R * 0.006;
    ctx.stroke();
  }

  // Lume filament on exposed tip
  if (theme.lume > 0.15) {
    ctx.strokeStyle = theme.lumeColor;
    ctx.globalAlpha = theme.lume * 0.72;
    ctx.lineWidth = Math.max(1.2, w * R * 0.17);
    ctx.lineCap = 'round';
    ctx.beginPath();
    ctx.moveTo(0, -len * 0.72 * R);
    ctx.lineTo(0, -len * 0.90 * R);
    ctx.stroke();
    ctx.globalAlpha = 1;
  }

  ctx.restore();
}

// MARK: Carriage structural palette per HandStyle
function carriagePalette(style, theme, meta) {
  if (theme.mono) {
    return {
      rimA: '#FFFFFF', rimB: '#FFFFFF', fill: '#000000',
      inner: '#000000', accent: '#FFFFFF', plaqueBg: '#000000', plaqueFg: '#FFFFFF', plaqueEdge: '#FFFFFF',
    };
  }
  switch (style) {
    case 'observatory':
      return {
        rimA: theme.isDark ? '#DDE5F0' : '#2E4C73',
        rimB: theme.isDark ? '#8E9DB3' : '#162842',
        fill: theme.isDark ? 'rgba(20,28,44,0.88)' : 'rgba(244,239,230,0.82)',
        inner: theme.isDark ? 'rgba(130,152,186,0.35)' : 'rgba(38,66,102,0.22)',
        accent: theme.lume > 0.2 ? theme.lumeColor : meta.band,
        plaqueBg: theme.isDark ? '#182235' : '#213654',
        plaqueFg: theme.lume > 0.3 ? '#D6FAF2' : '#F4EFE6',
        plaqueEdge: theme.isDark ? '#B9C7DA' : '#C9A45A',
      };
    case 'inkBrush':
      return {
        rimA: theme.isDark ? '#E6DFD1' : '#1D1916',
        rimB: theme.isDark ? '#B9B09E' : '#3C352F',
        fill: theme.isDark ? 'rgba(30,28,26,0.78)' : 'rgba(244,238,224,0.86)',
        inner: theme.isDark ? 'rgba(230,223,209,0.28)' : 'rgba(40,35,30,0.20)',
        accent: '#C9483B',
        plaqueBg: theme.isDark ? '#24201C' : '#F5EFE0',
        plaqueFg: theme.isDark ? '#EFE9DC' : '#1B1714',
        plaqueEdge: '#C9483B',
      };
    case 'oilPainting':
      return {
        rimA: theme.isDark ? '#D19D66' : '#7B4F2E',
        rimB: theme.isDark ? '#69452D' : '#3B281D',
        fill: theme.isDark ? 'rgba(48,34,25,0.88)' : 'rgba(236,220,196,0.88)',
        inner: meta.band,
        accent: meta.band,
        plaqueBg: theme.isDark ? '#3A281D' : '#4C3323',
        plaqueFg: '#F9EBD4',
        plaqueEdge: '#D8A569',
      };
    case 'artDeco':
      return {
        rimA: '#F5DE9A',
        rimB: '#9A7430',
        fill: theme.isDark ? 'rgba(26,22,16,0.92)' : 'rgba(38,31,20,0.88)',
        inner: meta.band,
        accent: '#F5DE9A',
        plaqueBg: '#231C11',
        plaqueFg: '#F8E7B4',
        plaqueEdge: '#E8C574',
      };
    case 'bauhaus':
      return {
        rimA: theme.isDark ? '#F2EEE4' : '#151515',
        rimB: theme.isDark ? '#F2EEE4' : '#151515',
        fill: meta.band,
        inner: theme.isDark ? '#151515' : '#F2EEE4',
        accent: '#E04736',
        plaqueBg: theme.isDark ? '#F2EEE4' : '#161616',
        plaqueFg: theme.isDark ? '#161616' : '#F4F0E6',
        plaqueEdge: meta.band,
      };
  }
}

// MARK: Carriage Rear Pass (welded to hour hand blade, drawn BEHIND Keeper)
function drawCarriageRear(ctx, anchor, size, hourDeg, swingRad, variant, style, theme, meta, compact) {
  const pal = carriagePalette(style, theme, meta);
  const rOuter = size * (variant === 'B' ? 0.64 : variant === 'C' ? 0.50 : 0.58);
  const seatY = size * 0.06;

  // 1. Structural fork / joinery aligned with the Hour Hand blade (rotates with hand!)
  ctx.save();
  ctx.translate(anchor.x, anchor.y);
  ctx.rotate(deg2rad(hourDeg));
  if (!theme.mono) {
    // Subtle collar + twin yoke pins locking the gimbal pivot onto the blade
    const yokeW = size * (variant === 'C' ? 0.30 : 0.38);
    ctx.strokeStyle = pal.rimA;
    ctx.lineWidth = size * (style === 'inkBrush' ? 0.10 : 0.075);
    ctx.lineCap = 'round';
    if (style === 'artDeco') {
      // Stepped brass bracket wings along blade
      ctx.fillStyle = pal.rimA;
      ctx.fillRect(-yokeW * 0.65, -size * 0.24, yokeW * 1.3, size * 0.48);
      ctx.strokeStyle = '#5C4318';
      ctx.lineWidth = size * 0.025;
      ctx.strokeRect(-yokeW * 0.65, -size * 0.24, yokeW * 1.3, size * 0.48);
    } else {
      ctx.beginPath();
      ctx.moveTo(-yokeW * 0.45, size * 0.34);
      ctx.quadraticCurveTo(-yokeW * 0.55, 0, -yokeW * 0.22, -size * 0.42);
      ctx.moveTo(yokeW * 0.45, size * 0.34);
      ctx.quadraticCurveTo(yokeW * 0.55, 0, yokeW * 0.22, -size * 0.42);
      ctx.stroke();
    }
    // Pivot bearing rivet
    ctx.fillStyle = pal.rimB;
    ctx.beginPath();
    ctx.arc(0, 0, size * 0.11, 0, Math.PI * 2);
    ctx.fill();
  }
  ctx.restore();

  // 2. Gravity-leveled rear cradle / alcove
  ctx.save();
  ctx.translate(anchor.x, anchor.y);
  ctx.rotate(swingRad);

  // Heat aura around carriage
  if (!theme.mono && meta.heat > 0.08) {
    ctx.save();
    ctx.filter = `blur(${Math.max(2, size * 0.12)}px)`;
    ctx.fillStyle = `rgba(224,118,58,${0.48 * meta.heat})`;
    ctx.beginPath();
    ctx.arc(0, -size * 0.08, rOuter * 1.05, 0, Math.PI * 2);
    ctx.fill();
    ctx.restore();
  }

  if (theme.mono) {
    ctx.strokeStyle = '#FFFFFF';
    ctx.lineWidth = Math.max(1.2, size * 0.045);
    ctx.beginPath();
    if (variant === 'C') {
      ctx.arc(0, seatY, rOuter * 0.92, 0.12 * Math.PI, 0.88 * Math.PI);
    } else {
      ctx.arc(0, -size * 0.08, rOuter, variant === 'B' ? -0.15 * Math.PI : 0.05 * Math.PI,
              variant === 'B' ? 1.15 * Math.PI : 0.95 * Math.PI);
    }
    ctx.stroke();
    ctx.restore();
    return;
  }

  // Variant B: deeper semi-enclosed automaton gallery backplate
  if (variant === 'B') {
    if (style === 'artDeco') {
      ctx.fillStyle = pal.fill;
      ctx.beginPath();
      ctx.moveTo(-rOuter * 0.95, -size * 0.34);
      ctx.lineTo(-rOuter * 0.72, -size * 0.62);
      ctx.lineTo(rOuter * 0.72, -size * 0.62);
      ctx.lineTo(rOuter * 0.95, -size * 0.34);
      ctx.lineTo(rOuter * 0.88, seatY + size * 0.24);
      ctx.lineTo(-rOuter * 0.88, seatY + size * 0.24);
      ctx.closePath();
      ctx.fill();
      ctx.strokeStyle = pal.rimA;
      ctx.lineWidth = size * 0.06;
      ctx.stroke();
      // Enamel inner panel
      ctx.fillStyle = meta.band;
      ctx.globalAlpha = 0.28;
      ctx.fill();
      ctx.globalAlpha = 1;
    } else {
      ctx.fillStyle = pal.fill;
      ctx.beginPath();
      ctx.arc(0, -size * 0.14, rOuter, Math.PI * 0.92, Math.PI * 2.08);
      ctx.lineTo(rOuter * 0.92, seatY + size * 0.22);
      ctx.arc(0, seatY + size * 0.05, rOuter * 0.92, 0.1 * Math.PI, 0.9 * Math.PI);
      ctx.closePath();
      ctx.fill();
      ctx.strokeStyle = pal.rimA;
      ctx.lineWidth = size * (style === 'oilPainting' ? 0.08 : 0.055);
      ctx.stroke();
      // Inner recessed trim
      ctx.strokeStyle = pal.inner;
      ctx.lineWidth = size * 0.028;
      ctx.beginPath();
      ctx.arc(0, -size * 0.14, rOuter * 0.84, Math.PI * 1.05, Math.PI * 1.95);
      ctx.stroke();
    }
  } else if (variant === 'C') {
    // Variant C: ultra-slim flush saddle deck + twin minimal side stanchions
    const w = rOuter * 1.85;
    ctx.fillStyle = pal.fill;
    ctx.beginPath();
    ctx.roundRect(-w / 2, seatY - size * 0.08, w, size * 0.22, size * 0.09);
    ctx.fill();
    ctx.strokeStyle = pal.rimA;
    ctx.lineWidth = size * 0.05;
    ctx.stroke();
    if (style === 'bauhaus') {
      ctx.fillStyle = meta.band;
      ctx.beginPath();
      ctx.arc(0, -size * 0.08, size * 0.42, 0, Math.PI * 2);
      ctx.fill();
    }
  } else {
    // Variant A (Recommended): Open Tourbillon Gimbal & Style-Native Ring
    if (style === 'observatory') {
      // Soft dark-enamel dish seat + open double gimbal track
      ctx.fillStyle = pal.fill;
      ctx.beginPath();
      ctx.ellipse(0, seatY + size * 0.06, rOuter * 0.86, size * 0.22, 0, 0, Math.PI * 2);
      ctx.fill();
      // Outer tourbillon ring (open at top so hat/umbrella breathe!)
      const rg = ctx.createLinearGradient(-rOuter, -rOuter, rOuter, rOuter);
      rg.addColorStop(0, pal.rimA);
      rg.addColorStop(0.5, theme.isDark ? '#FFFFFF' : '#4C73A8');
      rg.addColorStop(1, pal.rimB);
      ctx.strokeStyle = rg;
      ctx.lineWidth = size * 0.062;
      ctx.lineCap = 'round';
      ctx.beginPath();
      ctx.arc(0, -size * 0.14, rOuter, -0.18 * Math.PI, 1.18 * Math.PI);
      ctx.stroke();
      // Inner hairline track
      if (!compact) {
        ctx.strokeStyle = pal.inner;
        ctx.lineWidth = size * 0.022;
        ctx.beginPath();
        ctx.arc(0, -size * 0.14, rOuter * 0.84, -0.10 * Math.PI, 1.10 * Math.PI);
        ctx.stroke();
      }
      // Side trunnion pivot screws at 3h / 9h of gimbal
      for (const sx of [-1, 1]) {
        ctx.fillStyle = pal.rimA;
        ctx.beginPath();
        ctx.arc(sx * rOuter, -size * 0.10, size * 0.055, 0, Math.PI * 2);
        ctx.fill();
      }
    } else if (style === 'inkBrush') {
      // Organic calligraphic ink bough + soft xuan-paper auspicious cloud wash
      ctx.fillStyle = pal.fill;
      ctx.beginPath();
      ctx.ellipse(-size * 0.24, seatY + size * 0.04, size * 0.26, size * 0.16, -0.15, 0, Math.PI * 2);
      ctx.ellipse(size * 0.24, seatY + size * 0.05, size * 0.24, size * 0.15, 0.15, 0, Math.PI * 2);
      ctx.ellipse(0, seatY + size * 0.08, size * 0.34, size * 0.18, 0, 0, Math.PI * 2);
      ctx.fill();
      // Upward calligraphic branch cradling the back
      ctx.strokeStyle = pal.rimA;
      ctx.lineWidth = size * 0.075;
      ctx.lineCap = 'round';
      ctx.beginPath();
      ctx.moveTo(-rOuter * 1.05, -size * 0.22);
      ctx.bezierCurveTo(-rOuter * 0.95, seatY + size * 0.30, rOuter * 0.85, seatY + size * 0.32, rOuter * 1.02, -size * 0.16);
      ctx.stroke();
      // Dry-brush twig flourish on right
      if (!compact) {
        ctx.lineWidth = size * 0.032;
        ctx.beginPath();
        ctx.moveTo(rOuter * 0.88, -size * 0.02);
        ctx.quadraticCurveTo(rOuter * 1.18, -size * 0.18, rOuter * 1.24, -size * 0.36);
        ctx.stroke();
        // Tiny vermilion chop seal on left rim
        ctx.fillStyle = pal.accent;
        ctx.fillRect(-rOuter * 1.06, -size * 0.04, size * 0.13, size * 0.13);
      }
    } else if (style === 'oilPainting') {
      // Palette-knife impasto tray with warm umber ridge + painterly back-halo arc
      ctx.fillStyle = pal.rimB;
      ctx.beginPath();
      ctx.ellipse(0, seatY + size * 0.06, rOuter * 0.98, size * 0.26, -0.04, 0, Math.PI * 2);
      ctx.fill();
      ctx.strokeStyle = pal.rimA;
      ctx.lineWidth = size * 0.095;
      ctx.lineCap = 'round';
      ctx.beginPath();
      ctx.arc(0, -size * 0.10, rOuter * 0.96, 0.02 * Math.PI, 0.98 * Math.PI);
      ctx.stroke();
      if (!compact) {
        // Painted impasto ochre flecks
        ctx.strokeStyle = '#F2C98A';
        ctx.lineWidth = size * 0.036;
        ctx.beginPath();
        ctx.arc(0, -size * 0.10, rOuter * 0.92, 0.18 * Math.PI, 0.44 * Math.PI);
        ctx.stroke();
      }
    } else if (style === 'artDeco') {
      // Stepped skyscraper brass alcove + Thermal Spine enamel backplate
      ctx.fillStyle = pal.fill;
      ctx.beginPath();
      ctx.moveTo(-rOuter * 0.96, -size * 0.24);
      ctx.lineTo(-rOuter * 0.80, -size * 0.42);
      ctx.lineTo(rOuter * 0.80, -size * 0.42);
      ctx.lineTo(rOuter * 0.96, -size * 0.24);
      ctx.lineTo(rOuter * 0.96, seatY + size * 0.12);
      ctx.lineTo(rOuter * 0.68, seatY + size * 0.28);
      ctx.lineTo(-rOuter * 0.68, seatY + size * 0.28);
      ctx.lineTo(-rOuter * 0.96, seatY + size * 0.12);
      ctx.closePath();
      ctx.fill();
      // Enamel panel
      ctx.fillStyle = meta.band;
      ctx.globalAlpha = 0.40;
      ctx.fill();
      ctx.globalAlpha = 1;
      ctx.strokeStyle = pal.rimA;
      ctx.lineWidth = size * 0.055;
      ctx.stroke();
    } else {
      // Bauhaus: signature Thermal Spine geometric disc relocated to 0.38R!
      ctx.fillStyle = meta.band;
      ctx.beginPath();
      ctx.arc(0, -size * 0.12, rOuter * 0.96, 0, Math.PI * 2);
      ctx.fill();
      ctx.strokeStyle = pal.rimA;
      ctx.lineWidth = size * 0.055;
      ctx.stroke();
    }
  }

  // Clipped contact shadow strictly INSIDE the Carriage seat
  ctx.fillStyle = theme.isDark ? 'rgba(0,0,0,0.48)' : 'rgba(15,24,40,0.28)';
  ctx.beginPath();
  ctx.ellipse(0, seatY + size * 0.06, rOuter * 0.56, size * 0.11, 0, 0, Math.PI * 2);
  ctx.fill();

  // Frost rime wrapping the rear Carriage
  if (meta.frost > 0.08) {
    ctx.strokeStyle = `rgba(255,255,255,${0.75 * meta.frost})`;
    ctx.lineWidth = size * 0.036;
    ctx.beginPath();
    ctx.arc(0, -size * 0.12, rOuter * 1.01, 0.05 * Math.PI, 0.95 * Math.PI);
    ctx.stroke();
  }

  ctx.restore();
}

// MARK: Carriage Front Lip + Integrated Lower Temperature Plaque (drawn OVER Keeper's feet/hem, UNDER sitSwing legs)
function drawCarriageFront(ctx, anchor, size, swingRad, variant, style, theme, meta, compact) {
  const pal = carriagePalette(style, theme, meta);
  const rOuter = size * (variant === 'B' ? 0.64 : variant === 'C' ? 0.50 : 0.58);
  const lipY = size * 0.08;

  ctx.save();
  ctx.translate(anchor.x, anchor.y);
  ctx.rotate(swingRad);

  if (theme.mono) {
    ctx.strokeStyle = '#FFFFFF';
    ctx.lineWidth = Math.max(1.3, size * 0.052);
    ctx.lineCap = 'round';
    ctx.beginPath();
    ctx.moveTo(-rOuter * 0.85, lipY);
    ctx.quadraticCurveTo(0, lipY + size * 0.16, rOuter * 0.85, lipY);
    ctx.stroke();
    if (!compact) drawPlaque(ctx, size, lipY + size * 0.31, style, theme, meta, pal);
    ctx.restore();
    return;
  }

  // Front lip sculpted per HandStyle & Variant
  if (style === 'observatory') {
    const g = ctx.createLinearGradient(-rOuter, lipY, rOuter, lipY);
    g.addColorStop(0, pal.rimB);
    g.addColorStop(0.5, pal.rimA);
    g.addColorStop(1, pal.rimB);
    ctx.strokeStyle = g;
    ctx.lineWidth = size * (variant === 'B' ? 0.11 : variant === 'C' ? 0.075 : 0.095);
    ctx.lineCap = 'round';
    ctx.beginPath();
    ctx.moveTo(-rOuter * 0.90, lipY - size * 0.03);
    ctx.quadraticCurveTo(0, lipY + size * 0.18, rOuter * 0.90, lipY - size * 0.03);
    ctx.stroke();
    // Upper chamfer glint
    if (!compact) {
      ctx.strokeStyle = 'rgba(255,255,255,0.45)';
      ctx.lineWidth = size * 0.022;
      ctx.beginPath();
      ctx.moveTo(-rOuter * 0.72, lipY - size * 0.02);
      ctx.quadraticCurveTo(0, lipY + size * 0.14, rOuter * 0.72, lipY - size * 0.02);
      ctx.stroke();
    }
    // Center BGW9 Lume pip on front bar
    ctx.fillStyle = pal.accent;
    ctx.beginPath();
    ctx.arc(0, lipY + size * 0.075, size * 0.044, 0, Math.PI * 2);
    ctx.fill();
  } else if (style === 'inkBrush') {
    ctx.strokeStyle = pal.rimA;
    ctx.lineWidth = size * 0.095;
    ctx.lineCap = 'round';
    ctx.beginPath();
    ctx.moveTo(-rOuter * 0.92, lipY - size * 0.04);
    ctx.bezierCurveTo(-rOuter * 0.35, lipY + size * 0.18, rOuter * 0.35, lipY + size * 0.16, rOuter * 0.92, lipY - size * 0.05);
    ctx.stroke();
    if (!compact) {
      // Dry-brush pale highlight streak
      ctx.strokeStyle = theme.isDark ? 'rgba(0,0,0,0.38)' : 'rgba(255,255,255,0.40)';
      ctx.lineWidth = size * 0.024;
      ctx.beginPath();
      ctx.moveTo(-rOuter * 0.55, lipY + size * 0.04);
      ctx.quadraticCurveTo(0, lipY + size * 0.13, rOuter * 0.60, lipY + size * 0.02);
      ctx.stroke();
    }
  } else if (style === 'oilPainting') {
    // Thick curved brushstroke of Thermal Spine temperature color!
    ctx.strokeStyle = meta.band;
    ctx.lineWidth = size * 0.115;
    ctx.lineCap = 'round';
    ctx.beginPath();
    ctx.moveTo(-rOuter * 0.88, lipY - size * 0.02);
    ctx.quadraticCurveTo(0, lipY + size * 0.18, rOuter * 0.88, lipY - size * 0.02);
    ctx.stroke();
    ctx.strokeStyle = 'rgba(0,0,0,0.35)';
    ctx.lineWidth = size * 0.024;
    ctx.stroke();
    if (!compact) {
      for (const fx of [-0.36, 0.06, 0.42]) {
        ctx.fillStyle = 'rgba(255,255,255,0.52)';
        ctx.beginPath();
        ctx.ellipse(fx * rOuter, lipY + size * 0.05, size * 0.055, size * 0.026, -0.15, 0, Math.PI * 2);
        ctx.fill();
      }
    }
  } else if (style === 'artDeco') {
    // Stepped polished brass front rail with sunburst engraving
    const g = ctx.createLinearGradient(-rOuter, lipY, rOuter, lipY);
    g.addColorStop(0, '#8A6A2E'); g.addColorStop(0.3, '#F6E1A1');
    g.addColorStop(0.5, '#C49B45'); g.addColorStop(0.7, '#F6E1A1'); g.addColorStop(1, '#8A6A2E');
    ctx.fillStyle = g;
    ctx.beginPath();
    ctx.moveTo(-rOuter * 0.92, lipY - size * 0.05);
    ctx.lineTo(rOuter * 0.92, lipY - size * 0.05);
    ctx.lineTo(rOuter * 0.78, lipY + size * 0.13);
    ctx.lineTo(-rOuter * 0.78, lipY + size * 0.13);
    ctx.closePath();
    ctx.fill();
    ctx.strokeStyle = '#5C4318';
    ctx.lineWidth = size * 0.024;
    ctx.stroke();
    if (!compact) {
      ctx.strokeStyle = 'rgba(92,67,24,0.65)';
      ctx.lineWidth = size * 0.016;
      for (let k = -2; k <= 2; k++) {
        ctx.beginPath();
        ctx.moveTo(k * size * 0.10, lipY - size * 0.03);
        ctx.lineTo(k * size * 0.14, lipY + size * 0.11);
        ctx.stroke();
      }
    }
  } else {
    // Bauhaus: crisp flat primary crossbar + architectural outline
    ctx.fillStyle = pal.rimA;
    ctx.fillRect(-rOuter * 0.88, lipY - size * 0.03, rOuter * 1.76, size * 0.12);
    ctx.fillStyle = pal.accent;
    ctx.fillRect(-rOuter * 0.30, lipY - size * 0.03, rOuter * 0.60, size * 0.12);
  }

  // Frost rim on front lip
  if (meta.frost > 0.08) {
    ctx.strokeStyle = `rgba(255,255,255,${0.82 * meta.frost})`;
    ctx.lineWidth = size * 0.03;
    ctx.beginPath();
    ctx.moveTo(-rOuter * 0.82, lipY - size * 0.04);
    ctx.quadraticCurveTo(0, lipY + size * 0.14, rOuter * 0.82, lipY - size * 0.04);
    ctx.stroke();
  }

  // Integrated lower temperature plaque (hidden on compact widget, clear below sitSwing shoes!)
  if (!compact) {
    drawPlaque(ctx, size, lipY + size * 0.31, style, theme, meta, pal);
  }

  ctx.restore();
}

function drawPlaque(ctx, size, cy, style, theme, meta, pal) {
  const pw = size * 0.78;
  const ph = size * 0.30;
  const text = meta.temp === null ? '--°' : `${meta.temp}°`;

  ctx.save();
  ctx.beginPath();
  if (style === 'artDeco') {
    const c = size * 0.06;
    ctx.moveTo(-pw / 2 + c, cy - ph / 2);
    ctx.lineTo(pw / 2 - c, cy - ph / 2);
    ctx.lineTo(pw / 2, cy);
    ctx.lineTo(pw / 2 - c, cy + ph / 2);
    ctx.lineTo(-pw / 2 + c, cy + ph / 2);
    ctx.lineTo(-pw / 2, cy);
    ctx.closePath();
  } else if (style === 'bauhaus' || style === 'inkBrush') {
    ctx.roundRect(-pw / 2, cy - ph / 2, pw, ph, style === 'bauhaus' ? 0 : size * 0.04);
  } else {
    ctx.roundRect(-pw / 2, cy - ph / 2, pw, ph, ph * 0.45);
  }
  ctx.fillStyle = pal.plaqueBg;
  ctx.fill();
  ctx.strokeStyle = pal.plaqueEdge;
  ctx.lineWidth = Math.max(1, size * 0.028);
  ctx.stroke();

  ctx.fillStyle = pal.plaqueFg;
  ctx.font = `600 ${Math.max(8, Math.round(size * 0.23))}px ui-monospace, -apple-system, Menlo, monospace`;
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.fillText(text, 0, cy + size * 0.01);
  ctx.restore();
}

// MARK: Temperature Keeper with 5-Style Brushwork Assimilation + Over-Lip sitSwing Layer
function drawKeeperAssembly(ctx, anchor, size, swingRad, state, theme, meta, pass) {
  // pass: 'body' (behind front lip), 'overLip' (swinging legs in sitSwing), or 'legacy' (old detached full)
  const { outfit, vignette, style, umbrella, tapBounce, t } = state;
  const isSit = vignette === 'sitSwing';
  const isDoze = vignette === 'doze';
  const isWarm = vignette === 'warmCup';
  const hop = tapBounce > 0 ? Math.sin(tapBounce * Math.PI) * 0.20 : 0;
  const breath = 0.016 * Math.sin(t * 2.1);
  const sitDrop = isSit ? (outfit === 'snowman' ? 0.06 : 0.09) : 0;
  const tapDip = tapBounce > 0 ? Math.sin(tapBounce * Math.PI * 2) * 0.028 : 0;

  ctx.save();
  ctx.translate(anchor.x, anchor.y);
  ctx.rotate(swingRad);
  if (pass === 'legacy') {
    ctx.translate(0, size * (-0.55 - hop - breath + sitDrop));
  } else {
    // Seated inside the Carriage cradle so feet land at local y ≈ 0.56 → world y ≈ +0.10 (tucked behind front lip!)
    ctx.translate(0, size * (-0.46 - hop - breath + sitDrop + tapDip));
  }

  // Style-assimilated stroke/shading helpers
  const outlineColor = theme.mono ? '#FFFFFF'
    : style === 'inkBrush' ? (theme.isDark ? '#EFE9DC' : '#181412')
    : style === 'oilPainting' ? '#2E1F16'
    : style === 'artDeco' ? '#B99242'
    : style === 'bauhaus' ? (theme.isDark ? '#FFFFFF' : '#121212')
    : (theme.isDark ? 'rgba(255,255,255,0.22)' : 'rgba(18,24,36,0.22)');

  const outlineW = theme.mono ? size * 0.036
    : style === 'bauhaus' ? size * 0.034
    : style === 'inkBrush' ? size * 0.036
    : style === 'oilPainting' ? size * 0.032
    : style === 'artDeco' ? size * 0.028
    : size * 0.022;

  function fillShape(color) {
    if (theme.mono) {
      ctx.fillStyle = '#000000';
      ctx.fill();
      ctx.strokeStyle = '#FFFFFF';
      ctx.lineWidth = outlineW;
      ctx.stroke();
    } else {
      ctx.fillStyle = color;
      ctx.fill();
      ctx.strokeStyle = outlineColor;
      ctx.lineWidth = outlineW;
      ctx.stroke();
    }
  }

  function drawBall(cx, cy, r, light, dark) {
    ctx.beginPath();
    ctx.arc(cx * size, cy * size, r * size, 0, Math.PI * 2);
    if (theme.mono) {
      ctx.fillStyle = '#000000';
      ctx.fill();
      ctx.strokeStyle = '#FFFFFF';
      ctx.lineWidth = outlineW;
      ctx.stroke();
      return;
    }
    if (style === 'bauhaus') {
      // Pure flat primary fill!
      ctx.fillStyle = dark;
    } else {
      const g = ctx.createRadialGradient((cx - r * 0.3) * size, (cy - r * 0.3) * size, r * 0.1 * size, cx * size, cy * size, r * size);
      g.addColorStop(0, light);
      g.addColorStop(1, dark);
      ctx.fillStyle = g;
    }
    ctx.fill();
    ctx.strokeStyle = outlineColor;
    ctx.lineWidth = outlineW;
    ctx.stroke();
    if (style === 'oilPainting') {
      // Warm impasto highlight dab
      ctx.fillStyle = 'rgba(255,244,224,0.42)';
      ctx.beginPath();
      ctx.ellipse((cx - r * 0.28) * size, (cy - r * 0.28) * size, r * 0.36 * size, r * 0.18 * size, -0.5, 0, Math.PI * 2);
      ctx.fill();
    }
  }

  // OVER-LIP PASS: only swinging legs in sitSwing (drawn IN FRONT of the Carriage front lip!)
  if (pass === 'overLip') {
    if (isSit && outfit !== 'snowman') {
      const swingL = Math.sin(t * 4.2) * 0.45;
      const swingR = -swingL;
      const pants = theme.mono ? '#FFFFFF' : (outfit === 'summer' ? '#C78A52' : '#2C384B');
      const shoe = theme.mono ? '#FFFFFF' : '#2A2F3A';
      for (const [side, sw] of [[-1, swingL], [1, swingR]]) {
        const kx = side * 0.13 + sw * 0.07;
        const fx = kx + sw * 0.13;
        const fy = 0.55 - Math.abs(sw) * 0.05;
        ctx.strokeStyle = pants;
        ctx.lineWidth = size * 0.10;
        ctx.lineCap = 'round';
        ctx.beginPath();
        ctx.moveTo(side * 0.10 * size, 0.41 * size);
        ctx.quadraticCurveTo(kx * size, 0.47 * size, fx * size, fy * size);
        ctx.stroke();
        ctx.beginPath();
        ctx.ellipse(fx * size, (fy + 0.015) * size, 0.074 * size, 0.038 * size, 0, 0, Math.PI * 2);
        fillShape(shoe);
      }
    }
    ctx.restore();
    return;
  }

  // Legacy floating black shadow oval (ONLY in old detached mode!)
  if (pass === 'legacy' && !theme.mono) {
    ctx.fillStyle = theme.shadow;
    ctx.beginPath();
    ctx.ellipse(0, 0.58 * size, 0.44 * size, 0.14 * size, 0, 0, Math.PI * 2);
    ctx.fill();
  }

  // Standing feet (hidden when sitSwing draws them in overLip pass)
  if (outfit !== 'snowman' && (!isSit || pass === 'legacy')) {
    const shoe = '#2D3440';
    for (const sx of [-0.10, 0.10]) {
      ctx.beginPath();
      ctx.ellipse(sx * size, 0.56 * size, 0.08 * size, 0.04 * size, 0, 0, Math.PI * 2);
      fillShape(shoe);
    }
  }

  // Body + Head + Hat
  if (outfit === 'snowman') {
    drawBall(0, 0.24, 0.34, '#FFFFFF', theme.isDark ? '#C9D8EC' : '#DFE8F4');
    // Twig arms
    ctx.strokeStyle = theme.mono ? '#FFFFFF' : '#785B40';
    ctx.lineWidth = size * 0.038;
    ctx.lineCap = 'round';
    ctx.beginPath();
    ctx.moveTo(-0.30 * size, 0.12 * size); ctx.lineTo(-0.52 * size, -0.02 * size);
    ctx.moveTo(0.30 * size, 0.12 * size); ctx.lineTo(0.52 * size, isWarm ? 0.16 * size : -0.04 * size);
    ctx.stroke();
    drawBall(0, -0.22, 0.24, '#FFFFFF', theme.isDark ? '#C9D8EC' : '#DFE8F4');
    // Carrot nose
    ctx.beginPath();
    ctx.moveTo(0, -0.24 * size); ctx.lineTo(0.22 * size, -0.18 * size); ctx.lineTo(0.01 * size, -0.15 * size);
    ctx.closePath();
    fillShape('#D97A2B');
    // Top hat
    ctx.beginPath(); ctx.rect(-0.18 * size, -0.47 * size, 0.36 * size, 0.06 * size); fillShape('#1B212C');
    ctx.beginPath(); ctx.rect(-0.12 * size, -0.71 * size, 0.24 * size, 0.25 * size); fillShape('#1B212C');
    ctx.beginPath(); ctx.rect(-0.12 * size, -0.51 * size, 0.24 * size, 0.05 * size); fillShape('#D94E3E');
    // Scarf
    ctx.beginPath(); ctx.rect(-0.18 * size, -0.04 * size, 0.36 * size, 0.09 * size); fillShape('#3B74BF');
  } else {
    // Coat / torso
    const coat = meta.coat;
    const wTop = outfit === 'parka' ? 0.27 : 0.22;
    const wBot = outfit === 'parka' ? 0.25 : 0.20;
    ctx.beginPath();
    ctx.moveTo(-wTop * size, 0.06 * size);
    ctx.lineTo(-wBot * size, 0.56 * size);
    ctx.lineTo(wBot * size, 0.56 * size);
    ctx.lineTo(wTop * size, 0.06 * size);
    ctx.closePath();
    fillShape(coat);

    if (style === 'oilPainting' && !theme.mono) {
      ctx.strokeStyle = 'rgba(255,255,255,0.34)';
      ctx.lineWidth = size * 0.045;
      ctx.lineCap = 'round';
      ctx.beginPath();
      ctx.moveTo(-0.08 * size, 0.18 * size);
      ctx.lineTo(-0.06 * size, 0.44 * size);
      ctx.stroke();
    }
    if (style === 'artDeco' && !theme.mono) {
      ctx.strokeStyle = 'rgba(246,225,161,0.55)';
      ctx.lineWidth = size * 0.022;
      ctx.beginPath();
      ctx.moveTo(0, 0.10 * size); ctx.lineTo(0, 0.52 * size);
      ctx.stroke();
    }

    // Arms
    const skin = '#E0B28C';
    const cold = outfit === 'parka' || outfit === 'bundled';
    ctx.strokeStyle = theme.mono ? '#FFFFFF' : (cold ? coat : skin);
    ctx.lineWidth = size * (outfit === 'parka' ? 0.11 : 0.085);
    ctx.lineCap = 'round';
    ctx.beginPath();
    ctx.moveTo(-wTop * size, 0.16 * size);
    ctx.quadraticCurveTo((-wTop - 0.16) * size, 0.28 * size, -0.28 * size, isWarm ? 0.26 * size : 0.50 * size);
    ctx.moveTo(wTop * size, 0.16 * size);
    ctx.quadraticCurveTo((wTop + 0.16) * size, 0.28 * size, 0.28 * size, isWarm ? 0.24 * size : 0.48 * size);
    ctx.stroke();

    // Scarf on cold outfits
    if (cold) {
      ctx.beginPath(); ctx.rect(-0.20 * size, -0.02 * size, 0.40 * size, 0.10 * size);
      fillShape(outfit === 'parka' ? '#F2EDE4' : '#D94E3E');
    }

    // Head
    const nod = isDoze ? 0.05 : 0;
    drawBall(0, -0.16 + nod, 0.25, '#F4D9BC', skin);

    // Eyes + smile
    ctx.strokeStyle = theme.mono ? '#FFFFFF' : '#141820';
    ctx.lineWidth = size * 0.026;
    ctx.lineCap = 'round';
    for (const ex of [-0.10, 0.10]) {
      ctx.beginPath();
      if (isDoze) {
        ctx.arc(ex * size, (-0.20 + nod) * size, 0.048 * size, 0.1 * Math.PI, 0.9 * Math.PI);
      } else {
        ctx.arc(ex * size, (-0.20 + nod) * size, 0.048 * size, 1.15 * Math.PI, 1.85 * Math.PI);
      }
      ctx.stroke();
    }
    ctx.beginPath();
    ctx.arc(0, (-0.12 + nod) * size, 0.068 * size, 0.15 * Math.PI, 0.85 * Math.PI);
    ctx.stroke();

    // Hat per outfit
    if (outfit === 'melting') {
      ctx.beginPath(); ctx.ellipse(0, -0.44 * size, 0.46 * size, 0.14 * size, -0.1, 0, Math.PI * 2); fillShape('#E7C97A');
      ctx.beginPath(); ctx.arc(0, -0.42 * size, 0.24 * size, Math.PI, 2 * Math.PI); ctx.closePath(); fillShape('#D4B465');
    } else if (outfit === 'parka') {
      ctx.beginPath(); ctx.arc(0, -0.34 * size, 0.25 * size, Math.PI, 2 * Math.PI); ctx.closePath(); fillShape('#6B4A33');
      ctx.beginPath(); ctx.roundRect(-0.27 * size, -0.41 * size, 0.54 * size, 0.09 * size, 0.04 * size); fillShape('#E8DCC6');
    } else if (outfit === 'bundled') {
      ctx.beginPath(); ctx.arc(0, -0.35 * size, 0.23 * size, Math.PI, 2 * Math.PI); ctx.closePath(); fillShape('#3B74BF');
      ctx.beginPath(); ctx.arc(0, -0.60 * size, 0.07 * size, 0, Math.PI * 2); fillShape('#FFFFFF');
    } else if (outfit === 'summer') {
      ctx.beginPath(); ctx.arc(0, -0.36 * size, 0.22 * size, Math.PI, 2 * Math.PI); ctx.closePath(); fillShape('#E8553E');
      ctx.beginPath(); ctx.ellipse(0.14 * size, -0.38 * size, 0.20 * size, 0.045 * size, 0, 0, Math.PI * 2); fillShape('#E8553E');
    } else {
      ctx.beginPath(); ctx.ellipse(0, -0.40 * size, 0.24 * size, 0.11 * size, 0, Math.PI, 2 * Math.PI); ctx.closePath(); fillShape('#A8946A');
      ctx.beginPath(); ctx.rect(-0.24 * size, -0.42 * size, 0.48 * size, 0.05 * size); fillShape('#A8946A');
    }
  }

  // Warm cup micro-prop
  if (isWarm) {
    ctx.beginPath();
    ctx.roundRect(-0.09 * size, 0.16 * size, 0.18 * size, 0.16 * size, 0.03 * size);
    fillShape('#F4EFE6');
    if (!theme.mono) {
      ctx.strokeStyle = 'rgba(255,255,255,0.65)';
      ctx.lineWidth = size * 0.02;
      for (const sx of [-0.04, 0.04]) {
        ctx.beginPath();
        ctx.moveTo(sx * size, 0.13 * size);
        ctx.quadraticCurveTo((sx + 0.04 * Math.sin(t * 4)) * size, 0.04 * size, sx * size, -0.04 * size);
        ctx.stroke();
      }
    }
  }

  // Umbrella prop
  if (umbrella) {
    const cx = 0.20, base = -0.80, r = 0.58;
    ctx.strokeStyle = theme.mono ? '#FFFFFF' : (theme.isDark ? '#C8D1DC' : '#2A303B');
    ctx.lineWidth = size * 0.035;
    ctx.beginPath(); ctx.moveTo(cx * size, (base - r) * size); ctx.lineTo(cx * size, 0.16 * size); ctx.stroke();
    ctx.beginPath();
    ctx.arc(cx * size, base * size, r * size, Math.PI, 2 * Math.PI);
    ctx.closePath();
    fillShape('#3D6FB6');
  }

  // Floating legacy label ONLY in legacy mode
  if (pass === 'legacy' && state.surface !== 'compact') {
    const text = meta.temp === null ? '--°' : `${meta.temp}°`;
    ctx.fillStyle = theme.mono ? '#FFFFFF' : (theme.isDark ? '#AAB6C8' : '#5E6673');
    ctx.font = `600 ${Math.round(size * 0.26)}px ui-monospace, -apple-system, monospace`;
    ctx.textAlign = 'center';
    ctx.fillText(text, 0, 0.94 * size);
  }

  ctx.restore();
}

function renderFullScene(ctx, C, R, state) {
  const mono = state.surface === 'mono';
  const compact = state.surface === 'compact';
  const fused = state.compare === 'fused';
  const theme = makeTheme(state.sunAlt, mono);
  const meta = OUTFIT_META[state.outfit];

  drawDialBackdrop(ctx, C, R, theme, state);

  const anchorFrac = fused ? (compact ? 0.34 : 0.38) : (compact ? 0.40 : 0.47);
  const keeperSize = R * (compact ? 0.30 : 0.175);
  const anchor = polarPt(C, R, anchorFrac, state.hourDeg);
  const swingRad = (mono || !fused) ? 0 : state.swingRad;

  if (fused) {
    // TRUE PHYSICAL WATCH STACK: Hour blade -> Carriage rear -> Keeper body -> Carriage front + plaque -> sitSwing over-lip legs
    drawHandBlade(ctx, C, R, 'hour', state.hourDeg, state.style, theme, meta, true, compact);
    drawCarriageRear(ctx, anchor, keeperSize, state.hourDeg, swingRad, state.variant, state.style, theme, meta, compact);
    drawKeeperAssembly(ctx, anchor, keeperSize, swingRad, state, theme, meta, 'body');
    drawCarriageFront(ctx, anchor, keeperSize, swingRad, state.variant, state.style, theme, meta, compact);
    drawKeeperAssembly(ctx, anchor, keeperSize, swingRad, state, theme, meta, 'overLip');

    // Minute hand sweeps ABOVE the Hour Hand + Keeper assembly!
    drawHandBlade(ctx, C, R, 'minute', state.minuteDeg, state.style, theme, meta, true, compact);
  } else {
    // LEGACY DETACHED STACK: Hour -> Minute -> Keeper pasted on top!
    drawHandBlade(ctx, C, R, 'hour', state.hourDeg, state.style, theme, meta, false, compact);
    drawHandBlade(ctx, C, R, 'minute', state.minuteDeg, state.style, theme, meta, false, compact);
    drawKeeperAssembly(ctx, anchor, keeperSize, 0, state, theme, meta, 'legacy');
  }

  // Center pinion cap
  const cap = R * 0.042;
  ctx.fillStyle = mono ? '#FFFFFF' : (theme.isDark ? '#CBD4E0' : '#2E3A4D');
  ctx.beginPath(); ctx.arc(C.x, C.y, cap, 0, Math.PI * 2); ctx.fill();
  ctx.fillStyle = mono ? '#000000' : meta.band;
  ctx.beginPath(); ctx.arc(C.x, C.y, cap * 0.45, 0, Math.PI * 2); ctx.fill();

  return { anchor, keeperSize };
}
