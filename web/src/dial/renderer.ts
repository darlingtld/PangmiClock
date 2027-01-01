import {
  COBALT,
  FROST,
  GOLD,
  VERMILION,
  atmosphericPlateTintFor,
  atmosphericTransmittanceFor,
  celestialAlphaFor,
  detRand,
  thermalBandColor,
  type DialTheme,
} from "../core";
import { drawMinuteMover, drawSecondHandActor } from "./companions";
import { drawGlassWeather } from "./glassWeather";
import { HAND_STYLE_REGISTRY, drawAstrolabeRehaut } from "./handStyles";
import { drawKeeperCarriage } from "./keeper";
import {
  DEG,
  DIAL_LAYOUT,
  TAU,
  drawTabularText,
  type DialFrame,
  type DialHitTargets,
} from "./layout";
import { LIVING_HAND_REGISTRY } from "./livingHands";

/**
 * Pure imperative HTML5 Canvas 2D Web Dial renderer (spec §8b.1):
 * - Follows DialRenderer draw order: halo -> plate -> sky -> chapter ring -> printing -> hands/Keeper -> glass layers
 * - HiDPI (dpr <= 2.5) offscreen static base-layer cache
 * - Reusable scratch canvas for `destination-out` mist isolation
 * - Zero `ctx.filter` calls
 */
export class WebDialRenderer {
  private readonly canvas: HTMLCanvasElement;
  private readonly ctx: CanvasRenderingContext2D;
  private readonly baseCache: HTMLCanvasElement;
  private readonly baseCtx: CanvasRenderingContext2D;
  private readonly scratch: HTMLCanvasElement;
  private readonly scratchCtx: CanvasRenderingContext2D;
  private cacheKey = "";
  private cssSize = 0;
  private dpr = 1;

  public hitTargets: DialHitTargets = {
    keeper: { x: 0, y: 0, r: 0 },
    minuteTip: { x: 0, y: 0, r: 0 },
    center: 0,
    radius: 0,
  };

  constructor(canvas: HTMLCanvasElement) {
    const ctx = canvas.getContext("2d", { alpha: false });
    if (!ctx) throw new Error("Canvas 2D context unavailable");
    this.canvas = canvas;
    this.ctx = ctx;

    this.baseCache = document.createElement("canvas");
    const bctx = this.baseCache.getContext("2d");
    if (!bctx) throw new Error("Offscreen Canvas 2D unavailable");
    this.baseCtx = bctx;

    this.scratch = document.createElement("canvas");
    const sctx = this.scratch.getContext("2d");
    if (!sctx) throw new Error("Scratch Canvas 2D unavailable");
    this.scratchCtx = sctx;
  }

  public resize(cssSize: number): void {
    const clampedCss = Math.max(200, Math.floor(cssSize));
    const dpr = Math.min(window.devicePixelRatio || 1, 2.5);
    const px = Math.round(clampedCss * dpr);
    if (this.canvas.width !== px || this.canvas.height !== px || this.dpr !== dpr) {
      this.dpr = dpr;
      this.cssSize = clampedCss;
      this.canvas.width = px;
      this.canvas.height = px;
      this.canvas.style.width = `${clampedCss}px`;
      this.canvas.style.height = `${clampedCss}px`;
      this.baseCache.width = px;
      this.baseCache.height = px;
      this.scratch.width = px;
      this.scratch.height = px;
      this.cacheKey = "";
    }
  }

  private ensureStaticBase(R: number, C: number, theme: DialTheme): void {
    const key = `${this.canvas.width}|${theme.plateTopHex}|${theme.plateBottomHex}|${theme.darkness.toFixed(2)}`;
    if (this.cacheKey === key) return;
    this.cacheKey = key;

    const ctx = this.baseCtx;
    ctx.save();
    ctx.setTransform(this.dpr, 0, 0, this.dpr, 0, 0);
    ctx.clearRect(0, 0, this.cssSize, this.cssSize);

    // Clip to outer Rehaut circle so the dynamic outer halo renders cleanly behind it
    ctx.beginPath();
    ctx.arc(C, C, R * DIAL_LAYOUT.rehautOuter, 0, TAU);
    ctx.clip();

    // 1. Dial plate gradient
    const plateGrad = ctx.createLinearGradient(C, C - R, C, C + R);
    plateGrad.addColorStop(0, theme.plateTopHex);
    plateGrad.addColorStop(1, theme.plateBottomHex);
    ctx.fillStyle = plateGrad;
    ctx.fillRect(0, 0, this.cssSize, this.cssSize);

    // Subtle porcelain/obsidian edge vignette
    const vig = ctx.createRadialGradient(C, C, R * 0.45, C, C, R * 0.985);
    vig.addColorStop(0, "rgba(0,0,0,0)");
    vig.addColorStop(1, theme.isDark ? "rgba(0,0,0,0.36)" : "rgba(42,35,24,0.08)");
    ctx.fillStyle = vig;
    ctx.fillRect(0, 0, this.cssSize, this.cssSize);

    // 2. Rehaut metallic bevel ring
    const rehaut = ctx.createRadialGradient(
      C, C, R * DIAL_LAYOUT.rehautInner,
      C, C, R * DIAL_LAYOUT.rehautOuter,
    );
    rehaut.addColorStop(0, theme.rehautInner);
    rehaut.addColorStop(1, theme.rehautOuter);
    ctx.strokeStyle = rehaut;
    ctx.lineWidth = R * (DIAL_LAYOUT.rehautOuter - DIAL_LAYOUT.rehautInner);
    ctx.beginPath();
    ctx.arc(C, C, R * ((DIAL_LAYOUT.rehautOuter + DIAL_LAYOUT.rehautInner) / 2), 0, TAU);
    ctx.stroke();

    // 3. Chapter Ring railroad track + 60 ticks + 12 applied hour batons + lining numerals
    ctx.strokeStyle = theme.isDark ? "rgba(234,240,248,0.18)" : "rgba(31,36,45,0.20)";
    ctx.lineWidth = Math.max(0.7, R * 0.0022);
    for (const rad of [DIAL_LAYOUT.trackOuter, DIAL_LAYOUT.trackInner]) {
      ctx.beginPath();
      ctx.arc(C, C, R * rad, 0, TAU);
      ctx.stroke();
    }

    for (let i = 0; i < 60; i++) {
      const a = (i * 6 - 90) * DEG;
      const isFive = i % 5 === 0;
      const r0 = R * (isFive ? DIAL_LAYOUT.fiveMinuteTickInner : DIAL_LAYOUT.trackInner);
      const r1 = R * DIAL_LAYOUT.trackOuter;
      ctx.strokeStyle = isFive ? theme.ink : theme.inkMuted;
      ctx.lineWidth = Math.max(0.8, R * (isFive ? 0.0055 : 0.0025));
      ctx.beginPath();
      ctx.moveTo(C + r0 * Math.cos(a), C + r0 * Math.sin(a));
      ctx.lineTo(C + r1 * Math.cos(a), C + r1 * Math.sin(a));
      ctx.stroke();
    }

    for (let h = 0; h < 12; h++) {
      const degs = h === 0
        ? [-DIAL_LAYOUT.doubleBatonSpreadDeg, DIAL_LAYOUT.doubleBatonSpreadDeg]
        : [h * 30];
      for (const d of degs) {
        const a = (d - 90) * DEG;
        ctx.save();
        ctx.translate(C, C);
        ctx.rotate(a);
        const w = R * DIAL_LAYOUT.batonWidth * (h === 0 ? 0.72 : 1);
        const x0 = R * DIAL_LAYOUT.batonInner;
        const x1 = R * DIAL_LAYOUT.batonOuter;
        ctx.fillStyle = theme.isDark ? "#dce5f2" : "#222935";
        ctx.fillRect(x0, -w / 2, x1 - x0, w);
        if (theme.lume > 0.05) {
          ctx.fillStyle = `rgba(213,243,255,${0.86 * theme.lume})`;
          ctx.fillRect(x0 + w * 0.25, -w * 0.22, (x1 - x0) - w * 0.5, w * 0.44);
        }
        ctx.restore();
      }
      const num = h === 0 ? "60" : String(h * 5).padStart(2, "0");
      const na = (h * 30 - 90) * DEG;
      const nx = C + R * DIAL_LAYOUT.numeralRadius * Math.cos(na);
      const ny = C + R * DIAL_LAYOUT.numeralRadius * Math.sin(na);
      drawTabularText(ctx, num, nx, ny, Math.max(8, R * DIAL_LAYOUT.numeralSize), theme.inkMuted, 500);
    }

    ctx.restore();
  }

  public draw(frame: DialFrame): void {
    if (this.cssSize === 0) return;
    const ctx = this.ctx;
    const C = this.cssSize / 2;
    const R = (this.cssSize / 2) * DIAL_LAYOUT.dialScale;
    const { theme } = frame;
    const secDeg = frame.seconds * 6;

    this.ensureStaticBase(R, C, theme);

    ctx.save();
    ctx.setTransform(this.dpr, 0, 0, this.dpr, 0, 0);

    // 0. Pure-black surround + Style-Matched Outer Halo (`0.985R..1.11R`)
    ctx.fillStyle = "#000000";
    ctx.fillRect(0, 0, this.cssSize, this.cssSize);
    HAND_STYLE_REGISTRY[frame.handStyle].drawHalo(ctx, R, C, secDeg, frame.ambientPhase, theme);

    // 1. Static cached Dial base (plate, Rehaut bevel, chapter ring, ticks, batons, numerals)
    ctx.drawImage(this.baseCache, 0, 0, this.cssSize, this.cssSize);

    // Engraved astrolabe Rehaut + rotating vernier jewel
    drawAstrolabeRehaut(ctx, R, C, frame.bezelRotationDeg, secDeg, theme, frame.language !== "en");

    // Active scrub gold highlight ring
    if (frame.isScrubbing || frame.isPreview) {
      ctx.save();
      ctx.strokeStyle = `rgba(196,161,90,${frame.isScrubbing ? 0.85 : 0.42})`;
      ctx.lineWidth = Math.max(2, R * 0.012);
      ctx.beginPath();
      ctx.arc(C, C, R * ((DIAL_LAYOUT.rehautOuter + DIAL_LAYOUT.rehautInner) / 2), 0, TAU);
      ctx.stroke();
      ctx.restore();
    }

    // Clip interior face (`0.985R`)
    ctx.save();
    ctx.beginPath();
    ctx.arc(C, C, R * DIAL_LAYOUT.rehautOuter, 0, TAU);
    ctx.clip();

    // 1b. Atmospheric haze/dust plate tint (capped with thermal heat via max(); spec §2.2a, §3.1)
    const plateTint = atmosphericPlateTintFor(frame.weather);
    if (plateTint) {
      const tintRgb =
        plateTint.kind === "dust"
          ? theme.isDark ? "rgba(34,26,18," : "rgba(223,195,150,"
          : theme.isDark ? "rgba(22,26,34," : "rgba(213,208,197,";
      ctx.fillStyle = `${tintRgb}${Math.min(0.45, plateTint.mix)})`;
      ctx.fillRect(0, 0, this.cssSize, this.cssSize);
    }

    // 2. Sky Dome: horizon hairline, orbiting Sun & true-tilt Moon, plus background WeatherScene clouds/sunbeams
    this.drawSkyDome(ctx, R, C, frame);
    this.drawBackgroundWeatherScene(ctx, R, C, frame);

    // 3. Chapter arcs: Thermal Arc (0.880R) + Forecast Ring (0.908R)
    const hourDeg = ((frame.hours % 12) + frame.minutes / 60 + frame.seconds / 3600) * 30;
    this.drawChapterArcs(ctx, R, C, hourDeg, frame);

    // 4. Frameless Dial Printing
    if (frame.printing) {
      this.drawDialPrinting(ctx, R, C, frame);
    }

    // 5. Main Hands + Keeper Carriage + Companions
    const minDeg = frame.minutes * 6 + frame.minuteBounceDeg;
    const spineColor = thermalBandColor(frame.weather.band, theme.isDark);
    const stylePainter = HAND_STYLE_REGISTRY[frame.handStyle];

    // Hour hand
    ctx.save();
    ctx.translate(C, C);
    ctx.rotate((hourDeg - 90) * DEG);
    if (frame.livingHand) {
      LIVING_HAND_REGISTRY[frame.livingHand](
        ctx, R * DIAL_LAYOUT.hourHandLength, R * 0.10, R * 0.024, spineColor, theme, frame.ambientPhase, true,
      );
    } else {
      stylePainter.drawBlade(
        ctx, R, R * DIAL_LAYOUT.hourHandLength, R * 0.10, R * 0.032, spineColor, theme, true,
      );
    }
    ctx.restore();

    // Gravity-leveled Keeper Carriage & Hour-Hand Resident
    const keeperHit = drawKeeperCarriage(
      ctx, R, C, hourDeg, frame.weather, frame.resident, theme,
      frame.ambientPhase, frame.keeperHop, frame.vignetteIndex, frame.reducedMotion,
    );

    // Minute hand
    ctx.save();
    ctx.translate(C, C);
    ctx.rotate((minDeg - 90) * DEG);
    if (frame.livingHand) {
      LIVING_HAND_REGISTRY[frame.livingHand](
        ctx, R * DIAL_LAYOUT.minuteHandLength, R * 0.10, R * 0.018, spineColor, theme, frame.ambientPhase, false,
      );
    } else {
      stylePainter.drawBlade(
        ctx, R, R * DIAL_LAYOUT.minuteHandLength, R * 0.10, R * 0.022, spineColor, theme, false,
      );
    }
    ctx.restore();

    // Minute-Hand Mover preview
    if (frame.minuteMoverAnim) {
      drawMinuteMover(ctx, R, C, minDeg, frame.minuteMoverAnim);
    }

    // Weather Second Hand + Second-Hand Actor (hidden during Time-Scrubbing preview)
    if (!frame.isPreview) {
      this.drawWeatherSecondHand(ctx, R, C, secDeg, frame);
      if (frame.companionsEnabled && !frame.reducedMotion) {
        drawSecondHandActor(
          ctx, R, C, secDeg, frame.actor, frame.ambientPhase, theme,
          frame.weather.category === "rain" || frame.weather.category === "storm",
        );
      }
    }

    // Center pinion cap
    ctx.fillStyle = GOLD;
    ctx.beginPath();
    ctx.arc(C, C, R * 0.026, 0, TAU);
    ctx.fill();
    ctx.fillStyle = theme.isDark ? "#0d111a" : "#f5efe6";
    ctx.beginPath();
    ctx.arc(C, C, R * 0.009, 0, TAU);
    ctx.fill();

    // 6. Glass Weather layers strictly on top of hands
    drawGlassWeather(
      ctx, this.scratch, this.scratchCtx, this.cssSize, this.cssSize, this.dpr,
      R, C, frame.weather, frame.sky, theme, frame.ambientPhase, frame.reducedMotion,
      { x: keeperHit.x, y: keeperHit.y, r: keeperHit.hitRadius * 0.85 },
    );

    ctx.restore();
    ctx.restore();

    const minRad = (minDeg - 90) * DEG;
    this.hitTargets = {
      keeper: { x: keeperHit.x, y: keeperHit.y, r: keeperHit.hitRadius },
      minuteTip: {
        x: C + R * 0.66 * Math.cos(minRad),
        y: C + R * 0.66 * Math.sin(minRad),
        r: R * 0.12,
      },
      center: C,
      radius: R,
    };
  }

  private drawSkyDome(ctx: CanvasRenderingContext2D, R: number, C: number, frame: DialFrame): void {
    const { sky, theme } = frame;

    // 9h-to-3h hairline horizon
    const hGrad = ctx.createLinearGradient(
      C - R * DIAL_LAYOUT.horizonHalfWidth, C,
      C + R * DIAL_LAYOUT.horizonHalfWidth, C,
    );
    hGrad.addColorStop(0, "rgba(196,161,90,0)");
    hGrad.addColorStop(0.5, theme.isDark ? "rgba(196,161,90,0.34)" : "rgba(31,36,45,0.20)");
    hGrad.addColorStop(1, "rgba(196,161,90,0)");
    ctx.strokeStyle = hGrad;
    ctx.lineWidth = Math.max(0.8, R * 0.0024);
    ctx.beginPath();
    ctx.moveTo(C - R * DIAL_LAYOUT.horizonHalfWidth, C);
    ctx.lineTo(C + R * DIAL_LAYOUT.horizonHalfWidth, C);
    ctx.stroke();

    // Sun position (hour angle: 0 = 12 o'clock noon, +6h = 3 o'clock west, -6h = 9 o'clock east)
    const sunAngle = (sky.sunHourAngle * 15 - 90) * DEG;
    const sx = C + R * DIAL_LAYOUT.orbitRadius * Math.cos(sunAngle);
    const sy = C + R * DIAL_LAYOUT.orbitRadius * Math.sin(sunAngle);
    const sr = R * DIAL_LAYOUT.bodyRadius;

    const celAlpha = celestialAlphaFor(frame.weather);

    ctx.save();
    ctx.globalAlpha = sky.sunAltitude > -0.833 ? celAlpha : DIAL_LAYOUT.belowHorizonAlpha * (celAlpha / 0.95);
    if (theme.darkness >= 0.35) ctx.globalCompositeOperation = "lighter";
    const sg = ctx.createRadialGradient(sx, sy, sr * 0.2, sx, sy, sr * 2.5);
    sg.addColorStop(0, theme.darkness < 0.35 ? "rgba(235,166,64,0.85)" : "#fff2c6");
    sg.addColorStop(0.42, "rgba(235,178,76,0.45)");
    sg.addColorStop(1, "rgba(235,178,76,0)");
    ctx.fillStyle = sg;
    ctx.beginPath();
    ctx.arc(sx, sy, sr * 2.5, 0, TAU);
    ctx.fill();

    ctx.fillStyle = theme.darkness < 0.35 ? "#d98d2b" : "#ffe7a3";
    ctx.beginPath();
    ctx.arc(sx, sy, sr * 0.80, 0, TAU);
    ctx.fill();
    ctx.restore();

    // Moon position & true-tilt phase (chi - q bright-limb zenith angle)
    const moonAngle = (sky.moonHourAngle * 15 - 90) * DEG;
    const mx = C + R * DIAL_LAYOUT.orbitRadius * Math.cos(moonAngle);
    const my = C + R * DIAL_LAYOUT.orbitRadius * Math.sin(moonAngle);
    const mr = sr * 0.78;

    ctx.save();
    ctx.translate(mx, my);
    ctx.rotate((sky.moonBrightLimbZenithAngle - 90) * DEG);
    ctx.globalAlpha = sky.moonAltitude > -0.833 ? celAlpha : DIAL_LAYOUT.belowHorizonAlpha * (celAlpha / 0.95);

    ctx.fillStyle = theme.isDark ? "#232c3f" : "#c8c2b4";
    ctx.beginPath();
    ctx.arc(0, 0, mr, 0, TAU);
    ctx.fill();

    const phaseRad = sky.moonPhaseAngle * DEG;
    const rx = Math.abs(Math.cos(phaseRad)) * mr;
    const waning = sky.moonPhaseAngle > 180;
    const gibbous = sky.moonIllumination > 0.5;
    ctx.fillStyle = theme.isDark ? "#eef3fc" : "#f7f4ec";
    ctx.beginPath();
    ctx.arc(0, 0, mr, -Math.PI / 2, Math.PI / 2, waning);
    ctx.ellipse(0, 0, Math.max(0.4, rx), mr, 0, Math.PI / 2, -Math.PI / 2, gibbous ? !waning : waning);
    ctx.fill();
    ctx.restore();
  }

  private drawBackgroundWeatherScene(
    ctx: CanvasRenderingContext2D,
    R: number,
    C: number,
    frame: DialFrame,
  ): void {
    const { weather, sky, theme } = frame;
    if (weather.freshness === "unavailable" || !weather.category) return;
    const fade = Math.max(0, 1 - weather.desaturation);
    if (fade <= 0.02) return;
    const t = frame.reducedMotion ? 0 : frame.ambientPhase;
    const cat = weather.category;
    const trans = atmosphericTransmittanceFor(weather);

    // Clear-sky sunbeams strictly daytime (`sunAltitude > -0.833°`) and high transmittance (`> 0.2`)
    if (cat === "clear" && sky.sunAltitude > -0.833 && trans > 0.2) {
      const sunAngle = (sky.sunHourAngle * 15 - 90) * DEG;
      const sx = C + R * DIAL_LAYOUT.orbitRadius * Math.cos(sunAngle);
      const sy = C + R * DIAL_LAYOUT.orbitRadius * Math.sin(sunAngle);
      ctx.save();
      ctx.globalAlpha = (theme.isDark ? 0.08 : 0.20) * fade * trans;
      ctx.fillStyle = theme.isDark ? "#b9ccf0" : "#ffd98a";
      for (let k = 0; k < 10; k++) {
        const a = (k / 10) * TAU + t * 0.02;
        ctx.beginPath();
        ctx.moveTo(sx, sy);
        ctx.lineTo(sx + R * 2 * Math.cos(a - 0.06), sy + R * 2 * Math.sin(a - 0.06));
        ctx.lineTo(sx + R * 2 * Math.cos(a + 0.06), sy + R * 2 * Math.sin(a + 0.06));
        ctx.closePath();
        ctx.fill();
      }
      ctx.restore();
      return;
    }

    // Cloud decks for partlyCloudy, overcast, rain, snow, storm (wind-coupled drift)
    if (cat === "partlyCloudy" || cat === "overcast" || cat === "rain" || cat === "snow" || cat === "storm") {
      const cloudSpeed = Math.min(3.8, 1 + weather.atmosphere.wind.speedKmh / 18);
      const densityCount =
        weather.atmosphere.cloudDensity === "clear"
          ? 2
          : weather.atmosphere.cloudDensity === "scattered"
            ? 3
            : weather.atmosphere.cloudDensity === "broken"
              ? 4
              : 5;
      const count = cat === "storm" ? densityCount + 1 : cat === "partlyCloudy" ? Math.max(2, densityCount - 1) : densityCount;
      const stormy = cat === "storm" || weather.atmosphere.precipitation.intensity === "heavy";
      ctx.save();
      ctx.globalAlpha = (stormy ? 0.42 : 0.28) * fade;
      ctx.fillStyle = stormy ? "#4a5468" : theme.isDark ? "#8e9bb2" : "#ffffff";
      const span = R * 3;
      for (let i = 0; i < count; i++) {
        const x = C - R * 1.5 + (((detRand(i, 11) * span + t * R * 0.02 * cloudSpeed * (1 + detRand(i, 12))) % span + span) % span);
        const y = C - R * 0.72 + (i / Math.max(1, count)) * R * 0.9;
        const s = R * (0.18 + detRand(i, 13) * 0.12);
        for (const [dx, dy, r] of [[-0.9, 0.15, 0.55], [-0.35, -0.25, 0.75], [0.35, -0.15, 0.65], [0.95, 0.15, 0.5], [0, 0.25, 0.7]] as const) {
          ctx.beginPath();
          ctx.arc(x + s * dx, y + s * dy, s * r, 0, TAU);
          ctx.fill();
        }
      }
      ctx.restore();
    }
  }

  private drawChapterArcs(
    ctx: CanvasRenderingContext2D,
    R: number,
    C: number,
    hourDeg: number,
    frame: DialFrame,
  ): void {
    const { weather, theme } = frame;
    if (weather.freshness === "unavailable") return;
    const fade = 1 - weather.desaturation;

    ctx.save();
    ctx.lineCap = "round";

    // Thermal Arc (`0.880R`, +1h..+11h feels-like bands)
    for (const m of weather.thermalArc) {
      const a0 = (hourDeg + (m.hoursAhead - 0.42) * 30 - 90) * DEG;
      const a1 = (hourDeg + (m.hoursAhead + 0.42) * 30 - 90) * DEG;
      ctx.strokeStyle = thermalBandColor(m.band, theme.isDark);
      ctx.globalAlpha = (theme.isDark ? 0.84 : 0.72) * fade;
      ctx.lineWidth = R * DIAL_LAYOUT.thermalArcWidth;
      ctx.beginPath();
      ctx.arc(C, C, R * DIAL_LAYOUT.thermalArcRadius, a0, a1);
      ctx.stroke();
    }

    // Forecast Ring (`0.908R`, precipitation >= 30%)
    for (const m of weather.forecast) {
      const a0 = (hourDeg + (m.hoursAhead - 0.40) * 30 - 90) * DEG;
      const a1 = (hourDeg + (m.hoursAhead + 0.40) * 30 - 90) * DEG;
      ctx.strokeStyle = m.isSnow ? FROST : COBALT;
      ctx.globalAlpha = (0.45 + 0.50 * m.probability) * fade;
      ctx.lineWidth = R * DIAL_LAYOUT.forecastRingWidth;
      ctx.beginPath();
      ctx.arc(C, C, R * DIAL_LAYOUT.forecastRingRadius, a0, a1);
      ctx.stroke();
    }

    ctx.restore();
  }

  private drawDialPrinting(ctx: CanvasRenderingContext2D, R: number, C: number, frame: DialFrame): void {
    const p = frame.printing;
    if (!p) return;
    const { theme } = frame;
    const isCN = p.language !== "en";
    const serifStack = p.language === "zh-Hant"
      ? '"Songti TC", "Hiragino Mincho ProN", "Noto Serif CJK TC", "Source Han Serif TC", "PMingLiU", serif'
      : '"Songti SC", "Hiragino Mincho ProN", "Noto Serif CJK SC", "Source Han Serif SC", "SimSun", serif';
    const sansStack = '-apple-system, BlinkMacSystemFont, "SF Pro Display", "Segoe UI", "PingFang SC", system-ui, sans-serif';

    ctx.save();
    ctx.textAlign = "center";
    ctx.textBaseline = "middle";

    // Gregorian weekday + date
    ctx.font = `500 ${Math.max(10, R * DIAL_LAYOUT.gregorianSize)}px ${sansStack}`;
    ctx.fillStyle = theme.inkMuted;
    ctx.fillText(p.gregorian, C, C + R * DIAL_LAYOUT.gregorianY);

    // Hairline divider
    ctx.strokeStyle = theme.isDark ? "rgba(196,161,90,0.38)" : "rgba(31,36,45,0.22)";
    ctx.lineWidth = Math.max(0.8, R * 0.0022);
    ctx.beginPath();
    ctx.moveTo(C - R * 0.14, C + R * DIAL_LAYOUT.dividerY);
    ctx.lineTo(C + R * 0.14, C + R * DIAL_LAYOUT.dividerY);
    ctx.stroke();

    // Chinese lunar line + leap prefix + Solar Term entry day (higher-contrast burnished gold on pale day plates)
    const termColor = theme.isDark ? "#dfc074" : "#8f6a20";
    if (isCN) {
      const lunarFull = `${p.leapPrefix}${p.lunar}${p.solarTerm ? ` · ${p.solarTerm}` : ""}`;
      ctx.font = `500 ${Math.max(11, R * DIAL_LAYOUT.lunarSizeChinese)}px ${serifStack}`;
      ctx.fillStyle = p.solarTerm ? termColor : theme.ink;
      ctx.fillText(lunarFull, C, C + R * DIAL_LAYOUT.lunarYChinese);
    } else {
      ctx.font = `500 ${Math.max(10, R * DIAL_LAYOUT.lunarSizeEnglish)}px Georgia, serif`;
      ctx.fillStyle = theme.ink;
      ctx.fillText(`${p.leapPrefix}${p.lunar}`, C, C + R * DIAL_LAYOUT.lunarYEnglish);
      if (p.solarTerm) {
        ctx.font = `600 ${Math.max(9.5, R * DIAL_LAYOUT.termSizeEnglish)}px ${sansStack}`;
        ctx.fillStyle = termColor;
        ctx.fillText(p.solarTerm, C, C + R * DIAL_LAYOUT.termYEnglish);
      }
    }
    ctx.restore();
  }

  private drawWeatherSecondHand(
    ctx: CanvasRenderingContext2D,
    R: number,
    C: number,
    secDeg: number,
    frame: DialFrame,
  ): void {
    const a = (secDeg - 90) * DEG;
    const cat = frame.weather.category;
    const col = cat === "storm" ? VERMILION : cat === "rain" ? COBALT : cat === "snow" ? FROST : GOLD;

    ctx.save();
    ctx.translate(C, C);
    ctx.rotate(a);
    ctx.strokeStyle = col;
    ctx.lineWidth = Math.max(1.2, R * 0.005);
    ctx.lineCap = "round";
    ctx.beginPath();
    ctx.moveTo(-R * 0.22, 0);
    ctx.lineTo(R * DIAL_LAYOUT.secondHandLength, 0);
    ctx.stroke();

    // Sculpted sky-condition counterweight motif
    ctx.fillStyle = col;
    if (cat === "rain") {
      ctx.beginPath();
      ctx.moveTo(-R * 0.20, 0);
      ctx.quadraticCurveTo(-R * 0.14, -R * 0.032, -R * 0.11, 0);
      ctx.quadraticCurveTo(-R * 0.14, R * 0.032, -R * 0.20, 0);
      ctx.fill();
    } else if (cat === "partlyCloudy" || cat === "overcast") {
      ctx.strokeStyle = col;
      ctx.lineWidth = Math.max(1.5, R * 0.006);
      ctx.beginPath();
      ctx.arc(-R * 0.15, 0, R * 0.026, 0, TAU);
      ctx.stroke();
    } else {
      ctx.beginPath();
      ctx.arc(-R * 0.15, 0, R * 0.024, 0, TAU);
      ctx.fill();
    }
    ctx.restore();
  }
}
