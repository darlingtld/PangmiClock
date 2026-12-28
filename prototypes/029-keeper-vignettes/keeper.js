// PROTOTYPE 029 · Temperature Keeper Vignettes across 6 outfits + offline, 12 vignettes, and 3 Variants (A/B/C)

const VIGNETTES = [
  { id: 'auto',      en: 'Auto (8–16s / 5–7s seeded)', zh: '自动节奏 (随机洗牌)' },
  { id: 'sitSwing',  en: 'Sit & Swing Legs',           zh: '坐针晃腿' },
  { id: 'stretch',   en: 'Big Stretch & Yawn',         zh: '伸懒腰打哈欠' },
  { id: 'dance',     en: 'Cheerful Sway Dance',        zh: '轻快摇摆舞' },
  { id: 'peer',      en: 'Lean & Peer',                zh: '俯身远眺' },
  { id: 'warmCup',   en: 'Warm Cup Sip',               zh: '捧热杯哈白气' },
  { id: 'snowball',  en: 'Snowball Juggle',            zh: '抛接迷你雪球' },
  { id: 'spyglass',  en: 'Brass Spyglass',             zh: '举黄铜望远镜' },
  { id: 'popsicle',  en: 'Popsicle & Mop Brow',        zh: '迷你冰棍 / 擦汗' },
  { id: 'rainPlay',  en: 'Umbrella Rain Play',         zh: '歪伞接雨滴' },
  { id: 'doze',      en: 'Late-Night Doze',            zh: '深夜打盹' },
  { id: 'stargaze',  en: 'Stargaze',                   zh: '仰望星空' },
  { id: 'hatTip',    en: 'Top-of-Hour Hat Tip',        zh: '整点举帽致意' },
  { id: 'calm',      en: 'Calm Stand (suppressed)',    zh: '安静站立' },
];

function variantParams(variant) {
  if (variant === 'B') return { amp: 0.58, propScale: 0.80, cues: false, strokeAlpha: 0.30, label: 'B (Horological Restraint · 钟表克制)' };
  if (variant === 'C') return { amp: 1.32, propScale: 1.25, cues: true,  strokeAlpha: 0.52, label: 'C (Theatrical Vignette · 剧场微缩)' };
  return { amp: 1.00, propScale: 1.00, cues: false, strokeAlpha: 0.42, label: 'A (Expressive Automaton · 灵动自动偶)' };
}

function drawDetailedKeeper(ctx, C, R, th, opts, pose) {
  const mono = opts.surface === 'standby';
  const widget = opts.surface === 'widget';
  const anchor = polar(C, R, 0.47, opts.hourDeg);
  const size = R * (widget ? 0.255 : (R >= 330 ? 0.17 : 0.105));
  const vp = variantParams(opts.variant);
  const outfit = opts.outfit;
  const prop = opts.prop;
  const offline = outfit === 'offline';

  // Seated vertical drop adapts gently to hour-hand tilt so vertical 12h/6h hands keep legs off the temperature label.
  const handSin = Math.abs(Math.sin(opts.hourDeg * Math.PI / 180)); // 1 at 3h/9h, 0 at 12h/6h
  const sit = mono ? 0 : pose.sit * vp.amp;
  const seatDrop = outfit === 'snowman' ? size * 0.08 * sit : size * (0.14 + 0.06 * handSin) * sit;
  const originX = anchor.x + size * pose.shiver;
  const originY = anchor.y - size * (0.48 + pose.hop * vp.amp) + seatDrop;

  // Clearance guide circle (0.75 * keeperSize, matching PrintingPlacement)
  if (opts.guides) {
    ctx.save();
    ctx.setLineDash([3, 3]);
    ctx.strokeStyle = mono ? 'rgba(255,80,80,0.45)' : (th.isDark ? 'rgba(213,243,255,0.28)' : 'rgba(200,75,49,0.30)');
    ctx.lineWidth = 1;
    ctx.beginPath(); ctx.arc(anchor.x, anchor.y - size * 0.45, size * 0.75, 0, Math.PI * 2); ctx.stroke();
    ctx.restore();
  }

  ctx.save();
  ctx.translate(originX, originY);

  const ink = mono ? '#FF3B30' : th.ink;
  const edge = mono ? '#FF3B30' : (th.isDark ? 'rgba(218,228,244,0.68)' : `rgba(31,36,45,${vp.strokeAlpha})`);
  const lw = Math.max(0.9, size * 0.032);
  const s = size;
  const skin = mono ? '#000' : (offline ? '#B5BBC4' : '#F4D4B5');
  const gray = '#9BA2AD';
  const pants = mono ? '#000' : (offline ? '#5F6670' : outfit === 'summer' ? '#C78A52' : '#2C384B');
  const coat = mono ? '#000' : {
    snowman: '#F7FAFE', parka: '#C84B31', bundled: '#4A6FA5',
    content: '#5F846B', summer: '#E8A848', melting: '#E38452', offline: gray
  }[outfit];

  function paint(fillCol, customStroke) {
    if (mono) {
      ctx.fillStyle = '#000';
      ctx.fill();
      ctx.strokeStyle = '#FF3B30';
      ctx.lineWidth = Math.max(1.2, s * 0.042);
      ctx.stroke();
    } else {
      ctx.fillStyle = fillCol;
      ctx.fill();
      ctx.strokeStyle = customStroke || edge;
      ctx.lineWidth = lw;
      ctx.stroke();
    }
  }

  // Contact shadow on hour hand (anchored under feet/seat)
  if (!mono) {
    ctx.fillStyle = th.shadow;
    ctx.beginPath();
    ctx.ellipse(0, s * 0.48 - seatDrop * 0.75, s * (0.30 + 0.08 * sit), s * 0.09, 0, 0, Math.PI * 2);
    ctx.fill();
  }

  // Breath + squash/stretch pivot at hips
  ctx.save();
  const sx = 1 + (outfit === 'snowman' ? 0.14 * sit : 0) - 0.04 * pose.stretch * vp.amp;
  const sy = (1 + pose.breath) * (1 - (outfit === 'snowman' ? 0.13 * sit : 0) + 0.06 * pose.stretch * vp.amp);
  ctx.scale(sx, sy);
  ctx.rotate(pose.lean * vp.amp);

  const u = s;
  ctx.lineCap = 'round'; ctx.lineJoin = 'round';

  // --- SNOWMAN ---
  if (outfit === 'snowman') {
    const snow = mono ? '#000' : '#F4F8FD';
    const twig = mono ? '#FF3B30' : '#5E402B';
    // Lower snowball
    ctx.beginPath(); ctx.arc(0, 0.22 * u, 0.27 * u, 0, Math.PI * 2); paint(snow);
    // Upper snowball (rotates playfully in dance / doze)
    ctx.save();
    ctx.translate(0, -0.14 * u);
    ctx.rotate(pose.headTilt * vp.amp);
    ctx.beginPath(); ctx.arc(0, 0, 0.21 * u, 0, Math.PI * 2); paint(snow);
    // Scarf
    if (!mono) {
      ctx.fillStyle = VERMILION;
      ctx.beginPath(); ctx.roundRect(-0.18 * u, 0.12 * u, 0.36 * u, 0.09 * u, 0.04 * u); ctx.fill();
    }
    // Eyes + carrot nose
    drawFace(ctx, u, 0, -0.02 * u, pose, mono, true);
    if (!mono) {
      ctx.fillStyle = '#E8772E';
      ctx.beginPath(); ctx.moveTo(0, 0.01 * u); ctx.lineTo(0.14 * u, 0.04 * u); ctx.lineTo(0, 0.06 * u); ctx.closePath(); ctx.fill();
    }
    // Top hat (slides over eye when dozing, tips on :00, tilts on sit squish)
    ctx.save();
    const hatDrop = pose.vignette === 'doze' ? 0.07 * u * pose.env : 0;
    const hatLift = pose.vignette === 'hatTip' ? -0.12 * u * pose.env : 0;
    ctx.translate(0, -0.20 * u + hatDrop + hatLift);
    ctx.rotate((pose.hatTilt + (pose.vignette === 'doze' ? 0.22 * pose.env : 0)) * vp.amp);
    ctx.beginPath();
    ctx.rect(-0.20 * u, -0.03 * u, 0.40 * u, 0.05 * u);
    ctx.rect(-0.13 * u, -0.26 * u, 0.26 * u, 0.24 * u);
    paint(mono ? '#000' : '#252B36');
    if (!mono) { ctx.fillStyle = VERMILION; ctx.fillRect(-0.13 * u, -0.08 * u, 0.26 * u, 0.05 * u); }
    ctx.restore();
    ctx.restore();

    // Twig arms
    for (const [side, ang] of [[-1, pose.leftArm], [1, pose.rightArm]]) {
      ctx.save();
      ctx.translate(side * 0.22 * u, 0.04 * u);
      ctx.rotate(ang * vp.amp);
      ctx.strokeStyle = twig; ctx.lineWidth = Math.max(1.2, u * 0.048);
      ctx.beginPath(); ctx.moveTo(0, 0); ctx.lineTo(side * 0.26 * u, -0.10 * u);
      ctx.moveTo(side * 0.16 * u, -0.06 * u); ctx.lineTo(side * 0.22 * u, -0.18 * u); ctx.stroke();
      ctx.restore();
    }
  } else {
    // --- HUMAN KEEPER ---
    // Legs (standing vs seated leg-swing)
    if (sit > 0.15) {
      for (const [side, swing] of [[-1, pose.leftLegSwing], [1, pose.rightLegSwing]]) {
        const kneeX = side * 0.11 * u + swing * 0.08 * u;
        const footX = kneeX + swing * 0.13 * u;
        const footY = 0.40 * u - Math.abs(swing) * 0.05 * u;
        ctx.strokeStyle = mono ? '#FF3B30' : pants;
        ctx.lineWidth = Math.max(2, u * 0.115);
        ctx.beginPath();
        ctx.moveTo(side * 0.09 * u, 0.24 * u);
        ctx.quadraticCurveTo(kneeX, 0.30 * u, footX, footY);
        ctx.stroke();
        // Little shoe
        ctx.beginPath(); ctx.ellipse(footX + side * 0.03 * u, footY + 0.02 * u, 0.075 * u, 0.048 * u, swing * 0.3, 0, Math.PI * 2);
        paint(mono ? '#000' : '#252B34');
      }
    } else {
      for (const [side, lift] of [[-1, pose.leftFoot], [1, pose.rightFoot]]) {
        ctx.strokeStyle = mono ? '#FF3B30' : pants;
        ctx.lineWidth = Math.max(2, u * 0.115);
        ctx.beginPath();
        ctx.moveTo(side * 0.09 * u, 0.22 * u);
        ctx.lineTo(side * 0.10 * u, (0.44 - lift * 0.12) * u);
        ctx.stroke();
        ctx.beginPath();
        ctx.ellipse(side * 0.11 * u, (0.46 - lift * 0.12) * u, 0.075 * u, 0.048 * u, 0, 0, Math.PI * 2);
        paint(mono ? '#000' : '#252B34');
      }
    }

    // Torso (parka puffy vs content vest vs summer tee vs melting)
    const tw = outfit === 'parka' ? 0.50 * u : outfit === 'bundled' ? 0.44 * u : 0.38 * u;
    ctx.beginPath();
    ctx.roundRect(-tw / 2, -0.06 * u, tw, 0.34 * u, 0.13 * u);
    paint(coat);
    if (!mono && outfit === 'bundled') {
      ctx.fillStyle = '#D96B38';
      ctx.beginPath(); ctx.roundRect(-0.18 * u, -0.06 * u, 0.36 * u, 0.08 * u, 0.04 * u); ctx.fill();
    }

    // Arms
    for (const [side, ang] of [[-1, pose.leftArm], [1, pose.rightArm]]) {
      ctx.save();
      ctx.translate(side * (tw / 2 - 0.02 * u), 0.02 * u);
      ctx.rotate(ang * vp.amp);
      ctx.strokeStyle = mono ? '#FF3B30' : coat;
      ctx.lineWidth = Math.max(1.8, u * 0.095);
      ctx.beginPath(); ctx.moveTo(0, 0); ctx.lineTo(side * 0.18 * u, 0.16 * u); ctx.stroke();
      ctx.beginPath(); ctx.arc(side * 0.19 * u, 0.17 * u, 0.055 * u, 0, Math.PI * 2);
      paint(skin);
      ctx.restore();
    }

    // Head + Face + Hat
    ctx.save();
    ctx.translate(pose.glanceX * 0.04 * u, -0.22 * u + pose.headNod * 0.06 * u);
    ctx.rotate(pose.headTilt * vp.amp);
    ctx.beginPath(); ctx.arc(0, 0, 0.19 * u, 0, Math.PI * 2); paint(skin);
    drawFace(ctx, u, pose.glanceX * 0.04 * u, 0, pose, mono, false);

    // Hat per outfit
    ctx.save();
    const tipY = pose.vignette === 'hatTip' ? -0.09 * u * pose.env : 0;
    ctx.translate(0, tipY);
    ctx.rotate(pose.hatTilt * vp.amp);
    if (outfit === 'bundled') {
      ctx.beginPath(); ctx.arc(0, -0.06 * u, 0.20 * u, Math.PI, 0); ctx.closePath(); paint(mono ? '#000' : COBALT);
      ctx.beginPath(); ctx.arc(0, -0.28 * u, 0.06 * u, 0, Math.PI * 2); paint(mono ? '#000' : '#FFFFFF');
    } else if (outfit === 'melting') {
      ctx.beginPath(); ctx.ellipse(0, -0.13 * u, 0.30 * u, 0.06 * u, 0, 0, Math.PI * 2); paint(mono ? '#000' : '#E6C987');
      ctx.beginPath(); ctx.arc(0, -0.13 * u, 0.16 * u, Math.PI, 0); paint(mono ? '#000' : '#E6C987');
    } else if (outfit === 'content' || outfit === 'offline') {
      ctx.beginPath(); ctx.arc(0, -0.08 * u, 0.195 * u, Math.PI, 0); ctx.closePath();
      paint(mono ? '#000' : (offline ? gray : '#A8946A'));
      ctx.beginPath(); ctx.rect(-0.21 * u, -0.10 * u, 0.42 * u, 0.04 * u); paint(mono ? '#000' : (offline ? gray : '#A8946A'));
    } else if (outfit === 'summer') {
      ctx.beginPath(); ctx.arc(0, -0.07 * u, 0.19 * u, Math.PI, 0); ctx.closePath(); paint(mono ? '#000' : '#E8553E');
      ctx.beginPath(); ctx.ellipse(0.10 * u, -0.09 * u, 0.16 * u, 0.04 * u, 0, 0, Math.PI * 2); paint(mono ? '#000' : '#E8553E');
    }
    ctx.restore();

    // Sunglasses weather prop
    if (prop === 'sunglasses') {
      ctx.fillStyle = mono ? '#FF3B30' : '#10141C';
      ctx.beginPath();
      ctx.ellipse(-0.075 * u, -0.02 * u, 0.062 * u, 0.045 * u, 0, 0, Math.PI * 2);
      ctx.ellipse(0.075 * u, -0.02 * u, 0.062 * u, 0.045 * u, 0, 0, Math.PI * 2);
      ctx.fill();
    }
    ctx.restore();
  }

  // --- WEATHER PROPS (Umbrella / Storm / Snow dusting) ---
  if (prop === 'umbrella' || prop === 'storm') {
    const insideOut = prop === 'storm';
    const rainTilt = pose.vignette === 'rainPlay' ? 0.22 * pose.env : 0;
    ctx.save();
    ctx.translate(0.18 * u, 0.08 * u);
    ctx.rotate((pose.sway + rainTilt) * vp.amp);
    ctx.translate(-0.18 * u, -0.08 * u);
    ctx.strokeStyle = mono ? '#FF3B30' : (th.isDark ? '#C8D1DC' : '#2A303B');
    ctx.lineWidth = Math.max(1.2, u * 0.036);
    ctx.beginPath(); ctx.moveTo(0.18 * u, 0.16 * u); ctx.lineTo(0.18 * u, -0.68 * u); ctx.stroke();
    ctx.beginPath();
    if (insideOut) {
      ctx.moveTo(-0.30 * u, -0.82 * u);
      ctx.quadraticCurveTo(0.18 * u, -0.50 * u, 0.66 * u, -0.78 * u);
      ctx.quadraticCurveTo(0.18 * u, -0.64 * u, -0.30 * u, -0.82 * u);
    } else {
      ctx.arc(0.18 * u, -0.58 * u, 0.48 * u, Math.PI, 0);
      ctx.closePath();
    }
    paint(mono ? '#000' : '#4A82CE');
    ctx.restore();
  } else if (prop === 'snow' && !mono) {
    ctx.fillStyle = '#FFFFFF';
    ctx.strokeStyle = 'rgba(130,155,190,0.75)'; ctx.lineWidth = lw * 0.8;
    ctx.beginPath(); ctx.ellipse(0, -0.44 * u, 0.15 * u, 0.06 * u, 0, 0, Math.PI * 2); ctx.fill(); ctx.stroke();
  }

  // --- KEEPER VIGNETTE MICRO-PROPS (suppressed in StandBy mono) ---
  if (!mono && pose.env > 0.08 && prop !== 'storm') {
    ctx.save();
    ctx.globalAlpha *= Math.min(1, pose.env * 1.4);
    const ps = vp.propScale;

    if (pose.vignette === 'warmCup' && prop !== 'umbrella') {
      // Terracotta mug held with both hands + 2 gentle steam wisps
      ctx.beginPath(); ctx.roundRect(-0.10 * u * ps, 0.04 * u, 0.20 * u * ps, 0.17 * u * ps, 0.04 * u);
      paint('#C8623B');
      ctx.strokeStyle = th.isDark ? 'rgba(235,242,255,0.68)' : 'rgba(120,132,150,0.58)';
      ctx.lineWidth = Math.max(0.9, u * 0.028);
      for (const sxOff of [-0.04, 0.04]) {
        const lift = ((pose.t * 0.9 + (sxOff > 0 ? 0.5 : 0)) % 1);
        ctx.save(); ctx.globalAlpha *= (1 - lift) * 0.8;
        ctx.beginPath();
        ctx.moveTo(sxOff * u, 0.01 * u - lift * 0.06 * u);
        ctx.quadraticCurveTo((sxOff + 0.05) * u, -0.08 * u - lift * 0.12 * u, sxOff * u, -0.17 * u - lift * 0.14 * u);
        ctx.stroke(); ctx.restore();
      }
    } else if (pose.vignette === 'snowball') {
      const arc = Math.abs(Math.sin(pose.t * 5.2));
      const bx = 0.26 * u, by = (-0.08 - arc * 0.34 * vp.amp) * u;
      ctx.beginPath(); ctx.arc(bx, by, 0.09 * u * ps, 0, Math.PI * 2);
      paint('#FFFFFF', th.isDark ? 'rgba(200,220,248,0.8)' : 'rgba(100,125,160,0.65)');
    } else if (pose.vignette === 'spyglass' && prop !== 'umbrella') {
      ctx.save();
      ctx.translate(0.18 * u, -0.20 * u);
      ctx.rotate(-0.22 + 0.18 * Math.sin(pose.t * 1.8));
      ctx.beginPath(); ctx.roundRect(-0.04 * u, -0.045 * u * ps, 0.34 * u * ps, 0.09 * u * ps, 0.03 * u);
      paint(GOLD);
      ctx.beginPath(); ctx.rect(0.24 * u * ps, -0.06 * u * ps, 0.08 * u * ps, 0.12 * u * ps);
      paint('#E8C97E');
      ctx.restore();
    } else if (pose.vignette === 'popsicle') {
      ctx.save();
      ctx.translate(0.22 * u, -0.02 * u + Math.sin(pose.t * 4) * 0.04 * u);
      ctx.rotate(-0.25);
      ctx.strokeStyle = '#D7B07A'; ctx.lineWidth = Math.max(1.2, u * 0.035);
      ctx.beginPath(); ctx.moveTo(0, 0.08 * u); ctx.lineTo(0, 0.18 * u); ctx.stroke();
      ctx.beginPath(); ctx.roundRect(-0.065 * u * ps, -0.10 * u * ps, 0.13 * u * ps, 0.18 * u * ps, 0.05 * u);
      paint('#F06B6B');
      ctx.fillStyle = '#FFE4A3';
      ctx.fillRect(-0.06 * u * ps, 0.01 * u, 0.12 * u * ps, 0.06 * u * ps);
      ctx.restore();
    } else if (pose.vignette === 'rainPlay' && prop === 'umbrella') {
      // Free left hand catching 2 bouncing droplets
      ctx.fillStyle = COBALT;
      for (let k = 0; k < 2; k++) {
        const drop = ((pose.t * 1.5 + k * 0.5) % 1);
        const dx = (-0.34 - k * 0.08) * u;
        const dy = (-0.30 + drop * 0.40) * u;
        ctx.beginPath(); ctx.arc(dx, dy, 0.032 * u * ps, 0, Math.PI * 2); ctx.fill();
      }
    } else if (pose.vignette === 'doze') {
      // 2 faint miniature floating z's
      ctx.fillStyle = th.isDark ? 'rgba(213,243,255,0.72)' : 'rgba(65,78,98,0.62)';
      ctx.textAlign = 'center';
      for (let k = 0; k < 2; k++) {
        const age = ((pose.t * 0.55 + k * 0.5) % 1);
        ctx.save(); ctx.globalAlpha *= (1 - age) * 0.85;
        ctx.font = `600 ${Math.max(7, u * (0.11 + age * 0.05) * ps)}px -apple-system, sans-serif`;
        ctx.fillText('z', (0.24 + age * 0.12 + k * 0.06) * u, (-0.30 - age * 0.28) * u);
        ctx.restore();
      }
    }

    // Variant C comic cue stars on tap / :00 hat tip
    if (vp.cues && (pose.tapBounce > 0.1 || pose.vignette === 'hatTip')) {
      ctx.fillStyle = GOLD;
      for (const [cx, cy] of [[-0.36, -0.46], [0.36, -0.42]]) {
        ctx.beginPath(); ctx.arc(cx * u, cy * u, 0.045 * u, 0, Math.PI * 2); ctx.fill();
      }
    }
    ctx.restore();
  }

  ctx.restore(); // end breath/lean
  ctx.restore(); // end origin

  // Air temperature label fixed cleanly below feet anchor (never overlaps legs)
  const tempText = { snowman: '-4°', parka: '3°', bundled: '11°', content: '18°', summer: '26°', melting: '35°', offline: '--' }[outfit];
  ctx.save();
  ctx.fillStyle = mono ? '#FF3B30' : th.ink;
  ctx.font = `600 ${Math.max(9, size * 0.25)}px -apple-system, sans-serif`;
  ctx.textAlign = 'center'; ctx.textBaseline = 'top';
  ctx.fillText(tempText, anchor.x, anchor.y + size * 0.08);
  ctx.restore();

  return { hitCenter: { x: anchor.x, y: anchor.y - size * 0.45 }, hitR: Math.max(26, size * 0.85), size };
}

function drawFace(ctx, u, ox, oy, pose, mono, isSnowman) {
  const eyeCol = mono ? '#FF3B30' : '#1A2029';
  ctx.fillStyle = eyeCol; ctx.strokeStyle = eyeCol; ctx.lineWidth = Math.max(0.9, u * 0.025);
  const closed = pose.blink || pose.vignette === 'doze' || pose.vignette === 'stargaze';
  const surprised = pose.flinch > 0.2 || pose.tapBounce > 0.25;
  for (const ex of [-0.068, 0.068]) {
    if (closed && !surprised) {
      ctx.beginPath();
      ctx.arc(ox + ex * u, oy - 0.02 * u, 0.028 * u, pose.vignette === 'doze' ? 0.1 * Math.PI : 1.1 * Math.PI,
              pose.vignette === 'doze' ? 0.9 * Math.PI : 1.9 * Math.PI);
      ctx.stroke();
    } else {
      ctx.beginPath(); ctx.arc(ox + ex * u, oy - 0.03 * u, (surprised ? 0.032 : 0.024) * u, 0, Math.PI * 2); ctx.fill();
    }
  }
  if (!isSnowman) {
    if (pose.vignette === 'stretch' && pose.env > 0.3) {
      // Round yawn
      ctx.beginPath(); ctx.ellipse(ox, oy + 0.06 * u, 0.038 * u, 0.048 * u, 0, 0, Math.PI * 2); ctx.fill();
    } else if (surprised) {
      ctx.beginPath(); ctx.arc(ox, oy + 0.06 * u, 0.032 * u, 0, Math.PI * 2); ctx.stroke();
    } else {
      ctx.beginPath(); ctx.arc(ox, oy + 0.04 * u, 0.045 * u, 0.15 * Math.PI, 0.85 * Math.PI); ctx.stroke();
    }
  }
}
