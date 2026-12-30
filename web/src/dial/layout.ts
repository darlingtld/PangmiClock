import type {
  DialLanguage,
  DialPrinting,
  DialTheme,
  HandStyle,
  HourHandResident,
  LivingHand,
  MinuteHandMover,
  SecondHandActor,
  SkyState,
  WeatherFace,
} from "../core";

export const TAU = Math.PI * 2;
export const DEG = Math.PI / 180;

/** Exact fractions from app/Packages/ClockCore/Sources/DialKit/DialLayout.swift (spec §9.2). */
export const DIAL_LAYOUT = {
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
  secondHandLength: 0.82,
  keeperAnchor: 0.38,
  keeperSize: 0.105,
  keeperSizeLarge: 0.17,
  largeDialRadius: 330,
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
} as const;

export interface MinuteMoverAnimation {
  mover: MinuteHandMover;
  progress: number;
}

export interface DialFrame {
  hours: number;
  minutes: number;
  seconds: number;
  sky: SkyState;
  theme: DialTheme;
  weather: WeatherFace;
  printing: DialPrinting | null;
  language: DialLanguage;
  handStyle: HandStyle;
  livingHand: LivingHand | null;
  resident: HourHandResident;
  actor: SecondHandActor;
  companionsEnabled: boolean;
  reducedMotion: boolean;
  isScrubbing: boolean;
  isPreview: boolean;
  bezelRotationDeg: number;
  ambientPhase: number;
  keeperHop: number;
  vignetteIndex: number;
  minuteMoverAnim: MinuteMoverAnimation | null;
  minuteBounceDeg: number;
}

export interface DialHitTargets {
  keeper: { x: number; y: number; r: number };
  minuteTip: { x: number; y: number; r: number };
  center: number;
  radius: number;
}

const LINING_SANS =
  '-apple-system, BlinkMacSystemFont, "SF Pro Display", "Segoe UI", system-ui, sans-serif';

/**
 * Fixed-advance lining Canvas 2D numeral drawing (spec §8b.2).
 * WHATWG HTML §4.12.5.1.5 ignores CSS `font-variant-numeric: tabular-nums` inside Canvas 2D.
 */
export function drawTabularText(
  ctx: CanvasRenderingContext2D,
  text: string,
  x: number,
  y: number,
  fontPx: number,
  color: string,
  weight = 600,
): void {
  ctx.save();
  ctx.font = `${weight} ${fontPx}px ${LINING_SANS}`;
  ctx.fillStyle = color;
  ctx.textBaseline = "middle";
  ctx.textAlign = "center";
  const digitAdvance = ctx.measureText("0").width * 1.03;
  const chars = [...text];
  const widths = chars.map((ch) => (/[0-9]/.test(ch) ? digitAdvance : ctx.measureText(ch).width));
  const total = widths.reduce((a, b) => a + b, 0);
  let cursor = x - total / 2;
  for (let i = 0; i < chars.length; i++) {
    const w = widths[i] ?? 0;
    ctx.fillText(chars[i] ?? "", cursor + w / 2, y);
    cursor += w;
  }
  ctx.restore();
}
