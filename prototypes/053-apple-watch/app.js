// PROTOTYPE 053 · Interactive state controller & floating variant switcher (?variant=A|B|C)

(() => {
  const { VARIANTS, drawWatchDial, drawInfographFace, drawModularFace, drawSmartStackPanel } = window.WatchProto;
  const ORDER = ['A', 'B', 'C'];

  const params = new URLSearchParams(location.search);
  const initV = ORDER.includes(params.get('variant')) ? params.get('variant') : 'A';

  const state = {
    variant: initV,
    scene: 'clearDay',
    displayMode: 'active', // active | aodMin | aodSec
    tier: 'pass',          // pass | free
    lang: 'zh-Hans',       // zh-Hans | zh-Hant | en
    resident: 'keeper',
    handForm: 'classic',
    scrubMode: 'forecast', // forecast | almanac
    crownOffset: 0,
    settingsOpen: false,
    renderMode: 'fullColor', // fullColor | accented
    accentColor: '#D9A84E',
    sec: 18,
    anim: 0,
    pokePulse: 0,
  };

  const els = {
    w40: document.getElementById('w40'),
    w46: document.getElementById('w46'),
    w49: document.getElementById('w49'),
    faceInfograph: document.getElementById('faceInfograph'),
    faceModular: document.getElementById('faceModular'),
    faceUltra: document.getElementById('faceUltra'),
    smartStack: document.getElementById('smartStack'),
    scene: document.getElementById('scene'),
    resident: document.getElementById('resident'),
    handForm: document.getElementById('handForm'),
    crown: document.getElementById('crown'),
    crownV: document.getElementById('crownV'),
    doubleTapBtn: document.getElementById('doubleTapBtn'),
    settingsBtn: document.getElementById('settingsBtn'),
    dialModeTag: document.getElementById('dialModeTag'),
    compModeTag: document.getElementById('compModeTag'),
    stateBox: document.getElementById('state'),
    vlabel: document.getElementById('vlabel'),
    prev: document.getElementById('prev'),
    next: document.getElementById('next'),
  };

  function bindSeg(id, key, onChange) {
    const root = document.getElementById(id);
    root.querySelectorAll('button').forEach((btn) => {
      btn.addEventListener('click', () => {
        root.querySelectorAll('button').forEach((b) => b.classList.remove('on'));
        btn.classList.add('on');
        state[key] = btn.dataset.v;
        if (onChange) onChange(state[key]);
        render();
      });
    });
  }

  function setVariant(v) {
    state.variant = v;
    const url = new URL(location.href);
    url.searchParams.set('variant', v);
    history.replaceState(null, '', url);
    render();
  }

  function updateCrownBounds() {
    if (state.scrubMode === 'forecast') {
      els.crown.min = -12;
      els.crown.max = 36;
    } else {
      els.crown.min = -180;
      els.crown.max = 180;
    }
    state.crownOffset = 0;
    els.crown.value = 0;
  }

  function triggerDoubleTap() {
    if (state.settingsOpen) {
      state.settingsOpen = false;
    } else if (state.crownOffset !== 0) {
      state.crownOffset = 0;
      els.crown.value = 0;
    } else {
      state.pokePulse = 1.0;
    }
    render();
  }

  bindSeg('displayMode', 'displayMode');
  bindSeg('tierMode', 'tier');
  bindSeg('langMode', 'lang');
  bindSeg('scrubMode', 'scrubMode', updateCrownBounds);
  bindSeg('renderMode', 'renderMode');
  bindSeg('accentColor', 'accentColor');

  els.scene.addEventListener('change', () => { state.scene = els.scene.value; render(); });
  els.resident.addEventListener('change', () => { state.resident = els.resident.value; render(); });
  els.handForm.addEventListener('change', () => { state.handForm = els.handForm.value; render(); });
  els.crown.addEventListener('input', () => { state.crownOffset = Number(els.crown.value); render(); });
  els.doubleTapBtn.addEventListener('click', triggerDoubleTap);
  els.settingsBtn.addEventListener('click', () => { state.settingsOpen = !state.settingsOpen; render(); });

  // Direct watch canvas interactions: click = poke/return-live, wheel = Digital Crown scrub
  [els.w40, els.w46, els.w49].forEach((c) => {
    c.addEventListener('click', triggerDoubleTap);
    c.addEventListener('wheel', (e) => {
      e.preventDefault();
      const step = e.deltaY > 0 ? 1 : -1;
      const min = Number(els.crown.min), max = Number(els.crown.max);
      state.crownOffset = Math.max(min, Math.min(max, state.crownOffset + step));
      els.crown.value = state.crownOffset;
      render();
    }, { passive: false });
  });

  els.prev.addEventListener('click', () => {
    const i = (ORDER.indexOf(state.variant) + ORDER.length - 1) % ORDER.length;
    setVariant(ORDER[i]);
  });
  els.next.addEventListener('click', () => {
    const i = (ORDER.indexOf(state.variant) + 1) % ORDER.length;
    setVariant(ORDER[i]);
  });

  window.addEventListener('keydown', (e) => {
    if (['INPUT', 'SELECT', 'TEXTAREA'].includes(document.activeElement.tagName)) return;
    if (e.key === 'ArrowLeft') els.prev.click();
    else if (e.key === 'ArrowRight') els.next.click();
    else if (e.key === 'a' || e.key === 'A') {
      const next = state.displayMode === 'active' ? 'aodMin' : state.displayMode === 'aodMin' ? 'aodSec' : 'active';
      state.displayMode = next;
      document.querySelectorAll('#displayMode button').forEach((b) => b.classList.toggle('on', b.dataset.v === next));
      render();
    } else if (e.key === 'd' || e.key === 'D') {
      triggerDoubleTap();
    }
  });

  function render() {
    const v = VARIANTS[state.variant];
    els.vlabel.textContent = `Variant ${v.key} · ${v.name}`;
    els.crownV.textContent = state.crownOffset === 0
      ? 'Live'
      : `${state.crownOffset > 0 ? '+' : ''}${state.crownOffset}${state.scrubMode === 'forecast' ? 'h' : 'd'}`;

    els.dialModeTag.textContent = state.displayMode === 'active'
      ? 'Wrist-Up · 30 fps · 1 Hz stepped seconds'
      : state.displayMode === 'aodMin'
        ? 'Always-On (isLuminanceReduced) · .minutes · Mono'
        : 'Always-On (LTPO3 opportunistic) · .seconds · Mono';

    els.compModeTag.textContent = `${state.renderMode === 'fullColor' ? '.fullColor' : `.accented (${state.accentColor})`} · ${state.tier === 'pass' ? 'Observatory Pass' : 'Free Offline'}`;

    drawWatchDial(els.w40, state);
    drawWatchDial(els.w46, state);
    drawWatchDial(els.w49, state);
    drawInfographFace(els.faceInfograph, state);
    drawModularFace(els.faceModular, state, false);
    drawModularFace(els.faceUltra, state, true);
    drawSmartStackPanel(els.smartStack, state);

    els.stateBox.textContent = [
      `variant      : ${v.key} (${v.name})`,
      `layout       : ${v.summary}`,
      `display      : ${state.displayMode} | tier=${state.tier} | lang=${state.lang}`,
      `hands/res    : ${state.handForm} / ${state.resident}`,
      `crown scrub  : ${state.scrubMode} (${els.crownV.textContent})`,
      `complication : ${state.renderMode} (no .vibrant on watchOS)`,
      `bundle/kinds : com.pangmiclock.app.watchkitapp.widgets`,
      `               PangmiWatchKeeper | PangmiWatchDial`,
    ].join('\n');
  }

  let last = performance.now();
  function tick(now) {
    const dt = (now - last) / 1000;
    last = now;
    if (state.displayMode === 'active' || state.displayMode === 'aodSec') {
      state.sec = (state.sec + dt) % 60;
      state.anim += dt;
    }
    if (state.pokePulse > 0) {
      state.pokePulse = Math.max(0, state.pokePulse - dt * 2.8);
    }
    render();
    requestAnimationFrame(tick);
  }

  render();
  requestAnimationFrame(tick);
})();
