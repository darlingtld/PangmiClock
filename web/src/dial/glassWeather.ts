import {
  atmosphericTransmittanceFor,
  detRand,
  isBlizzard,
  isWindyOrStronger,
  windSlantFor,
  type DialTheme,
  type SkyState,
  type WeatherFace,
} from "../core";
import { DEG, DIAL_LAYOUT, TAU } from "./layout";

export interface ClearanceCircle {
  x: number;
  y: number;
  r: number;
}

/**
 * Safari-safe Canvas 2D glass weather layers drawn strictly above the hands (spec §3.6, §8b.4):
 * - Zero `ctx.filter` usage
 * - Lightning below hailstones & rain
 * - GlassMist and GlassAirQuality `destination-out` Keeper clearance isolated inside reusable scratch canvas
 * - Fades smoothly by `1 - weather.desaturation`
 */
export function drawGlassWeather(
  ctx: CanvasRenderingContext2D,
  scratch: HTMLCanvasElement,
  scratchCtx: CanvasRenderingContext2D,
  width: number,
  height: number,
  dpr: number,
  R: number,
  C: number,
  weather: WeatherFace,
  sky: SkyState,
  theme: DialTheme,
  phase: number,
  reducedMotion: boolean,
  keeperClear: ClearanceCircle = { x: -9999, y: -9999, r: 0 },
): void {
  if (weather.freshness === "unavailable") return;
  const fade = Math.max(0, 1 - weather.desaturation);
  if (fade <= 0.01) return;

  const cat = weather.category;
  const atm = weather.atmosphere;
  const feels = weather.feelsLike ?? 18;
  const t = reducedMotion ? 0 : phase;
  const pale = theme.darkness < 0.35;
  const slant = windSlantFor(weather);
  const trans = atmosphericTransmittanceFor(weather);
  const blz = isBlizzard(atm, cat);
  const precipPhase = atm.precipitation.phase;
  const intensityScale =
    atm.precipitation.intensity === "heavy"
      ? 1.4
      : atm.precipitation.intensity === "moderate"
        ? 1.0
        : 0.65;

  const hitsKeeper = (x: number, y: number, pad = 0): boolean =>
    Math.hypot(x - keeperClear.x, y - keeperClear.y) < keeperClear.r + pad;

  ctx.save();
  ctx.globalAlpha *= fade;

  // 1. Cold fern frost rim (feelsLike <= 0°C)
  if (feels <= 0) {
    const strength = Math.min(0.85, Math.max(0.22, -feels / 14));
    const frost = ctx.createRadialGradient(C, C, R * 0.70, C, C, R * 0.99);
    frost.addColorStop(0, "rgba(207,230,255,0)");
    frost.addColorStop(1, `rgba(207,230,255,${0.44 * strength})`);
    ctx.fillStyle = frost;
    ctx.fillRect(0, 0, width, height);

    ctx.strokeStyle = pale
      ? `rgba(120,164,212,${0.32 * strength})`
      : `rgba(220,238,255,${0.42 * strength})`;
    ctx.lineWidth = Math.max(0.8, R * 0.0028);
    for (let i = 0; i < 24; i++) {
      const ang = detRand(i, 41) * TAU;
      const len = R * (0.04 + detRand(i, 42) * 0.06) * strength;
      ctx.beginPath();
      ctx.moveTo(C + R * 0.98 * Math.cos(ang), C + R * 0.98 * Math.sin(ang));
      ctx.lineTo(C + (R * 0.98 - len) * Math.cos(ang), C + (R * 0.98 - len) * Math.sin(ang));
      ctx.stroke();
    }
  }

  // 2. Heat copper edge + subtle rising heat waves (feelsLike >= 30°C; damped if dust already warms the plate)
  if (feels >= 30) {
    const dustSuppress = atm.airQuality.kind === "dust" ? 0.45 : 1.0;
    const strength = Math.min(0.85, Math.max(0.25, (feels - 29) / 10)) * dustSuppress;
    const heat = ctx.createRadialGradient(C, C, R * 0.68, C, C, R * 0.99);
    heat.addColorStop(0, "rgba(225,112,56,0)");
    heat.addColorStop(1, `rgba(225,112,56,${0.40 * strength})`);
    ctx.fillStyle = heat;
    ctx.fillRect(0, 0, width, height);

    if (!reducedMotion) {
      ctx.strokeStyle = `rgba(244,178,108,${0.18 * strength})`;
      ctx.lineWidth = Math.max(1, R * 0.004);
      for (let i = 0; i < 5; i++) {
        const y = C + R * (0.55 - ((detRand(i, 51) + t * 0.12) % 0.95));
        const x0 = C + (detRand(i, 52) - 0.5) * R * 1.1;
        ctx.beginPath();
        ctx.moveTo(x0 - R * 0.10, y);
        ctx.quadraticCurveTo(x0, y - Math.sin(t * 4 + i) * R * 0.025, x0 + R * 0.10, y);
        ctx.stroke();
      }
    }
  }

  // 3. Storm lightning flash + bolt (drawn strictly BELOW hail & rain streaks)
  if (cat === "storm") {
    const flash = reducedMotion ? 0.65 : Math.sin(t * 1.7 + 0.5) > 0.95 ? 1 : 0;
    if (flash > 0) {
      ctx.fillStyle = pale ? `rgba(75,63,168,${0.14 * flash})` : `rgba(235,244,255,${0.24 * flash})`;
      ctx.fillRect(0, 0, width, height);
      const side = keeperClear.x > C ? -1 : 1;
      ctx.strokeStyle = pale ? "#4b3fa8" : "#fff7d6";
      ctx.lineWidth = Math.max(1.5, R * 0.013);
      ctx.lineCap = "round";
      ctx.beginPath();
      ctx.moveTo(C + side * R * 0.28, C - R * 0.95);
      ctx.lineTo(C + side * R * 0.12, C - R * 0.45);
      ctx.lineTo(C + side * R * 0.24, C - R * 0.40);
      ctx.lineTo(C + side * R * 0.06, C + R * 0.05);
      ctx.stroke();
    }
  }

  // 4. Hailstones (between lightning and rain)
  if (precipPhase === "hail") {
    const count = Math.round(18 * intensityScale);
    for (let i = 0; i < count; i++) {
      const u = (detRand(i, 62) + t * (1.2 + detRand(i, 63) * 0.4)) % 1;
      const x = C + (detRand(i, 61) * 1.75 - 0.875) * R - slant * 0.35 * R * u;
      const y = C - R * 0.92 + u * R * 1.84;
      if (hitsKeeper(x, y, R * 0.02)) continue;
      const s = R * (0.011 + detRand(i, 64) * 0.008);
      ctx.fillStyle = "rgba(255,255,255,0.95)";
      ctx.strokeStyle = pale ? "#4e6e94" : "#9fb8da";
      ctx.lineWidth = Math.max(0.8, s * 0.18);
      ctx.beginPath();
      ctx.moveTo(x, y - s);
      ctx.lineTo(x + s * 0.9, y);
      ctx.lineTo(x, y + s);
      ctx.lineTo(x - s * 0.9, y);
      ctx.closePath();
      ctx.fill();
      ctx.stroke();
    }
  }

  // 5. Freezing rain / sleet glaze-ice sheen arcs
  if (precipPhase === "freezingRain" || precipPhase === "sleet") {
    ctx.strokeStyle = pale ? "rgba(90,130,180,0.52)" : "rgba(220,240,255,0.52)";
    ctx.lineWidth = Math.max(1.5, R * 0.012);
    ctx.lineCap = "round";
    for (const [a0, a1] of [[200, 315], [18, 68]] as const) {
      ctx.beginPath();
      ctx.arc(C, C, R * 0.948, a0 * DEG, a1 * DEG);
      ctx.stroke();
    }
  }

  // 6. Rain streaks (above lightning & hail; wind-slanted and intensity-scaled)
  if (cat === "rain" || cat === "storm") {
    const isDrizzle = precipPhase === "drizzle";
    ctx.strokeStyle = pale ? "rgba(52,98,168,0.44)" : "rgba(170,210,255,0.54)";
    ctx.lineWidth = Math.max(0.9, R * (isDrizzle ? 0.0026 : 0.0042));
    ctx.lineCap = "round";
    const count = Math.round((cat === "storm" ? 42 : 28) * intensityScale);
    for (let i = 0; i < count; i++) {
      const x = C + (detRand(i, 1) * 1.9 - 0.95) * R;
      const speed = (isDrizzle ? 0.42 : 0.58) + detRand(i, 2) * 0.65;
      const y = C - R + (((detRand(i, 3) + t * speed) % 1) * R * 2);
      if (hitsKeeper(x, y, R * 0.01)) continue;
      const len = R * (isDrizzle ? 0.028 : 0.045 + detRand(i, 4) * 0.045);
      ctx.beginPath();
      ctx.moveTo(x, y);
      ctx.lineTo(x - len * slant * 0.72, y + len);
      ctx.stroke();
      if (precipPhase === "freezingRain" && i % 4 === 0) {
        ctx.fillStyle = "rgba(238,248,255,0.95)";
        ctx.fillRect(x - len * slant * 0.72 - 1.3, y + len - 1.3, 2.6, 2.6);
      }
    }
  }

  // 7. Snow particles + wind drift + lower crystal snow drift
  if (cat === "snow") {
    ctx.fillStyle = pale ? "rgba(255,255,255,0.94)" : "rgba(226,240,255,0.88)";
    ctx.strokeStyle = pale ? "rgba(110,140,180,0.65)" : "transparent";
    const count = Math.round(36 * intensityScale);
    for (let i = 0; i < count; i++) {
      const sway = Math.sin(t * 1.2 + i) * R * 0.03;
      const x = C + (((detRand(i, 7) * 2.2 - 1.1) * R + t * slant * R * 0.35 + R * 2.2) % (R * 2.2)) - R * 1.1 + sway;
      const y = C - R + (((detRand(i, 8) + t * (0.14 + detRand(i, 9) * 0.12) * (1 + slant)) % 1) * R * 2);
      if (hitsKeeper(x, y, R * 0.015)) continue;
      const rad = R * (0.006 + detRand(i, 10) * 0.009);
      ctx.beginPath();
      ctx.arc(x, y, rad, 0, TAU);
      ctx.fill();
      if (pale) {
        ctx.lineWidth = 0.6;
        ctx.stroke();
      }
    }
    const drift = ctx.createLinearGradient(C, C + R * 0.80, C, C + R * 0.99);
    drift.addColorStop(0, "rgba(235,245,255,0)");
    drift.addColorStop(1, "rgba(235,245,255,0.34)");
    ctx.fillStyle = drift;
    ctx.fillRect(C - R, C + R * 0.80, R * 2, R * 0.20);
  }

  // 8. GlassMist + rimeFog crystalline rim stars isolated in reusable scratch canvas
  if (cat === "mist") {
    scratchCtx.save();
    scratchCtx.setTransform(dpr, 0, 0, dpr, 0, 0);
    scratchCtx.clearRect(0, 0, width, height);
    const fog = scratchCtx.createRadialGradient(C, C, R * 0.28, C, C, R);
    fog.addColorStop(0, "rgba(225,232,242,0.08)");
    fog.addColorStop(1, "rgba(225,232,242,0.46)");
    scratchCtx.fillStyle = fog;
    scratchCtx.fillRect(0, 0, width, height);

    scratchCtx.globalCompositeOperation = "destination-out";
    // Wiped clear around Keeper
    if (keeperClear.r > 0) {
      const clearG = scratchCtx.createRadialGradient(
        keeperClear.x, keeperClear.y, keeperClear.r * 0.4,
        keeperClear.x, keeperClear.y, keeperClear.r * 1.25,
      );
      clearG.addColorStop(0, "rgba(0,0,0,0.95)");
      clearG.addColorStop(1, "rgba(0,0,0,0)");
      scratchCtx.fillStyle = clearG;
      scratchCtx.beginPath();
      scratchCtx.arc(keeperClear.x, keeperClear.y, keeperClear.r * 1.25, 0, TAU);
      scratchCtx.fill();
    }
    scratchCtx.strokeStyle = "rgba(0,0,0,0.88)";
    scratchCtx.lineWidth = Math.max(2, R * 0.012);
    scratchCtx.lineCap = "round";
    for (let i = 0; i < 6; i++) {
      const dx = C + (detRand(i, 21) * 1.2 - 0.6) * R;
      const dy = C - R * 0.58 + (((detRand(i, 22) + t * 0.04) % 1) * R * 1.15);
      scratchCtx.beginPath();
      scratchCtx.moveTo(dx, dy);
      scratchCtx.lineTo(dx, dy + R * 0.14);
      scratchCtx.stroke();
    }
    scratchCtx.restore();
    ctx.drawImage(scratch, 0, 0, width, height);

    if (atm.fogKind === "rimeFog") {
      ctx.strokeStyle = pale ? "rgba(94,133,178,0.75)" : "rgba(230,242,255,0.85)";
      ctx.lineWidth = Math.max(0.8, R * 0.0028);
      for (let i = 0; i < 54; i++) {
        const ang = detRand(i, 71) * TAU;
        const d = R * (0.85 + 0.11 * detRand(i, 72));
        const px = C + d * Math.cos(ang);
        const py = C + d * Math.sin(ang);
        if (hitsKeeper(px, py, R * 0.02)) continue;
        const s = R * (0.005 + 0.005 * detRand(i, 73));
        ctx.beginPath();
        ctx.moveTo(px - s, py); ctx.lineTo(px + s, py);
        ctx.moveTo(px, py - s); ctx.lineTo(px, py + s);
        ctx.stroke();
      }
    }
  }

  // 9. GlassAirQuality: haze veil & ochre blowing dust particulates (zero ctx.filter, scratch-cleared around Keeper)
  if (atm.airQuality.kind === "haze" || atm.airQuality.kind === "dust") {
    const isDust = atm.airQuality.kind === "dust";
    const blowing = atm.airQuality.kind === "dust" && atm.airQuality.blowing;
    const tierK = atm.airQuality.tier === "heavy" ? 0.85 : atm.airQuality.tier === "moderate" ? 0.60 : 0.35;
    const k = tierK * atm.airQuality.visualAttenuation;
    const col = isDust
      ? pale ? "196,150,84" : "150,110,60"
      : pale ? "170,164,150" : "110,116,128";

    scratchCtx.save();
    scratchCtx.setTransform(dpr, 0, 0, dpr, 0, 0);
    scratchCtx.clearRect(0, 0, width, height);
    const veil = scratchCtx.createRadialGradient(C, C, R * 0.2, C, C, R * 0.97);
    veil.addColorStop(0, `rgba(${col},${0.08 * k})`);
    veil.addColorStop(1, `rgba(${col},${0.38 * k})`);
    scratchCtx.fillStyle = veil;
    scratchCtx.fillRect(0, 0, width, height);
    if (keeperClear.r > 0) {
      scratchCtx.globalCompositeOperation = "destination-out";
      const cg = scratchCtx.createRadialGradient(
        keeperClear.x, keeperClear.y, keeperClear.r * 0.35,
        keeperClear.x, keeperClear.y, keeperClear.r * 1.15,
      );
      cg.addColorStop(0, "rgba(0,0,0,0.92)");
      cg.addColorStop(1, "rgba(0,0,0,0)");
      scratchCtx.fillStyle = cg;
      scratchCtx.beginPath();
      scratchCtx.arc(keeperClear.x, keeperClear.y, keeperClear.r * 1.15, 0, TAU);
      scratchCtx.fill();
    }
    scratchCtx.restore();
    ctx.drawImage(scratch, 0, 0, width, height);

    if (isDust) {
      ctx.fillStyle = pale ? `rgba(143,98,38,${0.65 * k})` : `rgba(222,180,110,${0.60 * k})`;
      const speed = blowing ? 0.34 : 0.05;
      for (let i = 0; i < 48; i++) {
        const u = (detRand(i, 81) + t * speed * (0.6 + detRand(i, 82))) % 1;
        const px = C + (-0.92 + 1.84 * u) * R;
        const py = C + (-0.85 + 1.70 * detRand(i, 83)) * R;
        if (Math.hypot(px - C, py - C) > R * 0.94 || hitsKeeper(px, py, R * 0.02)) continue;
        const r = R * (0.004 + 0.004 * detRand(i, 84));
        ctx.beginPath();
        ctx.arc(px, py, r, 0, TAU);
        ctx.fill();
      }
      if (blowing) {
        ctx.strokeStyle = pale ? `rgba(140,96,40,${0.42 * k})` : `rgba(230,196,130,${0.40 * k})`;
        ctx.lineWidth = Math.max(1, R * 0.0045);
        ctx.setLineDash([R * 0.10, R * 0.06]);
        ctx.lineDashOffset = -t * R * 0.72;
        for (let i = 0; i < 6; i++) {
          const y = C + R * (-0.58 + (1.16 * (i + 0.5)) / 6);
          ctx.beginPath();
          ctx.moveTo(C - R * 0.94, y + R * 0.02);
          ctx.quadraticCurveTo(C, y - R * 0.06 * (i % 2 === 0 ? 1 : -1), C + R * 0.94, y - R * 0.02);
          ctx.stroke();
        }
        ctx.setLineDash([]);
      }
    }
  }

  // 10. GlassWind: gust streaks across crystal (blizzard driving snow, sandstorm streaks, dry leaves; no leaves in snow/hail/dust)
  if (cat === "storm" || (weather.windSpeed ?? 0) >= 20 || isWindyOrStronger(atm) || blz) {
    const streaks = blz ? 8 : 6;
    ctx.strokeStyle = blz
      ? pale ? "rgba(112,144,184,0.68)" : "rgba(235,245,255,0.72)"
      : atm.airQuality.kind === "dust"
        ? pale ? "rgba(156,110,52,0.55)" : "rgba(228,190,122,0.55)"
        : pale ? "rgba(127,155,190,0.52)" : "rgba(220,230,245,0.48)";
    ctx.lineWidth = Math.max(1, R * (blz ? 0.006 : 0.0042));
    ctx.lineCap = "round";
    ctx.setLineDash([R * 0.09, R * 0.05]);
    ctx.lineDashOffset = -t * R * (blz ? 0.85 : 0.60);
    for (let i = 0; i < streaks; i++) {
      const y = C + R * (-0.60 + (1.20 * (i + 0.5)) / streaks);
      ctx.beginPath();
      ctx.moveTo(C - R * 0.95, y);
      ctx.bezierCurveTo(C - R * 0.3, y + R * 0.08, C + R * 0.25, y - R * 0.08, C + R * 0.92, y - R * 0.02);
      ctx.stroke();
    }
    ctx.setLineDash([]);

    if (blz) {
      ctx.fillStyle = pale ? "rgba(255,255,255,0.88)" : "rgba(232,243,255,0.82)";
      for (let i = 0; i < 24; i++) {
        const u = (detRand(i, 91) + t * 0.55) % 1;
        const px = C + (-0.92 + 1.84 * u) * R;
        const py = C + (-0.82 + 1.64 * detRand(i, 92)) * R;
        if (Math.hypot(px - C, py - C) > R * 0.94 || hitsKeeper(px, py, R * 0.02)) continue;
        const r = R * (0.005 + 0.005 * detRand(i, 93));
        ctx.beginPath();
        ctx.ellipse(px, py, r * 1.5, r * 0.75, 0, 0, TAU);
        ctx.fill();
      }
    } else if (cat !== "snow" && precipPhase !== "hail" && atm.airQuality.kind !== "dust") {
      const palette = feels > 18 ? ["#7fa34a", "#9bbb55", "#c9a640"] : ["#d98b3a", "#c2603a", "#e0b04a"];
      for (let i = 0; i < 6; i++) {
        const u = (detRand(i, 45) + t * 0.07) % 1;
        const px = C + (-0.82 + 1.64 * u) * R;
        const py = C + (-0.65 + 1.30 * detRand(i, 46)) * R;
        if (Math.hypot(px - C, py - C) > R * 0.88 || hitsKeeper(px, py, R * 0.04)) continue;
        const s = R * 0.032;
        ctx.save();
        ctx.translate(px, py);
        ctx.rotate(t * 2.4 + i);
        ctx.fillStyle = palette[i % palette.length]!;
        ctx.beginPath();
        ctx.ellipse(0, 0, s, s * 0.45, 0, 0, TAU);
        ctx.fill();
        ctx.restore();
      }
    }
  }

  // 11. GlassSun / GlassGoldenHour / GlassMoonlight / GlassStars (transmittance-gated)
  if ((cat === "clear" || cat === "partlyCloudy") && sky.sunAltitude > 0 && trans > 0.2 && pale) {
    const sunAngle = (sky.sunHourAngle * 15 - 90) * DEG;
    const sx = C + R * DIAL_LAYOUT.orbitRadius * Math.cos(sunAngle);
    const sy = C + R * DIAL_LAYOUT.orbitRadius * Math.sin(sunAngle);
    const g = ctx.createRadialGradient(sx, sy, R * 0.04, sx, sy, R * 0.48);
    const k = (cat === "partlyCloudy" ? 0.5 : 1) * trans;
    g.addColorStop(0, `rgba(255,214,110,${0.26 * k})`);
    g.addColorStop(1, "rgba(255,214,110,0)");
    ctx.fillStyle = g;
    ctx.fillRect(0, 0, width, height);
  }

  if (sky.sunAltitude > -6 && sky.sunAltitude < 8) {
    const golden = Math.sin(((sky.sunAltitude + 6) / 14) * Math.PI);
    const skyK = cat === "clear" ? 1 : cat === "partlyCloudy" ? 0.75 : 0.28;
    const sunAngle = (sky.sunHourAngle * 15 - 90) * DEG;
    const ex = C + R * 0.92 * Math.cos(sunAngle);
    const ey = C + R * 0.92 * Math.sin(sunAngle);
    const g = ctx.createRadialGradient(ex, ey, 0, ex, ey, R * 1.1);
    const col = sky.sunRising ? "255,154,122" : "255,166,64";
    g.addColorStop(0, `rgba(${col},${0.22 * golden * skyK * Math.max(0.25, trans)})`);
    g.addColorStop(1, `rgba(${col},0)`);
    ctx.fillStyle = g;
    ctx.fillRect(0, 0, width, height);
  }

  if (theme.darkness > 0.65 && sky.moonAltitude > 0 && sky.moonIllumination > 0.15 && trans > 0.2) {
    const moonAngle = (sky.moonHourAngle * 15 - 90) * DEG;
    const mx = C + R * DIAL_LAYOUT.orbitRadius * Math.cos(moonAngle);
    const my = C + R * DIAL_LAYOUT.orbitRadius * Math.sin(moonAngle);
    const skyK = cat === "clear" ? 1 : cat === "partlyCloudy" ? 0.75 : cat === "mist" ? 0.5 : 0.2;
    const g = ctx.createRadialGradient(mx, my, R * 0.02, mx, my, R * 0.52);
    g.addColorStop(0, `rgba(218,230,248,${0.26 * Math.pow(sky.moonIllumination, 0.7) * skyK * trans})`);
    g.addColorStop(1, "rgba(218,230,248,0)");
    ctx.fillStyle = g;
    ctx.fillRect(0, 0, width, height);
  }

  if ((cat === "clear" || cat === "partlyCloudy") && theme.darkness > 0.7 && trans > 0.2) {
    const starK = (cat === "partlyCloudy" ? 0.5 : 1) * trans;
    for (let i = 0; i < 30; i++) {
      const ang = detRand(i, 31) * TAU;
      const rad = R * (0.16 + detRand(i, 32) * 0.70);
      const sx = C + rad * Math.cos(ang);
      const sy = C + rad * Math.sin(ang);
      if (hitsKeeper(sx, sy, R * 0.02)) continue;
      const tw = 0.35 + 0.65 * Math.abs(Math.sin(t * (1.2 + detRand(i, 33) * 2) + i));
      ctx.fillStyle = `rgba(235,244,255,${tw * 0.76 * starK})`;
      ctx.beginPath();
      ctx.arc(sx, sy, Math.max(0.8, R * 0.004), 0, TAU);
      ctx.fill();
    }
    if (!reducedMotion && starK > 0.4) {
      const cycle = t % 11;
      if (cycle < 0.75) {
        const p = cycle / 0.75;
        const x0 = C - R * 0.45 + p * R * 0.55;
        const y0 = C - R * 0.60 + p * R * 0.25;
        const g = ctx.createLinearGradient(x0, y0, x0 - R * 0.16, y0 - R * 0.07);
        g.addColorStop(0, `rgba(255,250,230,${Math.sin(p * Math.PI) * 0.85 * starK})`);
        g.addColorStop(1, "rgba(255,250,230,0)");
        ctx.strokeStyle = g;
        ctx.lineWidth = Math.max(1.2, R * 0.004);
        ctx.beginPath();
        ctx.moveTo(x0, y0);
        ctx.lineTo(x0 - R * 0.16, y0 - R * 0.07);
        ctx.stroke();
      }
    }
  }

  ctx.restore();
}
