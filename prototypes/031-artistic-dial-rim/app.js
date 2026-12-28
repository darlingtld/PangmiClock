// PROTOTYPE 031 · Interactive Artistic Rim stage with live bezel scrubbing & tilt sheen

const $ = id => document.getElementById(id);
const canvas = $('dial'), ctx = canvas.getContext('2d');

let variant = (new URLSearchParams(location.search).get('variant') || 'A').toUpperCase();
if (!['A', 'B', 'C'].includes(variant)) variant = 'A';

const state = {
  style: 'observatory', alt: -14, rising: false, season: 'autumn', wx: 'clear', wind: 18,
  speed: 1, halo: true, t: 0, simMinutes: 610, // 10:10
  scrubAngle: 0, scrubPulse: 0, dragging: false, lastDragAng: 0,
  tiltX: 0.6, tiltY: -0.4,
};

function setVariant(v) {
  variant = v;
  $('vlabel').textContent = RIM_VARIANTS.find(x => x.key === v).label;
  const url = new URL(location.href); url.searchParams.set('variant', v);
  history.replaceState(null, '', url);
}
setVariant(variant);
$('prev').onclick = () => setVariant(RIM_VARIANTS[(RIM_VARIANTS.findIndex(x => x.key === variant) + 2) % 3].key);
$('next').onclick = () => setVariant(RIM_VARIANTS[(RIM_VARIANTS.findIndex(x => x.key === variant) + 1) % 3].key);
window.addEventListener('keydown', e => {
  if (['INPUT', 'SELECT', 'TEXTAREA'].includes(document.activeElement.tagName)) return;
  if (e.key === 'ArrowLeft') $('prev').click();
  if (e.key === 'ArrowRight') $('next').click();
});

$('style').onchange = e => state.style = e.target.value;
$('alt').oninput = e => state.alt = Number(e.target.value);
$('season').onchange = e => state.season = e.target.value;
$('wx').onchange = e => state.wx = e.target.value;
$('wind').oninput = e => state.wind = Number(e.target.value);
$('halo').onchange = e => state.halo = e.target.checked;

$('presets').querySelectorAll('button').forEach(b => b.onclick = () => {
  $('presets').querySelectorAll('button').forEach(x => x.classList.remove('on'));
  b.classList.add('on');
  state.alt = Number(b.dataset.alt);
  state.rising = b.dataset.r === '1';
  $('alt').value = String(state.alt);
});
$('speed').querySelectorAll('button').forEach(b => b.onclick = () => {
  $('speed').querySelectorAll('button').forEach(x => x.classList.remove('on'));
  b.classList.add('on');
  state.speed = Number(b.dataset.v);
});

// Canvas sizing: full pure-black square with room for the outer artistic halo (up to 1.13R)
const SIZE = 620, R = 262, C = { x: SIZE / 2, y: SIZE / 2 };
const dpr = Math.min(2, devicePixelRatio || 1);
canvas.style.width = canvas.style.height = SIZE + 'px';
canvas.width = canvas.height = Math.round(SIZE * dpr);
ctx.setTransform(dpr, 0, 0, dpr, 0, 0);

function pointerAngle(e) {
  const rect = canvas.getBoundingClientRect();
  return Math.atan2(e.clientY - rect.top - C.y, e.clientX - rect.left - C.x) * 180 / Math.PI;
}

canvas.addEventListener('pointerdown', e => {
  const rect = canvas.getBoundingClientRect();
  const dist = Math.hypot(e.clientX - rect.left - C.x, e.clientY - rect.top - C.y);
  if (dist >= R * 0.72) {
    state.dragging = true;
    state.lastDragAng = pointerAngle(e);
    canvas.setPointerCapture(e.pointerId);
  }
});
canvas.addEventListener('pointermove', e => {
  const rect = canvas.getBoundingClientRect();
  state.tiltX = (e.clientX - rect.left - C.x) / R;
  state.tiltY = (e.clientY - rect.top - C.y) / R;
  if (!state.dragging) return;
  const ang = pointerAngle(e);
  let delta = ang - state.lastDragAng;
  if (delta > 180) delta -= 360;
  if (delta < -180) delta += 360;
  state.lastDragAng = ang;
  state.scrubAngle = (state.scrubAngle + delta) % 360;
  state.simMinutes = (state.simMinutes + delta * 0.5 + 720) % 720;
  state.scrubPulse = 1.0;
});
canvas.addEventListener('pointerup', () => state.dragging = false);

let last = performance.now();
function loop(now) {
  const dt = Math.min(0.1, (now - last) / 1000);
  last = now;
  state.t += dt * state.speed;
  state.scrubPulse = Math.max(0, state.scrubPulse - dt * 2.2);

  const th = themeFor(state.alt, state.rising, state.wx);
  const hourDeg = ((state.simMinutes / 60) % 12) * 30;
  const minDeg = (state.simMinutes % 60) * 6;
  const secDeg = (state.t * 6) % 360;

  ctx.clearRect(0, 0, SIZE, SIZE);
  ctx.fillStyle = '#000000';
  ctx.fillRect(0, 0, SIZE, SIZE);

  const rimState = { ...state, secDeg };

  // 1. Outer artistic halo / wreath / orrery painted cleanly into the pure-black surround (0.985R..1.12R)
  if (variant === 'A') drawVariantAOuter(ctx, C, R, th, rimState);
  else if (variant === 'B') drawVariantBOuter(ctx, C, R, th, rimState);
  else drawVariantCOuter(ctx, C, R, th, rimState);

  // 2. Classic PangmiClock dial inside 0.985R (drawDialBase calls ctx.save()+clip without restore, so balance it!)
  drawDialBase(ctx, C, R, th, {
    alt: state.alt, rising: state.rising, wx: state.wx, moon: 0.78, fest: '', guides: false, hourDeg, minDeg,
  });

  // 3. Rehaut interior artistry overlay (0.928R..0.985R, stays neatly clipped inside 0.985R)
  if (variant === 'A') drawVariantARehautOverlay(ctx, C, R, th, rimState);
  else if (variant === 'C') drawVariantCRehautOverlay(ctx, C, R, th, rimState);

  // 4. Hands + Keeper + Pinion
  drawMainHand(ctx, C, R, th, state.style, 'hour', hourDeg);
  drawMainHand(ctx, C, R, th, state.style, 'minute', minDeg);
  drawSecondHand(ctx, C, R, th, state.style, state.wx, secDeg);
  drawKeeper(ctx, C, R, th, hourDeg);
  drawPinion(ctx, C, R, th);
  ctx.restore(); // balance drawDialBase's ctx.save() + 0.985R clip so next frame draws outer halo cleanly!

  $('altV').textContent = `${state.alt.toFixed(1)}°`;
  $('windV').textContent = `${state.wind} km/h`;
  const hh = Math.floor(state.simMinutes / 60) || 12, mm = Math.floor(state.simMinutes % 60);
  $('state').textContent =
`Variant:   ${RIM_VARIANTS.find(x => x.key === variant).label}
Style:     ${state.style}  ·  Time: ${String(hh).padStart(2, '0')}:${String(mm).padStart(2, '0')}
Sun Alt:   ${state.alt.toFixed(1)}° (${state.alt < -3 ? 'Night' : state.alt < 12 ? (state.rising ? 'Dawn' : 'Dusk') : 'Day'})
Season:    ${state.season}  ·  Wind: ${state.wind} km/h
Halo Zone: 0.985R..1.11R (zero intrusion inside 0.928R dial)
Bezel Rot: ${state.scrubAngle.toFixed(1)}° ${state.dragging ? '(SCRUBBING)' : '(idle)'}`;

  requestAnimationFrame(loop);
}
requestAnimationFrame(loop);
