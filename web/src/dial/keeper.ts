import {
  GOLD,
  VERMILION,
  isBlizzard,
  isClearSkyVisibility,
  isSevereHazard,
  isWindyOrStronger,
  type DialTheme,
  type HourHandResident,
  type WeatherFace,
} from "../core";
import { DEG, DIAL_LAYOUT, TAU, drawTabularText } from "./layout";

export interface KeeperDrawResult {
  x: number;
  y: number;
  hitRadius: number;
}

/**
 * Draws the gravity-leveled Keeper Carriage, active Hour-Hand Resident dressed for feels-like
 * warmth + sky prop + subtle idle vignette, and the dark-pill temperature plaque (spec §8b.2).
 */
export function drawKeeperCarriage(
  ctx: CanvasRenderingContext2D,
  R: number,
  C: number,
  hourDeg: number,
  weather: WeatherFace,
  resident: HourHandResident,
  theme: DialTheme,
  phase: number,
  keeperHop: number,
  vignetteIndex: number,
  reducedMotion: boolean,
): KeeperDrawResult {
  const a = (hourDeg - 90) * DEG;
  const kx = C + R * DIAL_LAYOUT.keeperAnchor * Math.cos(a);
  const ky = C + R * DIAL_LAYOUT.keeperAnchor * Math.sin(a);
  const kSize = R * (R >= DIAL_LAYOUT.largeDialRadius ? DIAL_LAYOUT.keeperSizeLarge : DIAL_LAYOUT.keeperSize * 1.32);
  const atm = weather.atmosphere;
  const offline = weather.freshness === "unavailable";
  const feels = weather.feelsLike ?? weather.temperature ?? 18;
  const severe = !offline && isSevereHazard(atm, weather.category);
  const windy = !offline && isWindyOrStronger(atm);
  const blz = !offline && isBlizzard(atm, weather.category);
  const hop = keeperHop > 0 ? Math.sin(keeperHop * Math.PI) * kSize * 0.36 : 0;
  const idleSway = reducedMotion ? 0 : Math.sin(phase * 1.6) * kSize * 0.025;
  const windLean = !offline && weather.prop === "umbrellaInsideOut"
    ? 0.18
    : windy
      ? Math.min(0.16, 0.08 + Math.max(0, (atm.wind.speedKmh - 29) / 250))
      : 0;
  const shiver = !reducedMotion && !offline && (blz || feels <= -10 || weather.prop === "umbrellaInsideOut")
    ? Math.sin(phase * 32) * kSize * 0.018
    : 0;
  const fade = 1 - weather.desaturation * 0.55;

  ctx.save();
  ctx.translate(kx + shiver, ky - hop);
  ctx.globalAlpha = fade;

  // Back rim of brass carriage cradle
  ctx.fillStyle = theme.isDark ? "rgba(22,28,40,0.92)" : "rgba(44,50,62,0.88)";
  ctx.strokeStyle = GOLD;
  ctx.lineWidth = Math.max(1.2, kSize * 0.045);
  ctx.beginPath();
  ctx.roundRect(-kSize * 0.56, -kSize * 0.12, kSize * 1.12, kSize * 0.40, kSize * 0.18);
  ctx.fill();
  ctx.stroke();

  const bodyColors: Record<WeatherFace["outfit"], string> = {
    snowman: "#f2f7ff",
    parka: "#386cb0",
    bundled: "#8a4b38",
    content: "#4d7a62",
    summer: "#e6a63e",
    melting: "#d95b3c",
    offline: "#8b94a3",
  };
  const furColors: Record<HourHandResident, string> = {
    keeper: weather.outfit === "snowman" ? "#f4f8ff" : "#f3d6b8",
    cat: "#f2c88b",
    bear: "#9e6b43",
    fox: "#d96b38",
    rabbit: "#f3eee6",
  };

  const headY = -kSize * 0.44 + idleSway;
  const headR = kSize * 0.25;
  const fur = furColors[resident];

  // Body
  ctx.fillStyle = bodyColors[weather.outfit];
  ctx.beginPath();
  ctx.ellipse(0, -kSize * 0.06, kSize * 0.28, kSize * 0.26, 0, 0, TAU);
  ctx.fill();

  // Apply wind lean to character silhouette while keeping brass carriage + plaque upright
  ctx.save();
  if (windLean > 0) ctx.rotate(windLean);

  // Weather-gated micro-props (replaces old unguarded vignetteIndex % 3 placeholder; spec §2.4, §8b.4)
  const holdsUmb = weather.prop === "umbrella" || weather.prop === "umbrellaInsideOut" || weather.prop === "hailShield";
  const vignette = vignetteIndex % 3;
  if (
    vignette === 1 &&
    !severe &&
    !holdsUmb &&
    !weather.wearsMask &&
    (weather.outfit === "parka" || weather.outfit === "bundled")
  ) {
    ctx.fillStyle = "#c8623b";
    ctx.fillRect(kSize * 0.18, -kSize * 0.20, kSize * 0.15, kSize * 0.16);
  } else if (
    vignette === 2 &&
    !severe &&
    !holdsUmb &&
    (offline || isClearSkyVisibility(atm, weather.category)) &&
    (weather.outfit === "content" || weather.outfit === "bundled" || weather.outfit === "offline")
  ) {
    ctx.strokeStyle = GOLD;
    ctx.lineWidth = Math.max(1.2, kSize * 0.05);
    ctx.beginPath();
    ctx.moveTo(kSize * 0.10, headY + headR * 0.12);
    ctx.lineTo(kSize * 0.48, headY - headR * 0.10);
    ctx.stroke();
  }

  // Resident ears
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

  // Outfit headgear / scarf
  if (weather.outfit === "snowman") {
    ctx.fillStyle = "#1c222e";
    ctx.fillRect(-headR * 0.72, headY - headR * 1.56, headR * 1.44, headR * 0.78);
    ctx.fillRect(-headR * 1.06, headY - headR * 0.86, headR * 2.12, headR * 0.22);
    // Carrot nose
    ctx.fillStyle = "#e67e22";
    ctx.beginPath();
    ctx.moveTo(0, headY);
    ctx.lineTo(headR * 0.55, headY + headR * 0.12);
    ctx.lineTo(0, headY + headR * 0.22);
    ctx.closePath();
    ctx.fill();
  } else if (weather.outfit === "melting") {
    ctx.fillStyle = "#e8c474";
    ctx.beginPath();
    ctx.ellipse(0, headY - headR * 0.75, headR * 1.45, headR * 0.32, 0, 0, TAU);
    ctx.fill();
  } else if (weather.outfit === "parka" || weather.outfit === "bundled") {
    ctx.fillStyle = VERMILION;
    ctx.fillRect(-headR * 0.90, headY + headR * 0.62, headR * 1.80, headR * 0.34);
  }

  // Eyes or sunglasses
  if (weather.prop === "sunglasses") {
    ctx.fillStyle = "#111622";
    ctx.fillRect(-headR * 0.68, headY - headR * 0.16, headR * 0.56, headR * 0.30);
    ctx.fillRect(headR * 0.12, headY - headR * 0.16, headR * 0.56, headR * 0.30);
  } else {
    ctx.fillStyle = "#161b24";
    const eyeR = Math.max(1.2, headR * 0.13);
    ctx.beginPath();
    ctx.arc(-headR * 0.34, headY - headR * 0.04, eyeR, 0, TAU);
    ctx.arc(headR * 0.34, headY - headR * 0.04, eyeR, 0, TAU);
    ctx.fill();
  }

  // Dual-polarity-outlined haze/dust mask across all 5 residents (snowman pulls scarf up; spec §2.2)
  if (!offline && weather.wearsMask) {
    ctx.fillStyle = weather.outfit === "snowman" ? "#2f6bd1" : "#ece8e0";
    ctx.strokeStyle = theme.isDark ? "rgba(218,228,244,0.75)" : "rgba(31,36,45,0.65)";
    ctx.lineWidth = Math.max(1, kSize * 0.032);
    ctx.beginPath();
    ctx.roundRect(-headR * 0.62, headY + headR * 0.04, headR * 1.24, headR * 0.50, headR * 0.16);
    ctx.fill();
    ctx.stroke();
  }

  // Cold breath puffs for all non-snowman residents at feels-like <= 2°C (suppressed under mask)
  if (!offline && !reducedMotion && feels <= 2 && weather.outfit !== "snowman" && !weather.wearsMask) {
    const puff = 0.5 + 0.5 * Math.sin(phase * 2.4);
    ctx.fillStyle = "rgba(255,255,255,0.62)";
    for (let i = 0; i < 3; i++) {
      ctx.beginPath();
      ctx.arc(-headR * (1.15 + i * 0.34), headY + headR * (0.14 - i * 0.14), headR * (0.15 + i * 0.05) * (0.8 + 0.25 * puff), 0, TAU);
      ctx.fill();
    }
  }

  // Snow dusting on head
  if (weather.prop === "snowDusting") {
    ctx.fillStyle = "rgba(244,250,255,0.92)";
    ctx.beginPath();
    ctx.arc(0, headY - headR * 0.85, headR * 0.58, Math.PI, 0);
    ctx.fill();
  }

  // Rain / freezing-rain / storm / hailShield umbrella prop
  if (holdsUmb) {
    const isHail = weather.prop === "hailShield";
    const isInsideOut = weather.prop === "umbrellaInsideOut";
    const ux = isHail ? kSize * 0.16 : kSize * 0.32;
    const uTop = isHail ? -kSize * 0.78 : -kSize * 0.96;
    ctx.strokeStyle = "#d9c18a";
    ctx.lineWidth = Math.max(1.1, kSize * 0.04);
    ctx.beginPath();
    ctx.moveTo(ux, -kSize * 0.08);
    ctx.lineTo(ux, isHail ? uTop : -kSize * 1.05);
    ctx.stroke();
    ctx.fillStyle = isHail ? "#24324a" : isInsideOut ? VERMILION : "#4a8fe7";
    ctx.beginPath();
    if (isInsideOut) {
      ctx.arc(ux, -kSize * 1.18, kSize * 0.42, 0.15 * Math.PI, 0.85 * Math.PI);
    } else {
      ctx.arc(ux, uTop, kSize * (isHail ? 0.50 : 0.44), Math.PI, 0);
    }
    ctx.closePath();
    ctx.fill();
    if (atm.precipitation.phase === "freezingRain" && !isInsideOut) {
      ctx.strokeStyle = "rgba(230,246,255,0.92)";
      ctx.lineWidth = Math.max(1, kSize * 0.035);
      ctx.beginPath();
      ctx.arc(ux, uTop, kSize * 0.44, Math.PI * 1.08, Math.PI * 1.92);
      ctx.stroke();
    }
    if (isHail) {
      ctx.fillStyle = "#ffffff";
      for (const [idx, dx] of [-0.26, 0.04, 0.28].entries()) {
        const bounce = reducedMotion ? 0.5 : Math.abs(Math.sin(phase * 5.8 + idx * 2.1));
        ctx.beginPath();
        ctx.arc(ux + kSize * dx, uTop - kSize * (0.52 + bounce * 0.12), Math.max(1.2, kSize * 0.04), 0, TAU);
        ctx.fill();
      }
    }
  }

  ctx.restore();

  // Cast lower temperature plaque: dark pill backing + mobile font cap (0.21 * kSize inside 0.38 * kSize pill)
  const tempText = weather.temperature !== null ? `${Math.round(weather.temperature)}°` : "--";
  const pillH = kSize * 0.38;
  const pillW = kSize * 0.94;
  const pillY = kSize * 0.11;
  ctx.fillStyle = "rgba(14, 18, 27, 0.94)";
  ctx.strokeStyle = "rgba(196, 161, 90, 0.72)";
  ctx.lineWidth = Math.max(1, kSize * 0.032);
  ctx.beginPath();
  ctx.roundRect(-pillW / 2, pillY, pillW, pillH, pillH * 0.44);
  ctx.fill();
  ctx.stroke();

  const fontCap = R < 200 ? kSize * 0.21 : kSize * 0.24;
  drawTabularText(ctx, tempText, 0, pillY + pillH * 0.52, Math.max(9.5, fontCap), "#f6efe2", 600);

  ctx.restore();
  return { x: kx, y: ky, hitRadius: kSize * 0.95 };
}
