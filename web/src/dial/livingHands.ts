import { GOLD, VERMILION, type DialTheme, type LivingHand } from "../core";
import { TAU } from "./layout";

export type LivingHandPainter = (
  ctx: CanvasRenderingContext2D,
  len: number,
  tail: number,
  halfWidth: number,
  spineColor: string,
  theme: DialTheme,
  phase: number,
  isHour: boolean,
) => void;

function drawReadingLine(
  ctx: CanvasRenderingContext2D,
  len: number,
  tail: number,
  w: number,
  spineColor: string,
  theme: DialTheme,
): void {
  ctx.strokeStyle = theme.isDark ? "rgba(235,242,252,0.56)" : "rgba(28,36,52,0.48)";
  ctx.lineWidth = Math.max(1.2, w * 0.20);
  ctx.lineCap = "round";
  ctx.beginPath();
  ctx.moveTo(-tail * 0.65, 0);
  ctx.lineTo(len, 0);
  ctx.stroke();

  // Exact tip pointer chevron
  ctx.fillStyle = spineColor;
  ctx.beginPath();
  ctx.moveTo(len, 0);
  ctx.lineTo(len - w * 1.4, -w * 0.62);
  ctx.lineTo(len - w * 1.4, w * 0.62);
  ctx.closePath();
  ctx.fill();
}

const starStream: LivingHandPainter = (ctx, len, tail, w, spineColor, theme, phase, isHour) => {
  drawReadingLine(ctx, len, tail, w, spineColor, theme);
  const count = isHour ? 7 : 11;
  for (let i = 1; i <= count; i++) {
    const t = i / (count + 0.6);
    const x = len * t;
    const sway = Math.sin(phase * 2.4 + i * 0.85) * w * 0.55;
    const rad = Math.max(1.6, w * (0.68 - 0.28 * t));
    const twinkle = 0.72 + 0.28 * Math.sin(phase * 4.2 + i * 1.7);
    ctx.save();
    ctx.globalAlpha = twinkle;
    ctx.fillStyle = i % 2 === 0 ? "#ffe7a3" : spineColor;
    ctx.beginPath();
    ctx.arc(x, sway, rad, 0, TAU);
    ctx.fill();
    ctx.restore();
  }
};

const livingBranch: LivingHandPainter = (ctx, len, tail, w, spineColor, theme, phase, isHour) => {
  // Organic bough reading line
  ctx.strokeStyle = theme.isDark ? "#9e8569" : "#5e4631";
  ctx.lineWidth = Math.max(1.6, w * 0.42);
  ctx.lineCap = "round";
  ctx.beginPath();
  ctx.moveTo(-tail * 0.6, 0);
  ctx.quadraticCurveTo(len * 0.45, Math.sin(phase * 1.2) * w * 0.25, len, 0);
  ctx.stroke();

  const count = isHour ? 6 : 9;
  for (let i = 1; i <= count; i++) {
    const t = i / (count + 0.5);
    const x = len * t;
    const side = i % 2 === 0 ? 1 : -1;
    const flutter = Math.sin(phase * 2.2 + i) * 0.14;
    ctx.save();
    ctx.translate(x, side * w * 0.65);
    ctx.rotate(side * 0.55 + flutter);
    ctx.fillStyle = i % 3 === 0 ? "#e8a2b6" : "#5ea872";
    ctx.beginPath();
    ctx.ellipse(0, 0, w * 0.85, w * 0.36, 0, 0, TAU);
    ctx.fill();
    ctx.restore();
  }
  drawReadingLine(ctx, len, tail, w * 0.65, spineColor, theme);
};

const koiStream: LivingHandPainter = (ctx, len, tail, w, spineColor, theme, phase, isHour) => {
  drawReadingLine(ctx, len, tail, w, spineColor, theme);
  const count = isHour ? 5 : 8;
  for (let i = 1; i <= count; i++) {
    const t = i / (count + 0.6);
    const x = len * t;
    const swim = Math.sin(phase * 3.4 - i * 0.9) * w * 0.68;
    const heading = Math.cos(phase * 3.4 - i * 0.9) * 0.22;
    ctx.save();
    ctx.translate(x, swim);
    ctx.rotate(heading);
    ctx.fillStyle = i % 2 === 0 ? "#e25d3c" : "#f5f1e8";
    ctx.beginPath();
    ctx.ellipse(0, 0, w * 0.92, w * 0.36, 0, 0, TAU);
    ctx.fill();
    ctx.fillStyle = spineColor;
    ctx.beginPath();
    ctx.arc(w * 0.25, 0, w * 0.18, 0, TAU);
    ctx.fill();
    ctx.restore();
  }
};

const brassExpress: LivingHandPainter = (ctx, len, tail, w, spineColor, theme, phase, isHour) => {
  drawReadingLine(ctx, len, tail, w, spineColor, theme);
  const cars = isHour ? 4 : 7;
  const chug = Math.sin(phase * 6) * w * 0.08;
  for (let i = 1; i <= cars; i++) {
    const t = (i / (cars + 0.65));
    const x = len * t;
    const isEngine = i === cars;
    ctx.fillStyle = isEngine ? VERMILION : GOLD;
    ctx.fillRect(x - w * 0.68, -w * 0.52 + chug, w * 1.32, w * 1.04);
    ctx.fillStyle = spineColor;
    ctx.fillRect(x - w * 0.42, -w * 0.20 + chug, w * 0.80, w * 0.40);
  }
};

/** Registry for v1 Living Hands (spec §8b.1); Phase 2 appends marchingCrowd/windLeaves/pangmiParade here. */
export const LIVING_HAND_REGISTRY: Record<LivingHand, LivingHandPainter> = {
  starStream,
  livingBranch,
  koiStream,
  brassExpress,
};
