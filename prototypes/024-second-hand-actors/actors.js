// PROTOTYPE 024 · All 13 Second-Hand Actors across 3 rendering variants (A Illustrated, B Engraved, C Lume)

const ACTORS = [
  { id: 'mouse',      en: 'Field Mouse',         zh: '小田鼠',       arch: 'Rim Runner',      orient: 'rim',     rare: false, rSpan: [0.80, 0.89] },
  { id: 'wind',       en: 'Puffing Wind Cloud',  zh: '鼓腮风精灵',   arch: 'Elemental Force', orient: 'upright', rare: false, rSpan: [0.59, 0.78] },
  { id: 'firefly',    en: 'Lantern Firefly',     zh: '提灯萤火虫',   arch: 'Front Tower',     orient: 'tangent', rare: false, rSpan: [0.73, 0.84] },
  { id: 'ants',       en: 'Ant Relay Crew',      zh: '搬针小蚁队',   arch: 'Tiny Crew',       orient: 'rim',     rare: false, rSpan: [0.82, 0.89] },
  { id: 'paperBoat',  en: 'Origami Paper Boat',  zh: '折纸小帆船',   arch: 'Track Glider',    orient: 'tangent', rare: false, rSpan: [0.71, 0.83] },
  { id: 'paperPlane', en: 'Paper Airplane',      zh: '纸飞机领航员', arch: 'Front Tower',     orient: 'tangent', rare: false, rSpan: [0.74, 0.85] },
  { id: 'scarab',     en: 'Star-Rolling Scarab', zh: '滚星圣甲虫',   arch: 'Rim Runner',      orient: 'rim',     rare: false, rSpan: [0.81, 0.89] },
  { id: 'acrobat',    en: 'Tightrope Acrobat',   zh: '走钢丝杂技人', arch: 'Hand Rider',      orient: 'upright', rare: false, rSpan: [0.60, 0.79] },
  { id: 'miniTrain',  en: 'Clockwork Mini Train',zh: '发条小火车',   arch: 'Track Glider',    orient: 'rim',     rare: false, rSpan: [0.81, 0.89] },
  { id: 'koi',        en: 'Pond Koi',            zh: '游园锦鲤',     arch: 'Track Glider',    orient: 'tangent', rare: false, rSpan: [0.72, 0.83] },
  { id: 'ghost',      en: 'Shy Little Ghost',    zh: '害羞小幽灵',   arch: 'Elemental Force', orient: 'upright', rare: true,  rSpan: [0.66, 0.80] },
  { id: 'comet',      en: 'Mini Comet',          zh: '微型小彗星',   arch: 'Elemental Force', orient: 'tangent', rare: true,  rSpan: [0.75, 0.85] },
  { id: 'jadeRabbit', en: 'Jade Rabbit',         zh: '月宫玉兔',     arch: 'Rim Runner',      orient: 'rim',     rare: true,  rSpan: [0.80, 0.89] },
];

// Variant paint helper:
//   A = Illustrated (full-color fills + light rim stroke on dark plates)
//   B = Engraved    (crisp dial-ink monoline + one accent fill)
//   C = Lume        (single-tone blued steel by day, glowing BGW9 lume by night)
function stylePaint(ctx, th, variant, fillCol, accentCol, lw) {
  if (variant === 'C') {
    const mono = th.isDark ? LUME : '#1E395B';
    if (th.isDark) { ctx.shadowColor = 'rgba(213,243,255,0.65)'; ctx.shadowBlur = lw * 4; }
    ctx.fillStyle = mono;
    ctx.strokeStyle = mono;
    ctx.lineWidth = lw;
    return { fill: true, stroke: false, accent: mono, detail: th.isDark ? '#0B101D' : '#F6F1E8' };
  }
  if (variant === 'B') {
    ctx.fillStyle = accentCol || 'transparent';
    ctx.strokeStyle = th.ink;
    ctx.lineWidth = lw * 1.15;
    return { fill: false, stroke: true, accent: accentCol || GOLD, detail: th.ink };
  }
  ctx.fillStyle = fillCol;
  // Light figures on a pale day plate need a crisp darker edge; dark figures on obsidian need a light rim.
  ctx.strokeStyle = th.isDark ? 'rgba(218,228,244,0.68)' : 'rgba(31,36,45,0.42)';
  ctx.lineWidth = lw;
  return { fill: true, stroke: true, accent: accentCol || GOLD, detail: '#141820' };
}

function paintShape(ctx, p, isAccent = false) {
  if (isAccent) {
    ctx.fillStyle = p.accent;
    ctx.fill();
    if (p.stroke) ctx.stroke();
    return;
  }
  if (p.fill) ctx.fill();
  if (p.stroke) ctx.stroke();
}

function actorUnit(R) { return R * (R < 330 ? 0.095 : 0.075); }

function drawActor(ctx, C, R, th, variant, actorId, deg, s, t, react, wx, alpha = 1) {
  if (alpha <= 0.01) return;
  const u = actorUnit(R);
  const lw = Math.max(0.9, u * 0.045);
  ctx.save();
  ctx.globalAlpha *= alpha;
  ctx.lineCap = 'round';
  ctx.lineJoin = 'round';

  // Helper to enter rim-grounded local frame (feet toward inner rim at r, facing clockwise +x)
  const enterRim = (r, lagDeg, bounce = 0) => {
    ctx.translate(C.x, C.y);
    ctx.rotate((deg - lagDeg) * Math.PI / 180);
    ctx.translate(0, -r * R);
    ctx.scale(1, -1); // +y is toward rim (feet), -y is toward center (head)
    ctx.translate(0, -bounce * u);
  };
  // Helper to enter tangent-aligned frame at radius r, leadDeg ahead of hand
  const enterTangent = (r, leadDeg, tilt = 0) => {
    ctx.translate(C.x, C.y);
    ctx.rotate((deg + leadDeg) * Math.PI / 180);
    ctx.translate(0, -r * R);
    ctx.rotate(tilt);
  };

  const phase = s * 4 * Math.PI;
  const flinch = react && react.flinch ? Math.sin(react.flinch * Math.PI) : 0;

  switch (actorId) {
    case 'mouse': {
      const behind = (0.8 * u / (0.865 * R)) * 180 / Math.PI;
      enterRim(0.865, behind, 0.04 * Math.abs(Math.sin(phase)) + (react?.hop || 0) * 0.25);
      ctx.rotate(0.10 - flinch * 0.12);
      const fur = th.isDark ? '#B7AEA6' : '#8F8178';
      const p = stylePaint(ctx, th, variant, fur, '#E89AA6', lw);
      // Tail
      ctx.beginPath();
      ctx.moveTo(-0.48 * u, 0.05 * u);
      ctx.bezierCurveTo(-0.75 * u, 0.25 * u, -0.85 * u, -0.35 * u, -1.05 * u, (-0.25 + 0.12 * Math.sin(phase * 0.5)) * u);
      ctx.strokeStyle = variant === 'C' ? p.accent : '#E89AA6'; ctx.lineWidth = Math.max(1, u * 0.06); ctx.stroke();
      // Back legs
      ctx.strokeStyle = variant === 'A' ? fur : p.detail; ctx.lineWidth = Math.max(1, u * 0.07);
      for (let k = 0; k < 2; k++) {
        const a = phase + k * Math.PI;
        ctx.beginPath(); ctx.moveTo(-0.22 * u, 0.15 * u);
        ctx.lineTo((-0.22 + 0.17 * Math.sin(a)) * u, (0.42 - 0.07 * Math.max(0, Math.cos(a))) * u); ctx.stroke();
      }
      // Body + head + ear
      stylePaint(ctx, th, variant, fur, '#E89AA6', lw);
      ctx.beginPath(); ctx.ellipse(0, 0, 0.5 * u, 0.32 * u, 0, 0, Math.PI * 2); paintShape(ctx, p);
      ctx.beginPath(); ctx.ellipse(0.46 * u, -0.08 * u, 0.25 * u, 0.22 * u, 0, 0, Math.PI * 2); paintShape(ctx, p);
      ctx.beginPath(); ctx.ellipse(0.32 * u, -0.31 * u, 0.14 * u, 0.14 * u, 0, 0, Math.PI * 2); paintShape(ctx, p);
      ctx.beginPath(); ctx.arc(0.76 * u, -0.03 * u, 0.05 * u, 0, Math.PI * 2); paintShape(ctx, p, true);
      // Eye (wide if scared or flinching)
      const scared = react?.scared || flinch > 0.2;
      ctx.fillStyle = scared ? '#fff' : p.detail;
      ctx.beginPath(); ctx.arc(0.54 * u, -0.14 * u, (scared ? 0.08 : 0.045) * u, 0, Math.PI * 2); ctx.fill();
      if (scared) {
        ctx.fillStyle = '#141820'; ctx.beginPath(); ctx.arc(0.57 * u, -0.14 * u, 0.035 * u, 0, Math.PI * 2); ctx.fill();
        ctx.fillStyle = '#6FB2F0'; ctx.beginPath(); ctx.arc(0.42 * u, -0.44 * u, 0.055 * u, 0, Math.PI * 2); ctx.fill();
      }
      // Front paws on hand
      ctx.strokeStyle = variant === 'A' ? fur : p.detail; ctx.lineWidth = Math.max(1, u * 0.07);
      for (const y of [0.02, 0.10]) {
        ctx.beginPath(); ctx.moveTo(0.30 * u, 0.08 * u); ctx.lineTo(0.80 * u, y * u); ctx.stroke();
      }
      break;
    }

    case 'wind': {
      const target = polar(C, R, 0.72, deg);
      const cloud = polar(C, R, 0.65, deg - 24);
      const dx = target.x - cloud.x, dy = target.y - cloud.y, len = Math.max(1, Math.hypot(dx, dy));
      const ux = dx / len, uy = dy / len, nx = -uy, ny = ux;
      const w = u * 1.35;
      const p = stylePaint(ctx, th, variant, th.isDark ? '#C9D3E3' : '#FFFFFF', '#D98B3A', lw);
      // Dashed gusts
      ctx.save();
      ctx.setLineDash([w * 0.26, w * 0.16]);
      ctx.lineDashOffset = -t * w * 2.4;
      ctx.strokeStyle = variant === 'C' ? p.accent : (th.isDark ? 'rgba(220,230,245,0.65)' : 'rgba(130,160,198,0.75)');
      ctx.lineWidth = Math.max(1.1, w * 0.045);
      for (let k = -1; k <= 1; k++) {
        const off = k * w * 0.18;
        ctx.beginPath();
        ctx.moveTo(cloud.x + ux * w * 0.45 + nx * off * 0.4, cloud.y + uy * w * 0.45 + ny * off * 0.4);
        ctx.quadraticCurveTo((cloud.x + target.x) / 2 + nx * (off + w * 0.16 * Math.sin(t * 2 + k)),
                             (cloud.y + target.y) / 2 + ny * (off + w * 0.16 * Math.sin(t * 2 + k)),
                             target.x + nx * off, target.y + ny * off);
        ctx.stroke();
      }
      ctx.restore();
      // Leaves unless rain/snow
      if (wx !== 'rain' && wx !== 'snow') {
        for (let k = 0; k < 3; k++) {
          const lp = polar(C, R, 0.62 + 0.06 * k, deg + 5 + k * 5 + 3 * Math.sin(t * 1.5 + k));
          ctx.save(); ctx.translate(lp.x, lp.y); ctx.rotate(t * 2.5 + k);
          ctx.beginPath(); ctx.ellipse(0, 0, w * 0.13, w * 0.06, 0, 0, Math.PI * 2);
          paintShape(ctx, p, true);
          ctx.restore();
        }
      }
      // Cloud body (upright)
      const br = 1 + 0.05 * Math.sin(t * 3);
      ctx.beginPath();
      for (const [cx, cy, cr] of [[-0.4, 0.08, 0.36], [0, -0.14, 0.48], [0.4, 0.05, 0.38], [0.1, 0.24, 0.35], [-0.22, 0.25, 0.33]]) {
        ctx.moveTo(cloud.x + (cx + cr * br) * w, cloud.y + cy * w);
        ctx.arc(cloud.x + cx * w, cloud.y + cy * w, cr * br * w, 0, Math.PI * 2);
      }
      paintShape(ctx, p);
      // Puffed cheek & eyes
      ctx.fillStyle = p.detail;
      ctx.beginPath(); ctx.arc(cloud.x + ux * w * 0.36, cloud.y + uy * w * 0.36 + w * 0.04, w * 0.06, 0, Math.PI * 2); ctx.fill();
      if (variant === 'A') {
        ctx.fillStyle = 'rgba(242,163,168,0.8)';
        ctx.beginPath(); ctx.arc(cloud.x + w * 0.12, cloud.y + w * 0.06, w * 0.09 * br, 0, Math.PI * 2); ctx.fill();
      }
      break;
    }

    case 'firefly': {
      // Glowing silk tow line from hand tip (0.78R) to firefly 9° ahead
      const aPos = polar(C, R, 0.78, deg), bPos = polar(C, R, 0.79, deg + 9);
      const glow = '#F6D365';
      const p = stylePaint(ctx, th, variant, th.isDark ? '#3B4252' : '#2C3440', glow, lw);
      ctx.save();
      ctx.strokeStyle = variant === 'C' ? p.accent : 'rgba(246,211,101,0.72)';
      ctx.lineWidth = Math.max(0.9, u * 0.04);
      ctx.beginPath(); ctx.moveTo(aPos.x, aPos.y);
      ctx.quadraticCurveTo((aPos.x + bPos.x) / 2, (aPos.y + bPos.y) / 2 - u * 0.15 * Math.sin(t * 5), bPos.x, bPos.y);
      ctx.stroke();
      ctx.restore();
      enterTangent(0.79, 9, 0.08 * Math.sin(t * 6));
      const pulse = 0.75 + 0.25 * Math.sin(t * 7);
      if (variant !== 'B') {
        const lg = ctx.createRadialGradient(-0.34 * u, 0.04 * u, 0, -0.34 * u, 0.04 * u, 0.45 * u);
        lg.addColorStop(0, `rgba(255,228,125,${0.85 * pulse})`);
        lg.addColorStop(1, 'rgba(255,228,125,0)');
        ctx.fillStyle = lg;
        ctx.beginPath(); ctx.arc(-0.34 * u, 0.04 * u, 0.45 * u, 0, Math.PI * 2); ctx.fill();
      }
      // Fluttering translucent wings
      const flap = Math.sin(t * 36) * 0.25;
      ctx.beginPath();
      ctx.ellipse(-0.02 * u, (-0.26 + flap * 0.3) * u, 0.28 * u, 0.12 * u, -0.5 + flap, 0, Math.PI * 2);
      ctx.ellipse(-0.02 * u, (0.26 - flap * 0.3) * u, 0.28 * u, 0.12 * u, 0.5 - flap, 0, Math.PI * 2);
      ctx.fillStyle = variant === 'C' ? p.accent : 'rgba(225,238,255,0.55)';
      if (variant !== 'B') ctx.fill();
      ctx.stroke();
      // Body & glowing lantern abdomen
      stylePaint(ctx, th, variant, th.isDark ? '#4B5568' : '#2C3440', glow, lw);
      ctx.beginPath(); ctx.ellipse(0.14 * u, 0, 0.22 * u, 0.11 * u, 0, 0, Math.PI * 2); paintShape(ctx, p);
      ctx.beginPath(); ctx.arc(0.36 * u, 0, 0.10 * u, 0, Math.PI * 2); paintShape(ctx, p);
      ctx.beginPath(); ctx.ellipse(-0.24 * u, 0.02 * u, 0.20 * u, 0.13 * u, 0, 0, Math.PI * 2); paintShape(ctx, p, true);
      break;
    }

    case 'ants': {
      // 3 tiny ants marching in formation along 0.86R carrying the shaft
      const col = th.isDark ? '#8C624A' : '#3B2820';
      const p = stylePaint(ctx, th, variant, col, '#C84B31', lw * 0.85);
      for (let k = 0; k < 3; k++) {
        ctx.save();
        const lag = (k - 1) * 3.6 + 1.5;
        enterRim(0.862, lag, 0.025 * Math.abs(Math.sin(phase * 1.4 + k)));
        const aU = u * 0.52;
        ctx.strokeStyle = variant === 'A' ? (th.isDark ? '#D0B8A8' : col) : p.detail;
        ctx.lineWidth = Math.max(0.8, aU * 0.09);
        for (let leg = -1; leg <= 1; leg++) {
          const swing = Math.sin(phase * 1.6 + k + leg) * 0.16 * aU;
          ctx.beginPath(); ctx.moveTo(leg * 0.22 * aU, 0.08 * aU); ctx.lineTo(leg * 0.26 * aU + swing, 0.42 * aU); ctx.stroke();
        }
        // Raised arms holding hand shaft when closest
        ctx.beginPath(); ctx.moveTo(0.18 * aU, -0.06 * aU); ctx.lineTo(0.28 * aU, -0.34 * aU); ctx.stroke();
        // 3 ant segments
        stylePaint(ctx, th, variant, col, '#C84B31', lw * 0.8);
        ctx.beginPath(); ctx.ellipse(-0.34 * aU, 0.04 * aU, 0.24 * aU, 0.16 * aU, 0, 0, Math.PI * 2); paintShape(ctx, p);
        ctx.beginPath(); ctx.ellipse(0, 0, 0.16 * aU, 0.11 * aU, 0, 0, Math.PI * 2); paintShape(ctx, p, k === 1 && variant === 'B');
        ctx.beginPath(); ctx.ellipse(0.28 * aU, -0.05 * aU, 0.16 * aU, 0.13 * aU, 0, 0, Math.PI * 2); paintShape(ctx, p);
        ctx.restore();
      }
      break;
    }

    case 'paperBoat': {
      const bob = Math.sin(t * 4.5) * 0.05 + (react?.ripple ? Math.sin(t * 14) * 0.08 : 0);
      enterTangent(0.765, 3.8, bob);
      const p = stylePaint(ctx, th, variant, '#F5F2EB', COBALT, lw);
      // Wake ripples trailing behind (-x)
      ctx.save();
      ctx.strokeStyle = variant === 'C' ? p.accent : (th.isDark ? 'rgba(130,185,245,0.55)' : 'rgba(74,143,231,0.55)');
      ctx.lineWidth = Math.max(0.8, u * 0.04);
      for (let k = 0; k < 2; k++) {
        const off = -0.68 * u - k * 0.30 * u;
        ctx.beginPath();
        ctx.moveTo(off, -0.18 * u - k * 0.07 * u);
        ctx.quadraticCurveTo(off - 0.18 * u, 0, off, 0.18 * u + k * 0.07 * u);
        ctx.stroke();
      }
      ctx.restore();
      // Folded hull & origami sail
      stylePaint(ctx, th, variant, '#F5F2EB', COBALT, lw);
      ctx.beginPath();
      ctx.moveTo(-0.56 * u, 0.02 * u); ctx.lineTo(0.62 * u, 0.02 * u);
      ctx.lineTo(0.38 * u, 0.32 * u); ctx.lineTo(-0.38 * u, 0.32 * u); ctx.closePath();
      paintShape(ctx, p);
      ctx.beginPath();
      ctx.moveTo(-0.28 * u, 0.02 * u); ctx.lineTo(0.04 * u, -0.52 * u); ctx.lineTo(0.30 * u, 0.02 * u); ctx.closePath();
      paintShape(ctx, p);
      // Blue waterline stripe / fold accent
      ctx.beginPath();
      ctx.moveTo(-0.42 * u, 0.18 * u); ctx.lineTo(0.44 * u, 0.18 * u);
      ctx.lineTo(0.38 * u, 0.30 * u); ctx.lineTo(-0.38 * u, 0.30 * u); ctx.closePath();
      paintShape(ctx, p, true);
      break;
    }

    case 'paperPlane': {
      // Dashed slipstream from hand tip to plane 10° ahead
      const aPos = polar(C, R, 0.79, deg), bPos = polar(C, R, 0.795, deg + 10);
      const p = stylePaint(ctx, th, variant, '#F7F4EC', VERMILION, lw);
      ctx.save();
      ctx.setLineDash([u * 0.18, u * 0.16]);
      ctx.lineDashOffset = -t * u * 1.8;
      ctx.strokeStyle = variant === 'C' ? p.accent : (th.isDark ? 'rgba(220,232,248,0.52)' : 'rgba(94,108,128,0.55)');
      ctx.lineWidth = Math.max(0.9, u * 0.038);
      ctx.beginPath(); ctx.moveTo(aPos.x, aPos.y); ctx.lineTo(bPos.x, bPos.y); ctx.stroke();
      ctx.restore();
      const bank = Math.sin(t * 3.2) * 0.10 + (react?.wiggle ? Math.sin(t * 16) * 0.16 : 0);
      enterTangent(0.795, 10, bank);
      stylePaint(ctx, th, variant, '#F7F4EC', VERMILION, lw);
      ctx.beginPath();
      ctx.moveTo(0.68 * u, 0); ctx.lineTo(-0.52 * u, -0.36 * u); ctx.lineTo(-0.28 * u, 0); ctx.lineTo(-0.52 * u, 0.34 * u); ctx.closePath();
      paintShape(ctx, p);
      // Center fold shade
      ctx.beginPath();
      ctx.moveTo(0.68 * u, 0); ctx.lineTo(-0.28 * u, 0); ctx.lineTo(-0.46 * u, 0.16 * u); ctx.closePath();
      paintShape(ctx, p, true);
      break;
    }

    case 'scarab': {
      const behind = (0.95 * u / (0.855 * R)) * 180 / Math.PI;
      enterRim(0.855, behind, 0.02 * Math.abs(Math.sin(phase)));
      const p = stylePaint(ctx, th, variant, '#2A3B66', GOLD, lw);
      // Glowing golden star orb pressed right against the second hand (+x)
      if (variant !== 'B') {
        const og = ctx.createRadialGradient(0.56 * u, 0.05 * u, 0, 0.56 * u, 0.05 * u, 0.42 * u);
        og.addColorStop(0, 'rgba(246,210,115,0.65)'); og.addColorStop(1, 'rgba(246,210,115,0)');
        ctx.fillStyle = og; ctx.beginPath(); ctx.arc(0.56 * u, 0.05 * u, 0.42 * u, 0, Math.PI * 2); ctx.fill();
      }
      ctx.beginPath(); ctx.arc(0.56 * u, 0.05 * u, 0.27 * u, 0, Math.PI * 2); paintShape(ctx, p, true);
      // Beetle walking backward (head at -x, hind legs pushing orb at +x)
      ctx.strokeStyle = variant === 'A' ? (th.isDark ? '#A5B8E6' : '#1E2A4A') : p.detail;
      ctx.lineWidth = Math.max(1, u * 0.06);
      const kick = Math.sin(phase * (react?.kick ? 2.2 : 1.1));
      ctx.beginPath();
      ctx.moveTo(0.18 * u, 0.04 * u); ctx.lineTo(0.36 * u, (-0.06 + 0.08 * kick) * u);
      ctx.moveTo(0.16 * u, 0.14 * u); ctx.lineTo(0.36 * u, (0.20 - 0.08 * kick) * u);
      ctx.moveTo(-0.22 * u, 0.12 * u); ctx.lineTo((-0.34 + 0.08 * kick) * u, 0.38 * u);
      ctx.stroke();
      stylePaint(ctx, th, variant, '#2A3B66', GOLD, lw);
      ctx.beginPath(); ctx.ellipse(-0.08 * u, 0.04 * u, 0.34 * u, 0.23 * u, -0.15, 0, Math.PI * 2); paintShape(ctx, p);
      ctx.beginPath(); ctx.arc(-0.42 * u, 0.12 * u, 0.13 * u, 0, Math.PI * 2); paintShape(ctx, p);
      break;
    }

    case 'acrobat': {
      // Gravity-upright automaton balancing atop the second hand at 0.69R
      const pt = polar(C, R, 0.69, deg);
      ctx.translate(pt.x, pt.y);
      const wobble = Math.sin(t * 3.4) * 0.10 + (react?.wobble ? Math.sin(t * 15) * 0.22 : 0) + flinch * 0.15;
      ctx.rotate(wobble);
      const bodyCol = th.isDark ? '#D5DDE8' : '#252D3A';
      const p = stylePaint(ctx, th, variant, bodyCol, GOLD, lw);
      // Long flexing balance pole
      ctx.strokeStyle = variant === 'C' ? p.accent : GOLD;
      ctx.lineWidth = Math.max(1.1, u * 0.055);
      ctx.beginPath();
      ctx.moveTo(-0.92 * u, -0.34 * u + wobble * 0.4 * u);
      ctx.quadraticCurveTo(0, -0.44 * u, 0.92 * u, -0.34 * u - wobble * 0.4 * u);
      ctx.stroke();
      // Legs planted on hand
      ctx.strokeStyle = variant === 'A' ? bodyCol : p.detail; ctx.lineWidth = Math.max(1.1, u * 0.075);
      ctx.beginPath();
      ctx.moveTo(-0.07 * u, -0.22 * u); ctx.lineTo(-0.09 * u, 0.02 * u);
      ctx.moveTo(0.07 * u, -0.22 * u); ctx.lineTo(0.11 * u, 0.02 * u);
      ctx.stroke();
      // Torso, head, miniature top hat
      stylePaint(ctx, th, variant, bodyCol, GOLD, lw);
      ctx.beginPath(); ctx.roundRect(-0.14 * u, -0.54 * u, 0.28 * u, 0.34 * u, 0.08 * u); paintShape(ctx, p);
      ctx.beginPath(); ctx.arc(0, -0.68 * u, 0.13 * u, 0, Math.PI * 2); paintShape(ctx, p);
      ctx.beginPath(); ctx.rect(-0.18 * u, -0.80 * u, 0.36 * u, 0.04 * u); ctx.rect(-0.11 * u, -0.99 * u, 0.22 * u, 0.20 * u); paintShape(ctx, p);
      ctx.beginPath(); ctx.rect(-0.11 * u, -0.84 * u, 0.22 * u, 0.05 * u); paintShape(ctx, p, true);
      break;
    }

    case 'miniTrain': {
      const behind = (0.72 * u / (0.855 * R)) * 180 / Math.PI;
      enterRim(0.855, behind, 0.015 * Math.abs(Math.sin(phase * 1.5)));
      const p = stylePaint(ctx, th, variant, '#2B4A70', '#D4A553', lw);
      // Rising fading white smoke puffs (-y is toward dial center)
      const puffs = react?.puff ? 4 : 3;
      for (let k = 0; k < puffs; k++) {
        const age = ((t * 1.4 + k / puffs) % 1);
        ctx.save();
        ctx.globalAlpha *= (1 - age) * 0.72;
        ctx.fillStyle = variant === 'C' ? p.accent : (th.isDark ? '#DCE6F5' : '#FFFFFF');
        ctx.strokeStyle = th.inkMuted;
        ctx.beginPath();
        ctx.arc((0.40 - age * 0.95) * u, (-0.42 - age * 0.55) * u, (0.07 + age * 0.14) * u, 0, Math.PI * 2);
        if (variant !== 'B') ctx.fill(); else ctx.stroke();
        ctx.restore();
      }
      // Tender carriage behind + locomotive ahead
      stylePaint(ctx, th, variant, '#2B4A70', '#D4A553', lw);
      ctx.beginPath(); ctx.roundRect(-1.10 * u, -0.18 * u, 0.52 * u, 0.42 * u, 0.06 * u); paintShape(ctx, p);
      ctx.beginPath(); ctx.roundRect(-0.46 * u, -0.26 * u, 0.36 * u, 0.50 * u, 0.05 * u); paintShape(ctx, p);
      ctx.beginPath(); ctx.roundRect(-0.12 * u, -0.14 * u, 0.68 * u, 0.38 * u, 0.06 * u); paintShape(ctx, p);
      ctx.beginPath(); ctx.rect(0.32 * u, -0.36 * u, 0.14 * u, 0.24 * u); paintShape(ctx, p, true);
      // Brass wheels
      for (const wxPos of [-0.96, -0.72, -0.32, 0.08, 0.38]) {
        ctx.beginPath(); ctx.arc(wxPos * u, 0.28 * u, 0.11 * u, 0, Math.PI * 2); paintShape(ctx, p, true);
      }
      break;
    }

    case 'koi': {
      const swish = Math.sin(t * (react?.fast ? 14 : 6.5));
      enterTangent(0.77, -3.5, swish * 0.06);
      const p = stylePaint(ctx, th, variant, '#F7F3EB', VERMILION, lw);
      // Subtle water ripple arc
      ctx.save();
      ctx.strokeStyle = variant === 'C' ? p.accent : (th.isDark ? 'rgba(196,161,90,0.42)' : 'rgba(74,143,231,0.38)');
      ctx.lineWidth = Math.max(0.8, u * 0.035);
      ctx.beginPath(); ctx.arc(-0.35 * u, 0, 0.55 * u, Math.PI * 0.72, Math.PI * 1.28); ctx.stroke();
      ctx.restore();
      // Flowing tail fin
      stylePaint(ctx, th, variant, '#F7F3EB', VERMILION, lw);
      ctx.beginPath();
      ctx.moveTo(-0.42 * u, 0);
      ctx.quadraticCurveTo(-0.78 * u, (-0.28 + swish * 0.18) * u, -0.96 * u, (-0.22 + swish * 0.22) * u);
      ctx.quadraticCurveTo(-0.72 * u, swish * 0.10 * u, -0.92 * u, (0.24 + swish * 0.22) * u);
      ctx.quadraticCurveTo(-0.70 * u, (0.20 + swish * 0.14) * u, -0.42 * u, 0);
      paintShape(ctx, p);
      // Pectoral fins + sinuous body
      ctx.beginPath();
      ctx.ellipse(0.08 * u, -0.24 * u, 0.20 * u, 0.09 * u, -0.45, 0, Math.PI * 2);
      ctx.ellipse(0.08 * u, 0.24 * u, 0.20 * u, 0.09 * u, 0.45, 0, Math.PI * 2);
      paintShape(ctx, p);
      ctx.beginPath();
      ctx.moveTo(0.56 * u, 0);
      ctx.bezierCurveTo(0.32 * u, -0.28 * u, -0.18 * u, -0.22 * u, -0.48 * u, swish * 0.08 * u);
      ctx.bezierCurveTo(-0.18 * u, 0.22 * u, 0.32 * u, 0.28 * u, 0.56 * u, 0);
      paintShape(ctx, p);
      // Vermilion koi markings
      ctx.beginPath(); ctx.ellipse(0.20 * u, -0.04 * u, 0.16 * u, 0.10 * u, 0.2, 0, Math.PI * 2); paintShape(ctx, p, true);
      ctx.beginPath(); ctx.ellipse(-0.14 * u, 0.05 * u, 0.12 * u, 0.08 * u, -0.2, 0, Math.PI * 2); paintShape(ctx, p, true);
      break;
    }

    case 'ghost': {
      const pt = polar(C, R, 0.73, deg - 6.5);
      ctx.translate(pt.x, pt.y + Math.sin(t * 3.8) * 0.08 * u);
      ctx.rotate(Math.sin(t * 2.1) * 0.10);
      ctx.globalAlpha *= variant === 'A' ? 0.86 : 0.92;
      const p = stylePaint(ctx, th, variant, '#F4F6FA', '#F2A3A8', lw);
      ctx.beginPath();
      ctx.arc(0, -0.16 * u, 0.34 * u, Math.PI, 0);
      ctx.lineTo(0.34 * u, 0.32 * u);
      ctx.quadraticCurveTo(0.22 * u, 0.18 * u, 0.11 * u, 0.32 * u);
      ctx.quadraticCurveTo(0, 0.18 * u, -0.11 * u, 0.32 * u);
      ctx.quadraticCurveTo(-0.22 * u, 0.18 * u, -0.34 * u, 0.32 * u);
      ctx.closePath();
      paintShape(ctx, p);
      // Shy eyes + rosy cheeks
      ctx.fillStyle = p.detail;
      const blink = flinch > 0.2 || react?.shy;
      for (const ex of [-0.11, 0.11]) {
        ctx.beginPath();
        if (blink) { ctx.rect((ex - 0.05) * u, -0.18 * u, 0.10 * u, 0.03 * u); }
        else { ctx.arc(ex * u, -0.18 * u, 0.048 * u, 0, Math.PI * 2); }
        ctx.fill();
      }
      if (variant === 'A') {
        ctx.fillStyle = 'rgba(242,163,168,0.65)';
        ctx.beginPath(); ctx.arc(-0.20 * u, -0.09 * u, 0.05 * u, 0, Math.PI * 2);
        ctx.arc(0.20 * u, -0.09 * u, 0.05 * u, 0, Math.PI * 2); ctx.fill();
      }
      break;
    }

    case 'comet': {
      // Golden stardust tail arc curving behind comet at 0.80R
      const p = stylePaint(ctx, th, variant, '#FCE394', GOLD, lw);
      ctx.save();
      ctx.strokeStyle = variant === 'C' ? p.accent : 'rgba(250,214,116,0.75)';
      ctx.lineWidth = Math.max(1.4, u * 0.09);
      const a1 = (deg - 10 - 90) * Math.PI / 180, a2 = (deg + 6 - 90) * Math.PI / 180;
      ctx.beginPath(); ctx.arc(C.x, C.y, R * 0.80, a1, a2); ctx.stroke();
      // 4 tiny trailing stardust motes
      for (let k = 0; k < 4; k++) {
        const mp = polar(C, R, 0.80 + (k % 2 ? 0.015 : -0.015), deg - 2 - k * 3.5);
        ctx.fillStyle = variant === 'C' ? p.accent : '#FFE8A3';
        ctx.beginPath(); ctx.arc(mp.x, mp.y, Math.max(1, u * (0.045 - k * 0.007)), 0, Math.PI * 2); ctx.fill();
      }
      ctx.restore();
      enterTangent(0.80, 6, 0);
      if (variant !== 'B') {
        const cg = ctx.createRadialGradient(0, 0, 0, 0, 0, 0.52 * u);
        cg.addColorStop(0, 'rgba(255,236,168,0.9)'); cg.addColorStop(1, 'rgba(255,236,168,0)');
        ctx.fillStyle = cg; ctx.beginPath(); ctx.arc(0, 0, 0.52 * u, 0, Math.PI * 2); ctx.fill();
      }
      // 4-point crisp star nucleus
      ctx.beginPath();
      for (let k = 0; k < 8; k++) {
        const a = k * Math.PI / 4, rr = (k % 2 === 0 ? 0.34 : 0.13) * u;
        k === 0 ? ctx.moveTo(Math.cos(a) * rr, Math.sin(a) * rr) : ctx.lineTo(Math.cos(a) * rr, Math.sin(a) * rr);
      }
      ctx.closePath();
      paintShape(ctx, p, true);
      break;
    }

    case 'jadeRabbit': {
      const bound = Math.abs(Math.sin(s * 2.2 * Math.PI));
      const behind = (0.85 * u / (0.855 * R)) * 180 / Math.PI;
      enterRim(0.855, behind, 0.22 * bound);
      ctx.rotate(-0.18 * Math.cos(s * 2.2 * Math.PI));
      const p = stylePaint(ctx, th, variant, '#F5F2EA', '#E8A5AE', lw);
      // Cotton tail + sleek body + head + long ears
      ctx.beginPath(); ctx.arc(-0.48 * u, -0.02 * u, 0.12 * u, 0, Math.PI * 2); paintShape(ctx, p);
      ctx.beginPath(); ctx.ellipse(-0.04 * u, 0.04 * u, 0.44 * u, 0.26 * u, -0.1, 0, Math.PI * 2); paintShape(ctx, p);
      ctx.beginPath(); ctx.arc(0.38 * u, -0.14 * u, 0.20 * u, 0, Math.PI * 2); paintShape(ctx, p);
      ctx.beginPath(); ctx.ellipse(0.24 * u, -0.50 * u, 0.08 * u, 0.26 * u, -0.25, 0, Math.PI * 2); paintShape(ctx, p);
      ctx.beginPath(); ctx.ellipse(0.36 * u, -0.48 * u, 0.08 * u, 0.24 * u, -0.08, 0, Math.PI * 2); paintShape(ctx, p);
      if (variant === 'A') {
        ctx.beginPath(); ctx.ellipse(0.24 * u, -0.50 * u, 0.04 * u, 0.16 * u, -0.25, 0, Math.PI * 2); paintShape(ctx, p, true);
      }
      ctx.fillStyle = variant === 'C' ? p.detail : '#C84B31';
      ctx.beginPath(); ctx.arc(0.45 * u, -0.17 * u, 0.038 * u, 0, Math.PI * 2); ctx.fill();
      // Extended front paws nudging hand
      ctx.strokeStyle = variant === 'A' ? '#F5F2EA' : p.detail; ctx.lineWidth = Math.max(1.1, u * 0.08);
      ctx.beginPath(); ctx.moveTo(0.32 * u, 0.05 * u); ctx.lineTo(0.76 * u, 0.02 * u); ctx.stroke();
      break;
    }
  }
  ctx.restore();
}
