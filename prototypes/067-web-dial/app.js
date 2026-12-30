// PROTOTYPE (067), throwaway. Never ship.
// Interactive controller for Variants A (Observatory Corners), B (Horological Dock),
// and C (Desk Showcase Frame) with live Open-Meteo, Rehaut scrubbing, keyboard parity,
// GPS privacy share URLs, Screen Wake Lock, and state inspection.

(function () {
  "use strict";

  const P = window.PangmiDial;
  const VARIANTS = [
    { key: "A", name: "Observatory Corners" },
    { key: "B", name: "Horological Dock" },
    { key: "C", name: "Desk Showcase Frame" },
  ];

  const params = new URLSearchParams(location.search);

  function detectLang() {
    const q = params.get("lang");
    if (q === "en" || q === "zh-Hans" || q === "zh-Hant") return q;
    const langs = navigator.languages || [navigator.language || "en"];
    for (const l of langs) {
      const low = l.toLowerCase();
      if (low.includes("hant") || low.includes("-tw") || low.includes("-hk") || low.includes("-mo")) return "zh-Hant";
      if (low.startsWith("zh")) return "zh-Hans";
    }
    return "en";
  }

  function detectInitialCity() {
    const slug = params.get("city");
    if (slug) {
      const found = P.CITIES.find(c => c.slug === slug);
      if (found) return found;
    }
    try {
      const tz = Intl.DateTimeFormat().resolvedOptions().timeZone;
      const byTz = P.CITIES.find(c => c.tz === tz);
      if (byTz) return byTz;
    } catch {}
    return P.CITIES[0]; // Shanghai default showcase city
  }

  const state = {
    variant: ["A", "B", "C"].includes(params.get("variant")) ? params.get("variant") : "A",
    frameMode: "fluid", // fluid | desktop | mobile
    city: detectInitialCity(),
    lang: detectLang(),
    handStyle: P.HAND_STYLES.includes(params.get("style")) ? params.get("style") : "observatory",
    handForm: params.get("form") || "ambient", // classic | ambient | starStream | livingBranch | koiStream | brassExpress
    alwaysDark: params.get("dark") === "1",
    companionsEnabled: true,
    residentIdx: 0,
    actorIdx: 0,
    moverIdx: 0,
    presetKey: "live", // live | freezingSnow | rainStorm | clearMild | hotMelting | starryNight | mistDawn
    liveSnapshot: null,
    liveStatus: "loading",
    scrubOffsetSec: (parseInt(params.get("scrubDays") || "0", 10) || 0) * 86400,
    isScrubbing: false,
    telemetryOpen: false,
    wakeLockActive: false,
    wakeLockSentinel: null,
    modal: null, // null | settings | places | share | shortcuts | scenes | state
    keeperHop: 0,
    minuteMoverAnim: null,
    minuteBounceDeg: 0,
    phase: 0,
    fps: 30,
    reducedMotion: window.matchMedia("(prefers-reduced-motion: reduce)").matches,
    lastActivityAt: Date.now(),
    lastAriaMinute: -1,
  };

  const el = {
    shell: document.getElementById("shell"),
    app: document.getElementById("app"),
    dialWrap: document.getElementById("dialWrap"),
    canvas: document.getElementById("dial"),
    ariaLive: document.getElementById("ariaLive"),
    scrubPill: document.getElementById("scrubPill"),
    scrubText: document.getElementById("scrubText"),
    telemetryA: document.getElementById("telemetryA"),
    telemetryB: document.getElementById("telemetryB"),
    railC: document.getElementById("railC"),
    modalBackdrop: document.getElementById("modalBackdrop"),
    modalCard: document.getElementById("modalCard"),
    toast: document.getElementById("toast"),
    protoLabel: document.getElementById("protoLabel"),
  };

  const renderer = new P.WebDialRenderer(el.canvas);

  function cityName(c) {
    return state.lang === "zh-Hant" ? c.hant : state.lang === "zh-Hans" ? c.hans : c.en;
  }

  let toastTimer = null;
  function showToast(msg) {
    el.toast.textContent = msg;
    el.toast.classList.add("show");
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => el.toast.classList.remove("show"), 2200);
  }

  function markActivity() {
    state.lastActivityAt = Date.now();
    el.app.classList.remove("hud-idle");
  }

  // Load real Open-Meteo weather directly from browser
  async function refreshWeather() {
    state.liveStatus = "fetching";
    try {
      state.liveSnapshot = await P.fetchOpenMeteo(state.city.lat, state.city.lon);
      state.liveStatus = "ok";
    } catch (e) {
      state.liveStatus = `offline (${e.message})`;
    }
    syncChrome();
  }

  function currentWeather(displayDate) {
    if (state.presetKey !== "live") {
      const pr = P.WEATHER_PRESETS[state.presetKey];
      return {
        temp: pr.temp, feelsLike: pr.feelsLike, wmo: pr.wmo, category: pr.category,
        wind: pr.wind, humidity: pr.humidity, pressure: pr.pressure, precipProb: pr.precipProb,
        forecastMarks: pr.precipProb >= 30 ? [
          { ahead: 1, isSnow: pr.category === "snow", prob: pr.precipProb / 100 },
          { ahead: 2, isSnow: pr.category === "snow", prob: pr.precipProb / 100 },
          { ahead: 4, isSnow: pr.category === "snow", prob: 0.55 },
        ] : [],
        thermalMarks: Array.from({ length: 11 }, (_, i) => ({
          ahead: i + 1, feelsLike: pr.feelsLike + Math.sin(i * 0.6) * 3,
        })),
        freshness: "preset",
        sunAltOverride: pr.sunAltOverride,
      };
    }
    const resolved = P.resolveWeatherAt(state.liveSnapshot, displayDate);
    if (resolved) return resolved;
    // Fallback while fetching or offline
    return {
      temp: 18, feelsLike: 18, wmo: 1, category: "clear",
      wind: 8, humidity: 54, pressure: 1016, precipProb: 10,
      forecastMarks: [], thermalMarks: Array.from({ length: 11 }, (_, i) => ({ ahead: i + 1, feelsLike: 18 + Math.sin(i * 0.5) * 2.5 })),
      freshness: "loading",
    };
  }

  function resolveEffectiveLivingHand(weather, sky) {
    if (state.handForm === "classic") return null;
    if (P.LIVING_HANDS.includes(state.handForm)) return state.handForm;
    // Ambient selection
    if (sky.sunAltitude < -3) return "starStream";
    if (weather.category === "rain" || weather.category === "storm") return "koiStream";
    return null; // Classic during clear/mild ambient rotation slot
  }

  function buildFrame(now) {
    const displayDate = new Date(now.getTime() + state.scrubOffsetSec * 1000);
    const weather = currentWeather(displayDate);
    const sky = P.computeSky(displayDate, state.city.lat, state.city.lon);
    if (weather.sunAltOverride != null) {
      sky.sunAltitude = weather.sunAltOverride;
      sky.sunHourAngle = weather.sunAltOverride < 0 ? 2.6 : -0.45;
    }
    const theme = P.resolveTheme(sky.sunAltitude, sky.sunRising, weather.category, state.alwaysDark);
    const clock = P.localClockParts(displayDate, state.city.tz);
    const printing = P.formatPrinting(displayDate, state.city.tz, state.lang, sky.solarLonDeg);
    const effectiveLivingHand = resolveEffectiveLivingHand(weather, sky);

    return {
      displayDate, weather, sky, theme, clock, printing,
      lang: state.lang,
      effectiveStyle: state.handStyle,
      effectiveLivingHand,
      resident: P.RESIDENTS[state.residentIdx],
      actor: P.ACTORS[state.actorIdx],
      companionsEnabled: state.companionsEnabled,
      reducedMotion: state.reducedMotion,
      isScrubbing: state.isScrubbing,
      scrubOffsetSec: state.scrubOffsetSec,
      keeperHop: state.keeperHop,
      minuteMoverAnim: state.minuteMoverAnim,
      minuteBounceDeg: state.minuteBounceDeg,
      phase: state.phase,
    };
  }

  function buildShareURL() {
    const u = new URL(location.href);
    u.search = "";
    u.searchParams.set("variant", state.variant);
    if (state.city.slug) {
      u.searchParams.set("city", state.city.slug);
    } else {
      // Ticket 065 GPS privacy guard: 0.1° (~11 km) rounding
      u.searchParams.set("lat", (Math.round(state.city.lat * 10) / 10).toFixed(1));
      u.searchParams.set("lon", (Math.round(state.city.lon * 10) / 10).toFixed(1));
      u.searchParams.set("name", cityName(state.city));
      u.searchParams.set("tz", state.city.tz);
    }
    u.searchParams.set("style", state.handStyle);
    u.searchParams.set("form", state.handForm);
    u.searchParams.set("lang", state.lang);
    if (state.alwaysDark) u.searchParams.set("dark", "1");
    if (Math.abs(state.scrubOffsetSec) >= 86400) {
      u.searchParams.set("scrubDays", String(Math.round(state.scrubOffsetSec / 86400)));
    }
    return u.toString();
  }

  function renderTelemetryHTML(frame, includeControls) {
    const outfit = P.keeperOutfit(frame.weather.feelsLike);
    const prop = P.keeperProp(frame.weather.category, frame.weather.temp);
    return `
      <div class="tCard">
        <h4><span>${cityName(state.city)}</span><span>${state.presetKey === "live" ? "Live Open-Meteo" : P.WEATHER_PRESETS[state.presetKey].label}</span></h4>
        <div class="tGrid">
          <div class="tMetric"><span class="k">Temperature</span><span class="v">${Math.round(frame.weather.temp)}°C</span></div>
          <div class="tMetric"><span class="k">Feels Like (体感)</span><span class="v">${Math.round(frame.weather.feelsLike)}°C</span></div>
          <div class="tMetric"><span class="k">Wind / Humidity</span><span class="v">${Math.round(frame.weather.wind)} km/h · ${Math.round(frame.weather.humidity)}%</span></div>
          <div class="tMetric"><span class="k">Pressure</span><span class="v">${Math.round(frame.weather.pressure)} hPa</span></div>
        </div>
      </div>
      <div class="tCard">
        <h4><span>Astronomy &amp; Calendar</span><span>${frame.printing.solarTerm}</span></h4>
        <div class="tGrid">
          <div class="tMetric"><span class="k">Solar Altitude</span><span class="v">${frame.sky.sunAltitude.toFixed(1)}°</span></div>
          <div class="tMetric"><span class="k">Moon Phase</span><span class="v">${Math.round(frame.sky.moonPhaseAngle)}°</span></div>
          <div class="tMetric"><span class="k">Gregorian</span><span class="v">${frame.printing.gregorian}</span></div>
          <div class="tMetric"><span class="k">Chinese Lunar</span><span class="v">${frame.printing.lunar}</span></div>
        </div>
      </div>
      <div class="tCard">
        <h4><span>Keeper &amp; Dial Life</span><span>${frame.resident}</span></h4>
        <div class="tGrid">
          <div class="tMetric"><span class="k">Outfit / Prop</span><span class="v">${outfit} · ${prop}</span></div>
          <div class="tMetric"><span class="k">Style / Form</span><span class="v">${state.handStyle} · ${state.handForm}</span></div>
        </div>
      </div>
      ${includeControls ? `
      <div class="tCard">
        <h4><span>Quick Switch</span><span>Desk Rail</span></h4>
        <div class="chipRow" style="margin-bottom:8px;">
          ${P.HAND_STYLES.map(s => `<button type="button" class="chip ${state.handStyle === s ? "on" : ""}" data-act="style" data-val="${s}">${s}</button>`).join("")}
        </div>
        <div class="chipRow">
          <button type="button" class="chip" data-act="modal" data-val="places">Places</button>
          <button type="button" class="chip ${state.wakeLockActive ? "on" : ""}" data-act="wake">Wake Lock</button>
          <button type="button" class="chip" data-act="full">Fullscreen</button>
          <button type="button" class="chip" data-act="modal" data-val="share">Share</button>
          <button type="button" class="chip" data-act="modal" data-val="settings">Settings</button>
        </div>
      </div>` : ""}
    `;
  }

  function syncChrome() {
    el.app.dataset.variant = state.variant;
    el.canvas.lang = state.lang;
    const vObj = VARIANTS.find(v => v.key === state.variant);
    el.protoLabel.textContent = `${vObj.key} (${vObj.name})`;

    document.querySelectorAll(".variant-only").forEach(node => {
      node.style.display = node.dataset.for === state.variant ? "" : "none";
    });

    const frame = buildFrame(new Date());
    const tempStr = `${Math.round(frame.weather.temp)}°`;
    const isLive = state.presetKey === "live";

    // Variant A labels
    document.getElementById("cityLabelA").textContent = `${cityName(state.city)} · ${tempStr}`;
    document.getElementById("dotA").className = `dot ${isLive ? "live" : "preset"}`;
    document.getElementById("btnWakeA").classList.toggle("active", state.wakeLockActive);
    document.getElementById("btnTelemetryA").classList.toggle("active", state.telemetryOpen);
    el.telemetryA.classList.toggle("open", state.variant === "A" && state.telemetryOpen);
    if (state.variant === "A" && state.telemetryOpen) {
      el.telemetryA.innerHTML = renderTelemetryHTML(frame, false);
    }

    // Variant B labels
    document.getElementById("cityTitleB").textContent = cityName(state.city);
    document.getElementById("citySubB").textContent = `${tempStr} · ${frame.weather.category} · ${frame.printing.lunar} ${frame.printing.solarTerm}`;
    document.getElementById("btnCityB").textContent = `${cityName(state.city)} ${tempStr}`;
    document.getElementById("btnStyleB").textContent = state.handStyle;
    document.getElementById("btnFormB").textContent = state.handForm;
    document.getElementById("btnWakeB").classList.toggle("active", state.wakeLockActive);
    document.getElementById("btnTelemetryB").classList.toggle("active", state.telemetryOpen);
    el.telemetryB.classList.toggle("open", state.variant === "B" && state.telemetryOpen);
    if (state.variant === "B" && state.telemetryOpen) {
      el.telemetryB.innerHTML = renderTelemetryHTML(frame, false);
    }

    // Variant C rail
    if (state.variant === "C") {
      el.railC.innerHTML = renderTelemetryHTML(frame, true);
      el.railC.classList.toggle("mobile-open", state.telemetryOpen);
    }

    // Scrub pill
    const scrubbed = state.scrubOffsetSec !== 0;
    el.scrubPill.classList.toggle("visible", scrubbed);
    if (scrubbed) {
      const hrs = state.scrubOffsetSec / 3600;
      const label = Math.abs(hrs) >= 24
        ? `${hrs > 0 ? "+" : ""}${Math.round(hrs / 24)}d · ${frame.printing.gregorian}`
        : `${hrs > 0 ? "+" : ""}${hrs.toFixed(1)}h · ${String(frame.clock.h).padStart(2, "0")}:${String(frame.clock.m).padStart(2, "0")}`;
      el.scrubText.textContent = label;
    }

    el.app.classList.toggle("drawer-open", state.telemetryOpen || state.modal != null);
    fitCanvas();
  }

  function openModal(kind) {
    state.modal = kind;
    el.modalBackdrop.classList.add("open");
    el.app.classList.add("drawer-open");
    renderModal();
  }

  function closeModal() {
    state.modal = null;
    el.modalBackdrop.classList.remove("open");
    syncChrome();
  }

  function renderModal() {
    if (!state.modal) return;
    const frame = buildFrame(new Date());
    let body = "";
    if (state.modal === "settings") {
      body = `
        <div class="mHead"><h3>Settings</h3><button class="mClose" data-close>×</button></div>
        <div class="mSection"><label class="secTitle">Hand Style (5 Classic Styles)</label>
          <div class="chipRow">${P.HAND_STYLES.map(s => `<button class="chip ${state.handStyle === s ? "on" : ""}" data-act="style" data-val="${s}">${s}</button>`).join("")}</div>
        </div>
        <div class="mSection"><label class="secTitle">Hand Form (v1 Classic + Ambient + 4 Living Hands)</label>
          <div class="chipRow">${["ambient", "classic", ...P.LIVING_HANDS].map(f => `<button class="chip ${state.handForm === f ? "on" : ""}" data-act="form" data-val="${f}">${f}</button>`).join("")}</div>
        </div>
        <div class="mSection"><label class="secTitle">Hour-Hand Resident (k)</label>
          <div class="chipRow">${P.RESIDENTS.map((r, i) => `<button class="chip ${state.residentIdx === i ? "on" : ""}" data-act="resident" data-val="${i}">${r}</button>`).join("")}</div>
        </div>
        <div class="mSection"><label class="secTitle">Language &amp; Polarity</label>
          <div class="chipRow">
            ${["en", "zh-Hans", "zh-Hant"].map(l => `<button class="chip ${state.lang === l ? "on" : ""}" data-act="lang" data-val="${l}">${l}</button>`).join("")}
            <button class="chip ${state.alwaysDark ? "on" : ""}" data-act="dark">Always Dark</button>
            <button class="chip ${state.companionsEnabled ? "on" : ""}" data-act="companions">Dial Companions</button>
          </div>
        </div>
        <div class="mSection" style="font-size:11px;color:var(--muted);border-top:1px solid rgba(255,255,255,.08);padding-top:10px;">
          Weather data by <a href="https://open-meteo.com" target="_blank" style="color:var(--gold)">Open-Meteo.com</a> (CC BY 4.0) ·
          Get the native <a href="https://github.com/darlingtld/PangmiClock/releases" target="_blank" style="color:var(--gold)">iOS / iPadOS / Apple Watch App</a> for Home Screen widgets &amp; StandBy.
        </div>`;
    } else if (state.modal === "places") {
      body = `
        <div class="mHead"><h3>Places (Bundled Index + Opt-In GPS)</h3><button class="mClose" data-close>×</button></div>
        <div class="mSection" style="display:flex;gap:8px;">
          <input id="citySearch" class="mInput" placeholder="Search Shanghai / 上海 / 东京 / New York...">
          <button class="pill" data-act="geolocate" style="flex:none;">Locate</button>
        </div>
        <div class="cityList" id="cityList">
          ${P.CITIES.map(c => `<div class="cityRow ${state.city.slug === c.slug ? "selected" : ""}" data-act="city" data-val="${c.slug}">
            <span><strong>${cityName(c)}</strong> <span style="color:var(--muted);font-size:11px;">${c.tz}</span></span>
            <span style="color:var(--muted);font-size:11px;">${c.lat.toFixed(1)}, ${c.lon.toFixed(1)}</span>
          </div>`).join("")}
        </div>`;
    } else if (state.modal === "share") {
      const shareUrl = buildShareURL();
      body = `
        <div class="mHead"><h3>Share Web Dial Scene</h3><button class="mClose" data-close>×</button></div>
        <div class="mSection"><label class="secTitle">Privacy-guarded link (city slug or 0.1° rounded coords)</label>
          <input class="mInput" readonly value="${shareUrl}" id="shareInput">
        </div>
        <div class="chipRow"><button class="pill active" data-act="copyShare">Copy Link</button></div>`;
    } else if (state.modal === "scenes") {
      body = `
        <div class="mHead"><h3>Weather &amp; Lighting Test Scenes (Prototype)</h3><button class="mClose" data-close>×</button></div>
        <div class="mSection"><label class="secTitle">Switch between Live Open-Meteo and extreme states</label>
          <div class="chipRow">
            ${Object.entries(P.WEATHER_PRESETS).map(([k, v]) => `<button class="chip ${state.presetKey === k ? "on" : ""}" data-act="preset" data-val="${k}">${v.label}</button>`).join("")}
          </div>
        </div>
        <div class="mSection"><label class="secTitle">Trigger Dial Life Actions</label>
          <div class="chipRow">
            <button class="chip" data-act="pokeKeeper">Poke Keeper</button>
            <button class="chip" data-act="pokeMinute">Minute-Hand Mover (m)</button>
            <button class="chip" data-act="rerollActor">Second-Hand Actor (r)</button>
            <button class="chip" data-act="swapResident">Swap Resident (k)</button>
          </div>
        </div>`;
    } else if (state.modal === "shortcuts") {
      body = `
        <div class="mHead"><h3>Keyboard Shortcuts</h3><button class="mClose" data-close>×</button></div>
        <pre class="statePre">← / →           Scrub ±15 minutes (Wheel also scrubs)
Shift + ← / →   Almanac Scrub ±1 day (Shift + Wheel)
Esc / 0         Return to live time
t               Toggle Telemetry
c               Cycle city
r               Reroll Second-Hand Actor
m               Preview Minute-Hand Mover
k               Swap Hour-Hand Resident
f               Toggle Fullscreen Desk Clock
w               Toggle Screen Wake Lock
s / p           Settings / Places
1 / 2 / 3       Switch Prototype Variants A / B / C</pre>`;
    } else if (state.modal === "state") {
      const snapshot = {
        variant: state.variant,
        frameMode: state.frameMode,
        city: state.city.slug || `${state.city.lat.toFixed(1)},${state.city.lon.toFixed(1)}`,
        weatherSource: state.presetKey === "live" ? `live-open-meteo (${state.liveStatus})` : `preset:${state.presetKey}`,
        tempC: Math.round(frame.weather.temp),
        feelsLikeC: Math.round(frame.weather.feelsLike),
        outfit: P.keeperOutfit(frame.weather.feelsLike),
        prop: P.keeperProp(frame.weather.category, frame.weather.temp),
        solarAltitudeDeg: Number(frame.sky.sunAltitude.toFixed(2)),
        darkness: Number(frame.theme.darkness.toFixed(2)),
        handStyle: state.handStyle,
        handForm: state.handForm,
        effectiveLivingHand: frame.effectiveLivingHand,
        resident: frame.resident,
        actor: frame.actor,
        scrubOffsetSec: state.scrubOffsetSec,
        wakeLockActive: state.wakeLockActive,
        reducedMotion: state.reducedMotion,
        ctxFilterUsed: false,
        dprCapped: Math.min(window.devicePixelRatio || 1, 2.5),
        targetFps: state.isScrubbing ? 60 : state.reducedMotion ? 1 : 30,
      };
      body = `
        <div class="mHead"><h3>Prototype State Inspector</h3><button class="mClose" data-close>×</button></div>
        <pre class="statePre">${JSON.stringify(snapshot, null, 2)}</pre>`;
    }
    el.modalCard.innerHTML = body;
    const search = document.getElementById("citySearch");
    if (search) {
      search.focus();
      search.addEventListener("input", () => {
        const q = search.value.trim().toLowerCase();
        document.querySelectorAll("#cityList .cityRow").forEach(row => {
          const c = P.CITIES.find(x => x.slug === row.dataset.val);
          const hay = `${c.en} ${c.hans} ${c.hant} ${c.pinyin}`.toLowerCase();
          row.style.display = !q || hay.includes(q) ? "" : "none";
        });
      });
    }
  }

  async function toggleWakeLock() {
    if (!("wakeLock" in navigator)) {
      showToast("Screen Wake Lock unavailable in this browser");
      return;
    }
    if (state.wakeLockActive && state.wakeLockSentinel) {
      await state.wakeLockSentinel.release().catch(() => {});
      state.wakeLockSentinel = null;
      state.wakeLockActive = false;
      showToast("Keep Screen On: Off");
      syncChrome();
      return;
    }
    try {
      state.wakeLockSentinel = await navigator.wakeLock.request("screen");
      state.wakeLockActive = true;
      state.wakeLockSentinel.addEventListener("release", () => {
        state.wakeLockActive = false;
        syncChrome();
      });
      showToast("Keep Screen On: Active");
    } catch {
      showToast("Wake Lock blocked until direct user tap");
    }
    syncChrome();
  }

  function toggleFullscreen() {
    if (!document.fullscreenElement) {
      document.documentElement.requestFullscreen?.().catch(() => showToast("Fullscreen unavailable"));
    } else {
      document.exitFullscreen?.();
    }
  }

  function triggerKeeperHop() {
    state.keeperHop = 1;
    showToast(`Keeper (${P.RESIDENTS[state.residentIdx]}) hopped`);
  }

  function triggerMinuteMover() {
    state.moverIdx = (state.moverIdx + 1) % P.MOVERS.length;
    state.minuteMoverAnim = { mover: P.MOVERS[state.moverIdx], progress: 0 };
    showToast(`Minute-Hand Mover: ${P.MOVERS[state.moverIdx]}`);
  }

  function rerollActor() {
    state.actorIdx = (state.actorIdx + 1) % P.ACTORS.length;
    showToast(`Second-Hand Actor: ${P.ACTORS[state.actorIdx]}`);
  }

  function swapResident() {
    state.residentIdx = (state.residentIdx + 1) % P.RESIDENTS.length;
    showToast(`Hour-Hand Resident: ${P.RESIDENTS[state.residentIdx]}`);
    syncChrome();
  }

  function setVariant(vKey) {
    state.variant = vKey;
    const u = new URL(location.href);
    u.searchParams.set("variant", vKey);
    history.replaceState(null, "", u.toString());
    syncChrome();
  }

  function fitCanvas() {
    const rect = el.dialWrap.getBoundingClientRect();
    const bottomReserve = state.variant === "B" ? 148 : 88;
    const topReserve = state.frameMode === "mobile" || rect.width < 520 ? 58 : 28;
    const availW = Math.max(200, rect.width - 16);
    const availH = Math.max(200, rect.height - bottomReserve - topReserve);
    const size = Math.floor(Math.min(availW, availH));
    renderer.resize(size);
    // Keep vertical centering balanced above bottom chrome
    el.canvas.style.transform = `translateY(${Math.round((topReserve - bottomReserve) / 4)}px)`;
  }

  new ResizeObserver(() => fitCanvas()).observe(el.dialWrap);

  // Unified pointer/touch Rehaut scrubbing + direct Keeper/Minute/Double-tap gestures
  let dragStartAngle = 0;
  let lastTapTime = 0;
  let longPressTimer = null;

  function pointerCoords(e) {
    const rect = el.canvas.getBoundingClientRect();
    return { x: e.clientX - rect.left, y: e.clientY - rect.top, C: rect.width / 2, R: (rect.width / 2) * P.LAYOUT.dialScale };
  }

  el.canvas.addEventListener("pointerdown", e => {
    markActivity();
    const { x, y, C, R } = pointerCoords(e);
    const dx = x - C, dy = y - C;
    const dist = Math.hypot(dx, dy);

    // Check Keeper Carriage hit first
    const hit = renderer.keeperHit;
    if (hit && Math.hypot(x - hit.x, y - hit.y) <= hit.r) {
      longPressTimer = setTimeout(() => {
        swapResident();
        longPressTimer = null;
      }, 450);
      return;
    }

    // Outer Rehaut ring drag (0.76R..1.08R): 1 rev = 12 hours
    if (dist >= R * 0.74 && dist <= R * 1.10) {
      state.isScrubbing = true;
      el.canvas.classList.add("dragging");
      el.canvas.setPointerCapture(e.pointerId);
      dragStartAngle = Math.atan2(dy, dx);
      syncChrome();
      return;
    }

    // Double-tap / double-click on face -> Second-Hand Actor relay
    const now = Date.now();
    if (now - lastTapTime < 320) {
      rerollActor();
      lastTapTime = 0;
    } else {
      lastTapTime = now;
    }
  });

  el.canvas.addEventListener("pointermove", e => {
    markActivity();
    if (!state.isScrubbing) return;
    const { x, y, C } = pointerCoords(e);
    const ang = Math.atan2(y - C, x - C);
    let delta = ang - dragStartAngle;
    if (delta > Math.PI) delta -= Math.PI * 2;
    if (delta < -Math.PI) delta += Math.PI * 2;
    dragStartAngle = ang;
    state.scrubOffsetSec += (delta / (Math.PI * 2)) * 12 * 3600;
    syncChrome();
  });

  el.canvas.addEventListener("pointerup", e => {
    if (longPressTimer) {
      clearTimeout(longPressTimer);
      longPressTimer = null;
      triggerKeeperHop();
    }
    if (state.isScrubbing) {
      state.isScrubbing = false;
      el.canvas.classList.remove("dragging");
      syncChrome();
    }
  });

  el.canvas.addEventListener("contextmenu", e => {
    const { x, y } = pointerCoords(e);
    const hit = renderer.keeperHit;
    if (hit && Math.hypot(x - hit.x, y - hit.y) <= hit.r) {
      e.preventDefault();
      swapResident();
    }
  });

  // Wheel / trackpad Time-Scrubbing (±15m, Shift = ±1d)
  el.canvas.addEventListener("wheel", e => {
    e.preventDefault();
    markActivity();
    const dir = e.deltaY > 0 ? 1 : -1;
    state.scrubOffsetSec += dir * (e.shiftKey ? 86400 : 900);
    syncChrome();
  }, { passive: false });

  // Action delegation for drawers, rail, and modals
  document.addEventListener("click", e => {
    markActivity();
    if (e.target === el.modalBackdrop || e.target.closest("[data-close]")) {
      closeModal();
      return;
    }
    const actNode = e.target.closest("[data-act]");
    if (!actNode) return;
    const act = actNode.dataset.act;
    const val = actNode.dataset.val;
    if (act === "style") { state.handStyle = val; syncChrome(); renderModal(); }
    else if (act === "form") { state.handForm = val; syncChrome(); renderModal(); }
    else if (act === "resident") { state.residentIdx = parseInt(val, 10); syncChrome(); renderModal(); }
    else if (act === "lang") { state.lang = val; syncChrome(); renderModal(); }
    else if (act === "dark") { state.alwaysDark = !state.alwaysDark; syncChrome(); renderModal(); }
    else if (act === "companions") { state.companionsEnabled = !state.companionsEnabled; syncChrome(); renderModal(); }
    else if (act === "preset") { state.presetKey = val; syncChrome(); renderModal(); }
    else if (act === "city") {
      state.city = P.CITIES.find(c => c.slug === val) || state.city;
      state.presetKey = "live";
      refreshWeather();
      closeModal();
    } else if (act === "geolocate") {
      if (!navigator.geolocation) { showToast("Geolocation unavailable"); return; }
      navigator.geolocation.getCurrentPosition(pos => {
        state.city = {
          slug: null, en: "Current Location", hans: "当前位置", hant: "目前位置",
          lat: pos.coords.latitude, lon: pos.coords.longitude,
          tz: Intl.DateTimeFormat().resolvedOptions().timeZone || "UTC",
        };
        state.presetKey = "live";
        refreshWeather();
        closeModal();
      }, () => showToast("Location permission declined"), { enableHighAccuracy: false, timeout: 10000, maximumAge: 300000 });
    } else if (act === "copyShare") {
      const url = buildShareURL();
      navigator.clipboard?.writeText(url).catch(() => {});
      showToast("Shareable URL copied");
    } else if (act === "modal") { openModal(val); }
    else if (act === "wake") { toggleWakeLock(); }
    else if (act === "full") { toggleFullscreen(); }
    else if (act === "pokeKeeper") { triggerKeeperHop(); }
    else if (act === "pokeMinute") { triggerMinuteMover(); }
    else if (act === "rerollActor") { rerollActor(); }
    else if (act === "swapResident") { swapResident(); }
  });

  // Wire Variant A / B / C buttons
  document.getElementById("btnCityA").onclick = () => openModal("places");
  document.getElementById("btnTelemetryA").onclick = () => { state.telemetryOpen = !state.telemetryOpen; syncChrome(); };
  document.getElementById("btnWakeA").onclick = toggleWakeLock;
  document.getElementById("btnFullA").onclick = toggleFullscreen;
  document.getElementById("btnShareA").onclick = () => openModal("share");
  document.getElementById("btnSettingsA").onclick = () => openModal("settings");

  document.getElementById("cityTitleB").onclick = () => openModal("places");
  document.getElementById("btnCityB").onclick = () => openModal("places");
  document.getElementById("btnStyleB").onclick = () => {
    const i = (P.HAND_STYLES.indexOf(state.handStyle) + 1) % P.HAND_STYLES.length;
    state.handStyle = P.HAND_STYLES[i];
    syncChrome();
  };
  document.getElementById("btnFormB").onclick = () => {
    const forms = ["ambient", "classic", ...P.LIVING_HANDS];
    state.handForm = forms[(forms.indexOf(state.handForm) + 1) % forms.length];
    syncChrome();
  };
  document.getElementById("btnTelemetryB").onclick = () => { state.telemetryOpen = !state.telemetryOpen; syncChrome(); };
  document.getElementById("btnWakeB").onclick = toggleWakeLock;
  document.getElementById("btnFullB").onclick = toggleFullscreen;
  document.getElementById("btnShareB").onclick = () => openModal("share");
  document.getElementById("btnSettingsB").onclick = () => openModal("settings");

  document.getElementById("btnRailMobileC").onclick = () => { state.telemetryOpen = !state.telemetryOpen; syncChrome(); };
  document.getElementById("btnSettingsMobileC").onclick = () => openModal("settings");

  document.getElementById("btnDayBack").onclick = () => { state.scrubOffsetSec -= 86400; syncChrome(); };
  document.getElementById("btnDayFwd").onclick = () => { state.scrubOffsetSec += 86400; syncChrome(); };
  document.getElementById("btnReturnLive").onclick = () => { state.scrubOffsetSec = 0; syncChrome(); };

  // Prototype Switcher Bar
  document.getElementById("protoPrev").onclick = () => {
    const idx = (VARIANTS.findIndex(v => v.key === state.variant) + VARIANTS.length - 1) % VARIANTS.length;
    setVariant(VARIANTS[idx].key);
  };
  document.getElementById("protoNext").onclick = () => {
    const idx = (VARIANTS.findIndex(v => v.key === state.variant) + 1) % VARIANTS.length;
    setVariant(VARIANTS[idx].key);
  };
  document.querySelectorAll("#protoBar [data-frame]").forEach(btn => {
    btn.onclick = () => {
      state.frameMode = btn.dataset.frame;
      el.shell.className = state.frameMode === "fluid" ? "" : `frame-${state.frameMode}`;
      document.querySelectorAll("#protoBar [data-frame]").forEach(b => b.classList.toggle("on", b === btn));
      setTimeout(fitCanvas, 60);
    };
  });
  document.getElementById("btnProtoScenes").onclick = () => openModal("scenes");
  document.getElementById("btnProtoState").onclick = () => openModal("state");

  // Full keyboard parity (ClockScreen.swift + Web Dial bindings)
  window.addEventListener("keydown", e => {
    if (["INPUT", "TEXTAREA"].includes(document.activeElement?.tagName)) return;
    markActivity();
    if (e.key === "Escape") {
      if (state.modal) closeModal();
      else { state.scrubOffsetSec = 0; syncChrome(); }
    } else if (e.key === "0") { state.scrubOffsetSec = 0; syncChrome(); }
    else if (e.key === "ArrowLeft") { state.scrubOffsetSec -= e.shiftKey ? 86400 : 900; syncChrome(); }
    else if (e.key === "ArrowRight") { state.scrubOffsetSec += e.shiftKey ? 86400 : 900; syncChrome(); }
    else if (e.key === "t") { state.telemetryOpen = !state.telemetryOpen; syncChrome(); }
    else if (e.key === "c") {
      const i = (P.CITIES.indexOf(state.city) + 1) % P.CITIES.length;
      state.city = P.CITIES[i];
      state.presetKey = "live";
      refreshWeather();
    } else if (e.key === "r") { rerollActor(); }
    else if (e.key === "m") { triggerMinuteMover(); }
    else if (e.key === "k") { swapResident(); }
    else if (e.key === "f") { toggleFullscreen(); }
    else if (e.key === "w") { toggleWakeLock(); }
    else if (e.key === "s") { openModal("settings"); }
    else if (e.key === "p") { openModal("places"); }
    else if (e.key === "?") { openModal("shortcuts"); }
    else if (e.key === "1") { setVariant("A"); }
    else if (e.key === "2") { setVariant("B"); }
    else if (e.key === "3") { setVariant("C"); }
  });

  document.addEventListener("fullscreenchange", () => {
    el.app.classList.toggle("is-fullscreen", Boolean(document.fullscreenElement));
    fitCanvas();
  });

  document.addEventListener("visibilitychange", async () => {
    if (document.visibilityState === "visible" && state.wakeLockActive && "wakeLock" in navigator) {
      try { state.wakeLockSentinel = await navigator.wakeLock.request("screen"); } catch {}
    }
  });

  window.addEventListener("pointermove", markActivity, { passive: true });
  window.addEventListener("resize", fitCanvas);

  // Adaptive frame clock (30 fps passive, 60 fps active scrub/mover, 1 Hz reduced motion, paused when hidden)
  let lastDraw = 0;
  function loop(ts) {
    requestAnimationFrame(loop);
    if (document.hidden) return;
    const active = state.isScrubbing || state.keeperHop > 0 || state.minuteMoverAnim != null;
    const minInterval = state.reducedMotion ? 1000 : active ? 16 : 33;
    if (ts - lastDraw < minInterval) return;
    const dt = Math.min(0.1, (ts - lastDraw) / 1000 || 0.033);
    lastDraw = ts;

    state.phase += dt;
    if (state.keeperHop > 0) state.keeperHop = Math.max(0, state.keeperHop - dt * 2.2);
    if (state.minuteMoverAnim) {
      state.minuteMoverAnim.progress += dt * 0.7;
      const p = state.minuteMoverAnim.progress;
      state.minuteBounceDeg = p > 0.45 && p < 0.85 ? Math.sin((p - 0.45) * 28) * Math.exp(-(p - 0.45) * 6) * 2.8 : 0;
      if (p >= 1) { state.minuteMoverAnim = null; state.minuteBounceDeg = 0; }
    }

    // Auto-hide HUD after 4s idle
    if (Date.now() - state.lastActivityAt > 4000 && !state.telemetryOpen && !state.modal) {
      el.app.classList.add("hud-idle");
    }

    const now = new Date();
    const frame = buildFrame(now);
    renderer.draw(frame);

    // Throttled DialSpeech accessibility summary (once per minute)
    const minStamp = Math.floor(frame.displayDate.getTime() / 60000);
    if (minStamp !== state.lastAriaMinute) {
      state.lastAriaMinute = minStamp;
      const summary = `${String(frame.clock.h).padStart(2, "0")}:${String(frame.clock.m).padStart(2, "0")}. ${cityName(state.city)}, ${Math.round(frame.weather.temp)} degrees, ${frame.weather.category}. ${frame.printing.gregorian}, ${frame.printing.lunar}, ${frame.printing.solarTerm}.`;
      el.canvas.setAttribute("aria-label", summary);
      el.ariaLive.textContent = summary;
    }
  }

  // Boot
  syncChrome();
  refreshWeather();
  requestAnimationFrame(loop);
})();
