// PROTOTYPE 053 · Watch Dial & Watch Complication Canvas Renderer (throwaway)
// Renders three structurally distinct wrist-scale variants (A / B / C), Always-On monochrome,
// Living Hands wrist legibility tests, and all 4 watchOS WidgetKit complication families.

window.WatchProto = (() => {
  const VARIANTS = {
    A: {
      key: 'A',
      name: 'Balanced Wrist Horology',
      summary: '12 batons + 60 ticks · 1.5× arcs · 1.35× Keeper · 2-line compact printing',
      tickMode: '60',
      batonWeight: 1.0,
      arcWidthMul: 1.5,
      keeperScale: 1.35,
      printingLines: 2,
      keeperCircularMode: 'bustAndRing',
      handWidthMul: 1.05,
    },
    B: {
      key: 'B',
      name: 'Bold Instrument (Tool Watch)',
      summary: '12 bold dive batons (no 60 minor ticks) · 2.0× perimeter arcs · 1.55× Keeper · 1-line date pill',
      tickMode: '12',
      batonWeight: 1.45,
      arcWidthMul: 2.0,
      keeperScale: 1.55,
      printingLines: 1,
      keeperCircularMode: 'oversizedNumeric',
      handWidthMul: 1.28,
    },
    C: {
      key: 'C',
      name: 'Open Observatory (Minimal)',
      summary: 'Fine batons + 60 hairline ticks · 1.15× arcs · 1.15× Keeper · wide Sky Dome',
      tickMode: '60fine',
      batonWeight: 0.72,
      arcWidthMul: 1.15,
      keeperScale: 1.15,
      printingLines: 2,
      keeperCircularMode: 'miniDialRing',
      handWidthMul: 0.88,
    },
  };

  const SCENES = {
    clearDay: {
      alt: 36, rising: true, temp: 22, weather: 'clear', labelEn: 'Clear', labelHans: '晴', labelHant: '晴',
      solarEn: 'Winter Solstice', solarHans: '冬至', solarHant: '冬至',
      lunarEn: '11th Mo · 20', lunarHans: '冬月二十', lunarHant: '冬月二十',
      weekdayEn: 'Tue 29', weekdayHans: '周二 29', weekdayHant: '週二 29',
      cityEn: 'Cupertino', cityHans: '库比蒂诺', cityHant: '庫比蒂諾',
      hour: 10, min: 9, rainHours: [],
      arcTemps: [22, 23, 24, 24, 23, 21, 19, 17, 15, 14, 13],
      relevanceEn: 'Solar Term · Winter Solstice', relevanceHans: '节气 · 冬至', relevanceHant: '節氣 · 冬至',
    },
    rainOnset: {
      alt: 18, rising: false, temp: 11, weather: 'rain', labelEn: 'Rain', labelHans: '小雨', labelHant: '小雨',
      solarEn: '', solarHans: '', solarHant: '',
      lunarEn: '11th Mo · 20', lunarHans: '冬月二十', lunarHant: '冬月二十',
      weekdayEn: 'Tue 29', weekdayHans: '周二 29', weekdayHant: '週二 29',
      cityEn: 'Seattle', cityHans: '西雅图', cityHant: '西雅圖',
      hour: 15, min: 22, rainHours: [1, 2, 3, 4, 5],
      arcTemps: [11, 10, 9, 8, 8, 7, 7, 7, 8, 9, 10],
      relevanceEn: 'Rain onset in 35m', relevanceHans: '35分钟后降雨', relevanceHant: '35分鐘後降雨',
    },
    snowFreeze: {
      alt: 12, rising: true, temp: -8, weather: 'snow', labelEn: 'Snow', labelHans: '雪', labelHant: '雪',
      solarEn: 'Minor Cold', solarHans: '小寒', solarHant: '小寒',
      lunarEn: '12th Mo · 06', lunarHans: '腊月初六', lunarHant: '臘月初六',
      weekdayEn: 'Tue 05', weekdayHans: '周二 05', weekdayHant: '週二 05',
      cityEn: 'Sapporo', cityHans: '札幌', cityHant: '札幌',
      hour: 9, min: 42, rainHours: [1, 2, 3, 6, 7],
      arcTemps: [-8, -9, -10, -10, -9, -7, -6, -7, -9, -11, -12],
      relevanceEn: 'Snow · Feels -8° (-7° swing)', relevanceHans: '降雪 · 体感 -8°', relevanceHant: '降雪 · 體感 -8°',
    },
    summerHeat: {
      alt: 58, rising: false, temp: 36, weather: 'clear', labelEn: 'Hot', labelHans: '酷暑', labelHant: '酷暑',
      solarEn: 'Major Heat', solarHans: '大暑', solarHant: '大暑',
      lunarEn: '6th Mo · 18', lunarHans: '六月十八', lunarHant: '六月十八',
      weekdayEn: 'Thu 23', weekdayHans: '周四 23', weekdayHant: '週四 23',
      cityEn: 'Tokyo', cityHans: '东京', cityHant: '東京',
      hour: 13, min: 48, rainHours: [],
      arcTemps: [36, 37, 37, 35, 33, 31, 29, 28, 27, 27, 28],
      relevanceEn: 'Solar Term · Major Heat', relevanceHans: '节气 · 大暑', relevanceHant: '節氣 · 大暑',
    },
    twilight: {
      alt: -3.2, rising: false, temp: 16, weather: 'clear', labelEn: 'Dusk', labelHans: '暮晴', labelHant: '暮晴',
      solarEn: 'Autumn Equinox', solarHans: '秋分', solarHant: '秋分',
      lunarEn: '8th Mo · 15', lunarHans: '八月十五', lunarHant: '八月十五',
      weekdayEn: 'Wed 23', weekdayHans: '周三 23', weekdayHant: '週三 23',
      cityEn: 'Hangzhou', cityHans: '杭州', cityHant: '杭州',
      hour: 18, min: 14, rainHours: [],
      arcTemps: [16, 14, 13, 12, 11, 10, 10, 11, 13, 15, 17],
      relevanceEn: 'Feels-like drop -6° in 3h', relevanceHans: '3小时降温 6°', relevanceHant: '3小時降溫 6°',
    },
    midnight: {
      alt: -28, rising: false, temp: 4, weather: 'clear', labelEn: 'Clear', labelHans: '晴夜', labelHant: '晴夜',
      solarEn: '', solarHans: '', solarHant: '',
      lunarEn: '11th Mo · 20', lunarHans: '冬月二十', lunarHant: '冬月二十',
      weekdayEn: 'Tue 29', weekdayHans: '周二 29', weekdayHant: '週二 29',
      cityEn: 'Zurich', cityHans: '苏黎世', cityHant: '蘇黎世',
      hour: 23, min: 16, rainHours: [],
      arcTemps: [4, 3, 2, 1, 1, 2, 3, 5, 7, 8, 9],
      relevanceEn: 'No active weather trigger', relevanceHans: '无天气触发（常态）', relevanceHant: '無天氣觸發（常態）',
    },
  };

  function bandColor(t) {
    if (t <= 0) return '#9CD3FF';      // Frost silver-blue
    if (t <= 10) return '#5FA4E8';     // Cold steel blue
    if (t <= 20) return '#56C2A8';     // Crisp jade
    if (t <= 28) return '#E0B55B';     // Warm champagne gold
    return '#E66343';                  // Hot vermilion copper
  }

  function themeFor(scene, isDarkForce) {
    const alt = isDarkForce ? -28 : scene.alt;
    if (alt >= 12) {
      const cool = scene.weather === 'rain' || scene.weather === 'snow';
      return {
        dark: false, lume: 0,
        top: cool ? '#D8DFEA' : '#F6F1E8',
        bot: cool ? '#C4CEDC' : '#EAE3D5',
        ink: '#1F242D', muted: '#5A6372',
        rehaut: '#C8C0B2',
        surroundTop: cool ? '#1E293B' : '#253954',
        surroundBot: '#0B1018',
      };
    }
    if (alt >= -5) {
      return {
        dark: true, lume: 0.72,
        top: '#323856', bot: '#181F36',
        ink: '#EEF3FA', muted: '#A8B5C9',
        rehaut: '#2A3347',
        surroundTop: '#3B2B4B', surroundBot: '#121828',
      };
    }
    return {
      dark: true, lume: 1,
      top: '#0D1324', bot: '#060911',
      ink: '#EAF0F8', muted: '#8E9BB0',
      rehaut: '#1A202D',
      surroundTop: '#101B33', surroundBot: '#060A13',
    };
  }

  function polar(cx, cy, r, deg) {
    const a = (deg - 90) * Math.PI / 180;
    return [cx + r * Math.cos(a), cy + r * Math.sin(a)];
  }

  function localize(scene, lang, field) {
    const suffix = lang === 'en' ? 'En' : lang === 'zh-Hant' ? 'Hant' : 'Hans';
    return scene[field + suffix];
  }

  function effectiveScene(state) {
    const base = SCENES[state.scene];
    const delta = state.crownOffset;
    if (delta === 0) return { ...base, tempDisplay: base.temp, h: base.hour, m: base.min, s: state.sec };
    if (state.scrubMode === 'forecast') {
      const totalH = (base.hour + delta + 240) % 24;
      const idx = Math.max(0, Math.min(base.arcTemps.length - 1, Math.abs(delta)));
      const tempDisplay = delta > 0 ? base.arcTemps[Math.min(delta - 1, base.arcTemps.length - 1)] : base.temp - Math.round(delta * 0.4);
      const altShift = Math.sin(((totalH - 6) / 12) * Math.PI) * 48;
      return {
        ...base,
        alt: altShift,
        temp: tempDisplay,
        tempDisplay,
        h: totalH,
        m: base.min,
        s: state.sec,
      };
    }
    // Almanac scrub (day offsets)
    const dayNum = ((29 + delta) % 30 + 30) % 30 + 1;
    return {
      ...base,
      tempDisplay: base.temp,
      weekdayEn: `Day ${dayNum}`,
      weekdayHans: `农历+${delta}日`,
      weekdayHant: `農曆+${delta}日`,
      h: base.hour,
      m: base.min,
      s: state.sec,
      almanacScrub: true,
    };
  }

  function drawResident(ctx, x, y, size, resident, temp, weather, mono, accentColor, offline) {
    ctx.save();
    ctx.translate(x, y);
    const r = size * 0.48;

    // Outfit palette from feels-like temperature
    let coat = '#58A88C';
    if (offline) coat = '#7F8A9C';
    else if (temp <= -5) coat = '#E8F2FC'; // snow sculpture
    else if (temp <= 4) coat = '#5C90D6';  // parka
    else if (temp <= 14) coat = '#4F9E8A'; // bundled
    else if (temp >= 30) coat = '#E69A45'; // summer straw hat

    const strokeCol = mono ? (accentColor || '#E8EEF5') : '#161B24';
    const fillMain = mono ? 'rgba(255,255,255,0.14)' : coat;
    const faceCol = mono ? 'rgba(255,255,255,0.22)' :
      (temp <= -5 && !offline ? '#F3F8FF' :
        resident === 'pangmiCat' ? '#F0A156' :
        resident === 'littleBear' ? '#9B6B46' :
        resident === 'littleFox' ? '#D96D3B' :
        resident === 'littleRabbit' ? '#F7EFE6' : '#F4D4B8');

    // Body
    ctx.beginPath();
    ctx.roundRect(-r * 0.68, r * 0.05, r * 1.36, r * 0.92, r * 0.45);
    ctx.fillStyle = fillMain;
    ctx.fill();
    ctx.strokeStyle = strokeCol;
    ctx.lineWidth = Math.max(1, size * 0.065);
    ctx.stroke();

    // Ears behind head
    if (resident === 'pangmiCat' || resident === 'littleFox') {
      for (const s of [-1, 1]) {
        ctx.beginPath();
        ctx.moveTo(s * r * 0.18, -r * 0.56);
        ctx.lineTo(s * r * 0.68, -r * 0.98);
        ctx.lineTo(s * r * 0.62, -r * 0.22);
        ctx.closePath();
        ctx.fillStyle = faceCol;
        ctx.fill();
        ctx.stroke();
      }
    } else if (resident === 'littleBear') {
      for (const s of [-1, 1]) {
        ctx.beginPath();
        ctx.arc(s * r * 0.52, -r * 0.68, r * 0.26, 0, Math.PI * 2);
        ctx.fillStyle = faceCol;
        ctx.fill();
        ctx.stroke();
      }
    } else if (resident === 'littleRabbit') {
      for (const s of [-1, 1]) {
        ctx.beginPath();
        ctx.ellipse(s * r * 0.32, -r * 0.95, r * 0.19, r * 0.46, s * 0.18, 0, Math.PI * 2);
        ctx.fillStyle = faceCol;
        ctx.fill();
        ctx.stroke();
      }
    }

    // Head
    ctx.beginPath();
    ctx.arc(0, -r * 0.30, r * 0.58, 0, Math.PI * 2);
    ctx.fillStyle = faceCol;
    ctx.fill();
    ctx.stroke();

    // Eyes
    ctx.fillStyle = mono ? '#FFFFFF' : '#181C24';
    for (const s of [-1, 1]) {
      ctx.beginPath();
      ctx.arc(s * r * 0.20, -r * 0.34, Math.max(0.9, r * 0.09), 0, Math.PI * 2);
      ctx.fill();
    }

    // Hat / umbrella cues
    if (!offline && temp >= 30) {
      // Straw hat brim
      ctx.beginPath();
      ctx.ellipse(0, -r * 0.78, r * 0.92, r * 0.20, 0, 0, Math.PI * 2);
      ctx.fillStyle = mono ? 'rgba(255,255,255,0.28)' : '#ECC978';
      ctx.fill();
      ctx.stroke();
    } else if (!offline && weather === 'rain') {
      // Mini rain umbrella canopy above resident
      ctx.beginPath();
      ctx.arc(0, -r * 0.82, r * 0.95, Math.PI, 0);
      ctx.closePath();
      ctx.fillStyle = mono ? (accentColor || 'rgba(255,255,255,0.35)') : '#3E84DF';
      ctx.fill();
      ctx.stroke();
    } else if (!offline && temp <= -5) {
      // Snowman top hat
      ctx.fillStyle = mono ? 'rgba(255,255,255,0.35)' : '#263040';
      ctx.fillRect(-r * 0.38, -r * 1.18, r * 0.76, r * 0.36);
      ctx.fillRect(-r * 0.56, -r * 0.86, r * 1.12, r * 0.12);
    }
    ctx.restore();
  }

  function drawLivingHandDecor(ctx, cx, cy, R, deg, fracLen, handForm, dark, mono) {
    if (handForm === 'classic' || mono) return;
    const count = Math.max(4, Math.round(R * 0.09));
    ctx.save();
    for (let i = 1; i <= count; i++) {
      const f = 0.16 + (i / (count + 0.5)) * (fracLen - 0.18);
      const [px, py] = polar(cx, cy, R * f, deg);
      if (handForm === 'livingBranch') {
        const side = i % 2 === 0 ? 1 : -1;
        const [lx, ly] = polar(px, py, R * 0.036, deg + side * 62);
        ctx.beginPath();
        ctx.ellipse(lx, ly, R * 0.028, R * 0.015, ((deg - 90) * Math.PI / 180) + side * 0.7, 0, Math.PI * 2);
        ctx.fillStyle = dark ? '#7ED29D' : '#3E8758';
        ctx.fill();
      } else if (handForm === 'starStream') {
        ctx.beginPath();
        ctx.arc(px, py, Math.max(1.2, R * 0.018 * (1 - i / (count + 3))), 0, Math.PI * 2);
        ctx.fillStyle = i % 2 === 0 ? '#F7DF9C' : '#9FD8FF';
        ctx.fill();
      } else if (handForm === 'koiStream') {
        ctx.beginPath();
        ctx.ellipse(px, py, R * 0.032, R * 0.014, (deg - 90) * Math.PI / 180, 0, Math.PI * 2);
        ctx.fillStyle = i % 2 === 0 ? '#EB6C42' : '#F4ECE0';
        ctx.fill();
      } else if (handForm === 'brassExpress') {
        ctx.save();
        ctx.translate(px, py);
        ctx.rotate((deg - 90) * Math.PI / 180);
        ctx.fillStyle = '#C4A15A';
        ctx.fillRect(-R * 0.022, -R * 0.016, R * 0.044, R * 0.032);
        ctx.restore();
      } else if (handForm === 'marchingCrowd') {
        ctx.beginPath();
        ctx.arc(px, py, Math.max(1.3, R * 0.019), 0, Math.PI * 2);
        ctx.fillStyle = ['#E06A4B', '#54A2E8', '#E5BD59', '#64BF95'][i % 4];
        ctx.fill();
      }
    }
    ctx.restore();
  }

  function drawWatchDial(canvas, state, opts = {}) {
    const dpr = window.devicePixelRatio || 1;
    const W = canvas.width / (canvas._dprApplied ? dpr : 1);
    const H = canvas.height / (canvas._dprApplied ? dpr : 1);
    if (!canvas._dprApplied) {
      canvas.style.width = W + 'px';
      canvas.style.height = H + 'px';
      canvas.width = Math.round(W * dpr);
      canvas.height = Math.round(H * dpr);
      canvas._dprApplied = true;
    }
    const ctx = canvas.getContext('2d');
    ctx.save();
    ctx.scale(dpr, dpr);

    // Pure black surround edge-to-edge
    ctx.fillStyle = '#000000';
    ctx.fillRect(0, 0, W, H);

    const v = VARIANTS[state.variant];
    const sc = effectiveScene(state);
    const isAOD = state.displayMode !== 'active';
    const mono = isAOD || opts.forceMono;
    const accent = opts.accentColor || null;
    const offline = state.tier === 'free' || sc.almanacScrub;
    const th = themeFor(sc, false);

    const cx = W / 2;
    const cy = H / 2 + (state.crownOffset !== 0 && !opts.mini ? 8 : 0);
    const R = opts.radius || (Math.min(W, H) / 2 - 2);

    // Clip to watch dial face
    ctx.save();
    ctx.beginPath();
    ctx.arc(cx, cy, R * 0.985, 0, Math.PI * 2);
    ctx.clip();

    // Plate
    if (mono) {
      ctx.fillStyle = '#000000';
      ctx.fillRect(cx - R, cy - R, R * 2, R * 2);
    } else {
      const grad = ctx.createLinearGradient(cx, cy - R, cx, cy + R);
      grad.addColorStop(0, th.top);
      grad.addColorStop(1, th.bot);
      ctx.fillStyle = grad;
      ctx.fillRect(cx - R, cy - R, R * 2, R * 2);
    }

    // Horizon & Sky Dome sun/moon (skipped in AOD)
    if (!mono) {
      ctx.strokeStyle = th.dark ? 'rgba(255,255,255,0.12)' : 'rgba(30,40,56,0.12)';
      ctx.lineWidth = 0.75;
      ctx.beginPath();
      ctx.moveTo(cx - R * 0.86, cy);
      ctx.lineTo(cx + R * 0.86, cy);
      ctx.stroke();

      // Sun / Moon orb
      const sunDeg = ((sc.h + sc.m / 60) / 24) * 360 + 180;
      const [sx, sy] = polar(cx, cy, R * 0.56, sunDeg);
      ctx.beginPath();
      ctx.arc(sx, sy, R * (sc.alt >= 0 ? 0.068 : 0.056), 0, Math.PI * 2);
      ctx.fillStyle = sc.alt >= 0 ? '#E8B85C' : '#DCE8FA';
      ctx.fill();
      if (sc.alt < 0) {
        ctx.beginPath();
        ctx.arc(sx + R * 0.022, sy - R * 0.012, R * 0.048, 0, Math.PI * 2);
        ctx.fillStyle = th.top;
        ctx.fill();
      }

      // Lightweight wrist glass weather (50% fewer particles, no offscreen blurs)
      if (!offline && !opts.mini) {
        if (sc.weather === 'rain') {
          ctx.strokeStyle = 'rgba(110,175,245,0.55)';
          ctx.lineWidth = 1.1;
          for (let i = 0; i < 16; i++) {
            const rx = cx + ((i * 53) % 160 - 80) * (R / 92);
            const ry = cy + ((i * 37 + state.anim * 38) % 160 - 80) * (R / 92);
            ctx.beginPath();
            ctx.moveTo(rx, ry);
            ctx.lineTo(rx - 2, ry + 7);
            ctx.stroke();
          }
        } else if (sc.weather === 'snow') {
          ctx.fillStyle = 'rgba(240,248,255,0.82)';
          for (let i = 0; i < 20; i++) {
            const rx = cx + ((i * 47 + Math.sin(state.anim + i) * 6) % 160 - 80) * (R / 92);
            const ry = cy + ((i * 29 + state.anim * 16) % 160 - 80) * (R / 92);
            ctx.beginPath();
            ctx.arc(rx, ry, 1.5, 0, Math.PI * 2);
            ctx.fill();
          }
        }
      }
    }

    // Rehaut inner ring
    ctx.strokeStyle = mono ? 'rgba(255,255,255,0.22)' : (th.dark ? 'rgba(255,255,255,0.16)' : 'rgba(20,30,45,0.18)');
    ctx.lineWidth = 1;
    ctx.beginPath();
    ctx.arc(cx, cy, R * 0.96, 0, Math.PI * 2);
    ctx.stroke();

    const hourDeg = ((sc.h % 12) + sc.m / 60) * 30;
    const minDeg = (sc.m + sc.s / 60) * 6;
    const secDeg = Math.floor(sc.s) * 6; // 1 Hz stepped seconds

    // Thermal Arc (0.880R) + Forecast Ring (0.908R) — omitted in AOD and offline
    if (!mono && !offline) {
      const arcW = Math.max(1.8, R * 0.017 * v.arcWidthMul);
      for (let i = 0; i < sc.arcTemps.length; i++) {
        const a0 = ((hourDeg + (i + 1) * 30 - 14 - 90) * Math.PI) / 180;
        const a1 = ((hourDeg + (i + 1) * 30 + 14 - 90) * Math.PI) / 180;
        if (!th.dark) {
          ctx.beginPath();
          ctx.arc(cx, cy, R * 0.875, a0, a1);
          ctx.strokeStyle = 'rgba(20,28,40,0.22)';
          ctx.lineWidth = arcW + 1.5;
          ctx.stroke();
        }
        ctx.beginPath();
        ctx.arc(cx, cy, R * 0.875, a0, a1);
        ctx.strokeStyle = bandColor(sc.arcTemps[i]);
        ctx.lineWidth = arcW;
        ctx.lineCap = 'round';
        ctx.stroke();
      }
      if (sc.rainHours.length > 0) {
        for (const hAhead of sc.rainHours) {
          const a0 = ((hourDeg + hAhead * 30 - 13 - 90) * Math.PI) / 180;
          const a1 = ((hourDeg + hAhead * 30 + 13 - 90) * Math.PI) / 180;
          ctx.beginPath();
          ctx.arc(cx, cy, R * 0.916, a0, a1);
          ctx.strokeStyle = sc.weather === 'snow' ? '#D6ECFF' : '#4A8FE7';
          ctx.lineWidth = Math.max(1.6, arcW * 0.82);
          ctx.lineCap = 'round';
          ctx.stroke();
        }
      }
    }

    // Chapter Ring ticks & batons
    if (v.tickMode !== '12' && !opts.mini) {
      ctx.strokeStyle = mono ? 'rgba(255,255,255,0.22)' : (th.dark ? 'rgba(234,240,248,0.30)' : 'rgba(31,36,45,0.32)');
      ctx.lineWidth = v.tickMode === '60fine' ? 0.65 : 0.9;
      for (let m = 0; m < 60; m++) {
        if (m % 5 === 0) continue;
        const [x0, y0] = polar(cx, cy, R * 0.945, m * 6);
        const [x1, y1] = polar(cx, cy, R * 0.905, m * 6);
        ctx.beginPath();
        ctx.moveTo(x0, y0);
        ctx.lineTo(x1, y1);
        ctx.stroke();
      }
    }

    for (let h = 0; h < 12; h++) {
      const deg = h * 30;
      const major4 = h % 3 === 0;
      const inner = v.key === 'B' && major4 ? 0.74 : 0.78;
      const bw = Math.max(1.4, R * 0.025 * v.batonWeight * (v.key === 'B' && major4 ? 1.35 : 1));
      const [x0, y0] = polar(cx, cy, R * inner, deg);
      const [x1, y1] = polar(cx, cy, R * 0.935, deg);
      ctx.beginPath();
      ctx.moveTo(x0, y0);
      ctx.lineTo(x1, y1);
      ctx.strokeStyle = mono ? 'rgba(255,255,255,0.72)' : (th.dark ? '#DCE6F2' : '#283240');
      ctx.lineWidth = bw;
      ctx.lineCap = 'round';
      ctx.stroke();
      if (!mono && th.lume > 0.2) {
        ctx.beginPath();
        ctx.moveTo(x0, y0);
        ctx.lineTo(x1, y1);
        ctx.strokeStyle = 'rgba(213,243,255,0.75)';
        ctx.lineWidth = bw * 0.36;
        ctx.stroke();
      }
    }

    // Compact Dial Printing (lower dial; omitted on mini circular dial)
    if (!opts.mini) {
      const line1 = localize(sc, state.lang, 'weekday');
      const solar = localize(sc, state.lang, 'solar');
      const lunar = localize(sc, state.lang, 'lunar');
      const line2 = solar || lunar;
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';

      const py = cy + R * 0.40;
      if (v.printingLines === 1 || isAOD) {
        const txt = isAOD ? line1 : (solar ? `${line1} · ${solar}` : line1);
        ctx.font = `600 ${Math.round(R * 0.118)}px -apple-system, "PingFang SC", sans-serif`;
        ctx.fillStyle = mono ? 'rgba(255,255,255,0.68)' : th.ink;
        ctx.fillText(txt, cx, py);
      } else {
        ctx.font = `600 ${Math.round(R * 0.115)}px -apple-system, "PingFang SC", sans-serif`;
        ctx.fillStyle = th.ink;
        ctx.fillText(line1, cx, py - R * 0.068);
        ctx.font = `500 ${Math.round(R * 0.112)}px "Songti SC", Georgia, serif`;
        ctx.fillStyle = solar ? '#C4A15A' : th.muted;
        ctx.fillText(line2, cx, py + R * 0.072);
      }
    }

    // Hour Hand + Thermal Spine
    const hTip = polar(cx, cy, R * 0.54, hourDeg);
    const hTail = polar(cx, cy, R * 0.12, hourDeg + 180);
    const spineColor = offline ? '#8D98A9' : bandColor(sc.tempDisplay);
    const handStroke = mono ? (accent || '#FFFFFF') : (th.dark ? '#E6EEF8' : '#1E3452');

    ctx.beginPath();
    ctx.moveTo(hTail[0], hTail[1]);
    ctx.lineTo(hTip[0], hTip[1]);
    ctx.strokeStyle = handStroke;
    ctx.lineWidth = Math.max(3, R * 0.062 * v.handWidthMul);
    ctx.lineCap = 'round';
    ctx.stroke();

    if (mono) {
      // Outlined hollow-lume AOD hand
      ctx.beginPath();
      ctx.moveTo(cx, cy);
      ctx.lineTo(hTip[0], hTip[1]);
      ctx.strokeStyle = '#000000';
      ctx.lineWidth = Math.max(1.4, R * 0.026 * v.handWidthMul);
      ctx.stroke();
    } else {
      ctx.beginPath();
      ctx.moveTo(cx, cy);
      ctx.lineTo(hTip[0], hTip[1]);
      ctx.strokeStyle = spineColor;
      ctx.lineWidth = Math.max(1.8, R * 0.028 * v.handWidthMul);
      ctx.stroke();
    }
    if (!opts.mini) drawLivingHandDecor(ctx, cx, cy, R, hourDeg, 0.50, state.handForm, th.dark, mono);

    // Keeper Carriage + Hour-Hand Resident + whole-degree plaque
    if (!opts.mini) {
      const [kx, ky] = polar(cx, cy, R * 0.43, hourDeg);
      const pokeBounce = state.pokePulse > 0 ? -Math.sin(state.pokePulse * Math.PI) * 5 : 0;
      const kSize = R * 0.155 * v.keeperScale;
      // Carriage cradle
      ctx.beginPath();
      ctx.arc(kx, ky + kSize * 0.34, kSize * 0.52, 0, Math.PI);
      ctx.fillStyle = mono ? 'rgba(255,255,255,0.16)' : (th.dark ? '#283244' : '#3C4759');
      ctx.fill();
      ctx.strokeStyle = mono ? 'rgba(255,255,255,0.55)' : '#C4A15A';
      ctx.lineWidth = 1;
      ctx.stroke();

      drawResident(ctx, kx, ky - kSize * 0.08 + pokeBounce, kSize, state.resident, sc.tempDisplay, sc.weather, mono, accent, offline);

      if (!offline && !isAOD) {
        const fontSize = Math.max(8, Math.round(R * 0.098 * Math.min(1.2, v.keeperScale * 0.88)));
        const txt = `${sc.tempDisplay}°`;
        ctx.font = `700 ${fontSize}px -apple-system, sans-serif`;
        const tw = ctx.measureText(txt).width;
        const pw = Math.max(tw + 7, fontSize * 1.9);
        const ph = fontSize + 4;
        const py = ky + kSize * 0.58;
        ctx.beginPath();
        ctx.roundRect(kx - pw / 2, py - ph / 2, pw, ph, ph / 2);
        ctx.fillStyle = 'rgba(18,23,32,0.92)';
        ctx.fill();
        ctx.strokeStyle = 'rgba(196,161,90,0.75)';
        ctx.lineWidth = 0.85;
        ctx.stroke();
        ctx.textAlign = 'center';
        ctx.textBaseline = 'middle';
        ctx.fillStyle = '#F6F1E8';
        ctx.fillText(txt, kx, py + 0.5);
      }
    }

    // Minute Hand + Thermal Spine
    const mTip = polar(cx, cy, R * 0.77, minDeg);
    const mTail = polar(cx, cy, R * 0.14, minDeg + 180);
    ctx.beginPath();
    ctx.moveTo(mTail[0], mTail[1]);
    ctx.lineTo(mTip[0], mTip[1]);
    ctx.strokeStyle = handStroke;
    ctx.lineWidth = Math.max(2.4, R * 0.044 * v.handWidthMul);
    ctx.lineCap = 'round';
    ctx.stroke();

    if (mono) {
      ctx.beginPath();
      ctx.moveTo(cx, cy);
      ctx.lineTo(mTip[0], mTip[1]);
      ctx.strokeStyle = '#000000';
      ctx.lineWidth = Math.max(1.1, R * 0.018 * v.handWidthMul);
      ctx.stroke();
    } else {
      ctx.beginPath();
      ctx.moveTo(cx, cy);
      ctx.lineTo(mTip[0], mTip[1]);
      ctx.strokeStyle = spineColor;
      ctx.lineWidth = Math.max(1.3, R * 0.019 * v.handWidthMul);
      ctx.stroke();
    }
    if (!opts.mini) drawLivingHandDecor(ctx, cx, cy, R, minDeg, 0.73, state.handForm, th.dark, mono);

    // Second Hand (1 Hz stepped when active or opportunistic AOD .seconds; hidden on AOD .minutes or preview scrub)
    const showSec = !opts.mini && state.crownOffset === 0 && (state.displayMode === 'active' || state.displayMode === 'aodSec');
    if (showSec) {
      const sTip = polar(cx, cy, R * 0.85, secDeg);
      const sTail = polar(cx, cy, R * 0.20, secDeg + 180);
      ctx.beginPath();
      ctx.moveTo(sTail[0], sTail[1]);
      ctx.lineTo(sTip[0], sTip[1]);
      ctx.strokeStyle = isAOD ? 'rgba(255,255,255,0.65)' : (sc.weather === 'rain' ? '#4A8FE7' : '#C84B31');
      ctx.lineWidth = Math.max(1.0, R * 0.013);
      ctx.lineCap = 'round';
      ctx.stroke();
    }

    // Center cap
    ctx.beginPath();
    ctx.arc(cx, cy, Math.max(2.2, R * 0.042), 0, Math.PI * 2);
    ctx.fillStyle = mono ? (accent || '#FFFFFF') : '#C4A15A';
    ctx.fill();

    ctx.restore(); // end dial clip

    // Digital Crown Scrub Pill (top edge)
    if (!opts.mini && state.crownOffset !== 0) {
      const sign = state.crownOffset > 0 ? '+' : '';
      const unit = state.scrubMode === 'forecast' ? 'h' : 'd';
      const hh = String(sc.h).padStart(2, '0');
      const mm = String(sc.m).padStart(2, '0');
      const pillTxt = state.scrubMode === 'forecast'
        ? `${sign}${state.crownOffset}${unit} · ${hh}:${mm}${offline ? '' : ` · ${sc.tempDisplay}°`}`
        : `${sign}${state.crownOffset}${unit} · ${localize(sc, state.lang, 'lunar')}`;
      ctx.fillStyle = 'rgba(24,30,42,0.92)';
      ctx.strokeStyle = '#C4A15A';
      ctx.lineWidth = 1;
      const pw = Math.min(W - 14, 148);
      ctx.beginPath();
      ctx.roundRect((W - pw) / 2, 5, pw, 20, 10);
      ctx.fill();
      ctx.stroke();
      ctx.fillStyle = '#F5E6BE';
      ctx.font = '600 10px -apple-system, "PingFang SC", sans-serif';
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillText(pillTxt, W / 2, 15.5);
    }

    // Long-press Watch Settings sheet overlay
    if (!opts.mini && state.settingsOpen) {
      ctx.fillStyle = 'rgba(8,10,14,0.94)';
      ctx.fillRect(0, 0, W, H);
      ctx.textAlign = 'left';
      ctx.fillStyle = '#C4A15A';
      ctx.font = '700 11px -apple-system, "PingFang SC", sans-serif';
      ctx.fillText(state.lang === 'en' ? 'Watch Settings' : '手表设置', 14, 24);

      const rows = [
        [state.lang === 'en' ? 'City' : '城市', localize(sc, state.lang, 'city')],
        [state.lang === 'en' ? 'Hands' : '指针', state.handForm === 'classic' ? 'Classic' : state.handForm],
        [state.lang === 'en' ? 'Pass' : '通行证', state.tier === 'pass' ? 'Active' : 'Restore'],
      ];
      rows.forEach((r, idx) => {
        const y = 42 + idx * 34;
        ctx.fillStyle = '#181D27';
        ctx.beginPath();
        ctx.roundRect(10, y, W - 20, 28, 8);
        ctx.fill();
        ctx.fillStyle = '#9BA5B6';
        ctx.font = '500 10px -apple-system, "PingFang SC", sans-serif';
        ctx.fillText(r[0], 18, y + 17);
        ctx.textAlign = 'right';
        ctx.fillStyle = '#F0F4FA';
        ctx.fillText(r[1], W - 18, y + 17);
        ctx.textAlign = 'left';
      });
      ctx.fillStyle = '#8994A6';
      ctx.font = '500 9px -apple-system, "PingFang SC", sans-serif';
      ctx.fillText(state.lang === 'en' ? 'Return to Clock: After 1h' : '返回时钟：设为 1 小时后', 14, H - 18);
    }

    ctx.restore();
  }

  // --- Watch Complication slot helpers ---

  function drawKeeperCircularSlot(ctx, cx, cy, r, state) {
    const sc = effectiveScene(state);
    const v = VARIANTS[state.variant];
    const accented = state.renderMode === 'accented';
    const accent = state.accentColor;
    const offline = state.tier === 'free';

    ctx.save();
    // Translucent disc
    ctx.beginPath();
    ctx.arc(cx, cy, r, 0, Math.PI * 2);
    ctx.fillStyle = accented ? 'rgba(255,255,255,0.11)' : 'rgba(26,33,46,0.92)';
    ctx.fill();

    // Outer Thermal Arc gauge ring
    ctx.beginPath();
    ctx.arc(cx, cy, r - 2.5, Math.PI * 0.75, Math.PI * 2.25);
    ctx.strokeStyle = accented ? accent : (offline ? '#7B879B' : bandColor(sc.tempDisplay));
    ctx.lineWidth = v.key === 'B' ? 3.5 : 2.6;
    ctx.lineCap = 'round';
    ctx.stroke();

    if (v.keeperCircularMode === 'miniDialRing') {
      // Variant C: mini dial hands + tiny temp
      ctx.beginPath();
      ctx.moveTo(cx, cy);
      const [hx, hy] = polar(cx, cy, r * 0.45, ((sc.h % 12) + sc.m / 60) * 30);
      ctx.lineTo(hx, hy);
      ctx.strokeStyle = accented ? accent : '#EDF2F9';
      ctx.lineWidth = 2.2;
      ctx.stroke();
      ctx.beginPath();
      ctx.moveTo(cx, cy);
      const [mx, my] = polar(cx, cy, r * 0.66, sc.m * 6);
      ctx.lineTo(mx, my);
      ctx.lineWidth = 1.6;
      ctx.stroke();
    } else if (v.keeperCircularMode === 'oversizedNumeric') {
      // Variant B: large temp numeral + top mini Keeper
      drawResident(ctx, cx, cy - r * 0.25, r * 0.56, state.resident, sc.tempDisplay, sc.weather, accented, accent, offline);
      ctx.font = `700 ${Math.round(r * 0.52)}px -apple-system, sans-serif`;
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillStyle = accented ? accent : '#FFFFFF';
      ctx.fillText(offline ? '☾' : `${sc.tempDisplay}°`, cx, cy + r * 0.44);
    } else {
      // Variant A: Keeper bust + crisp degree pill
      drawResident(ctx, cx, cy - r * 0.08, r * 0.72, state.resident, sc.tempDisplay, sc.weather, accented, accent, offline);
      ctx.font = `700 ${Math.round(r * 0.42)}px -apple-system, sans-serif`;
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillStyle = accented ? accent : '#F6F1E8';
      ctx.fillText(offline ? localize(sc, state.lang, 'solar').slice(0, 2) || '☾' : `${sc.tempDisplay}°`, cx, cy + r * 0.54);
    }
    ctx.restore();
  }

  function drawSplitRectangularCard(ctx, x, y, w, h, state, inSmartStack) {
    const sc = effectiveScene(state);
    const accented = state.renderMode === 'accented';
    const accent = state.accentColor;
    const offline = state.tier === 'free';
    const th = themeFor(sc, false);

    ctx.save();
    ctx.beginPath();
    ctx.roundRect(x, y, w, h, inSmartStack ? 16 : 8);
    if (inSmartStack) {
      const g = ctx.createLinearGradient(x, y, x, y + h);
      g.addColorStop(0, accented ? '#1D222B' : th.surroundTop);
      g.addColorStop(1, accented ? '#0D1016' : th.surroundBot);
      ctx.fillStyle = g;
    } else {
      ctx.fillStyle = 'rgba(22,26,35,0.86)';
    }
    ctx.fill();
    ctx.strokeStyle = 'rgba(255,255,255,0.08)';
    ctx.lineWidth = 1;
    ctx.stroke();

    // Left mini Dial
    const dialR = Math.min(h * 0.41, 31);
    const dialCx = x + dialR + 8;
    const dialCy = y + h / 2;
    drawMiniDialInline(ctx, dialCx, dialCy, dialR, state);

    // Right 3 rows
    const rx = dialCx + dialR + 9;
    const rw = x + w - rx - 8;
    ctx.textAlign = 'left';
    ctx.textBaseline = 'middle';

    const solar = localize(sc, state.lang, 'solar');
    const lunar = localize(sc, state.lang, 'lunar');
    const wday = localize(sc, state.lang, 'weekday');
    const city = localize(sc, state.lang, 'city');

    if (offline) {
      ctx.font = '700 12px -apple-system, "PingFang SC", sans-serif';
      ctx.fillStyle = accented ? accent : '#F4EFE6';
      ctx.fillText(solar || lunar, rx, y + h * 0.27);
      ctx.font = '500 10px -apple-system, "PingFang SC", sans-serif';
      ctx.fillStyle = '#C9D2DF';
      ctx.fillText(`${wday} · ${city}`, rx, y + h * 0.53);
      ctx.fillStyle = '#92A0B5';
      ctx.fillText(state.lang === 'en' ? '☀ 07:19 · ☾ 17:01' : '日出 07:19 · 日落 17:01', rx, y + h * 0.78);
    } else {
      // Row 1: bold feels-like + condition + city
      ctx.font = '700 13.5px -apple-system, sans-serif';
      ctx.fillStyle = accented ? accent : '#FFFFFF';
      const tempTxt = `${sc.tempDisplay}°`;
      ctx.fillText(tempTxt, rx, y + h * 0.25);
      const tW = ctx.measureText(tempTxt).width;
      ctx.font = '600 10px -apple-system, "PingFang SC", sans-serif';
      ctx.fillStyle = accented ? '#E2E8F0' : (sc.weather === 'rain' ? '#6BB2FF' : '#E2C379');
      const cond = localize(sc, state.lang, 'label');
      ctx.fillText(` ${cond} · ${city}`, rx + tW + 2, y + h * 0.26);

      // Row 2: date + Solar Term/lunar
      ctx.font = '500 10px -apple-system, "PingFang SC", sans-serif';
      ctx.fillStyle = '#D0D8E4';
      ctx.fillText(`${wday} · `, rx, y + h * 0.52);
      const dW = ctx.measureText(`${wday} · `).width;
      ctx.fillStyle = solar ? (accented ? accent : '#D9B668') : '#9BA8BC';
      ctx.fillText(solar || lunar, rx + dW, y + h * 0.52);

      // Row 3: 4-step upcoming hourly thermal/precip strip (+2h +4h +6h +8h), clean non-overlapping columns
      const steps = [2, 4, 6, 8];
      const colW = rw / steps.length;
      ctx.textAlign = 'center';
      steps.forEach((off, idx) => {
        const sx = rx + idx * colW;
        const midX = sx + (colW - 4) / 2;
        const t = sc.arcTemps[Math.min(off - 1, sc.arcTemps.length - 1)];
        const isRain = sc.rainHours.includes(off);
        ctx.fillStyle = accented ? (isRain ? accent : '#CBD5E1') : (isRain ? '#5CA6F5' : bandColor(t));
        ctx.beginPath();
        ctx.roundRect(sx, y + h * 0.67, colW - 4, 3, 1.5);
        ctx.fill();
        ctx.font = '700 8.5px -apple-system, sans-serif';
        ctx.fillStyle = isRain ? (accented ? accent : '#86C1FF') : '#DCE4F0';
        ctx.fillText(`${t}°`, midX, y + h * 0.81);
        ctx.font = '500 7.5px -apple-system, sans-serif';
        ctx.fillStyle = '#7E8BA0';
        ctx.fillText(`+${off}h`, midX, y + h * 0.92);
      });
      ctx.textAlign = 'left';
    }
    ctx.restore();
  }

  function drawMiniDialInline(ctx, cx, cy, R, state) {
    const sc = effectiveScene(state);
    const accented = state.renderMode === 'accented';
    const accent = state.accentColor;
    const offline = state.tier === 'free';
    const th = themeFor(sc, false);

    ctx.save();
    ctx.beginPath();
    ctx.arc(cx, cy, R, 0, Math.PI * 2);
    ctx.fillStyle = accented ? '#0C0F15' : th.top;
    ctx.fill();
    ctx.strokeStyle = accented ? 'rgba(255,255,255,0.4)' : 'rgba(196,161,90,0.6)';
    ctx.lineWidth = 1;
    ctx.stroke();

    const hourDeg = ((sc.h % 12) + sc.m / 60) * 30;
    const minDeg = sc.m * 6;
    if (!offline) {
      for (let i = 0; i < 6; i++) {
        const a0 = ((hourDeg + (i + 1) * 30 - 14 - 90) * Math.PI) / 180;
        const a1 = ((hourDeg + (i + 1) * 30 + 14 - 90) * Math.PI) / 180;
        ctx.beginPath();
        ctx.arc(cx, cy, R * 0.86, a0, a1);
        ctx.strokeStyle = accented ? accent : bandColor(sc.arcTemps[i]);
        ctx.lineWidth = 2.2;
        ctx.stroke();
      }
    }
    for (let h = 0; h < 12; h += 3) {
      const [x0, y0] = polar(cx, cy, R * 0.68, h * 30);
      const [x1, y1] = polar(cx, cy, R * 0.86, h * 30);
      ctx.beginPath();
      ctx.moveTo(x0, y0);
      ctx.lineTo(x1, y1);
      ctx.strokeStyle = accented ? '#FFFFFF' : th.ink;
      ctx.lineWidth = 1.4;
      ctx.stroke();
    }
    const [hx, hy] = polar(cx, cy, R * 0.48, hourDeg);
    const [mx, my] = polar(cx, cy, R * 0.72, minDeg);
    ctx.strokeStyle = accented ? accent : th.ink;
    ctx.lineCap = 'round';
    ctx.lineWidth = 2.2;
    ctx.beginPath(); ctx.moveTo(cx, cy); ctx.lineTo(hx, hy); ctx.stroke();
    ctx.lineWidth = 1.6;
    ctx.beginPath(); ctx.moveTo(cx, cy); ctx.lineTo(mx, my); ctx.stroke();
    ctx.restore();
  }

  function setupHiDPI(canvas) {
    const dpr = window.devicePixelRatio || 1;
    const W = canvas._baseW || canvas.width;
    const H = canvas._baseH || canvas.height;
    if (!canvas._baseW) {
      canvas._baseW = W;
      canvas._baseH = H;
      canvas.style.width = W + 'px';
      canvas.style.height = H + 'px';
      canvas.width = Math.round(W * dpr);
      canvas.height = Math.round(H * dpr);
    }
    const ctx = canvas.getContext('2d');
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    return { ctx, W, H };
  }

  function drawInfographFace(canvas, state) {
    const { ctx, W, H } = setupHiDPI(canvas);
    const sc = effectiveScene(state);
    const accented = state.renderMode === 'accented';
    const accent = state.accentColor;
    const offline = state.tier === 'free';

    ctx.fillStyle = '#000000';
    ctx.fillRect(0, 0, W, H);

    const cx = W / 2, cy = H / 2, R = 82;
    // Infograph bezel
    ctx.strokeStyle = 'rgba(255,255,255,0.22)';
    ctx.lineWidth = 1;
    ctx.beginPath(); ctx.arc(cx, cy, R, 0, Math.PI * 2); ctx.stroke();
    for (let i = 0; i < 60; i++) {
      const [x0, y0] = polar(cx, cy, R - 2, i * 6);
      const [x1, y1] = polar(cx, cy, R - (i % 5 === 0 ? 7 : 4), i * 6);
      ctx.beginPath(); ctx.moveTo(x0, y0); ctx.lineTo(x1, y1);
      ctx.strokeStyle = i % 5 === 0 ? 'rgba(255,255,255,0.6)' : 'rgba(255,255,255,0.25)';
      ctx.stroke();
    }

    // 4 Corner slots (accessoryCorner)
    const solar = localize(sc, state.lang, 'solar') || localize(sc, state.lang, 'lunar');
    const cond = localize(sc, state.lang, 'label');
    ctx.font = '700 10px -apple-system, "PingFang SC", sans-serif';
    ctx.fillStyle = accented ? accent : (offline ? '#9FB0C8' : bandColor(sc.tempDisplay));
    ctx.textAlign = 'left';
    ctx.fillText(offline ? '☾ ' + solar.slice(0, 4) : `${sc.tempDisplay}° ${cond}`, 12, 22);
    ctx.textAlign = 'right';
    ctx.fillStyle = accented ? '#FFFFFF' : '#D9B668';
    ctx.fillText(solar.slice(0, 6), W - 12, 22);
    ctx.textAlign = 'left';
    ctx.fillStyle = '#8F9BB0';
    ctx.fillText(localize(sc, state.lang, 'weekday'), 12, H - 14);
    ctx.textAlign = 'right';
    ctx.fillStyle = sc.rainHours.length ? (accented ? accent : '#5DA8F5') : '#8F9BB0';
    ctx.fillText(sc.rainHours.length ? (state.lang === 'en' ? 'Rain 16:00' : '16:00 降雨') : localize(sc, state.lang, 'city'), W - 12, H - 14);

    // Sub-dial Top: PangmiWatchKeeper circular (r=22)
    drawKeeperCircularSlot(ctx, cx, cy - 40, 22, state);
    // Sub-dial Left: PangmiWatchDial mini circular (r=22)
    drawMiniDialInline(ctx, cx - 42, cy + 4, 21, state);
    // Sub-dial Right: Feels-like arc preview
    drawKeeperCircularSlot(ctx, cx + 42, cy + 4, 21, { ...state, variant: 'B' });
    // Sub-dial Bottom: Lunar / Solar Term badge
    ctx.beginPath(); ctx.arc(cx, cy + 44, 20, 0, Math.PI * 2);
    ctx.fillStyle = 'rgba(255,255,255,0.08)'; ctx.fill();
    ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
    ctx.fillStyle = accented ? accent : '#D9B668';
    ctx.font = '600 9.5px "Songti SC", Georgia, serif';
    ctx.fillText(solar.slice(0, 4), cx, cy + 44);

    // Native Apple Infograph hands over top
    const hourDeg = ((sc.h % 12) + sc.m / 60) * 30;
    const minDeg = sc.m * 6;
    const [hx, hy] = polar(cx, cy, 46, hourDeg);
    const [mx, my] = polar(cx, cy, 72, minDeg);
    ctx.strokeStyle = '#FFFFFF';
    ctx.lineCap = 'round';
    ctx.lineWidth = 4; ctx.beginPath(); ctx.moveTo(cx, cy); ctx.lineTo(hx, hy); ctx.stroke();
    ctx.lineWidth = 2.6; ctx.beginPath(); ctx.moveTo(cx, cy); ctx.lineTo(mx, my); ctx.stroke();
    ctx.beginPath(); ctx.arc(cx, cy, 3.2, 0, Math.PI * 2); ctx.fillStyle = '#E85D2A'; ctx.fill();
  }

  function drawModularFace(canvas, state, isUltra) {
    const { ctx, W, H } = setupHiDPI(canvas);
    const sc = effectiveScene(state);
    const accented = state.renderMode === 'accented';
    const accent = state.accentColor;
    const offline = state.tier === 'free';

    ctx.fillStyle = '#000000';
    ctx.fillRect(0, 0, W, H);

    // accessoryInline top row
    const solar = localize(sc, state.lang, 'solar') || localize(sc, state.lang, 'lunar');
    const cond = localize(sc, state.lang, 'label');
    const inlineTxt = offline
      ? `${localize(sc, state.lang, 'weekday')} · ${solar}`
      : `${sc.tempDisplay}° ${cond} · ${solar}`;
    ctx.textAlign = 'left';
    ctx.textBaseline = 'middle';
    ctx.font = '600 11.5px -apple-system, "PingFang SC", sans-serif';
    ctx.fillStyle = accented ? accent : '#D9B668';
    ctx.fillText(inlineTxt, 14, 24);

    // Digital time (Modular / Modular Ultra)
    const hh = String(sc.h).padStart(2, '0');
    const mm = String(sc.m).padStart(2, '0');
    ctx.textAlign = 'right';
    ctx.font = `700 ${isUltra ? 48 : 44}px -apple-system, sans-serif`;
    ctx.fillStyle = isUltra && !accented ? '#F0713C' : (accented ? accent : '#F4EFE6');
    ctx.fillText(`${hh}:${mm}`, W - 14, 62);

    // Center accessoryRectangular: Split Horological Card
    drawSplitRectangularCard(ctx, 10, 96, W - 20, 78, state, false);

    // Bottom 3 circular slots
    const by = H - 36;
    drawKeeperCircularSlot(ctx, 38, by, 23, state);
    drawMiniDialInline(ctx, W / 2, by, 23, state);
    // Right circular: Solar Term / Precip badge
    ctx.beginPath(); ctx.arc(W - 38, by, 23, 0, Math.PI * 2);
    ctx.fillStyle = 'rgba(255,255,255,0.09)'; ctx.fill();
    ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
    ctx.font = '700 10px -apple-system, "PingFang SC", sans-serif';
    ctx.fillStyle = sc.rainHours.length ? (accented ? accent : '#5DA8F5') : (accented ? accent : '#D9B668');
    ctx.fillText(sc.rainHours.length ? '☂ 16h' : solar.slice(0, 4), W - 38, by);
  }

  function drawSmartStackPanel(canvas, state) {
    const { ctx, W, H } = setupHiDPI(canvas);
    const sc = effectiveScene(state);

    ctx.fillStyle = '#07090D';
    ctx.fillRect(0, 0, W, H);

    // Relevance pill
    const rel = localize(sc, state.lang, 'relevance');
    ctx.fillStyle = 'rgba(196,161,90,0.16)';
    ctx.strokeStyle = 'rgba(196,161,90,0.5)';
    ctx.lineWidth = 1;
    ctx.beginPath();
    ctx.roundRect(10, 8, W - 20, 22, 11);
    ctx.fill();
    ctx.stroke();
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillStyle = '#F2DA9A';
    ctx.font = '600 10px -apple-system, "PingFang SC", sans-serif';
    ctx.fillText(`Smart Stack · ${rel}`, W / 2, 19);

    // 194×80.5 Smart Stack card with DialTheme.surround containerBackground
    drawSplitRectangularCard(ctx, 12, 38, 194, 81, state, true);

    // 2× Close-up loupe of Circular Keeper + Circular Mini Dial
    ctx.fillStyle = '#8B96A8';
    ctx.font = '600 10px -apple-system, sans-serif';
    ctx.textAlign = 'center';
    ctx.fillText('2× Slot Loupe (Keeper · Mini Dial)', W / 2, 134);

    drawKeeperCircularSlot(ctx, 64, 182, 38, state);
    drawMiniDialInline(ctx, 154, 182, 38, state);
  }

  return {
    VARIANTS,
    SCENES,
    drawWatchDial,
    drawInfographFace,
    drawModularFace,
    drawSmartStackPanel,
  };
})();
