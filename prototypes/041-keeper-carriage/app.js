// PROTOTYPE (041), throwaway. Never ship.
// Interactive stage controller: 360-degree drag with damped gravity pendulum,
// minute crossing animation, direct Keeper tap dip, 2.8x watchmaker loupe, and A/B/C switcher.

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

const initialVar = (new URLSearchParams(location.search).get('variant') || 'A').toUpperCase();
const state = {
  variant: CARRIAGE_VARIANTS[initialVar] ? initialVar : 'A',
  compare: 'fused',
  style: 'observatory',
  hourDeg: 305,
  minuteDeg: 58,
  sunAlt: -15,
  outfit: 'content',
  vignette: 'stand',
  surface: 'app',
  umbrella: false,
  autoSweep: false,
  crossing: false,
  crossProgress: 0,
  tapBounce: 0,
  // Damped pendulum physics
  swingRad: 0,
  swingVel: 0,
  lastHourDeg: 305,
  t: 0,
};

let lastAnchor = { x: DIAL_SIZE / 2, y: DIAL_SIZE / 2 };
let lastKeeperSize = 45;

function setVariant(v) {
  if (!CARRIAGE_VARIANTS[v]) return;
  state.variant = v;
  const u = new URL(location.href);
  u.searchParams.set('variant', v);
  history.replaceState(null, '', u);
  $('vlabel').textContent = CARRIAGE_VARIANTS[v].name;
}

$('prev').onclick = () => {
  const keys = Object.keys(CARRIAGE_VARIANTS);
  setVariant(keys[(keys.indexOf(state.variant) + keys.length - 1) % keys.length]);
};
$('next').onclick = () => {
  const keys = Object.keys(CARRIAGE_VARIANTS);
  setVariant(keys[(keys.indexOf(state.variant) + 1) % keys.length]);
};
window.addEventListener('keydown', e => {
  if (e.key === 'ArrowLeft') $('prev').click();
  if (e.key === 'ArrowRight') $('next').click();
});

function wireSeg(id, key, onPick) {
  const el = $(id);
  el.querySelectorAll('button').forEach(btn => {
    btn.onclick = () => {
      el.querySelectorAll('button').forEach(b => b.classList.remove('on'));
      btn.classList.add('on');
      if (onPick) onPick(btn);
      else state[key] = btn.dataset.v;
    };
  });
}

wireSeg('compare', 'compare');
wireSeg('vignette', 'vignette');
wireSeg('surface', 'surface');
wireSeg('phase', null, btn => { state.sunAlt = parseFloat(btn.dataset.alt); });

$('style').onchange = e => { state.style = e.target.value; };
$('outfit').onchange = e => { state.outfit = e.target.value; };
$('umbrella').onchange = e => { state.umbrella = e.target.checked; };
$('hourDeg').oninput = e => { state.hourDeg = parseFloat(e.target.value); };

$('sweepBtn').onclick = () => {
  state.autoSweep = !state.autoSweep;
  $('sweepBtn').classList.toggle('gold', state.autoSweep);
};
$('crossBtn').onclick = () => {
  state.crossing = true;
  state.crossProgress = 0;
};
$('tapBtn').onclick = () => {
  state.tapBounce = 1.0;
  state.swingVel += 1.6;
};

// Direct dial drag to scrub Hour Hand + click Keeper to tap
let dragging = false;
let dragStartAngle = 0;
let dragStartHour = 0;
let dragMoved = false;

function pointerAngle(e) {
  const rect = dialCanvas.getBoundingClientRect();
  const x = e.clientX - rect.left - DIAL_SIZE / 2;
  const y = e.clientY - rect.top - DIAL_SIZE / 2;
  return { deg: (Math.atan2(y, x) * 180 / Math.PI + 450) % 360, x: e.clientX - rect.left, y: e.clientY - rect.top };
}

dialCanvas.addEventListener('pointerdown', e => {
  const p = pointerAngle(e);
  dragging = true;
  dragMoved = false;
  dragStartAngle = p.deg;
  dragStartHour = state.hourDeg;
  dialCanvas.setPointerCapture(e.pointerId);
});

dialCanvas.addEventListener('pointermove', e => {
  if (!dragging) return;
  const p = pointerAngle(e);
  let delta = p.deg - dragStartAngle;
  if (delta > 180) delta -= 360;
  if (delta < -180) delta += 360;
  if (Math.abs(delta) > 2) dragMoved = true;
  state.hourDeg = (dragStartHour + delta + 360) % 360;
  $('hourDeg').value = state.hourDeg.toFixed(1);
});

dialCanvas.addEventListener('pointerup', e => {
  if (!dragging) return;
  dragging = false;
  if (!dragMoved) {
    const p = pointerAngle(e);
    if (Math.hypot(p.x - lastAnchor.x, p.y - lastAnchor.y) < lastKeeperSize * 1.15) {
      $('tapBtn').click();
    }
  }
});

let prevTs = performance.now();
function tick(now) {
  const dt = Math.min(0.05, (now - prevTs) / 1000);
  prevTs = now;
  state.t += dt;

  if (state.autoSweep && !dragging) {
    state.hourDeg = (state.hourDeg + dt * 52) % 360;
    $('hourDeg').value = state.hourDeg.toFixed(1);
  }

  if (state.crossing) {
    state.crossProgress += dt / 2.2;
    state.minuteDeg = (state.hourDeg - 32 + state.crossProgress * 64 + 360) % 360;
    if (state.crossProgress >= 1) state.crossing = false;
  }

  if (state.tapBounce > 0) {
    state.tapBounce = Math.max(0, state.tapBounce - dt / 0.72);
  }

  // Gravity pendulum physics coupled to angular velocity of Hour Hand
  let dHour = state.hourDeg - state.lastHourDeg;
  if (dHour > 180) dHour -= 360;
  if (dHour < -180) dHour += 360;
  state.lastHourDeg = state.hourDeg;

  const angVel = dHour / Math.max(dt, 0.008); // deg/sec
  const targetTilt = Math.max(-14, Math.min(14, -angVel * 0.045)) * Math.PI / 180;
  const calmBreath = 0.012 * Math.sin(state.t * 1.7);
  const k = 38, damp = 7.5;
  const acc = (targetTilt + calmBreath - state.swingRad) * k - state.swingVel * damp;
  state.swingVel += acc * dt;
  state.swingRad = Math.max(-0.245, Math.min(0.245, state.swingRad + state.swingVel * dt));

  // Render main dial
  dialCtx.save();
  dialCtx.setTransform(DPR, 0, 0, DPR, 0, 0);
  dialCtx.fillStyle = '#000000';
  dialCtx.fillRect(0, 0, DIAL_SIZE, DIAL_SIZE);
  const C = { x: DIAL_SIZE / 2, y: DIAL_SIZE / 2 };
  const R = DIAL_SIZE * 0.455;
  const res = renderFullScene(dialCtx, C, R, state);
  lastAnchor = res.anchor;
  lastKeeperSize = res.keeperSize;
  dialCtx.restore();

  // Render 2.8x Watchmaker Loupe centered directly on the Keeper Carriage!
  loupeCtx.save();
  loupeCtx.setTransform(DPR, 0, 0, DPR, 0, 0);
  loupeCtx.fillStyle = '#080B10';
  loupeCtx.fillRect(0, 0, LOUPE_SIZE, LOUPE_SIZE);
  const zoom = 2.05;
  loupeCtx.translate(LOUPE_SIZE / 2, LOUPE_SIZE / 2);
  loupeCtx.scale(zoom, zoom);
  loupeCtx.translate(-lastAnchor.x, -lastAnchor.y + lastKeeperSize * 0.30);
  renderFullScene(loupeCtx, C, R, state);
  loupeCtx.restore();

  $('hourDegV').textContent = `${state.hourDeg.toFixed(0)}°`;
  $('state').textContent =
`Variant:   ${CARRIAGE_VARIANTS[state.variant].name}
Mode:      ${state.compare === 'fused' ? 'Keeper Carriage Fusion' : 'Old Detached Baseline'}
Style:     ${state.style} · Surface: ${state.surface}
Anchor:    ${state.compare === 'fused' ? (state.surface === 'compact' ? '0.34R (tip 0.60R)' : '0.38R (tip 0.56R)') : '0.47R (tip 0.52R)'}
Pendulum:  ${(state.swingRad * 180 / Math.PI).toFixed(1)}°  · Vignette: ${state.vignette}
Layering:  ${state.compare === 'fused' ? 'Blade → Rear → Keeper → Front Lip → Over-Lip Legs → Minute' : 'Hour → Minute → Keeper (pasted on top)'}
Summary:   ${CARRIAGE_VARIANTS[state.variant].desc}`;

  requestAnimationFrame(tick);
}

setVariant(state.variant);
requestAnimationFrame(tick);
