// PROTOTYPE 029 · Seeded Keeper Vignette state machine, direct Keeper tap hit-testing, and Variant Switcher

const VARIANT_LIST = [
  { key: 'A', label: 'A (Expressive Automaton · 灵动自动偶)' },
  { key: 'B', label: 'B (Horological Restraint · 钟表克制)' },
  { key: 'C', label: 'C (Theatrical Vignette · 剧场微缩)' },
];

function hash01(seed, ch) {
  let x = (Math.imul(seed ^ 0x9E3779B9, 2654435761) + Math.imul(ch, 40503) + 977) >>> 0;
  x ^= x >>> 13; x = Math.imul(x, 0x5BD1E995) >>> 0; x = (x ^ (x >>> 15)) >>> 0;
  return (x % 10000) / 10000;
}

function eligibleVignettes(opts) {
  const { outfit, prop, alt } = opts;
  if (prop === 'storm') return ['calm'];
  const night = alt < -3;
  const umbrella = prop === 'umbrella';
  const pool = [
    ['sitSwing', 1.0],
    ['stretch', (alt >= 0 && alt < 15) ? 2.5 : 1.0],
    ['dance', 1.0],
    ['peer', 1.0],
  ];
  if ((outfit === 'parka' || outfit === 'bundled') && !umbrella) pool.push(['warmCup', 2.5]);
  if (outfit === 'snowman' || prop === 'snow') pool.push(['snowball', 2.5]);
  if ((outfit === 'content' || outfit === 'bundled' || outfit === 'offline') && !umbrella) pool.push(['spyglass', 2.5]);
  if ((outfit === 'summer' || outfit === 'melting') && !umbrella) pool.push(['popsicle', 2.5]);
  if (umbrella) pool.push(['rainPlay', 2.8]);
  if (night) { pool.push(['doze', 2.5]); if (!umbrella) pool.push(['stargaze', 2.5]); }
  return pool;
}

function pickVignette(seed, cycleIdx, cooldown, opts) {
  const pool = eligibleVignettes(opts);
  const maxCool = Math.min(3, Math.max(0, pool.length - 1));
  const blocked = new Set(cooldown.slice(0, maxCool));
  let cand = pool.filter(([id]) => !blocked.has(id));
  if (!cand.length) cand = pool;
  const total = cand.reduce((s, [, w]) => s + w, 0);
  let r = hash01(seed, cycleIdx * 29 + 7) * total;
  for (const [id, w] of cand) { r -= w; if (r <= 0) return id; }
  return cand[0][0];
}

// Compute full KeeperPose for a vignette + envelope (0..1) + ambient t
function buildPose(vignette, env, t, extras) {
  const p = {
    vignette, env, t,
    breath: 0.015 * Math.sin(t * 1.9),
    blink: ((t + 1.3) % 4.6) < 0.14,
    hop: 0, lean: 0, shiver: 0, sit: 0, stretch: 0,
    leftArm: 0, rightArm: 0, leftFoot: 0, rightFoot: 0,
    leftLegSwing: 0, rightLegSwing: 0,
    headTilt: 0, headNod: 0, hatTilt: 0, glanceX: extras.glanceX || 0,
    sway: 0.07 * Math.sin(t * 1.6),
    flinch: extras.flinch || 0, tapBounce: extras.tapBounce || 0,
  };
  if (extras.prop === 'storm') {
    p.lean = 0.22 + 0.08 * Math.sin(t * 7);
    p.sway = 0.30 * Math.sin(t * 9);
    p.shiver = 0.018 * Math.sin(t * 36);
  }
  if (env > 0.01) {
    switch (vignette) {
      case 'sitSwing':
        p.sit = env;
        p.lean = -0.06 * env;
        p.leftLegSwing = Math.sin(t * 4.4) * env;
        p.rightLegSwing = -Math.sin(t * 4.4) * env;
        p.leftArm = 0.25 * env; p.rightArm = -0.25 * env;
        p.hatTilt = 0.10 * Math.sin(t * 2.2) * env;
        break;
      case 'stretch':
        p.stretch = env;
        p.leftArm = (extras.prop === 'umbrella' ? 0.1 : 2.55) * env;
        p.rightArm = -2.55 * env;
        p.headTilt = -0.10 * env;
        break;
      case 'dance':
        p.hop = 0.11 * Math.abs(Math.sin(t * 6.2)) * env;
        p.lean = 0.14 * Math.sin(t * 3.1) * env;
        p.leftArm = (0.9 + 0.7 * Math.sin(t * 6.2)) * env;
        p.rightArm = (-0.9 + 0.7 * Math.sin(t * 6.2)) * env;
        p.leftFoot = Math.max(0, Math.sin(t * 6.2)) * env;
        p.rightFoot = Math.max(0, -Math.sin(t * 6.2)) * env;
        break;
      case 'peer':
        p.lean = 0.16 * env;
        p.glanceX = Math.sin(t * 2.0) * env;
        p.leftArm = 1.9 * env;
        break;
      case 'warmCup':
        p.leftArm = -0.65 * env; p.rightArm = 0.65 * env;
        p.headNod = (0.35 + 0.25 * Math.sin(t * 2.8)) * env;
        break;
      case 'snowball':
        p.rightArm = (-1.1 - 0.5 * Math.sin(t * 5.2)) * env;
        p.hop = 0.05 * Math.abs(Math.sin(t * 5.2)) * env;
        break;
      case 'spyglass':
        p.rightArm = -1.65 * env;
        p.headTilt = -0.12 * env;
        p.glanceX = 0.8 * env;
        break;
      case 'popsicle':
        p.rightArm = -1.25 * env;
        p.headTilt = 0.10 * Math.sin(t * 3.5) * env;
        break;
      case 'rainPlay':
        p.leftArm = 1.15 * env;
        p.lean = -0.08 * env;
        break;
      case 'doze':
        p.headNod = (0.75 + 0.35 * Math.sin(t * 2.2)) * env;
        p.headTilt = 0.22 * env;
        p.lean = 0.08 * env;
        break;
      case 'stargaze':
        p.headTilt = -0.20 * env;
        p.lean = -0.08 * env;
        break;
      case 'hatTip':
        p.hop = 0.16 * Math.sin(env * Math.PI);
        p.rightArm = -2.2 * env;
        p.hatTilt = 0.26 * env;
        break;
    }
  }
  if (extras.tapBounce > 0) {
    p.hop = Math.max(p.hop, 0.18 * Math.sin(extras.tapBounce * Math.PI));
    p.leftArm = 2.1 * Math.sin(extras.tapBounce * Math.PI);
    p.rightArm = -2.1 * Math.sin(extras.tapBounce * Math.PI);
  }
  if (extras.flinch > 0) {
    p.shiver = 0.03 * Math.sin(t * 50);
    p.hop = Math.max(p.hop, 0.08 * Math.sin(extras.flinch * Math.PI));
  }
  return p;
}

// --- UI wiring ---
const $ = id => document.getElementById(id);
const canvas = $('dial'), ctx = canvas.getContext('2d');
$('vignette').innerHTML = VIGNETTES.map(v => `<option value="${v.id}">${v.en} · ${v.zh}</option>`).join('');

let variant = (new URLSearchParams(location.search).get('variant') || 'A').toUpperCase();
if (!['A', 'B', 'C'].includes(variant)) variant = 'A';

const state = {
  surface: 'iphone', outfit: 'content', prop: 'none', vignetteMode: 'auto',
  alt: 35, hm: 180, guides: true, companions: true,
  seed: (Math.random() * 1e9) >>> 0,
  t: 0, cycleIdx: 0, phase: 'quiet', phaseElapsed: 0, quietLen: 1.5, vigLen: 6.0,
  activeVignette: 'spyglass', cooldown: [],
  tapAt: -99, hatTipAt: -99, flashAt: -99, lastEvent: 'Ready (1.5s first-glance opener)',
};

function resetSeed() {
  state.seed = (Math.random() * 1e9) >>> 0;
  state.cycleIdx = 0; state.phase = 'quiet'; state.phaseElapsed = 0; state.quietLen = 1.5;
  state.cooldown = [];
  state.activeVignette = pickVignette(state.seed, 0, state.cooldown, state);
  state.lastEvent = 'Cold launch: first vignette in 1.5s';
}
resetSeed();

function triggerTap() {
  if (!state.companions || state.surface === 'widget' || state.surface === 'standby') return;
  if (state.t - state.tapAt < 1.5) { state.lastEvent = 'Tap debounced (1.5s cooldown)'; return; }
  state.tapAt = state.t;
  state.cooldown = [state.activeVignette, ...state.cooldown].slice(0, 3);
  state.cycleIdx++;
  state.activeVignette = pickVignette(state.seed, state.cycleIdx, state.cooldown, state);
  state.phase = 'vignette'; state.phaseElapsed = 0.5;
  state.vigLen = 5 + hash01(state.seed, state.cycleIdx * 11 + 3) * 2;
  if (state.vignetteMode !== 'auto') { state.vignetteMode = 'auto'; $('vignette').value = 'auto'; }
  state.lastEvent = `Keeper tapped! Hop + switched to ${state.activeVignette}`;
}

function setVariant(v) {
  variant = v;
  $('vlabel').textContent = VARIANT_LIST.find(x => x.key === v).label;
  const url = new URL(location.href); url.searchParams.set('variant', v);
  history.replaceState(null, '', url);
}
setVariant(variant);
$('prev').onclick = () => setVariant(VARIANT_LIST[(VARIANT_LIST.findIndex(x => x.key === variant) + 2) % 3].key);
$('next').onclick = () => setVariant(VARIANT_LIST[(VARIANT_LIST.findIndex(x => x.key === variant) + 1) % 3].key);
window.addEventListener('keydown', e => {
  if (['INPUT', 'SELECT', 'TEXTAREA'].includes(document.activeElement.tagName)) return;
  if (e.key === 'ArrowLeft') $('prev').click();
  if (e.key === 'ArrowRight') $('next').click();
});

const bindSeg = (id, fn) => {
  $(id).querySelectorAll('button').forEach(b => b.onclick = () => {
    $(id).querySelectorAll('button').forEach(x => x.classList.remove('on'));
    b.classList.add('on');
    fn(b.dataset.v);
  });
};
bindSeg('surface', v => { state.surface = v; resize(); });
bindSeg('angles', v => { state.hm = Number(v); $('hm').value = v; });

$('outfit').onchange = e => { state.outfit = e.target.value; state.activeVignette = pickVignette(state.seed, state.cycleIdx, [], state); };
$('prop').onchange = e => { state.prop = e.target.value; state.activeVignette = pickVignette(state.seed, state.cycleIdx, [], state); };
$('vignette').onchange = e => state.vignetteMode = e.target.value;
$('alt').oninput = e => state.alt = Number(e.target.value);
$('hm').oninput = e => state.hm = Number(e.target.value);
$('guides').onchange = e => state.guides = e.target.checked;
$('comp').onchange = e => state.companions = e.target.checked;
$('tapBtn').onclick = triggerTap;
$('hourBtn').onclick = () => { state.hatTipAt = state.t; state.lastEvent = ':00 Top-of-Hour Hat Tip (2.5s)'; };
$('flashBtn').onclick = () => { state.flashAt = state.t; state.lastEvent = '⚡ GlassLightning 0.3s startle'; };
$('wakeBtn').onclick = resetSeed;

let lastKeeperHit = { hitCenter: { x: 0, y: 0 }, hitR: 32 };
canvas.addEventListener('click', e => {
  const rect = canvas.getBoundingClientRect();
  const x = e.clientX - rect.left, y = e.clientY - rect.top;
  if (Math.hypot(x - lastKeeperHit.hitCenter.x, y - lastKeeperHit.hitCenter.y) <= lastKeeperHit.hitR) {
    triggerTap();
  } else {
    state.lastEvent = 'Empty dial tapped -> revealChrome() (4s top bar)';
  }
});

let R = 170;
function resize() {
  R = state.surface === 'ipad' ? 340 : 175;
  const dpr = Math.min(2, devicePixelRatio || 1);
  canvas.style.width = canvas.style.height = (R * 2) + 'px';
  canvas.width = canvas.height = Math.round(R * 2 * dpr);
  ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
}
resize();

let last = performance.now();
function loop(now) {
  const dt = Math.min(0.1, (now - last) / 1000);
  last = now;
  const live = state.surface === 'iphone' || state.surface === 'ipad';
  if (live) {
    state.t += dt;
    state.phaseElapsed += dt;
    if (state.phase === 'quiet' && state.phaseElapsed >= state.quietLen) {
      state.phase = 'vignette'; state.phaseElapsed = 0;
      state.vigLen = 5 + hash01(state.seed, state.cycleIdx * 11 + 3) * 2;
      state.activeVignette = pickVignette(state.seed, state.cycleIdx, state.cooldown, state);
    } else if (state.phase === 'vignette' && state.phaseElapsed >= state.vigLen) {
      state.phase = 'quiet'; state.phaseElapsed = 0;
      state.cooldown = [state.activeVignette, ...state.cooldown].slice(0, 3);
      state.cycleIdx++;
      state.quietLen = 8 + hash01(state.seed, state.cycleIdx * 13 + 5) * 8;
    }
  }

  const C = { x: R, y: R };
  const wx = state.prop === 'umbrella' ? 'rain' : state.prop === 'storm' ? 'storm' : state.prop === 'snow' ? 'snow' : 'clear';
  const th = themeFor(state.alt, false, wx);
  const hourDeg = ((state.hm / 60) % 12) * 30;
  const minDeg = (state.hm % 60) * 6;
  const secDeg = (state.t * 6) % 360;

  ctx.clearRect(0, 0, R * 2, R * 2);
  if (state.surface === 'standby') {
    ctx.fillStyle = '#000'; ctx.beginPath(); ctx.arc(C.x, C.y, R * 0.985, 0, Math.PI * 2); ctx.fill();
    ctx.strokeStyle = 'rgba(255,59,48,0.45)'; ctx.lineWidth = 2; ctx.stroke();
  } else {
    drawDialBase(ctx, C, R, th, { alt: state.alt, rising: false, wx, moon: 0.7, fest: '', guides: false, hourDeg, minDeg });
  }
  drawMainHand(ctx, C, R, state.surface === 'standby' ? { ...th, handA: '#FF3B30', shadow: 'transparent' } : th, 'observatory', 'hour', hourDeg);
  drawMainHand(ctx, C, R, state.surface === 'standby' ? { ...th, handA: '#FF3B30', shadow: 'transparent' } : th, 'observatory', 'minute', minDeg);
  if (live) drawSecondHand(ctx, C, R, th, 'observatory', wx, secDeg);

  // Resolve active vignette & smooth 0.7s ease-in/out envelope
  let vig = 'calm', env = 0;
  const hatAge = state.t - state.hatTipAt;
  const tapAge = state.t - state.tapAt;
  const flashAge = state.t - state.flashAt;
  const flinch = (flashAge >= 0 && flashAge < 0.3) ? 1 - flashAge / 0.3 : 0;
  const tapBounce = (tapAge >= 0 && tapAge < 0.8) ? tapAge / 0.8 : 0;

  if (state.surface === 'standby' || !state.companions) {
    vig = 'calm'; env = 0;
  } else if (state.surface === 'widget') {
    vig = state.vignetteMode === 'auto' ? state.activeVignette : state.vignetteMode;
    env = vig === 'calm' ? 0 : 1;
  } else if (hatAge >= 0 && hatAge < 2.5) {
    vig = 'hatTip'; env = Math.min(1, hatAge / 0.4, (2.5 - hatAge) / 0.5);
  } else if (state.vignetteMode !== 'auto') {
    vig = state.vignetteMode; env = vig === 'calm' ? 0 : 1;
  } else if (state.phase === 'vignette') {
    vig = state.activeVignette;
    const ei = smoothstep(0, 0.7, state.phaseElapsed);
    const eo = smoothstep(0, 0.7, state.vigLen - state.phaseElapsed);
    env = Math.min(ei, eo);
  }

  // Subtle cross-hand glance when second hand passes near hour hand (< 18°)
  const diff = Math.abs(((secDeg - hourDeg + 540) % 360) - 180);
  const glanceX = (live && state.companions && diff < 18 && vig !== 'doze' && vig !== 'spyglass')
    ? Math.sin((secDeg - hourDeg) * Math.PI / 180) * 1.4 : 0;

  const pose = buildPose(vig, env, state.surface === 'widget' ? 2.4 : state.t, { prop: state.prop, flinch, tapBounce, glanceX });
  lastKeeperHit = drawDetailedKeeper(ctx, C, R, th, { ...state, variant, hourDeg }, pose);
  drawPinion(ctx, C, R, state.surface === 'standby' ? { ...th, isDark: true } : th);

  if (flinch > 0) {
    ctx.fillStyle = `rgba(235,245,255,${0.25 * Math.sin(flinch * Math.PI)})`;
    ctx.beginPath(); ctx.arc(C.x, C.y, R * 0.985, 0, Math.PI * 2); ctx.fill();
  }

  $('altV').textContent = `${state.alt.toFixed(1)}°`;
  const hh = Math.floor(state.hm / 60) || 12, mm = state.hm % 60;
  $('hmV').textContent = `${String(hh).padStart(2, '0')}:${String(mm).padStart(2, '0')}`;

  const priority = flinch > 0 ? '1. Lightning Flinch' : tapBounce > 0 ? '2. Direct Tap Hop' :
    (hatAge >= 0 && hatAge < 2.5) ? '3. :00 Hat Tip' : env > 0 ? '5. Keeper Vignette' : '6. Ambient Breathing';
  const vMeta = VIGNETTES.find(x => x.id === vig) || VIGNETTES[0];
  $('state').innerHTML =
`Variant:   ${variantParams(variant).label}
Surface:   ${state.surface} · Companions: ${state.companions ? 'ON' : 'OFF (calm stand)'}
Outfit:    ${state.outfit} · Prop: ${state.prop} · Hour: ${hh}:${String(mm).padStart(2, '0')}
Priority:  ${priority}
Vignette:  ${vMeta.en} (${vMeta.zh})  env=${(env * 100) | 0}%
Phase:     ${state.phase} (${state.phaseElapsed.toFixed(1)}s / ${(state.phase === 'quiet' ? state.quietLen : state.vigLen).toFixed(1)}s)
Cooldown:  [${state.cooldown.join(', ') || 'empty'}]
HitTarget: r=${Math.round(lastKeeperHit.hitR)}pt · Clearance: <span class="ok">inside 0.75u</span>
Event:     ${state.lastEvent}`;

  requestAnimationFrame(loop);
}
requestAnimationFrame(loop);
