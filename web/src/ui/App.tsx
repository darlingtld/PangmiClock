import { useEffect, useMemo, useRef, useState } from "preact/hooks";
import {
  ALL_HAND_STYLES,
  ALL_RESIDENTS,
  V1_LIVING_HANDS,
  V1_MINUTE_MOVERS,
  airQualityHourAt,
  aqScrubWindow,
  buildDialSpeechSummary,
  cityBySlug,
  cityDisplayName,
  civilParts,
  computeDayEphemeris,
  computeSky,
  coolingForCategory,
  defaultCityForTimeZone,
  deriveAtmosphericProfile,
  fourPillars,
  ganZhi,
  handFormName,
  handStyleName,
  isFreezingPrecipitationCode,
  keeperOutfitForFeelsLike,
  keeperPropFor,
  lunarDate,
  makeDialPrinting,
  nearestBundledCity,
  resolveDialTheme,
  resolveHandStyle,
  resolveLivingHand,
  resolveSecondActor,
  resolveWeatherFace,
  searchBundledCities,
  solarTerm,
  solarTermName,
  thermalBandForFeelsLike,
  warmthFraction,
  wearsMaskForAir,
  weatherCategoryFromWmo,
  weatherCategoryName,
  zodiacName,
  type AirQualitySnapshot,
  type DialLanguage,
  type HandForm,
  type HandRotationCadence,
  type HandStyleMode,
  type WeatherCategory,
  type WeatherFace,
  type WeatherSnapshot,
  civilDayBounds,
} from "../core";
import { WebDialRenderer, type DialFrame, type MinuteMoverAnimation } from "../dial";
import {
  fetchAirQuality,
  fetchAirQualityWindow,
  fetchArchiveWindow,
  fetchForecast,
  reverseGeocodeBigDataCloud,
  searchOpenMeteoCities,
  type GeocodedCity,
} from "./openMeteo";
import {
  AQ_REFRESH_TTL_MS,
  ARCHIVE_REFRESH_TTL_MS,
  FORECAST_REFRESH_TTL_MS,
  loadCachedAirQuality,
  loadCachedAirQualityWindow,
  loadCachedSnapshot,
  loadSavedPlaces,
  loadSettings,
  requestPersistentStorage,
  saveCachedAirQuality,
  saveCachedAirQualityWindow,
  saveCachedSnapshot,
  savePlaces,
  saveSettings,
  type SavedPlace,
  type WebSettings,
} from "./storage";
import { buildShareUrl, parseSessionUrl } from "./urlState";
import { WakeLockController } from "./wakeLock";

type ModalKind = null | "places" | "settings" | "share" | "shortcuts";

function initialPlaceForSession(saved: SavedPlace[], lang: DialLanguage): SavedPlace {
  if (saved[0]) return saved[0];
  const tz = Intl.DateTimeFormat().resolvedOptions().timeZone || "Asia/Shanghai";
  const entry = defaultCityForTimeZone(tz);
  return {
    slug: entry.slug,
    name: cityDisplayName(entry, lang),
    latitude: entry.lat,
    longitude: entry.lon,
    timeZone: entry.tz,
  };
}

function formatClockHM(date: Date | null, timeZone: string): string {
  if (!date) return "--:--";
  return new Intl.DateTimeFormat("en-GB", {
    timeZone,
    hour: "2-digit",
    minute: "2-digit",
    hour12: false,
  }).format(date);
}

export function App() {
  const urlOverrides = useMemo(() => parseSessionUrl(window.location.search), []);

  const [savedPlaces, setSavedPlaces] = useState<SavedPlace[]>(() => loadSavedPlaces());
  const [settings, setSettings] = useState<WebSettings>(() => {
    const stored = loadSettings();
    return {
      ...stored,
      language: urlOverrides.language ?? stored.language,
      handStyle: urlOverrides.style ?? stored.handStyle,
      handForm: urlOverrides.form ?? stored.handForm,
      alwaysDark: urlOverrides.alwaysDark ?? stored.alwaysDark,
    };
  });
  const [activePlace, setActivePlace] = useState<SavedPlace>(() =>
    urlOverrides.place ?? initialPlaceForSession(loadSavedPlaces(), urlOverrides.language ?? loadSettings().language),
  );

  const [forecast, setForecast] = useState<WeatherSnapshot | null>(() =>
    loadCachedSnapshot(activePlace.latitude, activePlace.longitude, false),
  );
  const [archive, setArchive] = useState<WeatherSnapshot | null>(() =>
    loadCachedSnapshot(activePlace.latitude, activePlace.longitude, true),
  );
  const [airQuality, setAirQuality] = useState<AirQualitySnapshot | null>(() =>
    loadCachedAirQuality(activePlace.latitude, activePlace.longitude),
  );
  const [scrubAirQuality, setScrubAirQuality] = useState<AirQualitySnapshot | null>(null);

  const [scrubOffsetSec, setScrubOffsetSec] = useState<number>(() => (urlOverrides.scrubDays ?? 0) * 86_400);
  const [telemetryOpen, setTelemetryOpen] = useState(false);
  const [modal, setModal] = useState<ModalKind>(null);
  const [hudIdle, setHudIdle] = useState(false);
  const [isFullscreen, setIsFullscreen] = useState(false);
  const [wakeLockActive, setWakeLockActive] = useState(false);
  const [residentIdx, setResidentIdx] = useState(0);
  const [manualActorIdx, setManualActorIdx] = useState<number | null>(null);
  const [toast, setToast] = useState<string | null>(null);
  const [cityQuery, setCityQuery] = useState("");
  const [remoteCities, setRemoteCities] = useState<GeocodedCity[]>([]);
  const [searchingRemote, setSearchingRemote] = useState(false);
  const [ariaSummary, setAriaSummary] = useState("PangmiClock Web Dial");

  // Mutable animation ref kept completely outside Preact's render loop (spec §8b.1)
  const canvasRef = useRef<HTMLCanvasElement | null>(null);
  const wrapRef = useRef<HTMLDivElement | null>(null);
  const rendererRef = useRef<WebDialRenderer | null>(null);
  const wakeLockRef = useRef<WakeLockController | null>(null);
  const toastTimerRef = useRef<number | null>(null);
  const lastActivityRef = useRef<number>(Date.now());
  const stateRef = useRef({
    settings,
    activePlace,
    forecast,
    archive,
    airQuality,
    scrubAirQuality,
    scrubOffsetSec,
    residentIdx,
    manualActorIdx,
    telemetryOpen,
    modal,
    isScrubbing: false,
    bezelRotationDeg: 0,
    ambientPhase: 0,
    keeperHop: 0,
    vignetteIndex: 0,
    minuteMoverAnim: null as MinuteMoverAnimation | null,
    minuteBounceDeg: 0,
    moverIdx: 0,
    reducedMotion: window.matchMedia("(prefers-reduced-motion: reduce)").matches,
    lastAriaKey: "",
    fixedDate: urlOverrides.fixedDate ?? null,
    debugWeather: urlOverrides.debugWeather ?? null,
    debugWmo: urlOverrides.debugWmo ?? null,
    debugTemp: urlOverrides.debugTemp ?? null,
    debugFeelsLike: urlOverrides.debugFeelsLike ?? null,
    debugWind: urlOverrides.debugWind ?? null,
    debugGust: urlOverrides.debugGust ?? null,
    debugDust: urlOverrides.debugDust ?? null,
    debugPm25: urlOverrides.debugPm25 ?? null,
  });

  stateRef.current.settings = settings;
  stateRef.current.activePlace = activePlace;
  stateRef.current.forecast = forecast;
  stateRef.current.archive = archive;
  stateRef.current.airQuality = airQuality;
  stateRef.current.scrubAirQuality = scrubAirQuality;
  stateRef.current.scrubOffsetSec = scrubOffsetSec;
  stateRef.current.residentIdx = residentIdx;
  stateRef.current.manualActorIdx = manualActorIdx;
  stateRef.current.telemetryOpen = telemetryOpen;
  stateRef.current.modal = modal;

  function flashToast(msg: string): void {
    setToast(msg);
    if (toastTimerRef.current !== null) window.clearTimeout(toastTimerRef.current);
    toastTimerRef.current = window.setTimeout(() => setToast(null), 2200);
  }

  function markActivity(): void {
    lastActivityRef.current = Date.now();
    setHudIdle(false);
    void wakeLockRef.current?.retryIfDesired();
  }

  function updateSetting<K extends keyof WebSettings>(key: K, value: WebSettings[K]): void {
    setSettings((prev) => {
      const next = { ...prev, [key]: value };
      saveSettings(next);
      return next;
    });
  }

  function resolvePlaceLabel(place: SavedPlace, lang: DialLanguage): string {
    if (place.slug) {
      const entry = cityBySlug(place.slug);
      if (entry) return cityDisplayName(entry, lang);
    }
    return place.name;
  }

  function selectPlace(place: SavedPlace, persist = true): void {
    setActivePlace(place);
    if (persist) {
      setSavedPlaces((prev) => {
        const deduped = prev.filter(
          (p) => !(Math.abs(p.latitude - place.latitude) < 0.02 && Math.abs(p.longitude - place.longitude) < 0.02),
        );
        const next = [place, ...deduped].slice(0, 10);
        savePlaces(next);
        return next;
      });
      requestPersistentStorage();
    }
  }

  // Forecast fetching with 30-min localStorage TTL
  useEffect(() => {
    let cancelled = false;
    const cached = loadCachedSnapshot(activePlace.latitude, activePlace.longitude, false);
    setForecast(cached);
    const cachedArchive = loadCachedSnapshot(activePlace.latitude, activePlace.longitude, true);
    setArchive(cachedArchive);

    const cachedAQ = loadCachedAirQuality(activePlace.latitude, activePlace.longitude);
    setAirQuality(cachedAQ);
    setScrubAirQuality(null);

    const hasDebug = Boolean(urlOverrides.debugWeather || urlOverrides.debugWmo !== undefined);
    const shouldFetch = !cached || Date.now() - cached.fetchedAtMs >= FORECAST_REFRESH_TTL_MS;
    if (shouldFetch && !hasDebug) {
      fetchForecast(activePlace.latitude, activePlace.longitude)
        .then((snap) => {
          if (cancelled) return;
          setForecast(snap);
          saveCachedSnapshot(activePlace.latitude, activePlace.longitude, snap, savedPlaces, false);
        })
        .catch(() => {
          // Offline or throttled: cached snapshot continues aging smoothly via WeatherFace.freshness
        });
    }
    const shouldFetchAQ = !cachedAQ || Date.now() - cachedAQ.fetchedAtMs >= AQ_REFRESH_TTL_MS;
    if (shouldFetchAQ && !hasDebug) {
      fetchAirQuality(activePlace.latitude, activePlace.longitude)
        .then((aqSnap) => {
          if (cancelled || !aqSnap) return;
          setAirQuality(aqSnap);
          saveCachedAirQuality(activePlace.latitude, activePlace.longitude, aqSnap);
        })
        .catch(() => {
          // Isolated AQ failure degrades only airQuality to unknown without touching core Forecast freshness
        });
    }
    return () => {
      cancelled = true;
    };
  }, [activePlace.latitude, activePlace.longitude]);

  // Lazy Almanac Scrub 14-day archive + historical AQ window fetch when scrubbed past +72h / -24h
  useEffect(() => {
    if (Math.abs(scrubOffsetSec) < 3 * 86_400 || urlOverrides.debugWeather || urlOverrides.debugWmo !== undefined) return;
    const target = new Date(Date.now() + scrubOffsetSec * 1000);
    let cancelled = false;
    const cached = loadCachedSnapshot(activePlace.latitude, activePlace.longitude, true);
    if (!cached || Date.now() - cached.fetchedAtMs >= ARCHIVE_REFRESH_TTL_MS) {
      fetchArchiveWindow(activePlace.latitude, activePlace.longitude, target)
        .then((snap) => {
          if (cancelled) return;
          setArchive(snap);
          saveCachedSnapshot(activePlace.latitude, activePlace.longitude, snap, savedPlaces, true);
        })
        .catch(() => {});
    }
    const win = aqScrubWindow(target.getTime());
    if (win) {
      const cachedWin = loadCachedAirQualityWindow(activePlace.latitude, activePlace.longitude, win.startIso);
      if (cachedWin) {
        setScrubAirQuality(cachedWin);
      } else {
        fetchAirQualityWindow(activePlace.latitude, activePlace.longitude, win.startIso, win.endIso)
          .then((snap) => {
            if (cancelled || !snap) return;
            setScrubAirQuality(snap);
            saveCachedAirQualityWindow(activePlace.latitude, activePlace.longitude, win.startIso, snap);
          })
          .catch(() => {});
      }
    } else {
      setScrubAirQuality(null);
    }
    return () => {
      cancelled = true;
    };
  }, [Math.round(scrubOffsetSec / 86_400), activePlace.latitude, activePlace.longitude]);

  // Open-Meteo long-tail geocoding fallback when bundled 120-city search yields < 4 hits
  useEffect(() => {
    const q = cityQuery.trim();
    if (modal !== "places" || q.length < 2) {
      setRemoteCities([]);
      return;
    }
    const localHits = searchBundledCities(q, 6);
    if (localHits.length >= 4) {
      setRemoteCities([]);
      return;
    }
    let cancelled = false;
    setSearchingRemote(true);
    const id = window.setTimeout(() => {
      searchOpenMeteoCities(q, settings.language)
        .then((res) => {
          if (!cancelled) setRemoteCities(res);
        })
        .catch(() => {
          if (!cancelled) setRemoteCities([]);
        })
        .finally(() => {
          if (!cancelled) setSearchingRemote(false);
        });
    }, 260);
    return () => {
      cancelled = true;
      window.clearTimeout(id);
    };
  }, [cityQuery, modal, settings.language]);

  // Screen Wake Lock & Fullscreen listeners
  useEffect(() => {
    const wl = new WakeLockController((active) => setWakeLockActive(active));
    wakeLockRef.current = wl;
    const onFs = () => setIsFullscreen(Boolean(document.fullscreenElement));
    document.addEventListener("fullscreenchange", onFs);
    const mq = window.matchMedia("(prefers-reduced-motion: reduce)");
    const onMq = (e: MediaQueryListEvent) => {
      stateRef.current.reducedMotion = e.matches;
    };
    mq.addEventListener("change", onMq);
    return () => {
      wl.destroy();
      document.removeEventListener("fullscreenchange", onFs);
      mq.removeEventListener("change", onMq);
    };
  }, []);

  function resolveFaceFor(displayDate: Date, nowDate: Date, isDaylight: boolean): WeatherFace {
    const s = stateRef.current;
    if (s.debugWeather !== null || s.debugWmo !== null || s.debugTemp !== null || s.debugDust !== null || s.debugPm25 !== null) {
      const temp = s.debugTemp ?? 18;
      const feels = s.debugFeelsLike ?? temp;
      const wmoFromCat: Record<WeatherCategory, number> = {
        clear: 0, partlyCloudy: 2, overcast: 3, mist: 45, rain: 63, snow: 73, storm: 95,
      };
      const wmo = s.debugWmo ?? (s.debugWeather ? wmoFromCat[s.debugWeather] : 0);
      const cat = s.debugWmo !== null ? weatherCategoryFromWmo(wmo) : (s.debugWeather ?? "clear");
      const wind = s.debugWind ?? (cat === "storm" ? 36 : 9);
      const gust = s.debugGust ?? (cat === "storm" ? 58 : null);
      const mm = cat === "storm" ? 12 : cat === "rain" ? 4.5 : cat === "snow" ? 2.0 : 0;
      const hour = {
        timeMs: displayDate.getTime(),
        weatherCode: wmo,
        temperature: temp,
        apparentTemperature: feels,
        precipitationProbability: mm > 0 ? 85 : 5,
        precipitation: mm,
        cloudCover: cat === "clear" ? 8 : cat === "partlyCloudy" ? 40 : 96,
        pressure: cat === "storm" ? 1001 : 1018,
        windSpeed: wind,
        windGusts: gust,
        uvIndex: isDaylight ? 4 : 0,
        humidity: cat === "mist" ? 98 : cat === "rain" || cat === "storm" ? 90 : 52,
      };
      const aqHr =
        s.debugDust !== null || s.debugPm25 !== null
          ? {
              timeMs: displayDate.getTime(),
              pm25: s.debugPm25 ?? (s.debugDust ? 180 : 12),
              pm10: s.debugDust ? Math.max(800, s.debugDust * 0.6) : (s.debugPm25 ?? 20),
              dust: s.debugDust ?? 10,
              aerosolOpticalDepth: s.debugPm25 && s.debugPm25 >= 150 ? 0.9 : 0.4,
            }
          : null;
      const atmosphere = deriveAtmosphericProfile(hour, temp, aqHr, aqHr !== null);
      return {
        outfit: keeperOutfitForFeelsLike(feels),
        prop: keeperPropFor(cat, feels, isDaylight, atmosphere),
        band: thermalBandForFeelsLike(feels),
        category: cat,
        temperature: temp,
        feelsLike: feels,
        freshness: "fresh",
        desaturation: 0,
        warmth: warmthFraction(feels),
        forecast: cat === "rain" || cat === "storm" || cat === "snow"
          ? [
              { hoursAhead: 1, isSnow: cat === "snow" || isFreezingPrecipitationCode(wmo), probability: 0.85 },
              { hoursAhead: 2, isSnow: cat === "snow" || isFreezingPrecipitationCode(wmo), probability: 0.72 },
              { hoursAhead: 4, isSnow: cat === "snow" || isFreezingPrecipitationCode(wmo), probability: 0.50 },
            ]
          : [],
        thermalArc: Array.from({ length: 11 }, (_, i) => {
          const f = feels + Math.sin(i * 0.55) * 3;
          return { hoursAhead: i + 1, feelsLike: f, band: thermalBandForFeelsLike(f) };
        }),
        windSpeed: wind,
        humidity: hour.humidity,
        pressure: hour.pressure,
        precipitationProbability: hour.precipitationProbability,
        atmosphere,
        wearsMask: wearsMaskForAir(atmosphere.airQuality),
      };
    }
    const activeAQ =
      s.scrubOffsetSec !== 0 && s.scrubAirQuality && airQualityHourAt(s.scrubAirQuality, displayDate.getTime())
        ? s.scrubAirQuality
        : s.airQuality;
    return resolveWeatherFace(s.forecast, s.archive, displayDate.getTime(), nowDate.getTime(), activeAQ, isDaylight);
  }

  // Imperative Canvas 2D render loop + ResizeObserver (strictly outside Preact render cycle)
  useEffect(() => {
    const canvas = canvasRef.current;
    const wrap = wrapRef.current;
    if (!canvas || !wrap) return;

    const renderer = new WebDialRenderer(canvas);
    rendererRef.current = renderer;

    const fit = () => {
      const rect = wrap.getBoundingClientRect();
      const topPad = rect.width < 520 ? 58 : 28;
      const bottomPad = 24;
      const size = Math.max(200, Math.floor(Math.min(rect.width - 16, rect.height - topPad - bottomPad)));
      renderer.resize(size);
    };
    const ro = new ResizeObserver(fit);
    ro.observe(wrap);
    fit();

    let rafId = 0;
    let lastDrawTs = 0;

    const tick = (ts: number) => {
      rafId = requestAnimationFrame(tick);
      if (document.hidden) return;
      const s = stateRef.current;
      const activeAnim = s.isScrubbing || s.keeperHop > 0 || s.minuteMoverAnim !== null;
      const minInterval = s.reducedMotion ? 1000 : activeAnim ? 16 : 33;
      if (ts - lastDrawTs < minInterval) return;
      const dt = Math.min(0.1, (ts - lastDrawTs) / 1000 || 0.033);
      lastDrawTs = ts;

      s.ambientPhase += dt;
      if (s.keeperHop > 0) s.keeperHop = Math.max(0, s.keeperHop - dt * 2.2);
      if (s.minuteMoverAnim) {
        s.minuteMoverAnim.progress += dt * 0.65;
        const p = s.minuteMoverAnim.progress;
        s.minuteBounceDeg =
          p > 0.45 && p < 0.85 ? Math.sin((p - 0.45) * 28) * Math.exp(-(p - 0.45) * 6) * 2.8 : 0;
        if (p >= 1) {
          s.minuteMoverAnim = null;
          s.minuteBounceDeg = 0;
        }
      }

      if (Date.now() - lastActivityRef.current > 4000 && !s.telemetryOpen && s.modal === null) {
        setHudIdle(true);
      }

      const now = s.fixedDate ?? new Date();
      const displayDate = new Date(now.getTime() + s.scrubOffsetSec * 1000);
      const obs = { latitude: s.activePlace.latitude, longitude: s.activePlace.longitude };
      const sky = computeSky(displayDate, obs);
      const weather = resolveFaceFor(displayDate, now, sky.sunAltitude > -0.833);
      const theme = resolveDialTheme(
        sky.sunAltitude,
        sky.sunRising,
        weather.freshness === "unavailable"
          ? 0
          : coolingForCategory(weather.category, weather.atmosphere) * (1 - weather.desaturation),
        s.settings.alwaysDark,
      );
      const parts = civilParts(displayDate, s.activePlace.timeZone);
      const seconds = s.reducedMotion
        ? parts.second
        : Math.floor((parts.second + displayDate.getMilliseconds() / 1000) * 60) / 60;
      const printing = makeDialPrinting(
        displayDate,
        s.activePlace.timeZone,
        s.settings.language,
        s.settings.strictBeijingTime,
      );
      const effectiveStyle = resolveHandStyle(
        s.settings.handStyle,
        displayDate,
        s.activePlace.timeZone,
        s.settings.handRotationCadence,
      );
      const livingHand = resolveLivingHand(
        s.settings.handForm,
        displayDate,
        s.activePlace.timeZone,
        s.settings.handRotationCadence,
        sky.sunAltitude,
        weather.category,
        weather.windSpeed,
        weather.atmosphere,
      );
      const actor = resolveSecondActor(
        sky.sunAltitude,
        weather.category,
        weather.windSpeed,
        s.manualActorIdx,
        weather.atmosphere,
      );

      const frame: DialFrame = {
        hours: parts.hour,
        minutes: parts.minute,
        seconds,
        sky,
        theme,
        weather,
        printing,
        language: s.settings.language,
        handStyle: effectiveStyle,
        livingHand,
        resident: ALL_RESIDENTS[s.residentIdx] ?? "keeper",
        actor,
        companionsEnabled: s.settings.companionsEnabled,
        reducedMotion: s.reducedMotion,
        isScrubbing: s.isScrubbing,
        isPreview: s.scrubOffsetSec !== 0,
        bezelRotationDeg: s.bezelRotationDeg,
        ambientPhase: s.ambientPhase,
        keeperHop: s.keeperHop,
        vignetteIndex: s.vignetteIndex,
        minuteMoverAnim: s.minuteMoverAnim,
        minuteBounceDeg: s.minuteBounceDeg,
      };
      renderer.draw(frame);

      // Throttled DialSpeech accessibility summary (once per minute or city/scrub change)
      const ariaKey = `${s.activePlace.name}|${Math.floor(displayDate.getTime() / 60_000)}|${s.scrubOffsetSec}`;
      if (ariaKey !== s.lastAriaKey) {
        s.lastAriaKey = ariaKey;
        setAriaSummary(
          buildDialSpeechSummary({
            date: displayDate,
            timeZone: s.activePlace.timeZone,
            sky,
            weather,
            printing,
          }),
        );
      }
    };

    rafId = requestAnimationFrame(tick);
    return () => {
      cancelAnimationFrame(rafId);
      ro.disconnect();
    };
  }, []);

  // Unified pointer, touch, wheel & keyboard interactions (spec §8b.2)
  function triggerKeeperHop(): void {
    stateRef.current.keeperHop = 1;
    stateRef.current.vignetteIndex = (stateRef.current.vignetteIndex + 1) % 3;
  }

  function triggerMinuteMover(): void {
    const s = stateRef.current;
    s.moverIdx = (s.moverIdx + 1) % V1_MINUTE_MOVERS.length;
    const mover = V1_MINUTE_MOVERS[s.moverIdx] ?? "sparrow";
    s.minuteMoverAnim = { mover, progress: 0 };
    flashToast(`Minute-Hand Mover: ${mover}`);
  }

  function rerollActor(): void {
    setManualActorIdx((prev) => ((prev ?? 0) + 1) % 4);
    flashToast("Switched Second-Hand Actor");
  }

  function swapResident(): void {
    setResidentIdx((prev) => {
      const next = (prev + 1) % ALL_RESIDENTS.length;
      flashToast(`Hour-Hand Resident: ${ALL_RESIDENTS[next]}`);
      return next;
    });
  }

  function toggleFullscreen(): void {
    if (!document.fullscreenElement) {
      document.documentElement.requestFullscreen?.().catch(() => flashToast("Fullscreen unavailable"));
    } else {
      void document.exitFullscreen?.();
    }
  }

  async function handleWakeLockToggle(): Promise<void> {
    const res = await wakeLockRef.current?.toggle();
    if (res === "acquired") flashToast("Keep Screen On: Active");
    else if (res === "released") flashToast("Keep Screen On: Off");
    else if (res === "unsupported") flashToast("Screen Wake Lock unavailable in this browser");
    else flashToast("Tap dial to activate Keep Screen On");
  }

  function handleLocateUser(): void {
    if (!navigator.geolocation) {
      flashToast("Geolocation unavailable");
      return;
    }
    navigator.geolocation.getCurrentPosition(
      async (pos) => {
        const lat = pos.coords.latitude;
        const lon = pos.coords.longitude;
        const tz = Intl.DateTimeFormat().resolvedOptions().timeZone || "UTC";
        const near = nearestBundledCity(lat, lon, 50);
        let label = near ? cityDisplayName(near, settings.language) : null;
        if (!label) {
          label = await reverseGeocodeBigDataCloud(lat, lon, settings.language);
        }
        selectPlace({
          slug: near?.slug ?? null,
          name: label ?? `${lat.toFixed(2)}°, ${lon.toFixed(2)}°`,
          latitude: lat,
          longitude: lon,
          timeZone: near?.tz ?? tz,
          isCurrentLocation: true,
        });
        setModal(null);
      },
      () => flashToast("Location permission declined"),
      { enableHighAccuracy: false, timeout: 10_000, maximumAge: 300_000 },
    );
  }

  // Keyboard shortcuts (exact ClockScreen.swift parity + web-native f/w/s/p/?)
  useEffect(() => {
    const onKeyDown = (e: KeyboardEvent) => {
      const tag = (document.activeElement as HTMLElement | null)?.tagName;
      if (tag === "INPUT" || tag === "TEXTAREA") {
        if (e.key === "Escape") setModal(null);
        return;
      }
      markActivity();
      if (e.key === "Escape") {
        if (modal !== null) setModal(null);
        else setScrubOffsetSec(0);
      } else if (e.key === "0") {
        setScrubOffsetSec(0);
      } else if (e.key === "ArrowLeft") {
        setScrubOffsetSec((v) => v - (e.shiftKey ? 86_400 : 900));
      } else if (e.key === "ArrowRight") {
        setScrubOffsetSec((v) => v + (e.shiftKey ? 86_400 : 900));
      } else if (e.key === "t") {
        setTelemetryOpen((v) => !v);
      } else if (e.key === "c") {
        if (savedPlaces.length > 1) {
          const idx = savedPlaces.findIndex((p) => p.name === activePlace.name);
          const next = savedPlaces[(idx + 1) % savedPlaces.length];
          if (next) setActivePlace(next);
        } else {
          setModal("places");
        }
      } else if (e.key === "r") {
        rerollActor();
      } else if (e.key === "m") {
        triggerMinuteMover();
      } else if (e.key === "k") {
        swapResident();
      } else if (e.key === "f") {
        toggleFullscreen();
      } else if (e.key === "w") {
        void handleWakeLockToggle();
      } else if (e.key === "s") {
        setModal((m) => (m === "settings" ? null : "settings"));
      } else if (e.key === "p") {
        setModal((m) => (m === "places" ? null : "places"));
      } else if (e.key === "?") {
        setModal((m) => (m === "shortcuts" ? null : "shortcuts"));
      }
    };
    window.addEventListener("keydown", onKeyDown);
    return () => window.removeEventListener("keydown", onKeyDown);
  }, [modal, savedPlaces, activePlace]);

  // Pointer/Touch Rehaut drag + direct Keeper/Minute/Double-tap
  const dragRef = useRef({ startAngle: 0, lastTapMs: 0, longPressId: null as number | null });

  function onPointerDown(e: PointerEvent): void {
    markActivity();
    const canvas = canvasRef.current;
    const hit = rendererRef.current?.hitTargets;
    if (!canvas || !hit) return;
    const rect = canvas.getBoundingClientRect();
    const x = e.clientX - rect.left;
    const y = e.clientY - rect.top;
    const dx = x - hit.center;
    const dy = y - hit.center;
    const dist = Math.hypot(dx, dy);

    // 1. Keeper Carriage tap / long-press
    if (Math.hypot(x - hit.keeper.x, y - hit.keeper.y) <= hit.keeper.r) {
      dragRef.current.longPressId = window.setTimeout(() => {
        swapResident();
        dragRef.current.longPressId = null;
      }, 450);
      return;
    }

    // 2. Outer Minute Hand shaft tap -> Mover preview
    if (Math.hypot(x - hit.minuteTip.x, y - hit.minuteTip.y) <= hit.minuteTip.r) {
      triggerMinuteMover();
      return;
    }

    // 3. Outer Rehaut drag (0.76R..1.08R): 1 full revolution = 12 hours
    if (dist >= hit.radius * 0.76 && dist <= hit.radius * 1.08) {
      stateRef.current.isScrubbing = true;
      canvas.setPointerCapture(e.pointerId);
      dragRef.current.startAngle = Math.atan2(dy, dx);
      return;
    }

    // 4. Double-tap on face -> Second-Hand Actor relay
    const now = Date.now();
    if (now - dragRef.current.lastTapMs < 320) {
      rerollActor();
      dragRef.current.lastTapMs = 0;
    } else {
      dragRef.current.lastTapMs = now;
    }
  }

  function onPointerMove(e: PointerEvent): void {
    markActivity();
    if (!stateRef.current.isScrubbing) return;
    const canvas = canvasRef.current;
    const hit = rendererRef.current?.hitTargets;
    if (!canvas || !hit) return;
    const rect = canvas.getBoundingClientRect();
    const x = e.clientX - rect.left;
    const y = e.clientY - rect.top;
    const ang = Math.atan2(y - hit.center, x - hit.center);
    let delta = ang - dragRef.current.startAngle;
    if (delta > Math.PI) delta -= Math.PI * 2;
    if (delta < -Math.PI) delta += Math.PI * 2;
    dragRef.current.startAngle = ang;
    stateRef.current.bezelRotationDeg += (delta * 180) / Math.PI;
    setScrubOffsetSec((prev) => prev + (delta / (Math.PI * 2)) * 12 * 3600);
  }

  function onPointerUp(): void {
    if (dragRef.current.longPressId !== null) {
      window.clearTimeout(dragRef.current.longPressId);
      dragRef.current.longPressId = null;
      triggerKeeperHop();
    }
    stateRef.current.isScrubbing = false;
  }

  function onContextMenu(e: MouseEvent): void {
    const canvas = canvasRef.current;
    const hit = rendererRef.current?.hitTargets;
    if (!canvas || !hit) return;
    const rect = canvas.getBoundingClientRect();
    if (Math.hypot(e.clientX - rect.left - hit.keeper.x, e.clientY - rect.top - hit.keeper.y) <= hit.keeper.r) {
      e.preventDefault();
      swapResident();
    }
  }

  function onWheel(e: WheelEvent): void {
    e.preventDefault();
    markActivity();
    const dir = e.deltaY > 0 ? 1 : -1;
    setScrubOffsetSec((v) => v + dir * (e.shiftKey ? 86_400 : 900));
  }

  // Telemetry & corner badge live snapshot (recomputed only when state/weather/scrub changes)
  const displayNow = new Date((urlOverrides.fixedDate?.getTime() ?? Date.now()) + scrubOffsetSec * 1000);
  const currentSkyForTelemetry = computeSky(displayNow, {
    latitude: activePlace.latitude,
    longitude: activePlace.longitude,
  });
  const currentFace = resolveFaceFor(
    displayNow,
    urlOverrides.fixedDate ?? new Date(),
    currentSkyForTelemetry.sunAltitude > -0.833,
  );
  const currentSky = computeSky(displayNow, { latitude: activePlace.latitude, longitude: activePlace.longitude });
  const dayBounds = civilDayBounds(displayNow, activePlace.timeZone, settings.strictBeijingTime);
  const dayEph = telemetryOpen
    ? computeDayEphemeris(dayBounds.dayStart, { latitude: activePlace.latitude, longitude: activePlace.longitude })
    : null;
  const lunar = lunarDate(dayBounds.parts.year, dayBounds.parts.month, dayBounds.parts.day);
  const term = solarTerm(dayBounds.dayStart, dayBounds.dayEnd);
  const pillars = lunar
    ? fourPillars(
        displayNow,
        activePlace.timeZone,
        lunar.year,
        settings.lichunYearBoundary ? "lichun" : "lunarNewYear",
        settings.strictBeijingTime,
      )
    : null;

  const placeLabel = resolvePlaceLabel(activePlace, settings.language);
  const tempBadge = currentFace.temperature !== null ? `${Math.round(currentFace.temperature)}°` : "--";
  const shareUrl = modal === "share"
    ? buildShareUrl({
        baseHref: window.location.href,
        place: activePlace,
        style: settings.handStyle,
        form: settings.handForm,
        alwaysDark: settings.alwaysDark,
        language: settings.language,
        scrubOffsetSec,
      })
    : "";

  const bundledHits = modal === "places" ? searchBundledCities(cityQuery, 10) : [];
  const isCN = settings.language !== "en";

  return (
    <main
      class={`app ${hudIdle ? "hud-idle" : ""} ${isFullscreen ? "is-fullscreen" : ""} ${telemetryOpen || modal ? "drawer-open" : ""}`}
      onPointerMove={markActivity}
    >
      <div class="dial-wrap" ref={wrapRef}>
        <canvas
          ref={canvasRef}
          class="dial-canvas"
          role="img"
          lang={settings.language}
          aria-label={ariaSummary}
          onPointerDown={onPointerDown}
          onPointerMove={onPointerMove}
          onPointerUp={onPointerUp}
          onContextMenu={onContextMenu}
          onWheel={onWheel}
        />
      </div>
      <div class="sr-only" aria-live="polite">{ariaSummary}</div>

      {/* Top-center Scrub Pill (visible only while Time-Scrubbing) */}
      {scrubOffsetSec !== 0 && (
        <div class="scrub-pill" aria-label="Time-Scrubbing controls">
          <span class="scrub-label">
            {Math.abs(scrubOffsetSec) >= 86_400
              ? `${scrubOffsetSec > 0 ? "+" : ""}${Math.round(scrubOffsetSec / 86_400)}d`
              : `${scrubOffsetSec > 0 ? "+" : ""}${(scrubOffsetSec / 3600).toFixed(1)}h`}
          </span>
          <button type="button" onClick={() => setScrubOffsetSec((v) => v - 86_400)}>-1d</button>
          <button type="button" onClick={() => setScrubOffsetSec((v) => v + 86_400)}>+1d</button>
          <button type="button" class="live-btn" onClick={() => setScrubOffsetSec(0)}>
            {isCN ? "回到现在" : "Live"}
          </button>
        </div>
      )}

      {/* Variant A — Observatory Corners: Top-Left City Pill */}
      <div class="hud-left hud-autohide">
        <button type="button" class="pill" onClick={() => setModal("places")} title="Places (p)">
          <span class={`dot ${currentFace.freshness === "fresh" ? "live" : currentFace.freshness === "unavailable" ? "off" : "aging"}`} />
          <span>{placeLabel} · {tempBadge}</span>
        </button>
      </div>

      {/* Variant A — Observatory Corners: Top-Right 5 Compact Icon Buttons */}
      <div class="hud-right hud-autohide">
        <button type="button" class={`pill icon-btn ${telemetryOpen ? "active" : ""}`} onClick={() => setTelemetryOpen((v) => !v)} title="Telemetry (t)" aria-label="Toggle Telemetry">☰</button>
        <button type="button" class={`pill icon-btn ${wakeLockActive ? "active" : ""}`} onClick={() => void handleWakeLockToggle()} title="Keep Screen On (w)" aria-label="Keep Screen On">☀</button>
        <button type="button" class={`pill icon-btn ${isFullscreen ? "active" : ""}`} onClick={toggleFullscreen} title="Fullscreen (f)" aria-label="Fullscreen">⛶</button>
        <button type="button" class="pill icon-btn" onClick={() => setModal("share")} title="Share link" aria-label="Share link">↗</button>
        <button type="button" class="pill icon-btn" onClick={() => setModal("settings")} title="Settings (s)" aria-label="Settings">⚙</button>
      </div>

      {/* Toggleable Floating Obsidian Telemetry Drawer */}
      {telemetryOpen && (
        <aside class="telemetry-drawer" aria-label="Telemetry">
          <div class="t-card">
            <h4>
              <span>{placeLabel}</span>
              <span>{currentFace.category ? weatherCategoryName(currentFace.category, settings.language) : (isCN ? "离线" : "Offline")}</span>
            </h4>
            <div class="t-grid">
              <div class="t-metric">
                <span class="k">{isCN ? "气温" : "Temperature"}</span>
                <span class="v">{currentFace.temperature !== null ? `${Math.round(currentFace.temperature)}°C` : "--"}</span>
              </div>
              <div class="t-metric">
                <span class="k">{isCN ? "体感" : "Feels Like"}</span>
                <span class="v">{currentFace.feelsLike !== null ? `${Math.round(currentFace.feelsLike)}°C` : "--"}</span>
              </div>
              <div class="t-metric">
                <span class="k">{isCN ? "风速 / 湿度" : "Wind / Humidity"}</span>
                <span class="v">
                  {currentFace.windSpeed !== null ? `${Math.round(currentFace.windSpeed)} km/h` : "--"} · {currentFace.humidity !== null ? `${Math.round(currentFace.humidity)}%` : "--"}
                </span>
              </div>
              <div class="t-metric">
                <span class="k">{isCN ? "气压" : "Pressure"}</span>
                <span class="v">{currentFace.pressure !== null ? `${Math.round(currentFace.pressure)} hPa` : "--"}</span>
              </div>
            </div>
          </div>

          <div class="t-card">
            <h4>
              <span>{isCN ? "天文" : "Astronomy"}</span>
              <span>{term ? solarTermName(term.index, settings.language) : ""}</span>
            </h4>
            <div class="t-grid">
              <div class="t-metric">
                <span class="k">{isCN ? "太阳高度" : "Solar Alt"}</span>
                <span class="v">{currentSky.sunAltitude.toFixed(1)}°</span>
              </div>
              <div class="t-metric">
                <span class="k">{isCN ? "月相" : "Moon Illum"}</span>
                <span class="v">{Math.round(currentSky.moonIllumination * 100)}%</span>
              </div>
              <div class="t-metric">
                <span class="k">{isCN ? "日出 / 日落" : "Sunrise / Sunset"}</span>
                <span class="v">{formatClockHM(dayEph?.sunrise ?? null, activePlace.timeZone)} / {formatClockHM(dayEph?.sunset ?? null, activePlace.timeZone)}</span>
              </div>
              <div class="t-metric">
                <span class="k">{isCN ? "月出 / 月落" : "Moonrise / Set"}</span>
                <span class="v">{formatClockHM(dayEph?.moonrise ?? null, activePlace.timeZone)} / {formatClockHM(dayEph?.moonset ?? null, activePlace.timeZone)}</span>
              </div>
            </div>
          </div>

          {pillars && (
            <div class="t-card">
              <h4>
                <span>{isCN ? "干支四柱" : "Four Pillars"}</span>
                <span>{zodiacName(pillars.year.branch, settings.language)}</span>
              </h4>
              <div class="t-pillars">
                <span>{ganZhi(pillars.year)}</span>
                <span>{ganZhi(pillars.month)}</span>
                <span>{ganZhi(pillars.day)}</span>
                <span>{ganZhi(pillars.hour)}</span>
              </div>
            </div>
          )}
        </aside>
      )}

      {/* Modals: Places / Settings / Share / Shortcuts */}
      {modal !== null && (
        <div class="modal-backdrop" role="dialog" aria-modal="true" onClick={(e) => { if (e.target === e.currentTarget) setModal(null); }}>
          <div class="modal-card">
            {modal === "places" && (
              <>
                <div class="m-head">
                  <h3>{isCN ? "城市与位置" : "Places"}</h3>
                  <button type="button" class="m-close" onClick={() => setModal(null)}>×</button>
                </div>
                <div class="m-row">
                  <input
                    class="m-input"
                    value={cityQuery}
                    onInput={(e) => setCityQuery((e.target as HTMLInputElement).value)}
                    placeholder={isCN ? "搜索上海、北京、东京、纽约..." : "Search Shanghai, Tokyo, New York..."}
                    autoFocus
                  />
                  <button type="button" class="pill" onClick={handleLocateUser}>
                    {isCN ? "定位" : "Locate"}
                  </button>
                </div>
                <p class="m-hint">
                  {isCN
                    ? "定位仅在点击后请求；若距内置城市超过 50 km，将调用 BigDataCloud 匿名反查地名。"
                    : "Geolocation is opt-in only. Outside 50 km of a bundled city, BigDataCloud reverse-geocodes coordinates anonymously."}
                </p>

                {savedPlaces.length > 0 && !cityQuery.trim() && (
                  <div class="m-sec">
                    <span class="sec-title">{isCN ? "已保存" : "Saved Places"}</span>
                    <div class="city-list">
                      {savedPlaces.map((p) => (
                        <button
                          key={`${p.name}-${p.latitude}`}
                          type="button"
                          class={`city-row ${p.name === activePlace.name ? "selected" : ""}`}
                          onClick={() => { selectPlace(p, false); setModal(null); }}
                        >
                          <span><strong>{resolvePlaceLabel(p, settings.language)}</strong> <small>{p.timeZone}</small></span>
                          <small>{p.latitude.toFixed(1)}, {p.longitude.toFixed(1)}</small>
                        </button>
                      ))}
                    </div>
                  </div>
                )}

                <div class="m-sec">
                  <span class="sec-title">{isCN ? "内置城市索引 (120)" : "Bundled Cities (120)"}</span>
                  <div class="city-list">
                    {bundledHits.map((c) => (
                      <button
                        key={c.slug}
                        type="button"
                        class={`city-row ${activePlace.slug === c.slug ? "selected" : ""}`}
                        onClick={() => {
                          selectPlace({
                            slug: c.slug,
                            name: cityDisplayName(c, settings.language),
                            latitude: c.lat,
                            longitude: c.lon,
                            timeZone: c.tz,
                          });
                          setCityQuery("");
                          setModal(null);
                        }}
                      >
                        <span><strong>{cityDisplayName(c, settings.language)}</strong> <small>{c.tz}</small></span>
                        <small>{c.lat.toFixed(1)}, {c.lon.toFixed(1)}</small>
                      </button>
                    ))}
                    {searchingRemote && <div class="m-hint">{isCN ? "搜索 Open-Meteo 全球地名..." : "Searching Open-Meteo..."}</div>}
                    {remoteCities.map((r) => (
                      <button
                        key={`${r.name}-${r.latitude}-${r.longitude}`}
                        type="button"
                        class="city-row"
                        onClick={() => {
                          selectPlace({
                            slug: null,
                            name: r.name,
                            latitude: r.latitude,
                            longitude: r.longitude,
                            timeZone: r.timeZone,
                          });
                          setCityQuery("");
                          setModal(null);
                        }}
                      >
                        <span><strong>{r.name}</strong> <small>{[r.admin1, r.country].filter(Boolean).join(", ")}</small></span>
                        <small>{r.timeZone}</small>
                      </button>
                    ))}
                  </div>
                </div>
              </>
            )}

            {modal === "settings" && (
              <>
                <div class="m-head">
                  <h3>{isCN ? "设置" : "Settings"}</h3>
                  <button type="button" class="m-close" onClick={() => setModal(null)}>×</button>
                </div>

                <div class="m-sec">
                  <span class="sec-title">{isCN ? "指针艺术风格" : "Hand Style"}</span>
                  <div class="chip-row">
                    {(["auto", ...ALL_HAND_STYLES] as HandStyleMode[]).map((s) => (
                      <button
                        key={s}
                        type="button"
                        class={`chip ${settings.handStyle === s ? "on" : ""}`}
                        onClick={() => updateSetting("handStyle", s)}
                      >
                        {handStyleName(s, settings.language)}
                      </button>
                    ))}
                  </div>
                </div>

                <div class="m-sec">
                  <span class="sec-title">{isCN ? "指针形态 (v1)" : "Hand Form (v1)"}</span>
                  <div class="chip-row">
                    {(["ambient", "classic", ...V1_LIVING_HANDS] as HandForm[]).map((f) => (
                      <button
                        key={f}
                        type="button"
                        class={`chip ${settings.handForm === f ? "on" : ""}`}
                        onClick={() => updateSetting("handForm", f)}
                      >
                        {handFormName(f, settings.language)}
                      </button>
                    ))}
                  </div>
                </div>

                <div class="m-sec">
                  <span class="sec-title">{isCN ? "自动轮换频率" : "Auto-Switch Cadence"}</span>
                  <div class="chip-row">
                    {(["quarterHour", "hourly", "daily"] as HandRotationCadence[]).map((cad) => (
                      <button
                        key={cad}
                        type="button"
                        class={`chip ${settings.handRotationCadence === cad ? "on" : ""}`}
                        onClick={() => updateSetting("handRotationCadence", cad)}
                      >
                        {cad === "quarterHour" ? "15m" : cad === "hourly" ? "1h" : "1d"}
                      </button>
                    ))}
                  </div>
                </div>

                <div class="m-sec">
                  <span class="sec-title">{isCN ? "时针小住客 (k)" : "Hour-Hand Resident (k)"}</span>
                  <div class="chip-row">
                    {ALL_RESIDENTS.map((r, i) => (
                      <button
                        key={r}
                        type="button"
                        class={`chip ${residentIdx === i ? "on" : ""}`}
                        onClick={() => setResidentIdx(i)}
                      >
                        {r}
                      </button>
                    ))}
                  </div>
                </div>

                <div class="m-sec">
                  <span class="sec-title">{isCN ? "语言与选项" : "Language & Display"}</span>
                  <div class="chip-row">
                    {(["en", "zh-Hans", "zh-Hant"] as DialLanguage[]).map((l) => (
                      <button
                        key={l}
                        type="button"
                        class={`chip ${settings.language === l ? "on" : ""}`}
                        onClick={() => updateSetting("language", l)}
                      >
                        {l === "en" ? "English" : l === "zh-Hans" ? "简体中文" : "繁體中文"}
                      </button>
                    ))}
                    <button type="button" class={`chip ${settings.alwaysDark ? "on" : ""}`} onClick={() => updateSetting("alwaysDark", !settings.alwaysDark)}>
                      {isCN ? "始终深色" : "Always Dark"}
                    </button>
                    <button type="button" class={`chip ${settings.companionsEnabled ? "on" : ""}`} onClick={() => updateSetting("companionsEnabled", !settings.companionsEnabled)}>
                      {isCN ? "表盘伙伴" : "Dial Companions"}
                    </button>
                    <button type="button" class={`chip ${settings.strictBeijingTime ? "on" : ""}`} onClick={() => updateSetting("strictBeijingTime", !settings.strictBeijingTime)}>
                      {isCN ? "农历按北京时间" : "Beijing Lunar Date"}
                    </button>
                    <button type="button" class="chip" onClick={() => setModal("shortcuts")}>?</button>
                  </div>
                </div>

                <div class="m-foot">
                  Weather data by <a href="https://open-meteo.com" target="_blank" rel="noreferrer">Open-Meteo.com</a> (CC BY 4.0) ·
                  Geocoding via <a href="https://www.geonames.org" target="_blank" rel="noreferrer">GeoNames</a>.<br />
                  <a href="https://github.com/darlingtld/PangmiClock/releases" target="_blank" rel="noreferrer">
                    {isCN ? "获取 iOS / iPadOS / Apple Watch 原生应用（桌面小组件与待机显示）" : "Get the iOS / iPadOS / Apple Watch App (Widgets & StandBy)"}
                  </a>
                </div>
              </>
            )}

            {modal === "share" && (
              <>
                <div class="m-head">
                  <h3>{isCN ? "分享表盘链接" : "Share Web Dial"}</h3>
                  <button type="button" class="m-close" onClick={() => setModal(null)}>×</button>
                </div>
                <p class="m-hint">
                  {isCN
                    ? "当前定位分享时自动匹配城市或四舍五入至 0.1°（约 11 km），不会泄露精确 GPS 坐标。"
                    : "Current location links export the matched public city or 0.1° (~11 km) rounded coordinates, never exact GPS."}
                </p>
                <input class="m-input" readOnly value={shareUrl} onFocus={(e) => (e.target as HTMLInputElement).select()} />
                <div class="chip-row" style="margin-top:10px;">
                  <button
                    type="button"
                    class="pill active"
                    onClick={() => {
                      navigator.clipboard?.writeText(shareUrl).catch(() => {});
                      flashToast(isCN ? "链接已复制" : "Link copied");
                    }}
                  >
                    {isCN ? "复制链接" : "Copy Link"}
                  </button>
                </div>
              </>
            )}

            {modal === "shortcuts" && (
              <>
                <div class="m-head">
                  <h3>{isCN ? "键盘快捷键" : "Keyboard Shortcuts"}</h3>
                  <button type="button" class="m-close" onClick={() => setModal(null)}>×</button>
                </div>
                <pre class="shortcuts-pre">{`← / →           Scrub ±15 min (or mouse wheel)
Shift + ← / →   Almanac Scrub ±1 day (or Shift + wheel)
Esc / 0         Return to live time
t               Toggle Telemetry drawer
c               Cycle saved places
r               Reroll Second-Hand Actor
m               Preview Minute-Hand Mover
k               Swap Hour-Hand Resident
f               Toggle Fullscreen Desk Clock
w               Toggle Keep Screen On (Wake Lock)
s / p           Settings / Places`}</pre>
              </>
            )}
          </div>
        </div>
      )}

      {toast && <div class="toast">{toast}</div>}
    </main>
  );
}
