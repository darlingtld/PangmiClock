// PROTOTYPE (046), throwaway. Never ship.
// Interactive controller for Dial Life Theater: 5 residents, 4 moods, rain umbrellas, and Minute-Hand Living Props.

const $ = id => document.getElementById(id);
const dialCanvas = $('dial');
const dialCtx = dialCanvas.getContext('2d');
const loupeCanvas = $('loupe');
const loupeCtx = loupeCanvas.getContext('2d');

const DPR = Math.min(window.devicePixelRatio || 1, 2);
const DIAL_SIZE = 540;
dialCanvas.width = DIAL_SIZE * DPR;
dialCanvas.height = DIAL_SIZE * DPR;
dialCanvas.style.width = DIAL_SIZE + 'px';
dialCanvas.style.height = DIAL_SIZE + 'px';

const LOUPE_SIZE = 150;
loupeCanvas.width = LOUPE_SIZE * DPR;
loupeCanvas.height = LOUPE_SIZE * DPR;

const RESIDENTS = ['pangmiCat', 'keeper', 'littleBear', 'littleFox', 'littleRabbit'];
const initialVar = (new URLSearchParams(location.search).get('variant') || 'A').toUpperCase();
const state = {
  variant: DIAL_LIFE_VARIANTS[initialVar] ? initialVar : 'A',
  scene: 'sunnyLaundry',
  resident: 'pangmiCat',
  mood: 'peekBehind',
  hourDeg: 302,
  minDeg: 84,
  wind: 14,
  rainActor: 'mouse',
  sweepMin: false,
  wakeBounce: 0,
  loupeFocus: 'resident', // 'resident' | 'prop'
  t: 0,
};

let lastFocus = { anchor: { x: 270, y: 270 }, keeperSize: 45, propCenter: { x: 350, y: 270 } };

function setVariant(v) {
  if (!DIAL_LIFE_VARIANTS[v]) return;
  state.variant = v;
  const u = new URL(location.href);
  u.searchParams.set('variant', v);
  history.replaceState(null, '', u);
  $('vlabel').textContent = DIAL_LIFE_VARIANTS[v].name;
}

$('prev').onclick = () => {
  const keys = Object.keys(DIAL_LIFE_VARIANTS);
  setVariant(keys[(keys.indexOf(state.variant) + keys.length - 1) % keys.length]);
};
$('next').onclick = () => {
  const keys = Object.keys(DIAL_LIFE_VARIANTS);
  setVariant(keys[(keys.indexOf(state.variant) + 1) % keys.length]);
};

function swapResident() {
  const next = RESIDENTS[(RESIDENTS.indexOf(state.resident) + 1) % RESIDENTS.length];
  state.resident = next;
  $('resident').value = next;
  state.wakeBounce = 1.0;
}

window.addEventListener('keydown', e => {
  if (e.key === 'ArrowLeft') $('prev').click();
  if (e.key === 'ArrowRight') $('next').click();
  if (e.key === 'k' || e.key === 'K') swapResident();
});

$('mood').querySelectorAll('button').forEach(btn => {
  btn.onclick = () => {
    $('mood').querySelectorAll('button').forEach(b => b.classList.remove('on'));
    btn.classList.add('on');
    state.mood = btn.dataset.v;
  };
});

$('scene').onchange = e => {
  state.scene = e.target.value;
  state.wind = SCENES[state.scene].wind;
  $('wind').value = state.wind;
};
$('resident').onchange = e => { state.resident = e.target.value; state.wakeBounce = 0.8; };
$('hourDeg').oninput = e => { state.hourDeg = parseFloat(e.target.value); };
$('minDeg').oninput = e => { state.minDeg = parseFloat(e.target.value); };
$('wind').oninput = e => { state.wind = parseFloat(e.target.value); };
$('rainActor').onchange = e => { state.rainActor = e.target.value; };
$('sweepMinBtn').onclick = () => {
  state.sweepMin = !state.sweepMin;
  $('sweepMinBtn').classList.toggle('gold', state.sweepMin);
};
$('swapResBtn').onclick = swapResident;
$('wakeBtn').onclick = () => {
  state.wakeBounce = 1.0;
  if (state.mood === 'boredSleep') {
    state.mood = 'sing';
    $('mood').querySelectorAll('button').forEach(b => b.classList.toggle('on', b.dataset.v === 'sing'));
  }
};

loupeCanvas.onclick = () => {
  state.loupeFocus = state.loupeFocus === 'resident' ? 'prop' : 'resident';
  $('loupeTitle').textContent = state.loupeFocus === 'resident'
    ? '2.2× Resident & Carriage Loupe'
    : '2.2× Minute-Hand Living Prop Loupe';
};

dialCanvas.onclick = e => {
  const rect = dialCanvas.getBoundingClientRect();
  const x = e.clientX - rect.left, y = e.clientY - rect.top;
  if (Math.hypot(x - lastFocus.anchor.x, y - lastFocus.anchor.y) < lastFocus.keeperSize * 1.25) {
    $('wakeBtn').click();
  }
};

let prevTs = performance.now();
function tick(now) {
  const dt = Math.min(0.05, (now - prevTs) / 1000);
  prevTs = now;
  state.t += dt;

  if (state.sweepMin) {
    state.minDeg = (state.minDeg + dt * 36) % 360;
    $('minDeg').value = state.minDeg.toFixed(0);
  }
  if (state.wakeBounce > 0) {
    state.wakeBounce = Math.max(0, state.wakeBounce - dt / 0.65);
  }

  dialCtx.save();
  dialCtx.setTransform(DPR, 0, 0, DPR, 0, 0);
  dialCtx.fillStyle = '#000000';
  dialCtx.fillRect(0, 0, DIAL_SIZE, DIAL_SIZE);
  const C = { x: DIAL_SIZE / 2, y: DIAL_SIZE / 2 };
  const R = DIAL_SIZE * 0.455;
  const res = renderDialLife(dialCtx, C, R, state);
  lastFocus = { anchor: res.anchor, keeperSize: res.keeperSize, propCenter: res.propInfo.center || { x: C.x + R * 0.4, y: C.y } };
  dialCtx.restore();

  // Render 2.2x Loupe
  const target = state.loupeFocus === 'resident'
    ? { x: lastFocus.anchor.x, y: lastFocus.anchor.y - lastFocus.keeperSize * 0.18 }
    : { x: lastFocus.propCenter.x, y: lastFocus.propCenter.y + R * 0.04 };
  loupeCtx.save();
  loupeCtx.setTransform(DPR, 0, 0, DPR, 0, 0);
  loupeCtx.fillStyle = '#080B10';
  loupeCtx.fillRect(0, 0, LOUPE_SIZE, LOUPE_SIZE);
  loupeCtx.translate(LOUPE_SIZE / 2, LOUPE_SIZE / 2);
  loupeCtx.scale(2.15, 2.15);
  loupeCtx.translate(-target.x, -target.y);
  renderDialLife(loupeCtx, C, R, state);
  loupeCtx.restore();

  $('hourDegV').textContent = `${state.hourDeg.toFixed(0)}°`;
  $('minDegV').textContent = `${state.minDeg.toFixed(0)}°`;
  $('windV').textContent = `${state.wind.toFixed(0)}`;

  const sinM = Math.abs(Math.sin(deg2rad(state.minDeg)));
  $('state').textContent =
`Variant:   ${DIAL_LIFE_VARIANTS[state.variant].name}
Resident:  ${state.resident} · Mood: ${state.mood}
Scene:     ${state.scene} · Wind: ${state.wind} km/h
Min Prop:  ${res.propInfo.prop || 'none'} (alpha ${(res.propInfo.alpha * 100).toFixed(0)}%, |sin|=${sinM.toFixed(2)})
Summary:   ${DIAL_LIFE_VARIANTS[state.variant].desc}`;

  requestAnimationFrame(tick);
}

setVariant(state.variant);
requestAnimationFrame(tick);
