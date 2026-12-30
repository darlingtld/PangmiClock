// PROTOTYPE (067), throwaway. Never ship.
// Canvas 2D Web Dial renderer validating Ticket 064-066 invariants:
// - Exact DialLayout.swift fractions & DialTheme.swift solar-altitude palette
// - ZERO ctx.filter usage (Safari/iOS Safari safe)
// - Reusable offscreen scratch canvas for destination-out / source-atop
// - HiDPI (dpr <= 2.5) offscreen static base-layer cache
// - Fixed-advance lining Canvas 2D numerals + cross-OS CJK serif Dial Printing
// - Live direct browser Open-Meteo fetch + extreme weather/temp scene presets

(function () {
  "use strict";

  const TAU = Math.PI * 2;
  const DEG = Math.PI / 180;

  // Exact fractions from app/Packages/ClockCore/Sources/DialKit/DialLayout.swift
  const LAYOUT = {
    dialScale: 0.895,
    rehautOuter: 0.985,
    rehautInner: 0.928,
    trackOuter: 0.922,
    trackInner: 0.892,
    fiveMinuteTickInner: 0.876,
    batonInner: 0.785,
    batonOuter: 0.872,
    batonWidth: 0.0145,
    doubleBatonSpreadDeg: 1.55,
    numeralRadius: 0.735,
    numeralSize: 0.026,
    forecastRingRadius: 0.908,
    forecastRingWidth: 0.024,
    thermalArcRadius: 0.880,
    thermalArcWidth: 0.012,
    hourHandLength: 0.56,
    minuteHandLength: 0.76,
    keeperAnchor: 0.38,
    keeperSize: 0.105,
    keeperSizeLarge: 0.165,
    largeDialRadius: 310,
    horizonHalfWidth: 0.72,
    orbitRadius: 0.58,
    bodyRadius: 0.042,
    belowHorizonAlpha: 0.22,
    gregorianY: 0.39,
    gregorianSize: 0.036,
    dividerY: 0.445,
    lunarYChinese: 0.505,
    lunarSizeChinese: 0.045,
    lunarYEnglish: 0.495,
    lunarSizeEnglish: 0.038,
    termYEnglish: 0.555,
    termSizeEnglish: 0.035,
  };

  // Bundled starter subset of the ~120-city zero-prompt index (Ticket 065)
  const CITIES = [
    { slug: "shanghai", en: "Shanghai", hans: "上海", hant: "上海", pinyin: "shanghai", lat: 31.23, lon: 121.47, tz: "Asia/Shanghai" },
    { slug: "beijing", en: "Beijing", hans: "北京", hant: "北京", pinyin: "beijing", lat: 39.90, lon: 116.41, tz: "Asia/Shanghai" },
    { slug: "taipei", en: "Taipei", hans: "台北", hant: "臺北", pinyin: "taibei", lat: 25.03, lon: 121.57, tz: "Asia/Taipei" },
    { slug: "tokyo", en: "Tokyo", hans: "东京", hant: "東京", pinyin: "dongjing", lat: 35.68, lon: 139.65, tz: "Asia/Tokyo" },
    { slug: "seoul", en: "Seoul", hans: "首尔", hant: "首爾", pinyin: "shouer", lat: 37.57, lon: 126.98, tz: "Asia/Seoul" },
    { slug: "singapore", en: "Singapore", hans: "新加坡", hant: "新加坡", pinyin: "xinjiapo", lat: 1.35, lon: 103.82, tz: "Asia/Singapore" },
    { slug: "london", en: "London", hans: "伦敦", hant: "倫敦", pinyin: "lundun", lat: 51.51, lon: -0.13, tz: "Europe/London" },
    { slug: "new-york", en: "New York", hans: "纽约", hant: "紐約", pinyin: "niuyue", lat: 40.71, lon: -74.01, tz: "America/New_York" },
    { slug: "san-francisco", en: "San Francisco", hans: "旧金山", hant: "舊金山", pinyin: "jiujinshan", lat: 37.77, lon: -122.42, tz: "America/Los_Angeles" },
    { slug: "reykjavik", en: "Reykjavik", hans: "雷克雅未克", hant: "雷克雅維克", pinyin: "leikeyaweike", lat: 64.15, lon: -21.94, tz: "Atlantic/Reykjavik" },
    { slug: "sydney", en: "Sydney", hans: "悉尼", hant: "雪梨", pinyin: "xini", lat: -33.87, lon: 151.21, tz: "Australia/Sydney" },
  ];

  const HAND_STYLES = ["observatory", "inkBrush", "oilPainting", "artDeco", "bauhaus"];
  const LIVING_HANDS = ["starStream", "livingBranch", "koiStream", "brassExpress"];
  const RESIDENTS = ["keeper", "cat", "bear", "fox", "rabbit"];
  const ACTORS = ["mouse", "wind", "firefly", "paperBoat"];
  const MOVERS = ["sparrow", "raindropPlop", "watchmakerMallet"];

  const WEATHER_PRESETS = {
    live: { label: "Live Open-Meteo", isLive: true },
    freezingSnow: { label: "Freezing Snow (-9°C)", temp: -6, feelsLike: -9, wmo: 73, wind: 18, humidity: 82, pressure: 1024, precipProb: 85, category: "snow", sunAltOverride: 26 },
    rainStorm: { label: "Rain & Storm (11°C)", temp: 12, feelsLike: 10, wmo: 95, wind: 34, humidity: 91, pressure: 1002, precipProb: 90, category: "storm", sunAltOverride: 18 },
    clearMild: { label: "Clear Mild Day (20°C)", temp: 20, feelsLike: 19, wmo: 0, wind: 8, humidity: 48, pressure: 1018, precipProb: 5, category: "clear", sunAltOverride: 44 },
    hotMelting: { label: "Hot Summer (36°C)", temp: 34, feelsLike: 36, wmo: 0, wind: 6, humidity: 64, pressure: 1008, precipProb: 10, category: "clear", sunAltOverride: 62 },
    starryNight: { label: "Clear Starry Night (7°C)", temp: 8, feelsLike: 7, wmo: 0, wind: 5, humidity: 55, pressure: 1021, precipProb: 0, category: "clear", sunAltOverride: -28 },
    mistDawn: { label: "Misty Dawn (14°C)", temp: 14, feelsLike: 13, wmo: 45, wind: 4, humidity: 96, pressure: 1015, precipProb: 20, category: "mist", sunAltOverride: 3 },
  };

  function clamp(v, lo, hi) { return v < lo ? lo : v > hi ? hi : v; }
  function smoothstep(e0, e1, x) {
    const t = clamp((x - e0) / (e1 - e0), 0, 1);
    return t * t * (3 - 2 * t);
  }
  function mixRGB(a, b, t) {
    return [
      Math.round(a[0] + (b[0] - a[0]) * t),
      Math.round(a[1] + (b[1] - a[1]) * t),
      Math.round(a[2] + (b[2] - a[2]) * t),
    ];
  }
  function hexRGB(h) { return [(h >> 16) & 255, (h >> 8) & 255, h & 255]; }
  function rgba(c, a = 1) { return `rgba(${c[0]},${c[1]},${c[2]},${a})`; }

  function detRand(i, ch) {
    let x = (Math.imul(i | 0, 2654435761) ^ Math.imul(ch | 0, 40503) ^ 977) >>> 0;
    x ^= x >>> 13;
    x = Math.imul(x, 0x5bd1e995) >>> 0;
    x ^= x >>> 15;
    return (x % 10000) / 10000;
  }

  function wmoToCategory(code) {
    if (code === 0 || code === 1) return "clear";
    if (code === 2) return "partlyCloudy";
    if (code === 3) return "overcast";
    if (code === 45 || code === 48) return "mist";
    if ((code >= 51 && code <= 55) || (code >= 61 && code <= 65) || (code >= 80 && code <= 82)) return "rain";
    if ((code >= 56 && code <= 57) || (code >= 66 && code <= 67) || (code >= 71 && code <= 77) || code === 85 || code === 86) return "snow";
    if (code === 95 || code === 96 || code === 99) return "storm";
    return "overcast";
  }

  function keeperOutfit(feelsLike) {
    if (feelsLike == null) return "offline";
    if (feelsLike <= -5) return "snowman";
    if (feelsLike < 5) return "parka";
    if (feelsLike < 13) return "bundled";
    if (feelsLike < 22) return "content";
    if (feelsLike < 30) return "summer";
    return "melting";
  }

  function keeperProp(category, temp) {
    if (category === "storm") return "umbrellaInsideOut";
    if (category === "rain") return "umbrella";
    if (category === "snow") return "snowDusting";
    if (category === "clear" && (temp ?? 0) > 25) return "sunglasses";
    return "none";
  }

  function thermalBandColor(feelsLike) {
    if (feelsLike == null) return "#9aa4b4";
    if (feelsLike < 0) return "#7cc4ff";
    if (feelsLike < 15) return "#4a8fe7";
    if (feelsLike < 25) return "#43b581";
    if (feelsLike < 32) return "#e59a3c";
    return "#d95036";
  }

  // Exact DialTheme.swift solar-altitude palette computation
  function resolveTheme(altitude, rising, category, alwaysDark) {
    const cooling = category === "storm" ? 0.30 : (category === "overcast" || category === "rain" || category === "mist") ? 0.18 : 0;
    const alt = alwaysDark ? -28 : altitude;
    let top = hexRGB(0xf6f1e8), bottom = hexRGB(0xeae3d5);
    let ink = hexRGB(0x1f242d), muted = hexRGB(0x5e6673);
    let rOut = hexRGB(0xdbd4c6), rIn = hexRGB(0xc4bcb0);
    let dark = 0, lume = 0;

    if (alt >= 12) {
      if (cooling > 0) {
        top = mixRGB(top, hexRGB(0xcfd8e4), cooling);
        bottom = mixRGB(bottom, hexRGB(0xbfc9d6), cooling);
      }
    } else if (alt >= 0) {
      const k = 1 - alt / 12;
      top = mixRGB(top, hexRGB(rising ? 0xf0d5ce : 0xe7c59e), k * 0.72);
      bottom = mixRGB(bottom, hexRGB(rising ? 0xdcc8c4 : 0xd3af89), k * 0.65);
    } else if (alt >= -6) {
      const k = -alt / 6;
      dark = smoothstep(0.38, 0.62, k);
      const flip = smoothstep(0.36, 0.52, k);
      lume = smoothstep(0.42, 0.80, k);
      top = mixRGB(hexRGB(rising ? 0xe8c5be : 0xdfb98e), hexRGB(0x24304b), smoothstep(0.08, 0.92, k));
      bottom = mixRGB(hexRGB(rising ? 0xd2b9b7 : 0xc8a37d), hexRGB(0x141c30), smoothstep(0.12, 0.95, k));
      ink = mixRGB(hexRGB(0x1a2029), hexRGB(0xedf2f9), flip);
      muted = mixRGB(hexRGB(0x535c6a), hexRGB(0xaab6c8), flip);
      rOut = mixRGB(rOut, hexRGB(0x283040), dark);
      rIn = mixRGB(rIn, hexRGB(0x1a202d), dark);
    } else if (alt >= -12) {
      dark = 1; lume = 1;
      const k = (-alt - 6) / 6;
      top = mixRGB(hexRGB(0x24304b), hexRGB(0x0e1526), k);
      bottom = mixRGB(hexRGB(0x141c30), hexRGB(0x090d18), k);
      ink = hexRGB(0xeaf0f8); muted = hexRGB(0x96a3b8);
      rOut = mixRGB(hexRGB(0x283040), hexRGB(0x1b212e), k);
      rIn = mixRGB(hexRGB(0x1a202d), hexRGB(0x10141d), k);
    } else {
      dark = 1; lume = 1;
      top = hexRGB(alwaysDark ? 0x0b0f18 : 0x0b101d);
      bottom = hexRGB(alwaysDark ? 0x05070b : 0x060911);
      ink = hexRGB(0xeaf0f8); muted = hexRGB(0x8c99ae);
      rOut = hexRGB(0x191e29); rIn = hexRGB(0x0e121a);
    }
    return {
      plateTop: rgba(top), plateBottom: rgba(bottom),
      ink: rgba(ink), inkRGB: ink, inkMuted: rgba(muted),
      rehautOuter: rgba(rOut), rehautInner: rgba(rIn),
      darkness: dark, isDark: dark > 0.5, lume,
      handA: dark > 0.5 ? "#d4dde8" : "#1e395b",
      handB: dark > 0.5 ? "#8e9cae" : "#4e7299",
    };
  }

  // Lightweight solar & lunar astronomy (in production, powered by astronomy-engine@2.1.19)
  function computeSky(date, lat, lon) {
    const jd = date.getTime() / 86400000 + 2440587.5;
    const d = jd - 2451545.0;
    const g = (357.529 + 0.98560028 * d) * DEG;
    const q = (280.459 + 0.98564736 * d) % 360;
    const L = (q + 1.915 * Math.sin(g) + 0.020 * Math.sin(2 * g)) * DEG;
    const e = (23.439 - 0.00000036 * d) * DEG;
    const sinDec = Math.sin(e) * Math.sin(L);
    const dec = Math.asin(sinDec);
    const ra = Math.atan2(Math.cos(e) * Math.sin(L), Math.cos(L));
    const gmst = ((280.46061837 + 360.98564736629 * d) % 360 + 360) % 360;
    const lst = (gmst + lon) * DEG;
    let ha = lst - ra;
    ha = Math.atan2(Math.sin(ha), Math.cos(ha));
    const latR = lat * DEG;
    const alt = Math.asin(clamp(Math.sin(latR) * Math.sin(dec) + Math.cos(latR) * Math.cos(dec) * Math.cos(ha), -1, 1)) / DEG;
    // Moon phase angle (synodic month 29.530588d from known new moon 2000-01-06 18:14 UTC)
    const synodic = 29.53058867;
    const daysSinceNew = ((jd - 2451550.2597) % synodic + synodic) % synodic;
    const moonPhaseAngle = (daysSinceNew / synodic) * 360;
    const moonHourAngle = ha - (moonPhaseAngle * DEG);
    const solarLonDeg = ((L / DEG) % 360 + 360) % 360;
    return {
      sunAltitude: alt,
      sunRising: ha < 0,
      sunHourAngle: ha,
      moonHourAngle,
      moonPhaseAngle,
      solarLonDeg,
    };
  }

  // Approximate Solar Term & Chinese calendar formatting via browser Intl chinese calendar
  const SOLAR_TERMS = [
    ["Spring Begins", "立春", "立春"], ["Rain Water", "雨水", "雨水"], ["Awakening of Insects", "惊蛰", "驚蟄"],
    ["Vernal Equinox", "春分", "春分"], ["Clear & Bright", "清明", "清明"], ["Grain Rain", "谷雨", "穀雨"],
    ["Summer Begins", "立夏", "立夏"], ["Grain Buds", "小满", "小滿"], ["Grain in Ear", "芒种", "芒種"],
    ["Summer Solstice", "夏至", "夏至"], ["Minor Heat", "小暑", "小暑"], ["Major Heat", "大暑", "大暑"],
    ["Autumn Begins", "立秋", "立秋"], ["End of Heat", "处暑", "處暑"], ["White Dew", "白露", "白露"],
    ["Autumnal Equinox", "秋分", "秋分"], ["Cold Dew", "寒露", "寒露"], ["Frost's Descent", "霜降", "霜降"],
    ["Winter Begins", "立冬", "立冬"], ["Minor Snow", "小雪", "小雪"], ["Major Snow", "大雪", "大雪"],
    ["Winter Solstice", "冬至", "冬至"], ["Minor Cold", "小寒", "小寒"], ["Major Cold", "大寒", "大寒"],
  ];

  function formatPrinting(date, tz, lang, solarLonDeg) {
    const locale = lang === "zh-Hant" ? "zh-Hant" : lang === "zh-Hans" ? "zh-Hans" : "en-US";
    const greg = new Intl.DateTimeFormat(locale, {
      timeZone: tz, weekday: "short", month: lang === "en" ? "short" : "numeric", day: "numeric",
    }).format(date);

    let lunar = "";
    try {
      const parts = new Intl.DateTimeFormat(lang === "zh-Hant" ? "zh-Hant-u-ca-chinese" : "zh-Hans-u-ca-chinese", {
        timeZone: tz, month: "long", day: "numeric",
      }).formatToParts(date);
      const m = parts.find(p => p.type === "month")?.value || "";
      const rawDay = parts.find(p => p.type === "day")?.value || "1";
      const dNum = parseInt(rawDay, 10);
      const dayLabels = ["", "初一", "初二", "初三", "初四", "初五", "初六", "初七", "初八", "初九", "初十",
        "十一", "十二", "十三", "十四", "十五", "十六", "十七", "十八", "十九", "二十",
        "廿一", "廿二", "廿三", "廿四", "廿五", "廿六", "廿七", "廿八", "廿九", "三十"];
      const dayText = Number.isFinite(dNum) ? (dayLabels[dNum] || String(dNum)) : rawDay;
      lunar = lang === "en" ? `Lunar ${m} ${Number.isFinite(dNum) ? dNum : rawDay}` : `${m}${dayText}`;
    } catch {
      lunar = lang === "en" ? "Lunar Calendar" : "农历";
    }

    const idx = Math.floor((((solarLonDeg - 315) % 360) + 360) % 360 / 15) % 24;
    const termRow = SOLAR_TERMS[idx];
    const term = lang === "zh-Hant" ? termRow[2] : lang === "zh-Hans" ? termRow[1] : termRow[0];
    return { gregorian: greg, lunar, solarTerm: term };
  }

  function localClockParts(date, tz) {
    const f = new Intl.DateTimeFormat("en-US", {
      timeZone: tz, hour12: false, hour: "2-digit", minute: "2-digit", second: "2-digit",
    }).formatToParts(date);
    const h = parseInt(f.find(p => p.type === "hour")?.value || "0", 10) % 24;
    const m = parseInt(f.find(p => p.type === "minute")?.value || "0", 10);
    const s = parseInt(f.find(p => p.type === "second")?.value || "0", 10);
    const ms = date.getMilliseconds();
    return { h, m, s: s + ms / 1000 };
  }

  // Fixed-advance lining Canvas 2D numeral drawing (Ticket 066: Canvas ignores font-variant-numeric)
  function drawTabularText(ctx, text, x, y, fontPx, color, align = "center") {
    ctx.save();
    ctx.font = `600 ${fontPx}px -apple-system, BlinkMacSystemFont, "SF Pro Display", "Segoe UI", system-ui, sans-serif`;
    ctx.fillStyle = color;
    ctx.textBaseline = "middle";
    ctx.textAlign = "center";
    const digitAdvance = ctx.measureText("0").width * 1.03;
    const chars = [...text];
    const widths = chars.map(ch => /[0-9]/.test(ch) ? digitAdvance : ctx.measureText(ch).width);
    const total = widths.reduce((a, b) => a + b, 0);
    let cursor = align === "left" ? x : align === "right" ? x - total : x - total / 2;
    for (let i = 0; i < chars.length; i++) {
      ctx.fillText(chars[i], cursor + widths[i] / 2, y);
      cursor += widths[i];
    }
    ctx.restore();
  }

  // Direct browser Open-Meteo fetch (Ticket 063/065: CORS *, weight 1.0)
  async function fetchOpenMeteo(lat, lon) {
    const url = `https://api.open-meteo.com/v1/forecast?latitude=${lat.toFixed(2)}&longitude=${lon.toFixed(2)}` +
      `&hourly=weather_code,precipitation_probability,precipitation,cloud_cover,pressure_msl,wind_speed_10m,uv_index,relative_humidity_2m` +
      `&minutely_15=temperature_2m,apparent_temperature&past_hours=24&forecast_hours=72&timezone=GMT&timeformat=unixtime`;
    const res = await fetch(url);
    if (!res.ok) throw new Error(`HTTP ${res.status}`);
    const j = await res.json();
    const hTimes = j.hourly?.time || [];
    const qTimes = j.minutely_15?.time || [];
    return {
      fetchedAt: Date.now(),
      hourly: hTimes.map((t, i) => ({
        t: t * 1000,
        wmo: j.hourly.weather_code[i],
        precipProb: j.hourly.precipitation_probability[i] ?? 0,
        wind: j.hourly.wind_speed_10m[i] ?? 0,
        humidity: j.hourly.relative_humidity_2m[i] ?? 50,
        pressure: j.hourly.pressure_msl[i] ?? 1013,
      })),
      q15: qTimes.map((t, i) => ({
        t: t * 1000,
        temp: j.minutely_15.temperature_2m[i],
        feelsLike: j.minutely_15.apparent_temperature[i],
      })),
    };
  }

  function resolveWeatherAt(snapshot, date) {
    if (!snapshot || !snapshot.hourly?.length) return null;
    const ms = date.getTime();
    let hIdx = 0;
    for (let i = 0; i < snapshot.hourly.length; i++) {
      if (snapshot.hourly[i].t <= ms) hIdx = i;
    }
    let qIdx = 0;
    for (let i = 0; i < snapshot.q15.length; i++) {
      if (snapshot.q15[i].t <= ms) qIdx = i;
    }
    const h = snapshot.hourly[hIdx];
    const q = snapshot.q15[qIdx] || { temp: 18, feelsLike: 18 };
    const forecastMarks = [];
    const thermalMarks = [];
    for (let ahead = 1; ahead <= 11; ahead++) {
      const target = ms + ahead * 3600000;
      const fh = snapshot.hourly.find(x => Math.abs(x.t - target) < 2000000);
      const fq = snapshot.q15.find(x => Math.abs(x.t - target) < 900000);
      if (fh && fh.precipProb >= 30) {
        forecastMarks.push({ ahead, isSnow: wmoToCategory(fh.wmo) === "snow", prob: fh.precipProb / 100 });
      }
      if (fq) {
        thermalMarks.push({ ahead, feelsLike: fq.feelsLike });
      }
    }
    return {
      temp: q.temp,
      feelsLike: q.feelsLike,
      wmo: h.wmo,
      category: wmoToCategory(h.wmo),
      wind: h.wind,
      humidity: h.humidity,
      pressure: h.pressure,
      precipProb: h.precipProb,
      forecastMarks,
      thermalMarks,
      freshness: "fresh",
    };
  }

  class WebDialRenderer {
    constructor(canvas) {
      this.canvas = canvas;
      this.ctx = canvas.getContext("2d", { alpha: false });
      this.baseCache = document.createElement("canvas");
      this.baseCtx = this.baseCache.getContext("2d");
      this.scratch = document.createElement("canvas");
      this.scratchCtx = this.scratch.getContext("2d");
      this.cacheKey = "";
      this.width = 0;
      this.height = 0;
      this.dpr = 1;
    }

    resize(cssSize) {
      const dpr = Math.min(window.devicePixelRatio || 1, 2.5);
      const px = Math.max(200, Math.round(cssSize * dpr));
      if (this.canvas.width !== px || this.canvas.height !== px || this.dpr !== dpr) {
        this.dpr = dpr;
        this.width = cssSize;
        this.height = cssSize;
        this.canvas.width = px;
        this.canvas.height = px;
        this.canvas.style.width = `${cssSize}px`;
        this.canvas.style.height = `${cssSize}px`;
        this.baseCache.width = px;
        this.baseCache.height = px;
        this.scratch.width = px;
        this.scratch.height = px;
        this.cacheKey = "";
      }
    }

    // Static layer cache (plate, outer halo, rehaut, ticks, batons, lining numerals)
    ensureStaticBase(R, C, theme, style) {
      const key = `${this.canvas.width}|${theme.plateTop}|${theme.plateBottom}|${theme.darkness.toFixed(2)}|${style}`;
      if (this.cacheKey === key) return;
      this.cacheKey = key;
      const ctx = this.baseCtx;
      ctx.save();
      ctx.setTransform(this.dpr, 0, 0, this.dpr, 0, 0);
      ctx.fillStyle = "#000000";
      ctx.fillRect(0, 0, this.width, this.height);

      // 1. ArtisticRim outer halo in pure-black surround (0.985R..1.11R) — zero ctx.filter
      const haloColors = {
        observatory: ["rgba(196,161,90,0.28)", "rgba(74,143,231,0.14)"],
        inkBrush: ["rgba(220,214,200,0.24)", "rgba(180,75,55,0.16)"],
        oilPainting: ["rgba(226,164,74,0.32)", "rgba(76,120,196,0.20)"],
        artDeco: ["rgba(218,180,98,0.36)", "rgba(196,161,90,0.10)"],
        bauhaus: ["rgba(217,74,54,0.26)", "rgba(58,118,214,0.22)"],
      }[style] || ["rgba(196,161,90,0.25)", "rgba(74,143,231,0.12)"];
      const halo = ctx.createRadialGradient(C, C, R * 0.96, C, C, R * 1.11);
      halo.addColorStop(0, haloColors[0]);
      halo.addColorStop(0.55, haloColors[1]);
      halo.addColorStop(1, "rgba(0,0,0,0)");
      ctx.fillStyle = halo;
      ctx.beginPath();
      ctx.arc(C, C, R * 1.11, 0, TAU);
      ctx.fill();

      // 2. Dial plate clipped to 0.985R
      ctx.save();
      ctx.beginPath();
      ctx.arc(C, C, R * LAYOUT.rehautOuter, 0, TAU);
      ctx.clip();

      const plateGrad = ctx.createLinearGradient(C, C - R, C, C + R);
      plateGrad.addColorStop(0, theme.plateTop);
      plateGrad.addColorStop(1, theme.plateBottom);
      ctx.fillStyle = plateGrad;
      ctx.fillRect(0, 0, this.width, this.height);

      // Subtle inner vignette
      const vig = ctx.createRadialGradient(C, C, R * 0.45, C, C, R * 0.98);
      vig.addColorStop(0, "rgba(0,0,0,0)");
      vig.addColorStop(1, theme.isDark ? "rgba(0,0,0,0.35)" : "rgba(42,35,24,0.08)");
      ctx.fillStyle = vig;
      ctx.fillRect(0, 0, this.width, this.height);

      // 3. Rehaut beveled outer ring
      const rehaut = ctx.createRadialGradient(C, C, R * LAYOUT.rehautInner, C, C, R * LAYOUT.rehautOuter);
      rehaut.addColorStop(0, theme.rehautInner);
      rehaut.addColorStop(1, theme.rehautOuter);
      ctx.strokeStyle = rehaut;
      ctx.lineWidth = R * (LAYOUT.rehautOuter - LAYOUT.rehautInner);
      ctx.beginPath();
      ctx.arc(C, C, R * ((LAYOUT.rehautOuter + LAYOUT.rehautInner) / 2), 0, TAU);
      ctx.stroke();

      // Subtle astrolabe degree engraving on Rehaut
      ctx.strokeStyle = theme.isDark ? "rgba(196,161,90,0.22)" : "rgba(31,36,45,0.16)";
      ctx.lineWidth = Math.max(0.6, R * 0.002);
      ctx.beginPath();
      ctx.arc(C, C, R * LAYOUT.rehautInner, 0, TAU);
      ctx.stroke();

      // 4. Chapter Ring railroad track + 60 ticks + 12 applied hour batons + lining numerals
      ctx.strokeStyle = theme.isDark ? "rgba(234,240,248,0.18)" : "rgba(31,36,45,0.20)";
      ctx.lineWidth = Math.max(0.7, R * 0.0022);
      for (const rad of [LAYOUT.trackOuter, LAYOUT.trackInner]) {
        ctx.beginPath();
        ctx.arc(C, C, R * rad, 0, TAU);
        ctx.stroke();
      }

      for (let i = 0; i < 60; i++) {
        const a = (i * 6 - 90) * DEG;
        const isFive = i % 5 === 0;
        const r0 = R * (isFive ? LAYOUT.fiveMinuteTickInner : LAYOUT.trackInner);
        const r1 = R * LAYOUT.trackOuter;
        ctx.strokeStyle = isFive ? theme.ink : theme.inkMuted;
        ctx.lineWidth = Math.max(0.8, R * (isFive ? 0.0055 : 0.0025));
        ctx.beginPath();
        ctx.moveTo(C + r0 * Math.cos(a), C + r0 * Math.sin(a));
        ctx.lineTo(C + r1 * Math.cos(a), C + r1 * Math.sin(a));
        ctx.stroke();
      }

      for (let h = 0; h < 12; h++) {
        const degs = h === 0 ? [-LAYOUT.doubleBatonSpreadDeg, LAYOUT.doubleBatonSpreadDeg] : [h * 30];
        for (const d of degs) {
          const a = (d - 90) * DEG;
          ctx.save();
          ctx.translate(C, C);
          ctx.rotate(a);
          const w = R * LAYOUT.batonWidth * (h === 0 ? 0.72 : 1);
          const x0 = R * LAYOUT.batonInner, x1 = R * LAYOUT.batonOuter;
          ctx.fillStyle = theme.isDark ? "#dce5f2" : "#222935";
          ctx.fillRect(x0, -w / 2, x1 - x0, w);
          if (theme.lume > 0.05) {
            ctx.fillStyle = `rgba(213,243,255,${0.85 * theme.lume})`;
            ctx.fillRect(x0 + w * 0.25, -w * 0.22, (x1 - x0) - w * 0.5, w * 0.44);
          }
          ctx.restore();
        }
        // Lining 5-minute numerals (05..60)
        const num = h === 0 ? "60" : String(h * 5).padStart(2, "0");
        const na = (h * 30 - 90) * DEG;
        const nx = C + R * LAYOUT.numeralRadius * Math.cos(na);
        const ny = C + R * LAYOUT.numeralRadius * Math.sin(na);
        drawTabularText(ctx, num, nx, ny, Math.max(8, R * LAYOUT.numeralSize), theme.inkMuted);
      }

      ctx.restore();
      ctx.restore();
    }

    draw(frame) {
      const ctx = this.ctx;
      const C = this.width / 2;
      const R = (this.width / 2) * LAYOUT.dialScale;
      const theme = frame.theme;
      const style = frame.effectiveStyle;

      this.ensureStaticBase(R, C, theme, style);
      ctx.setTransform(this.dpr, 0, 0, this.dpr, 0, 0);
      ctx.drawImage(this.baseCache, 0, 0, this.width, this.height);

      // Scrub pulse on outer rehaut
      if (frame.isScrubbing || frame.scrubOffsetSec !== 0) {
        ctx.save();
        ctx.strokeStyle = `rgba(196,161,90,${frame.isScrubbing ? 0.85 : 0.42})`;
        ctx.lineWidth = Math.max(2, R * 0.012);
        ctx.beginPath();
        ctx.arc(C, C, R * ((LAYOUT.rehautOuter + LAYOUT.rehautInner) / 2), 0, TAU);
        ctx.stroke();
        ctx.restore();
      }

      // Clip interior dial face
      ctx.save();
      ctx.beginPath();
      ctx.arc(C, C, R * LAYOUT.rehautOuter, 0, TAU);
      ctx.clip();

      // 1. Sky Dome: horizon + orbiting Sun & tilted Moon
      this.drawSkyDome(ctx, R, C, frame, theme);

      // 2. Thermal Arc (0.880R) & Forecast Ring (0.908R)
      this.drawChapterArcs(ctx, R, C, frame, theme);

      // 3. Dial Printing (Gregorian + Lunar + Solar Term, dynamic upper/lower avoidance)
      this.drawDialPrinting(ctx, R, C, frame, theme);

      // 4. Main Hands (Classic HandStyle or Living Hand) + Keeper Carriage & Resident
      this.drawHandsAndResidents(ctx, R, C, frame, theme, style);

      // 5. Glass Weather layers (strictly above hands, zero ctx.filter, scratch canvas for mist)
      this.drawGlassWeather(ctx, R, C, frame, theme);

      ctx.restore();
    }

    drawSkyDome(ctx, R, C, frame, theme) {
      // Hairline 9h-to-3h horizon
      ctx.save();
      const grad = ctx.createLinearGradient(C - R * LAYOUT.horizonHalfWidth, C, C + R * LAYOUT.horizonHalfWidth, C);
      grad.addColorStop(0, "rgba(196,161,90,0)");
      grad.addColorStop(0.5, theme.isDark ? "rgba(196,161,90,0.34)" : "rgba(31,36,45,0.20)");
      grad.addColorStop(1, "rgba(196,161,90,0)");
      ctx.strokeStyle = grad;
      ctx.lineWidth = Math.max(0.8, R * 0.0025);
      ctx.beginPath();
      ctx.moveTo(C - R * LAYOUT.horizonHalfWidth, C);
      ctx.lineTo(C + R * LAYOUT.horizonHalfWidth, C);
      ctx.stroke();

      // Sun position
      const sunAngle = frame.sky.sunHourAngle - Math.PI / 2;
      const sx = C + R * LAYOUT.orbitRadius * Math.cos(sunAngle);
      const sy = C + R * LAYOUT.orbitRadius * Math.sin(sunAngle);
      const sunAlpha = frame.sky.sunAltitude >= 0 ? 1 : LAYOUT.belowHorizonAlpha;
      const sr = R * LAYOUT.bodyRadius;
      ctx.save();
      ctx.globalAlpha = sunAlpha;
      if (theme.darkness > 0.35) ctx.globalCompositeOperation = "lighter";
      const sg = ctx.createRadialGradient(sx, sy, sr * 0.2, sx, sy, sr * 2.5);
      sg.addColorStop(0, "#fff2c6");
      sg.addColorStop(0.4, "rgba(235,178,76,0.55)");
      sg.addColorStop(1, "rgba(235,178,76,0)");
      ctx.fillStyle = sg;
      ctx.beginPath();
      ctx.arc(sx, sy, sr * 2.5, 0, TAU);
      ctx.fill();
      ctx.fillStyle = theme.darkness < 0.35 ? "#d98d2b" : "#ffe7a3";
      ctx.beginPath();
      ctx.arc(sx, sy, sr * 0.82, 0, TAU);
      ctx.fill();
      ctx.restore();

      // Moon position & true phase
      const moonAngle = frame.sky.moonHourAngle - Math.PI / 2;
      const mx = C + R * LAYOUT.orbitRadius * Math.cos(moonAngle);
      const my = C + R * LAYOUT.orbitRadius * Math.sin(moonAngle);
      const mr = sr * 0.78;
      ctx.save();
      ctx.globalAlpha = my <= C ? 0.92 : LAYOUT.belowHorizonAlpha;
      ctx.fillStyle = theme.isDark ? "#232c3f" : "#c8c2b4";
      ctx.beginPath();
      ctx.arc(mx, my, mr, 0, TAU);
      ctx.fill();
      // Illuminated crescent/gibbous
      const phaseRad = frame.sky.moonPhaseAngle * DEG;
      const illum = (1 - Math.cos(phaseRad)) / 2;
      ctx.fillStyle = theme.isDark ? "#eef3fc" : "#f7f4ec";
      ctx.beginPath();
      ctx.arc(mx, my, mr, -Math.PI / 2, Math.PI / 2, frame.sky.moonPhaseAngle > 180);
      const rx = Math.abs(Math.cos(phaseRad)) * mr;
      ctx.ellipse(mx, my, Math.max(0.5, rx), mr, 0, Math.PI / 2, -Math.PI / 2, illum > 0.5 ? frame.sky.moonPhaseAngle <= 180 : frame.sky.moonPhaseAngle > 180);
      ctx.fill();
      ctx.restore();
      ctx.restore();
    }

    drawChapterArcs(ctx, R, C, frame, theme) {
      const hourDeg = ((frame.clock.h % 12) + frame.clock.m / 60) * 30;
      ctx.save();
      ctx.lineCap = "round";
      // Thermal Arc (inner Chapter Ring, +1h..+11h feels-like warmth)
      const tMarks = frame.weather.thermalMarks || [];
      for (const m of tMarks) {
        const a0 = (hourDeg + (m.ahead - 0.42) * 30 - 90) * DEG;
        const a1 = (hourDeg + (m.ahead + 0.42) * 30 - 90) * DEG;
        ctx.strokeStyle = thermalBandColor(m.feelsLike);
        ctx.globalAlpha = theme.isDark ? 0.82 : 0.72;
        ctx.lineWidth = R * LAYOUT.thermalArcWidth;
        ctx.beginPath();
        ctx.arc(C, C, R * LAYOUT.thermalArcRadius, a0, a1);
        ctx.stroke();
      }
      // Forecast Ring (outer Chapter Ring, precip prob >= 30%)
      const fMarks = frame.weather.forecastMarks || [];
      for (const m of fMarks) {
        const a0 = (hourDeg + (m.ahead - 0.40) * 30 - 90) * DEG;
        const a1 = (hourDeg + (m.ahead + 0.40) * 30 - 90) * DEG;
        ctx.strokeStyle = m.isSnow ? "#cfe6ff" : "#4a8fe7";
        ctx.globalAlpha = 0.45 + 0.5 * m.prob;
        ctx.lineWidth = R * LAYOUT.forecastRingWidth;
        ctx.beginPath();
        ctx.arc(C, C, R * LAYOUT.forecastRingRadius, a0, a1);
        ctx.stroke();
      }
      ctx.restore();
    }

    drawDialPrinting(ctx, R, C, frame, theme) {
      const p = frame.printing;
      const isCN = frame.lang !== "en";
      const serifStack = frame.lang === "zh-Hant"
        ? '"Songti TC", "Hiragino Mincho ProN", "Noto Serif CJK TC", "PMingLiU", serif'
        : '"Songti SC", "Hiragino Mincho ProN", "Noto Serif CJK SC", "SimSun", serif';
      const sansStack = '-apple-system, BlinkMacSystemFont, "SF Pro Display", "Segoe UI", system-ui, sans-serif';

      ctx.save();
      ctx.textAlign = "center";
      ctx.textBaseline = "middle";

      // Gregorian line
      ctx.font = `500 ${Math.max(10, R * LAYOUT.gregorianSize)}px ${sansStack}`;
      ctx.fillStyle = theme.inkMuted;
      ctx.fillText(p.gregorian, C, C + R * LAYOUT.gregorianY);

      // Hairline divider
      ctx.strokeStyle = theme.isDark ? "rgba(196,161,90,0.38)" : "rgba(31,36,45,0.22)";
      ctx.lineWidth = Math.max(0.8, R * 0.0022);
      ctx.beginPath();
      ctx.moveTo(C - R * 0.14, C + R * LAYOUT.dividerY);
      ctx.lineTo(C + R * 0.14, C + R * LAYOUT.dividerY);
      ctx.stroke();

      // Lunar + Solar Term
      if (isCN) {
        const lunarText = `${p.lunar} · ${p.solarTerm}`;
        ctx.font = `500 ${Math.max(11, R * LAYOUT.lunarSizeChinese)}px ${serifStack}`;
        ctx.fillStyle = theme.ink;
        ctx.fillText(lunarText, C, C + R * LAYOUT.lunarYChinese);
      } else {
        ctx.font = `500 ${Math.max(10, R * LAYOUT.lunarSizeEnglish)}px Georgia, serif`;
        ctx.fillStyle = theme.ink;
        ctx.fillText(p.lunar, C, C + R * LAYOUT.lunarYEnglish);
        ctx.font = `600 ${Math.max(9.5, R * LAYOUT.termSizeEnglish)}px ${sansStack}`;
        ctx.fillStyle = "#c4a15a";
        ctx.fillText(p.solarTerm, C, C + R * LAYOUT.termYEnglish);
      }
      ctx.restore();
    }

    drawHandsAndResidents(ctx, R, C, frame, theme, style) {
      const hourDeg = ((frame.clock.h % 12) + frame.clock.m / 60 + frame.clock.s / 3600) * 30;
      const bounceDeg = frame.minuteBounceDeg || 0;
      const minDeg = frame.clock.m * 6 + bounceDeg;
      const secDeg = frame.clock.s * 6;
      const spineCol = thermalBandColor(frame.weather.feelsLike);
      const livingForm = frame.effectiveLivingHand;

      // Hour hand
      this.drawHandBlade(ctx, R, C, hourDeg, LAYOUT.hourHandLength, 0.036, style, livingForm, theme, spineCol, frame.phase, true);

      // Gravity-leveled Keeper Carriage & Hour-Hand Resident (with tap hop)
      this.drawKeeperCarriage(ctx, R, C, hourDeg, frame, theme, style);

      // Minute hand
      this.drawHandBlade(ctx, R, C, minDeg, LAYOUT.minuteHandLength, 0.025, style, livingForm, theme, spineCol, frame.phase, false);

      // Minute-Hand Mover preview (if active)
      if (frame.minuteMoverAnim && frame.minuteMoverAnim.progress < 1) {
        this.drawMinuteMover(ctx, R, C, minDeg, frame.minuteMoverAnim, theme);
      }

      // Weather Second Hand + Second-Hand Actor (hidden while Time-Scrubbing)
      if (!frame.isScrubbing && frame.scrubOffsetSec === 0) {
        this.drawSecondHand(ctx, R, C, secDeg, frame, theme);
        if (frame.companionsEnabled && !frame.reducedMotion) {
          this.drawSecondActor(ctx, R, C, secDeg, frame, theme);
        }
      }

      // Center pinion cap
      ctx.save();
      ctx.fillStyle = "#c4a15a";
      ctx.beginPath();
      ctx.arc(C, C, R * 0.024, 0, TAU);
      ctx.fill();
      ctx.fillStyle = theme.isDark ? "#0d111a" : "#f5efe6";
      ctx.beginPath();
      ctx.arc(C, C, R * 0.009, 0, TAU);
      ctx.fill();
      ctx.restore();
    }

    drawHandBlade(ctx, R, C, deg, lenF, widthF, style, livingForm, theme, spineCol, phase, isHour) {
      const a = (deg - 90) * DEG;
      const len = R * lenF;
      const tail = R * (isHour ? 0.11 : 0.14);
      const w = R * widthF;

      ctx.save();
      ctx.translate(C, C);
      ctx.rotate(a);

      // Living Hand forms (curated v1 4: starStream, livingBranch, koiStream, brassExpress)
      if (livingForm) {
        // Continuous reading line to exact tip
        ctx.strokeStyle = theme.isDark ? "rgba(235,242,252,0.55)" : "rgba(28,36,52,0.48)";
        ctx.lineWidth = Math.max(1.2, R * 0.005);
        ctx.beginPath();
        ctx.moveTo(-tail * 0.6, 0);
        ctx.lineTo(len, 0);
        ctx.stroke();

        const count = isHour ? 7 : 10;
        for (let i = 1; i <= count; i++) {
          const t = i / (count + 0.5);
          const x = len * t;
          const sway = Math.sin(phase * 2.6 + i * 0.9) * w * 0.35;
          if (livingForm === "starStream") {
            const rad = w * (0.34 - 0.14 * t);
            ctx.fillStyle = i % 2 === 0 ? "#ffe7a3" : spineCol;
            ctx.beginPath();
            ctx.arc(x, sway * 0.45, Math.max(1.5, rad), 0, TAU);
            ctx.fill();
          } else if (livingForm === "livingBranch") {
            ctx.fillStyle = i % 3 === 0 ? "#e6a0b4" : "#5ea872";
            ctx.beginPath();
            ctx.ellipse(x, (i % 2 ? 1 : -1) * w * 0.42 + sway * 0.25, w * 0.45, w * 0.20, (i % 2 ? 0.5 : -0.5), 0, TAU);
            ctx.fill();
          } else if (livingForm === "koiStream") {
            ctx.fillStyle = i % 2 === 0 ? "#e05a3a" : "#f4f1ea";
            ctx.beginPath();
            ctx.ellipse(x, sway * 0.45, w * 0.46, w * 0.20, 0, 0, TAU);
            ctx.fill();
          } else if (livingForm === "brassExpress") {
            ctx.fillStyle = i === count ? "#c84b31" : "#c4a15a";
            ctx.fillRect(x - w * 0.38, -w * 0.26, w * 0.72, w * 0.52);
          }
        }
        // Exact reading tip chevron
        ctx.fillStyle = spineCol;
        ctx.beginPath();
        ctx.moveTo(len, 0);
        ctx.lineTo(len - w * 0.85, -w * 0.35);
        ctx.lineTo(len - w * 0.85, w * 0.35);
        ctx.closePath();
        ctx.fill();
        ctx.restore();
        return;
      }

      // Drop shadow (no ctx.filter)
      ctx.fillStyle = theme.isDark ? "rgba(0,0,0,0.42)" : "rgba(22,30,45,0.16)";
      ctx.beginPath();
      ctx.moveTo(-tail + 2, -w * 0.35 + 3);
      ctx.lineTo(len + 2, 3);
      ctx.lineTo(-tail + 2, w * 0.35 + 3);
      ctx.closePath();
      ctx.fill();

      // 5 Classic HandStyles
      if (style === "bauhaus") {
        ctx.fillStyle = isHour ? "#c84b31" : "#3a76d6";
        ctx.fillRect(-tail * 0.7, -w * 0.38, len + tail * 0.7, w * 0.76);
        ctx.fillStyle = spineCol;
        ctx.fillRect(0, -w * 0.14, len * 0.84, w * 0.28);
      } else if (style === "inkBrush") {
        ctx.fillStyle = theme.isDark ? "#dde4ef" : "#1c2026";
        ctx.beginPath();
        ctx.moveTo(-tail, -w * 0.22);
        ctx.quadraticCurveTo(len * 0.45, -w * 0.62, len, 0);
        ctx.quadraticCurveTo(len * 0.45, w * 0.52, -tail, w * 0.22);
        ctx.closePath();
        ctx.fill();
        ctx.fillStyle = spineCol;
        ctx.fillRect(len * 0.12, -w * 0.12, len * 0.65, w * 0.24);
      } else if (style === "artDeco") {
        ctx.fillStyle = "#c4a15a";
        ctx.beginPath();
        ctx.moveTo(-tail, -w * 0.32);
        ctx.lineTo(len * 0.72, -w * 0.32);
        ctx.lineTo(len * 0.84, -w * 0.16);
        ctx.lineTo(len, 0);
        ctx.lineTo(len * 0.84, w * 0.16);
        ctx.lineTo(len * 0.72, w * 0.32);
        ctx.lineTo(-tail, w * 0.32);
        ctx.closePath();
        ctx.fill();
        ctx.fillStyle = spineCol;
        ctx.fillRect(R * 0.05, -w * 0.14, len * 0.64, w * 0.28);
      } else if (style === "oilPainting") {
        const g = ctx.createLinearGradient(0, -w, 0, w);
        g.addColorStop(0, "#e2a94b");
        g.addColorStop(0.5, theme.handA);
        g.addColorStop(1, "#3b5e8f");
        ctx.fillStyle = g;
        ctx.beginPath();
        ctx.moveTo(-tail, -w * 0.48);
        ctx.lineTo(len, 0);
        ctx.lineTo(-tail, w * 0.48);
        ctx.closePath();
        ctx.fill();
        ctx.fillStyle = spineCol;
        ctx.fillRect(R * 0.04, -w * 0.15, len * 0.74, w * 0.30);
      } else {
        // Observatory faceted Dauphine
        ctx.fillStyle = theme.handA;
        ctx.beginPath();
        ctx.moveTo(-tail, 0);
        ctx.lineTo(0, -w * 0.52);
        ctx.lineTo(len, 0);
        ctx.closePath();
        ctx.fill();
        ctx.fillStyle = theme.handB;
        ctx.beginPath();
        ctx.moveTo(-tail, 0);
        ctx.lineTo(0, w * 0.52);
        ctx.lineTo(len, 0);
        ctx.closePath();
        ctx.fill();
        // Thermal Spine inlay
        ctx.fillStyle = spineCol;
        ctx.beginPath();
        ctx.moveTo(R * 0.04, -w * 0.14);
        ctx.lineTo(len * 0.84, 0);
        ctx.lineTo(R * 0.04, w * 0.14);
        ctx.closePath();
        ctx.fill();
      }
      ctx.restore();
    }

    drawKeeperCarriage(ctx, R, C, hourDeg, frame, theme) {
      const a = (hourDeg - 90) * DEG;
      const kx = C + R * LAYOUT.keeperAnchor * Math.cos(a);
      const ky = C + R * LAYOUT.keeperAnchor * Math.sin(a);
      const kSize = R * (R >= LAYOUT.largeDialRadius ? LAYOUT.keeperSizeLarge : LAYOUT.keeperSize * 1.25);
      const hop = frame.keeperHop > 0 ? Math.sin(frame.keeperHop * Math.PI) * kSize * 0.36 : 0;
      const outfit = keeperOutfit(frame.weather.feelsLike);
      const prop = keeperProp(frame.weather.category, frame.weather.temp);
      const resident = frame.resident;

      // Save hit target in CSS coords for click/tap interaction
      this.keeperHit = { x: kx, y: ky, r: kSize * 0.95 };

      ctx.save();
      ctx.translate(kx, ky - hop);

      // Gravity-leveled brass carriage cradle
      ctx.fillStyle = theme.isDark ? "rgba(22,28,40,0.92)" : "rgba(44,50,62,0.88)";
      ctx.strokeStyle = "#c4a15a";
      ctx.lineWidth = Math.max(1.2, kSize * 0.045);
      ctx.beginPath();
      ctx.roundRect(-kSize * 0.56, -kSize * 0.12, kSize * 1.12, kSize * 0.42, kSize * 0.18);
      ctx.fill();
      ctx.stroke();

      // Resident body dressed by feelsLike outfit
      const bodyColor = {
        snowman: "#f2f7ff",
        parka: "#386cb0",
        bundled: "#8a4b38",
        content: "#4d7a62",
        summer: "#e6a63e",
        melting: "#d95b3c",
        offline: "#8b94a3",
      }[outfit];

      // Head + ears by Hour-Hand Resident
      const headY = -kSize * 0.44;
      const headR = kSize * 0.25;
      const fur = {
        keeper: outfit === "snowman" ? "#f4f8ff" : "#f3d6b8",
        cat: "#f2c88b",
        bear: "#9e6b43",
        fox: "#d96b38",
        rabbit: "#f3eee6",
      }[resident];

      // Body
      ctx.fillStyle = bodyColor;
      ctx.beginPath();
      ctx.ellipse(0, -kSize * 0.06, kSize * 0.28, kSize * 0.26, 0, 0, TAU);
      ctx.fill();

      // Ears for non-human residents
      ctx.fillStyle = fur;
      if (resident === "cat" || resident === "fox") {
        for (const s of [-1, 1]) {
          ctx.beginPath();
          ctx.moveTo(s * headR * 0.35, headY - headR * 0.65);
          ctx.lineTo(s * headR * 0.95, headY - headR * 1.38);
          ctx.lineTo(s * headR * 0.95, headY - headR * 0.28);
          ctx.closePath();
          ctx.fill();
        }
      } else if (resident === "bear") {
        for (const s of [-1, 1]) {
          ctx.beginPath();
          ctx.arc(s * headR * 0.78, headY - headR * 0.72, headR * 0.36, 0, TAU);
          ctx.fill();
        }
      } else if (resident === "rabbit") {
        for (const s of [-1, 1]) {
          ctx.beginPath();
          ctx.ellipse(s * headR * 0.44, headY - headR * 1.35, headR * 0.24, headR * 0.68, s * 0.14, 0, TAU);
          ctx.fill();
        }
      }

      // Head
      ctx.fillStyle = fur;
      ctx.beginPath();
      ctx.arc(0, headY, headR, 0, TAU);
      ctx.fill();

      // Outfit hat / scarf
      if (outfit === "snowman") {
        ctx.fillStyle = "#1c222e";
        ctx.fillRect(-headR * 0.7, headY - headR * 1.55, headR * 1.4, headR * 0.78);
        ctx.fillRect(-headR * 1.05, headY - headR * 0.85, headR * 2.1, headR * 0.22);
      } else if (outfit === "melting") {
        ctx.fillStyle = "#e8c474";
        ctx.beginPath();
        ctx.ellipse(0, headY - headR * 0.75, headR * 1.45, headR * 0.32, 0, 0, TAU);
        ctx.fill();
      } else if (outfit === "parka" || outfit === "bundled") {
        ctx.fillStyle = "#c84b31";
        ctx.fillRect(-headR * 0.9, headY + headR * 0.62, headR * 1.8, headR * 0.34);
      }

      // Eyes / Sunglasses
      if (prop === "sunglasses") {
        ctx.fillStyle = "#111622";
        ctx.fillRect(-headR * 0.68, headY - headR * 0.16, headR * 0.56, headR * 0.30);
        ctx.fillRect(headR * 0.12, headY - headR * 0.16, headR * 0.56, headR * 0.30);
      } else {
        ctx.fillStyle = "#161b24";
        ctx.beginPath();
        ctx.arc(-headR * 0.34, headY - headR * 0.04, Math.max(1.2, headR * 0.13), 0, TAU);
        ctx.arc(headR * 0.34, headY - headR * 0.04, Math.max(1.2, headR * 0.13), 0, TAU);
        ctx.fill();
      }

      // Umbrella prop in rain / storm
      if (prop === "umbrella" || prop === "umbrellaInsideOut") {
        ctx.strokeStyle = "#d9c18a";
        ctx.lineWidth = Math.max(1.1, kSize * 0.04);
        ctx.beginPath();
        ctx.moveTo(kSize * 0.32, -kSize * 0.08);
        ctx.lineTo(kSize * 0.32, -kSize * 1.05);
        ctx.stroke();
        ctx.fillStyle = prop === "umbrellaInsideOut" ? "#c84b31" : "#4a8fe7";
        ctx.beginPath();
        if (prop === "umbrellaInsideOut") {
          ctx.arc(kSize * 0.32, -kSize * 1.18, kSize * 0.42, 0.15 * Math.PI, 0.85 * Math.PI);
        } else {
          ctx.arc(kSize * 0.32, -kSize * 0.96, kSize * 0.44, Math.PI, 0);
        }
        ctx.closePath();
        ctx.fill();
      }

      // Cast lower temperature plaque (dark pill backing locked in 053 for daylight legibility)
      const tempText = frame.weather.temp != null ? `${Math.round(frame.weather.temp)}°` : "--";
      ctx.fillStyle = "rgba(14, 18, 27, 0.94)";
      ctx.strokeStyle = "rgba(196, 161, 90, 0.65)";
      ctx.lineWidth = Math.max(1, kSize * 0.032);
      ctx.beginPath();
      ctx.roundRect(-kSize * 0.46, kSize * 0.12, kSize * 0.92, kSize * 0.36, kSize * 0.16);
      ctx.fill();
      ctx.stroke();
      drawTabularText(ctx, tempText, 0, kSize * 0.31, Math.max(10, kSize * 0.25), "#f6efe2");

      ctx.restore();
    }

    drawSecondHand(ctx, R, C, secDeg, frame, theme) {
      const a = (secDeg - 90) * DEG;
      ctx.save();
      ctx.translate(C, C);
      ctx.rotate(a);
      const col = frame.weather.category === "storm" ? "#c84b31" : frame.weather.category === "rain" ? "#4a8fe7" : "#c4a15a";
      ctx.strokeStyle = col;
      ctx.lineWidth = Math.max(1.2, R * 0.005);
      ctx.beginPath();
      ctx.moveTo(-R * 0.18, 0);
      ctx.lineTo(R * 0.86, 0);
      ctx.stroke();
      // Counterweight motif
      ctx.fillStyle = col;
      ctx.beginPath();
      ctx.arc(-R * 0.13, 0, R * 0.022, 0, TAU);
      ctx.fill();
      ctx.restore();
    }

    drawSecondActor(ctx, R, C, secDeg, frame, theme) {
      const actor = frame.actor;
      const a = (secDeg - 96) * DEG;
      const r = R * 0.84;
      const ax = C + r * Math.cos(a);
      const ay = C + r * Math.sin(a);
      const u = R * 0.042;
      ctx.save();
      ctx.translate(ax, ay);
      if (actor === "firefly") {
        const g = ctx.createRadialGradient(0, 0, 1, 0, 0, u * 1.3);
        g.addColorStop(0, "rgba(255,244,168,0.95)");
        g.addColorStop(1, "rgba(255,232,120,0)");
        ctx.fillStyle = g;
        ctx.beginPath();
        ctx.arc(0, 0, u * 1.3, 0, TAU);
        ctx.fill();
      } else if (actor === "paperBoat") {
        ctx.fillStyle = "#f4efe6";
        ctx.beginPath();
        ctx.moveTo(-u, 0);
        ctx.lineTo(u, 0);
        ctx.lineTo(u * 0.6, u * 0.45);
        ctx.lineTo(-u * 0.6, u * 0.45);
        ctx.closePath();
        ctx.fill();
        ctx.beginPath();
        ctx.moveTo(0, -u * 0.72);
        ctx.lineTo(u * 0.48, 0);
        ctx.lineTo(-u * 0.48, 0);
        ctx.closePath();
        ctx.fill();
      } else if (actor === "wind") {
        ctx.strokeStyle = theme.isDark ? "rgba(210,230,255,0.75)" : "rgba(74,110,160,0.65)";
        ctx.lineWidth = Math.max(1.2, u * 0.16);
        ctx.beginPath();
        ctx.arc(0, 0, u * 0.55, 0.2, Math.PI * 1.5);
        ctx.stroke();
      } else {
        // Mouse rim-runner
        ctx.fillStyle = "#a89d92";
        ctx.beginPath();
        ctx.ellipse(0, 0, u * 0.58, u * 0.36, 0, 0, TAU);
        ctx.fill();
        ctx.beginPath();
        ctx.arc(u * 0.36, -u * 0.24, u * 0.20, 0, TAU);
        ctx.fill();
      }
      ctx.restore();
    }

    drawMinuteMover(ctx, R, C, minDeg, anim, theme) {
      const t = anim.progress;
      const a = (minDeg - 90) * DEG;
      const tipX = C + R * 0.68 * Math.cos(a);
      const tipY = C + R * 0.68 * Math.sin(a);
      const u = R * 0.048;
      ctx.save();
      ctx.globalAlpha = Math.sin(t * Math.PI);
      if (anim.mover === "watchmakerMallet") {
        ctx.translate(tipX + (1 - t) * u * 1.2, tipY - Math.sin(t * Math.PI) * u * 0.8);
        ctx.fillStyle = "#c4a15a";
        ctx.fillRect(-u * 0.45, -u * 0.22, u * 0.9, u * 0.44);
        ctx.strokeStyle = "rgba(196,161,90,0.6)";
        ctx.lineWidth = 1.5;
        ctx.beginPath();
        ctx.arc(0, 0, u * (0.4 + t * 1.4), 0, TAU);
        ctx.stroke();
      } else if (anim.mover === "raindropPlop") {
        ctx.translate(tipX, tipY - (1 - t) * R * 0.22);
        ctx.fillStyle = "#4a8fe7";
        ctx.beginPath();
        ctx.arc(0, 0, u * 0.34, 0, TAU);
        ctx.fill();
      } else {
        // Sparrow Sky Swoop
        const sx = tipX + (t - 0.5) * R * 0.42;
        const sy = tipY - Math.abs(t - 0.5) * R * 0.28;
        ctx.translate(sx, sy);
        ctx.fillStyle = "#8c694a";
        ctx.beginPath();
        ctx.ellipse(0, 0, u * 0.62, u * 0.32, -0.2, 0, TAU);
        ctx.fill();
        const wing = Math.sin(t * 18) * u * 0.45;
        ctx.strokeStyle = "#5c432d";
        ctx.lineWidth = Math.max(1.5, u * 0.16);
        ctx.beginPath();
        ctx.moveTo(-u * 0.2, 0);
        ctx.lineTo(0, -u * 0.5 + wing);
        ctx.lineTo(u * 0.3, 0);
        ctx.stroke();
      }
      ctx.restore();
    }

    drawGlassWeather(ctx, R, C, frame, theme) {
      const cat = frame.weather.category;
      const feels = frame.weather.feelsLike ?? 18;
      const t = frame.reducedMotion ? 0 : frame.phase;

      // Freezing frost rim glow (radial gradient, zero ctx.filter)
      if (feels <= 0) {
        const strength = clamp(-feels / 14, 0.2, 0.85);
        const frost = ctx.createRadialGradient(C, C, R * 0.72, C, C, R * 0.99);
        frost.addColorStop(0, "rgba(207,230,255,0)");
        frost.addColorStop(1, `rgba(207,230,255,${0.42 * strength})`);
        ctx.fillStyle = frost;
        ctx.fillRect(0, 0, this.width, this.height);
      }

      // Heat copper glow (>= 30°C)
      if (feels >= 30) {
        const strength = clamp((feels - 29) / 10, 0.25, 0.85);
        const heat = ctx.createRadialGradient(C, C, R * 0.68, C, C, R * 0.99);
        heat.addColorStop(0, "rgba(225,112,56,0)");
        heat.addColorStop(1, `rgba(225,112,56,${0.38 * strength})`);
        ctx.fillStyle = heat;
        ctx.fillRect(0, 0, this.width, this.height);
      }

      // Rain / Storm streaks + lightning flash
      if (cat === "rain" || cat === "storm") {
        ctx.save();
        ctx.strokeStyle = theme.darkness < 0.35 ? "rgba(52,98,168,0.42)" : "rgba(170,210,255,0.52)";
        ctx.lineWidth = Math.max(1, R * 0.004);
        ctx.lineCap = "round";
        for (let i = 0; i < 36; i++) {
          const x = C + (detRand(i, 1) * 1.9 - 0.95) * R;
          const speed = 0.55 + detRand(i, 2) * 0.6;
          const y = C - R + (((detRand(i, 3) + t * speed) % 1) * R * 2);
          const len = R * (0.045 + detRand(i, 4) * 0.045);
          ctx.beginPath();
          ctx.moveTo(x, y);
          ctx.lineTo(x - len * 0.16, y + len);
          ctx.stroke();
        }
        if (cat === "storm" && Math.sin(t * 1.9) > 0.96) {
          ctx.fillStyle = "rgba(235,244,255,0.22)";
          ctx.fillRect(0, 0, this.width, this.height);
        }
        ctx.restore();
      }

      // Snow particles + gentle bottom drift
      if (cat === "snow") {
        ctx.save();
        ctx.fillStyle = theme.darkness < 0.35 ? "rgba(255,255,255,0.92)" : "rgba(226,240,255,0.88)";
        for (let i = 0; i < 38; i++) {
          const sway = Math.sin(t * 1.2 + i) * R * 0.03;
          const x = C + (detRand(i, 7) * 1.9 - 0.95) * R + sway;
          const y = C - R + (((detRand(i, 8) + t * (0.14 + detRand(i, 9) * 0.12)) % 1) * R * 2);
          const rad = R * (0.006 + detRand(i, 10) * 0.009);
          ctx.beginPath();
          ctx.arc(x, y, rad, 0, TAU);
          ctx.fill();
        }
        ctx.restore();
      }

      // Mist glass condensation isolated in scratch canvas (validating Ticket 064 destination-out isolation)
      if (cat === "mist") {
        const sctx = this.scratchCtx;
        sctx.save();
        sctx.setTransform(this.dpr, 0, 0, this.dpr, 0, 0);
        sctx.clearRect(0, 0, this.width, this.height);
        const fog = sctx.createRadialGradient(C, C, R * 0.35, C, C, R);
        fog.addColorStop(0, "rgba(225,232,242,0.06)");
        fog.addColorStop(1, "rgba(225,232,242,0.42)");
        sctx.fillStyle = fog;
        sctx.fillRect(0, 0, this.width, this.height);
        // Carve clear drip trails using destination-out safely inside scratch canvas
        sctx.globalCompositeOperation = "destination-out";
        sctx.strokeStyle = "rgba(0,0,0,0.85)";
        sctx.lineWidth = Math.max(2, R * 0.012);
        sctx.lineCap = "round";
        for (let i = 0; i < 6; i++) {
          const dx = C + (detRand(i, 21) * 1.2 - 0.6) * R;
          const dy = C - R * 0.6 + ((detRand(i, 22) + t * 0.05) % 1) * R * 1.2;
          sctx.beginPath();
          sctx.moveTo(dx, dy);
          sctx.lineTo(dx, dy + R * 0.14);
          sctx.stroke();
        }
        sctx.restore();
        ctx.drawImage(this.scratch, 0, 0, this.width, this.height);
      }

      // Clear night twinkling stars
      if (cat === "clear" && theme.darkness > 0.7) {
        ctx.save();
        for (let i = 0; i < 28; i++) {
          const ang = detRand(i, 31) * TAU;
          const rad = R * (0.18 + detRand(i, 32) * 0.68);
          const tw = 0.35 + 0.65 * Math.abs(Math.sin(t * (1.2 + detRand(i, 33) * 2) + i));
          ctx.fillStyle = `rgba(235,244,255,${tw * 0.75})`;
          ctx.beginPath();
          ctx.arc(C + rad * Math.cos(ang), C + rad * Math.sin(ang), Math.max(0.8, R * 0.004), 0, TAU);
          ctx.fill();
        }
        ctx.restore();
      }
    }
  }

  window.PangmiDial = {
    LAYOUT, CITIES, HAND_STYLES, LIVING_HANDS, RESIDENTS, ACTORS, MOVERS, WEATHER_PRESETS,
    computeSky, resolveTheme, formatPrinting, localClockParts, fetchOpenMeteo, resolveWeatherAt,
    keeperOutfit, keeperProp, WebDialRenderer,
  };
})();
