import { detRand, type DialTheme, type WeatherFace } from "../core";
import { TAU } from "./layout";

/**
 * Glass weather layers drawn strictly above the hands (spec §8b.1, AGENTS.md):
 * - Zero `ctx.filter` usage (Safari/iOS Safari safe)
 * - Rain drawn above lightning
 * - GlassMist condensation & `destination-out` drip trails isolated inside reusable scratch canvas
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
  theme: DialTheme,
  phase: number,
  reducedMotion: boolean,
): void {
  if (weather.freshness === "unavailable") return;
  const fade = Math.max(0, 1 - weather.desaturation);
  if (fade <= 0.01) return;

  const cat = weather.category;
  const feels = weather.feelsLike ?? 18;
  const t = reducedMotion ? 0 : phase;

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

    // Subtle crystalline rim needles
    ctx.strokeStyle = theme.darkness < 0.35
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

  // 2. Heat copper edge + subtle rising heat waves (feelsLike >= 30°C)
  if (feels >= 30) {
    const strength = Math.min(0.85, Math.max(0.25, (feels - 29) / 10));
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

  // 3. Storm lightning flash (drawn strictly BELOW rain streaks)
  if (cat === "storm" && !reducedMotion) {
    const flash = Math.sin(t * 1.7 + 0.5);
    if (flash > 0.965) {
      ctx.fillStyle = theme.darkness < 0.35 ? "rgba(70,110,185,0.16)" : "rgba(235,244,255,0.24)";
      ctx.fillRect(0, 0, width, height);
    }
  }

  // 4. Rain streaks (above lightning)
  if (cat === "rain" || cat === "storm") {
    ctx.strokeStyle = theme.darkness < 0.35 ? "rgba(52,98,168,0.44)" : "rgba(170,210,255,0.54)";
    ctx.lineWidth = Math.max(1, R * 0.0042);
    ctx.lineCap = "round";
    const count = cat === "storm" ? 44 : 30;
    for (let i = 0; i < count; i++) {
      const x = C + (detRand(i, 1) * 1.9 - 0.95) * R;
      const speed = 0.55 + detRand(i, 2) * 0.65;
      const y = C - R + (((detRand(i, 3) + t * speed) % 1) * R * 2);
      const len = R * (0.045 + detRand(i, 4) * 0.045);
      ctx.beginPath();
      ctx.moveTo(x, y);
      ctx.lineTo(x - len * 0.16, y + len);
      ctx.stroke();
    }
  }

  // 5. Snow particles + gentle lower crystal drift
  if (cat === "snow") {
    ctx.fillStyle = theme.darkness < 0.35 ? "rgba(255,255,255,0.92)" : "rgba(226,240,255,0.88)";
    for (let i = 0; i < 40; i++) {
      const sway = Math.sin(t * 1.2 + i) * R * 0.03;
      const x = C + (detRand(i, 7) * 1.9 - 0.95) * R + sway;
      const y = C - R + (((detRand(i, 8) + t * (0.14 + detRand(i, 9) * 0.12)) % 1) * R * 2);
      const rad = R * (0.006 + detRand(i, 10) * 0.009);
      ctx.beginPath();
      ctx.arc(x, y, rad, 0, TAU);
      ctx.fill();
    }
    const drift = ctx.createLinearGradient(C, C + R * 0.80, C, C + R * 0.99);
    drift.addColorStop(0, "rgba(235,245,255,0)");
    drift.addColorStop(1, "rgba(235,245,255,0.34)");
    ctx.fillStyle = drift;
    ctx.fillRect(C - R, C + R * 0.80, R * 2, R * 0.20);
  }

  // 6. GlassMist isolated in reusable scratch canvas (`destination-out` drip trails)
  if (cat === "mist") {
    scratchCtx.save();
    scratchCtx.setTransform(dpr, 0, 0, dpr, 0, 0);
    scratchCtx.clearRect(0, 0, width, height);
    const fog = scratchCtx.createRadialGradient(C, C, R * 0.32, C, C, R);
    fog.addColorStop(0, "rgba(225,232,242,0.06)");
    fog.addColorStop(1, "rgba(225,232,242,0.44)");
    scratchCtx.fillStyle = fog;
    scratchCtx.fillRect(0, 0, width, height);

    scratchCtx.globalCompositeOperation = "destination-out";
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
  }

  // 7. Clear night twinkling stars + occasional shooting star
  if (cat === "clear" && theme.darkness > 0.7) {
    for (let i = 0; i < 30; i++) {
      const ang = detRand(i, 31) * TAU;
      const rad = R * (0.16 + detRand(i, 32) * 0.70);
      const tw = 0.35 + 0.65 * Math.abs(Math.sin(t * (1.2 + detRand(i, 33) * 2) + i));
      ctx.fillStyle = `rgba(235,244,255,${tw * 0.76})`;
      ctx.beginPath();
      ctx.arc(C + rad * Math.cos(ang), C + rad * Math.sin(ang), Math.max(0.8, R * 0.004), 0, TAU);
      ctx.fill();
    }
    if (!reducedMotion) {
      const cycle = t % 11;
      if (cycle < 0.75) {
        const p = cycle / 0.75;
        const x0 = C - R * 0.45 + p * R * 0.55;
        const y0 = C - R * 0.60 + p * R * 0.25;
        const g = ctx.createLinearGradient(x0, y0, x0 - R * 0.16, y0 - R * 0.07);
        g.addColorStop(0, `rgba(255,250,230,${Math.sin(p * Math.PI) * 0.85})`);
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
