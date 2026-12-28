// PROTOTYPE 024 · Deterministic Cast Director, 3-zone minute timeline, Variant Switcher, and live readout

const VARIANTS = [
  { key: 'A', label: 'A (Illustrated · 绘本矢量)' },
  { key: 'B', label: 'B (Engraved · 铜版线刻)' },
  { key: 'C', label: 'C (Lume · 单色夜光)' },
];

function hash01(seed, ch) {
  let x = (Math.imul(seed ^ 0x9E3779B9, 2654435761) + Math.imul(ch, 40503) + 977) >>> 0;
  x ^= x >>> 13; x = Math.imul(x, 0x5BD1E995) >>> 0; x = (x ^ (x >>> 15)) >>> 0;
  return (x % 10000) / 10000;
}

// Context-weighted actor draw per ticket 021
function actorWeights(opts) {
  const night = opts.alt < -3, dusk = opts.alt >= -3 && opts.alt < 12;
  const wx = opts.wx, offline = wx === 'offline';
  const highWind = !offline && (wx === 'storm' || opts.wind >= 20);
  const w = {};
  for (const a of ACTORS) {
    if (a.rare) continue;
    let score = 1.0;
    if (a.id === 'firefly' && (night || dusk)) score = 2.8;
    if (a.id === 'scarab' && (night || dusk)) score = 2.6;
    if (a.id === 'ants' && !night) score = 2.5;
    if (a.id === 'paperBoat' && !offline && (wx === 'rain' || wx === 'overcast')) score = 2.9;
    if (a.id === 'paperPlane' && !offline && wx === 'clear' && opts.wind >= 6) score = 2.8;
    if (a.id === 'koi' && (!offline && wx === 'rain' || opts.season === 'spring')) score = 2.5;
    w[a.id] = score;
  }
  if (highWind) {
    const others = Object.entries(w).filter(([k]) => k !== 'wind').reduce((a, [, v]) => a + v, 0);
    w.wind = others; // ~50% draw share instead of 100% takeover
  }
  return w;
}

function drawCastActor(seed, shiftIdx, cooldownIds, opts) {
  const night = opts.alt < -3;
  const rRare = hash01(seed, shiftIdx * 17 + 3);
  if (night && (opts.moon >= 0.95 || opts.fest === 'midautumn') && rRare < 0.25) return 'jadeRabbit';
  if (night && rRare < 0.11) return ['ghost', 'comet', 'jadeRabbit'][Math.floor(hash01(seed, shiftIdx * 19 + 5) * 3)];
  if (!night && rRare < 0.02) return 'jadeRabbit';

  const w = actorWeights(opts);
  const pool = Object.entries(w).filter(([id]) => !cooldownIds.includes(id));
  const total = pool.reduce((s, [, v]) => s + v, 0);
  let pick = hash01(seed, shiftIdx * 23 + 7) * total;
  for (const [id, v] of pool) { pick -= v; if (pick <= 0) return id; }
  return pool[0][0];
}

function drawSeededCameo(seed, minuteIdx, actorId, opts) {
  // ~40% per minute, max 2 consecutive, max 4 quiet
  let consec = 0, quiet = 0, active = false;
  for (let m = Math.max(0, minuteIdx - 6); m <= minuteIdx; m++) {
    let fire = hash01(seed, m * 31 + 11) < 0.40;
    if (consec >= 2) fire = false;
    if (quiet >= 4) fire = true;
    consec = fire ? consec + 1 : 0;
    quiet = fire ? 0 : quiet + 1;
    if (m === minuteIdx) active = fire;
  }
  if (!active) return 'none';
  const night = opts.alt < -3;
  const eligible = ['seasonal'];
  if (actorId === 'mouse' || actorId === 'koi') eligible.push('cat', 'cat');
  if (!night) eligible.push('escort');
  if (night) eligible.push('nightSpark', 'nightSpark');
  if (['paperBoat', 'paperPlane', 'acrobat', 'miniTrain'].includes(actorId)) eligible.push('crane');
  if (['mouse', 'ants', 'scarab', 'miniTrain', 'acrobat'].includes(actorId)) eligible.push('hitchhiker');
  if (opts.wx === 'rain' || actorId === 'koi' || actorId === 'paperBoat') eligible.push('ripple');
  if (opts.fest) eligible.push('lantern', 'lantern');
  return eligible[Math.floor(hash01(seed, minuteIdx * 37 + 13) * eligible.length)];
}

// --- UI wiring ---
const $ = id => document.getElementById(id);
const canvas = $('dial'), ctx = canvas.getContext('2d');

const actorSel = $('actor');
actorSel.innerHTML = `<option value="auto">Auto (2-4m random shift)</option>` +
  ACTORS.map(a => `<option value="${a.id}">${a.en} · ${a.zh}${a.rare ? ' ★' : ''}</option>`).join('');
$('cameo').innerHTML = CAMEOS.map(c => `<option value="${c.id}">${c.en} · ${c.zh}</option>`).join('');

let variant = (new URLSearchParams(location.search).get('variant') || 'A').toUpperCase();
if (!['A', 'B', 'C'].includes(variant)) variant = 'A';

const state = {
  size: 'compact', actorMode: 'auto', cameoMode: 'auto',
  alt: 35, rising: false, wx: 'clear', wind: 8, moon: 0.4,
  season: 'winter', fest: '', style: 'observatory', hm: 130, speed: 1, guides: true,
  castSeed: (Math.random() * 1e9) >>> 0,
  simSeconds: 14, // start near cameo window so user sees action right away
  shiftIdx: 0, shiftStartMin: 0, shiftLenMin: 3,
  currentActor: 'mouse', prevActor: null, cooldown: [],
  manualHandoffAt: -99, lastRerollAt: -99,
  lightningAt: -99,
};

function mintSeed() {
  const prev = state.currentActor;
  state.castSeed = (Math.random() * 1e9) >>> 0;
  state.shiftIdx = 0; state.shiftStartMin = Math.floor(state.simSeconds / 60);
  state.shiftLenMin = 2 + Math.floor(hash01(state.castSeed, 1) * 3);
  state.cooldown = prev ? [prev] : [];
  state.currentActor = drawCastActor(state.castSeed, 0, state.cooldown, state);
  state.prevActor = null;
}
mintSeed();

function triggerReroll() {
  if (state.simSeconds - state.lastRerollAt < 3) return; // 3s cooldown (ticket 022)
  state.lastRerollAt = state.simSeconds;
  state.prevActor = state.currentActor;
  state.cooldown = [state.currentActor, ...state.cooldown].slice(0, 4);
  state.shiftIdx++;
  state.currentActor = drawCastActor(state.castSeed, state.shiftIdx, state.cooldown, state);
  state.manualHandoffAt = state.simSeconds;
  if (state.actorMode !== 'auto') { state.actorMode = 'auto'; actorSel.value = 'auto'; }
}

function setVariant(v) {
  variant = v;
  const idx = VARIANTS.findIndex(x => x.key === v);
  $('vlabel').textContent = VARIANTS[idx].label;
  const url = new URL(location.href);
  url.searchParams.set('variant', v);
  history.replaceState(null, '', url);
}
setVariant(variant);

$('prev').onclick = () => setVariant(VARIANTS[(VARIANTS.findIndex(x => x.key === variant) + 2) % 3].key);
$('next').onclick = () => setVariant(VARIANTS[(VARIANTS.findIndex(x => x.key === variant) + 1) % 3].key);
window.addEventListener('keydown', e => {
  if (['INPUT', 'SELECT', 'TEXTAREA'].includes(document.activeElement.tagName)) return;
  if (e.key === 'ArrowLeft') $('prev').click();
  if (e.key === 'ArrowRight') $('next').click();
  if (e.key === 'r' || e.key === 'R') triggerReroll();
});

const bindSeg = (id, key, conv = x => x) => {
  $(id).querySelectorAll('button').forEach(b => b.onclick = () => {
    $(id).querySelectorAll('button').forEach(x => x.classList.remove('on'));
    b.classList.add('on');
    state[key] = conv(b.dataset.v);
    resize();
  });
};
bindSeg('size', 'size');
bindSeg('rising', 'rising', v => v === '1');
bindSeg('speed', 'speed', Number);

actorSel.onchange = e => state.actorMode = e.target.value;
$('cameo').onchange = e => state.cameoMode = e.target.value;
$('alt').oninput = e => state.alt = Number(e.target.value);
$('wx').onchange = e => state.wx = e.target.value;
$('wind').oninput = e => state.wind = Number(e.target.value);
$('moon').oninput = e => state.moon = Number(e.target.value);
$('season').onchange = e => state.season = e.target.value;
$('fest').onchange = e => state.fest = e.target.value;
$('style').onchange = e => state.style = e.target.value;
$('hm').oninput = e => state.hm = Number(e.target.value);
$('guides').onchange = e => state.guides = e.target.checked;
$('reroll').onclick = triggerReroll;
$('wake').onclick = mintSeed;
canvas.ondblclick = triggerReroll;

let R = 170;
function resize() {
  R = state.size === 'compact' ? 170 : 380;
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
  state.simSeconds += dt * state.speed;
  const t = state.simSeconds;
  const minIdx = Math.floor(t / 60);
  const s = t % 60;

  // Automatic 2-4 min shift advance at 8s into the shift-change minute
  if (minIdx >= state.shiftStartMin + state.shiftLenMin && s >= 8 && s < 11 && state.manualHandoffAt < t - 4) {
    state.prevActor = state.currentActor;
    state.cooldown = [state.currentActor, ...state.cooldown].slice(0, 4);
    state.shiftIdx++;
    state.shiftStartMin = minIdx;
    state.shiftLenMin = 2 + Math.floor(hash01(state.castSeed, state.shiftIdx * 13 + 1) * 3);
    state.currentActor = drawCastActor(state.castSeed, state.shiftIdx, state.cooldown, state);
  }

  // Occasional simulated GlassLightning flash during Storm for 0.3s flinch
  if (state.wx === 'storm' && t - state.lightningAt > 7.5) state.lightningAt = t;
  const flashAge = t - state.lightningAt;
  const flinch = (state.wx === 'storm' && flashAge >= 0 && flashAge < 0.3) ? flashAge / 0.3 : 0;

  const activeId = state.actorMode === 'auto' ? state.currentActor : state.actorMode;
  const activeMeta = ACTORS.find(a => a.id === activeId);
  const cameoChoice = state.cameoMode === 'auto' ? drawSeededCameo(state.castSeed, minIdx, activeId, state) : state.cameoMode;
  const cameoEv = evalCameo(cameoChoice, s, activeId);

  const C = { x: R, y: R };
  const th = themeFor(state.alt, state.rising, state.wx);
  const hourDeg = ((state.hm / 60) % 12) * 30;
  const minDeg = (state.hm % 60) * 6;
  const secDeg = s * 6;

  ctx.clearRect(0, 0, R * 2, R * 2);
  const layout = drawDialBase(ctx, C, R, th, { ...state, hourDeg, minDeg });
  drawMainHand(ctx, C, R, th, state.style, 'hour', hourDeg);
  drawMainHand(ctx, C, R, th, state.style, 'minute', minDeg);
  drawSecondHand(ctx, C, R, th, state.style, state.wx, secDeg);

  // Handoff relay alpha (either manual 3s or automatic 8s..11s on shift minute)
  let handoffK = null;
  if (t - state.manualHandoffAt >= 0 && t - state.manualHandoffAt < 3) handoffK = (t - state.manualHandoffAt) / 3;
  else if (state.actorMode === 'auto' && minIdx === state.shiftStartMin && state.prevActor && s >= 8 && s < 11) handoffK = (s - 8) / 3;

  const react = { ...(cameoEv ? cameoEv.react : {}), flinch };
  if (cameoEv) drawCameo(ctx, C, R, th, variant, cameoEv, secDeg, s, t, { ...state, actorId: activeId });

  if (handoffK !== null && state.prevActor) {
    if (handoffK < 0.5) drawActor(ctx, C, R, th, variant, state.prevActor, secDeg, s, t, react, state.wx, 1 - handoffK * 2);
    else drawActor(ctx, C, R, th, variant, activeId, secDeg, s, t, react, state.wx, (handoffK - 0.5) * 2);
  } else {
    drawActor(ctx, C, R, th, variant, activeId, secDeg, s, t, react, state.wx, 1);
  }

  const keeper = drawKeeper(ctx, C, R, th, hourDeg);
  drawPinion(ctx, C, R, th);

  // Storm lightning flash overlay
  if (flinch > 0) {
    ctx.fillStyle = `rgba(235,245,255,${0.28 * Math.sin(flinch * Math.PI)})`;
    ctx.beginPath(); ctx.arc(C.x, C.y, R * 0.985, 0, Math.PI * 2); ctx.fill();
  }

  // Update readouts
  $('altV').textContent = `${state.alt.toFixed(1)}°`;
  $('windV').textContent = `${state.wind} km/h`;
  $('moonV').textContent = `${Math.round(state.moon * 100)}%`;
  const hh = Math.floor(state.hm / 60) || 12, mm = state.hm % 60;
  $('hmV').textContent = `${String(hh).padStart(2, '0')}:${String(mm).padStart(2, '0')}`;

  const zone = (s >= 56 || s < 6.5) ? 'Bird 56..6.5s (no handoff/cameo)' :
               handoffK !== null ? `Shift Relay ${(handoffK * 100) | 0}%` :
               (s >= 12 && s < 50) ? 'Cameo 12..50s' : 'Calm buffer';
  const stageOk = activeMeta.rSpan[0] >= 0.58 && activeMeta.rSpan[1] <= 0.89;
  const actorPt = polar(C, R, (activeMeta.rSpan[0] + activeMeta.rSpan[1]) / 2, secDeg);
  const hitKeeper = Math.hypot(actorPt.x - keeper.center.x, actorPt.y - keeper.center.y) < keeper.radius + actorUnit(R) * 0.5;
  const hitPrint = Math.hypot(actorPt.x - layout.printingCenter.x, actorPt.y - layout.printingCenter.y) < layout.printingR + actorUnit(R) * 0.5;

  $('state').innerHTML =
`Variant:   ${VARIANTS.find(x => x.key === variant).label}
Seed:      0x${state.castSeed.toString(16).padStart(8, '0')}  (shift #${state.shiftIdx}, ${state.shiftLenMin}m)
Second:    ${s.toFixed(1)}s  ·  Zone: ${zone}
Actor:     ${activeMeta.en} (${activeMeta.zh})${activeMeta.rare ? ' [RARE]' : ''}
Archetype: ${activeMeta.arch} · Orient: ${activeMeta.orient}
Cameo:     ${cameoEv ? `${cameoEv.cameoId} (${(cameoEv.p * 100) | 0}%)` : cameoChoice === 'none' ? 'none' : `${cameoChoice} (waiting 14s)`}
Cooldown:  [${state.cooldown.join(', ') || 'empty'}]
Stageband: ${activeMeta.rSpan[0].toFixed(2)}R..${activeMeta.rSpan[1].toFixed(2)}R ${stageOk ? 'OK' : '<span class="warn">OUT</span>'} · Keeper: ${hitKeeper ? '<span class="warn">near</span>' : 'clear'} · Date: ${hitPrint ? '<span class="warn">near</span>' : 'clear'}
Telemetry: 此刻推针：${activeMeta.zh} / On the second hand: ${activeMeta.en}`;

  requestAnimationFrame(loop);
}
requestAnimationFrame(loop);
