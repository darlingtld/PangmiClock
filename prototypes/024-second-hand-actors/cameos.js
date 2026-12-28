// PROTOTYPE 024 · All 8 Rim Cameos (strictly 12s..50s window, max 1 active, max 4 elements)

const CAMEOS = [
  { id: 'auto',       en: 'Auto (~40% seeded)',      zh: '自动抽签 (~40%)' },
  { id: 'none',       en: 'None (quiet minute)',     zh: '无插曲 (留白)' },
  { id: 'cat',        en: 'Stalking Cat',            zh: '偷袭小猫' },
  { id: 'escort',     en: 'Dragonfly / Butterfly',   zh: '蜻蜓 / 彩蝶伴飞' },
  { id: 'nightSpark', en: 'Shooting Star / Fireflies', zh: '流星掠缘 / 流萤伴行' },
  { id: 'seasonal',   en: 'Seasonal Drift (4 pcs)',  zh: '季候飘絮 (节气)' },
  { id: 'crane',      en: 'Origami Crane',           zh: '纸鹤同行' },
  { id: 'hitchhiker', en: 'Baton Hitchhiker',        zh: '刻度小访客' },
  { id: 'ripple',     en: 'Raindrop Ripple',         zh: '微雨落珠' },
  { id: 'lantern',    en: 'Festival Sky Lantern',    zh: '佳节微灯' },
];

// Returns { cameoId, progress 0..1, opacity, react } or null outside 12s..50s
function evalCameo(cameoId, s, actorId) {
  if (!cameoId || cameoId === 'none') return null;
  const dur = cameoId === 'cat' ? 28 : cameoId === 'nightSpark' ? 14 : 20;
  const start = 14;
  if (s < start || s >= start + dur) return null;
  const p = (s - start) / dur;
  const opacity = Math.min(1, p / 0.14, (1 - p) / 0.16);
  const react = {};
  if (cameoId === 'cat' && p > 0.35 && p < 0.72) { react.scared = true; react.fast = true; }
  if (cameoId === 'hitchhiker' && p > 0.42 && p < 0.58) { react.hop = 1; react.puff = true; react.wobble = true; }
  if (cameoId === 'ripple' && p > 0.35 && p < 0.65) { react.ripple = true; react.fast = true; }
  if (cameoId === 'escort' || cameoId === 'crane') { react.wiggle = true; react.kick = true; }
  if (cameoId === 'lantern' || cameoId === 'nightSpark') { react.shy = p > 0.4 && p < 0.65; }
  return { cameoId, p, opacity, react };
}

function drawCameo(ctx, C, R, th, variant, ev, deg, s, t, opts) {
  if (!ev) return;
  const u = actorUnit(R);
  const lw = Math.max(0.9, u * 0.042);
  ctx.save();
  ctx.globalAlpha *= ev.opacity;
  ctx.lineCap = 'round'; ctx.lineJoin = 'round';

  switch (ev.cameoId) {
    case 'cat': {
      const cu = u * 1.65;
      const night = opts.alt < -3;
      const p = ev.p;
      // Keyframed gap (creep, stalk, pounce at 52%, retreat)
      const keys = [[0, 78], [0.18, 48], [0.45, 28], [0.52, 18], [0.62, 28], [0.82, 42], [1, 74]];
      let gap = 74;
      for (let i = 1; i < keys.length; i++) {
        if (p <= keys[i][0]) {
          const k = (p - keys[i - 1][0]) / (keys[i][0] - keys[i - 1][0]);
          gap = keys[i - 1][1] + (keys[i][1] - keys[i - 1][1]) * k * k * (3 - 2 * k);
          break;
        }
      }
      const leap = p > 0.45 && p < 0.60 ? Math.sin(Math.PI * (p - 0.45) / 0.15) : 0;
      const fur = night ? '#23232B' : '#E0954A';
      const st = stylePaint(ctx, th, variant, fur, night ? '#F2E14C' : '#8BC34A', lw);
      ctx.translate(C.x, C.y);
      ctx.rotate((deg - 10 - gap) * Math.PI / 180);
      ctx.translate(0, -0.865 * R);
      ctx.scale(1, -1);
      ctx.translate(0, 0.42 * u - 0.45 * cu - cu * (0.03 * Math.abs(Math.sin(s * 3 * Math.PI)) + 0.30 * leap));
      ctx.rotate(0.04 - 0.22 * leap);
      // Tail
      ctx.beginPath(); ctx.moveTo(-0.55 * cu, -0.05 * cu);
      ctx.bezierCurveTo(-0.85 * cu, 0.05 * cu, -1.08 * cu, -0.25 * cu, -0.98 * cu, -0.55 * cu);
      ctx.strokeStyle = variant === 'A' ? fur : st.detail; ctx.lineWidth = Math.max(1.4, cu * 0.10); ctx.stroke();
      // Body & head & ears
      stylePaint(ctx, th, variant, fur, night ? '#F2E14C' : '#8BC34A', lw);
      ctx.beginPath(); ctx.ellipse(0, 0.02 * cu, 0.58 * cu, 0.25 * cu, 0, 0, Math.PI * 2); paintShape(ctx, st);
      ctx.beginPath(); ctx.arc(0.62 * cu, -0.18 * cu, 0.24 * cu, 0, Math.PI * 2); paintShape(ctx, st);
      for (const ex of [0.46, 0.68]) {
        ctx.beginPath(); ctx.moveTo(ex * cu, -0.34 * cu); ctx.lineTo((ex + 0.06) * cu, -0.58 * cu); ctx.lineTo((ex + 0.16) * cu, -0.36 * cu); ctx.closePath();
        paintShape(ctx, st);
      }
      // Glowing eye
      ctx.beginPath(); ctx.arc(0.70 * cu, -0.21 * cu, (leap > 0.2 ? 0.08 : 0.06) * cu, 0, Math.PI * 2);
      paintShape(ctx, st, true);
      // Koi variant swat paw
      if (opts.actorId === 'koi' && p > 0.45 && p < 0.65) {
        ctx.strokeStyle = variant === 'A' ? fur : st.detail; ctx.lineWidth = cu * 0.09;
        ctx.beginPath(); ctx.moveTo(0.42 * cu, 0.12 * cu); ctx.lineTo(0.95 * cu, -0.15 * cu * Math.sin(t * 25)); ctx.stroke();
      }
      break;
    }

    case 'escort': {
      // Butterfly (spring/autumn) or Dragonfly (summer/winter warm)
      const isDragonfly = opts.season === 'summer';
      const arc = Math.sin(ev.p * Math.PI);
      const r = 0.89 - 0.14 * arc;
      const pt = polar(C, R, r, deg + 12 - 22 * ev.p);
      ctx.translate(pt.x, pt.y);
      ctx.rotate((deg - 10) * Math.PI / 180);
      const flap = Math.abs(Math.sin(t * (isDragonfly ? 34 : 16)));
      const st = stylePaint(ctx, th, variant, isDragonfly ? '#5BB7C5' : '#E39D46', isDragonfly ? '#5BB7C5' : '#E39D46', lw);
      if (isDragonfly) {
        ctx.beginPath(); ctx.ellipse(-0.08 * u, 0, 0.42 * u, 0.055 * u, 0, 0, Math.PI * 2); paintShape(ctx, st, true);
        for (const side of [-1, 1]) {
          ctx.beginPath(); ctx.ellipse(0.08 * u, side * 0.24 * u * (0.4 + 0.6 * flap), 0.11 * u, 0.28 * u * (0.4 + 0.6 * flap), side * 0.2, 0, Math.PI * 2);
          paintShape(ctx, st);
        }
      } else {
        for (const side of [-1, 1]) {
          ctx.beginPath();
          ctx.ellipse(0.08 * u, side * 0.22 * u * (0.3 + 0.7 * flap), 0.22 * u, 0.20 * u * (0.3 + 0.7 * flap), side * 0.25, 0, Math.PI * 2);
          paintShape(ctx, st, true);
        }
        ctx.beginPath(); ctx.ellipse(0, 0, 0.24 * u, 0.05 * u, 0, 0, Math.PI * 2); ctx.fillStyle = st.detail; ctx.fill();
      }
      break;
    }

    case 'nightSpark': {
      // Hairline shooting star + 3 companion fireflies (4 elements total)
      const st = stylePaint(ctx, th, variant, '#FFE496', GOLD, lw);
      const starDeg = deg + 36 - ev.p * 62;
      const head = polar(C, R, 0.87, starDeg), tail = polar(C, R, 0.87, starDeg + 14);
      ctx.strokeStyle = variant === 'C' ? st.accent : '#FFE496';
      ctx.lineWidth = Math.max(1.2, u * 0.05);
      ctx.beginPath(); ctx.moveTo(tail.x, tail.y); ctx.lineTo(head.x, head.y); ctx.stroke();
      ctx.beginPath(); ctx.arc(head.x, head.y, u * 0.07, 0, Math.PI * 2); paintShape(ctx, st, true);
      for (let k = 0; k < 3; k++) {
        const fp = polar(C, R, 0.76 + 0.05 * Math.sin(t * 2 + k * 2), deg - 6 + k * 7 + 4 * Math.sin(t * 3 + k));
        ctx.globalAlpha = ev.opacity * (0.45 + 0.55 * Math.abs(Math.sin(t * 4 + k)));
        ctx.beginPath(); ctx.arc(fp.x, fp.y, u * 0.055, 0, Math.PI * 2); paintShape(ctx, st, true);
      }
      break;
    }

    case 'seasonal': {
      // Exactly 4 vector seasonal pieces keyed to season/24 Solar Terms
      const pal = { spring: '#F2B5C4', summer: '#F4F6FA', autumn: '#D96B38', winter: '#CFE6FF' }[opts.season];
      const st = stylePaint(ctx, th, variant, pal, pal, lw);
      for (let k = 0; k < 4; k++) {
        const pt = polar(C, R, 0.66 + 0.055 * k + 0.02 * Math.sin(t * 2 + k), deg + 24 - ev.p * 42 + k * 6);
        ctx.save(); ctx.translate(pt.x, pt.y); ctx.rotate(t * 1.8 + k * 1.4);
        if (opts.season === 'winter') {
          ctx.strokeStyle = variant === 'C' ? st.accent : pal; ctx.lineWidth = Math.max(1, u * 0.04);
          for (let a = 0; a < 3; a++) {
            const ang = a * Math.PI / 3;
            ctx.beginPath(); ctx.moveTo(-0.14 * u * Math.cos(ang), -0.14 * u * Math.sin(ang));
            ctx.lineTo(0.14 * u * Math.cos(ang), 0.14 * u * Math.sin(ang)); ctx.stroke();
          }
        } else if (opts.season === 'summer') {
          // Dandelion puff
          ctx.strokeStyle = variant === 'C' ? st.accent : (th.isDark ? '#EAF0F8' : '#7A8696');
          ctx.beginPath(); ctx.moveTo(0, 0.14 * u); ctx.lineTo(0, -0.04 * u); ctx.stroke();
          ctx.beginPath(); ctx.arc(0, -0.08 * u, 0.10 * u, 0, Math.PI * 2); paintShape(ctx, st);
        } else {
          ctx.beginPath(); ctx.ellipse(0, 0, 0.15 * u, 0.08 * u, 0, 0, Math.PI * 2); paintShape(ctx, st, true);
        }
        ctx.restore();
      }
      break;
    }

    case 'crane': {
      const arc = Math.sin(ev.p * Math.PI);
      const pt = polar(C, R, 0.89 - 0.13 * arc, deg + 16 - 10 * ev.p);
      ctx.translate(pt.x, pt.y);
      ctx.rotate((deg + 5) * Math.PI / 180);
      const flap = Math.sin(t * 10) * 0.24;
      const st = stylePaint(ctx, th, variant, '#F8F5EE', VERMILION, lw);
      ctx.beginPath();
      ctx.moveTo(0.45 * u, -0.08 * u); ctx.lineTo(0.14 * u, 0.06 * u); ctx.lineTo(-0.42 * u, -0.18 * u);
      ctx.lineTo(-0.12 * u, 0.12 * u); ctx.closePath(); paintShape(ctx, st);
      ctx.beginPath();
      ctx.moveTo(0.10 * u, 0.02 * u); ctx.lineTo(-0.10 * u, (-0.42 + flap) * u); ctx.lineTo(-0.22 * u, 0.04 * u); ctx.closePath();
      paintShape(ctx, st);
      ctx.beginPath(); ctx.arc(0.32 * u, -0.04 * u, 0.04 * u, 0, Math.PI * 2); paintShape(ctx, st, true);
      break;
    }

    case 'hitchhiker': {
      // Miniature ladybug perched on the upcoming baton ahead of the second hand
      const batonDeg = Math.round((deg + (0.5 - ev.p) * 32) / 30) * 30;
      const pt = polar(C, R, 0.84, batonDeg);
      ctx.translate(pt.x, pt.y);
      ctx.rotate(batonDeg * Math.PI / 180);
      const st = stylePaint(ctx, th, variant, VERMILION, VERMILION, lw);
      ctx.beginPath(); ctx.arc(0, 0, 0.15 * u, 0, Math.PI * 2); paintShape(ctx, st, true);
      ctx.fillStyle = st.detail;
      ctx.beginPath(); ctx.arc(0, -0.14 * u, 0.07 * u, 0, Math.PI * 2); ctx.fill();
      for (const [dx, dy] of [[-0.05, 0], [0.06, -0.03], [0.02, 0.07]]) {
        ctx.beginPath(); ctx.arc(dx * u, dy * u, 0.025 * u, 0, Math.PI * 2); ctx.fill();
      }
      break;
    }

    case 'ripple': {
      // 2 delicate concentric water ripples blooming just ahead on 0.77R
      const pt = polar(C, R, 0.77, deg + 9 - ev.p * 12);
      const col = variant === 'C' ? (th.isDark ? LUME : '#1E395B') : COBALT;
      ctx.strokeStyle = col;
      ctx.lineWidth = Math.max(1, u * 0.04);
      for (let k = 0; k < 2; k++) {
        const ring = ((t * 0.9 + k * 0.5) % 1);
        ctx.globalAlpha = ev.opacity * (1 - ring) * 0.75;
        ctx.beginPath(); ctx.arc(pt.x, pt.y, (0.10 + ring * 0.42) * u, 0, Math.PI * 2); ctx.stroke();
      }
      break;
    }

    case 'lantern': {
      // Restrained miniature glowing festival sky lantern drifting smoothly along 0.85R
      const pt = polar(C, R, 0.85 - 0.04 * Math.sin(ev.p * Math.PI), deg + 18 - ev.p * 28);
      ctx.translate(pt.x, pt.y);
      ctx.rotate(Math.sin(t * 2.2) * 0.08);
      const st = stylePaint(ctx, th, variant, '#E5673E', GOLD, lw);
      if (variant !== 'B') {
        const lg = ctx.createRadialGradient(0, 0, 0, 0, 0, 0.55 * u);
        lg.addColorStop(0, 'rgba(255,196,98,0.65)'); lg.addColorStop(1, 'rgba(255,196,98,0)');
        ctx.fillStyle = lg; ctx.beginPath(); ctx.arc(0, 0, 0.55 * u, 0, Math.PI * 2); ctx.fill();
      }
      ctx.beginPath(); ctx.roundRect(-0.18 * u, -0.24 * u, 0.36 * u, 0.42 * u, 0.14 * u); paintShape(ctx, st);
      ctx.beginPath(); ctx.rect(-0.10 * u, -0.28 * u, 0.20 * u, 0.05 * u);
      ctx.rect(-0.10 * u, 0.18 * u, 0.20 * u, 0.05 * u); paintShape(ctx, st, true);
      break;
    }
  }
  ctx.restore();
}
