import { COBALT, GOLD, type DialTheme, type MinuteHandMover, type SecondHandActor } from "../core";
import { DEG, TAU, type MinuteMoverAnimation } from "./layout";

export type SecondActorPainter = (
  ctx: CanvasRenderingContext2D,
  u: number,
  phase: number,
  theme: DialTheme,
  raining: boolean,
) => void;

const mouseActor: SecondActorPainter = (ctx, u, phase, _theme, raining) => {
  const bob = Math.sin(phase * 14) * u * 0.08;
  ctx.translate(0, bob);
  ctx.fillStyle = "#a89d92";
  ctx.beginPath();
  ctx.ellipse(0, 0, u * 0.58, u * 0.36, 0, 0, TAU);
  ctx.fill();
  ctx.beginPath();
  ctx.arc(u * 0.36, -u * 0.24, u * 0.20, 0, TAU);
  ctx.fill();
  ctx.fillStyle = "#161a22";
  ctx.beginPath();
  ctx.arc(u * 0.46, -u * 0.06, Math.max(1, u * 0.06), 0, TAU);
  ctx.fill();
  if (raining) {
    // Emerald lotus-leaf mini umbrella
    ctx.strokeStyle = "#4fa866";
    ctx.lineWidth = Math.max(1, u * 0.08);
    ctx.beginPath();
    ctx.moveTo(0, -u * 0.12);
    ctx.lineTo(0, -u * 0.85);
    ctx.stroke();
    ctx.fillStyle = "#4fa866";
    ctx.beginPath();
    ctx.arc(0, -u * 0.82, u * 0.45, Math.PI, 0);
    ctx.closePath();
    ctx.fill();
  }
};

const windActor: SecondActorPainter = (ctx, u, phase, theme) => {
  ctx.strokeStyle = theme.isDark ? "rgba(210,230,255,0.78)" : "rgba(74,110,160,0.68)";
  ctx.lineWidth = Math.max(1.2, u * 0.14);
  ctx.lineCap = "round";
  ctx.beginPath();
  ctx.arc(0, 0, u * 0.56, 0.2 + phase * 1.4, Math.PI * 1.45 + phase * 1.4);
  ctx.stroke();
};

const fireflyActor: SecondActorPainter = (ctx, u, phase) => {
  const pulse = 0.72 + 0.28 * Math.sin(phase * 5.2);
  const g = ctx.createRadialGradient(0, 0, 1, 0, 0, u * 1.35);
  g.addColorStop(0, `rgba(255,244,168,${0.95 * pulse})`);
  g.addColorStop(0.5, `rgba(232,216,108,${0.42 * pulse})`);
  g.addColorStop(1, "rgba(255,232,120,0)");
  ctx.fillStyle = g;
  ctx.beginPath();
  ctx.arc(0, 0, u * 1.35, 0, TAU);
  ctx.fill();
};

const paperBoatActor: SecondActorPainter = (ctx, u, phase) => {
  const rock = Math.sin(phase * 3.8) * 0.12;
  ctx.rotate(rock);
  ctx.fillStyle = "#f4efe6";
  ctx.beginPath();
  ctx.moveTo(-u * 0.92, 0);
  ctx.lineTo(u * 0.92, 0);
  ctx.lineTo(u * 0.56, u * 0.42);
  ctx.lineTo(-u * 0.56, u * 0.42);
  ctx.closePath();
  ctx.fill();
  ctx.beginPath();
  ctx.moveTo(0, -u * 0.70);
  ctx.lineTo(u * 0.46, 0);
  ctx.lineTo(-u * 0.46, 0);
  ctx.closePath();
  ctx.fill();
};

/** Registry for v1 Second-Hand Actors (spec §8b.1); Phase 2 appends remaining 9 actors here. */
export const SECOND_ACTOR_REGISTRY: Record<SecondHandActor, SecondActorPainter> = {
  mouse: mouseActor,
  wind: windActor,
  firefly: fireflyActor,
  paperBoat: paperBoatActor,
};

export function drawSecondHandActor(
  ctx: CanvasRenderingContext2D,
  R: number,
  C: number,
  secDeg: number,
  actor: SecondHandActor,
  phase: number,
  theme: DialTheme,
  raining: boolean,
): void {
  const a = (secDeg - 96) * DEG;
  const r = R * 0.855;
  const ax = C + r * Math.cos(a);
  const ay = C + r * Math.sin(a);
  const u = R * (R < 330 ? 0.052 : 0.044);
  ctx.save();
  ctx.translate(ax, ay);
  SECOND_ACTOR_REGISTRY[actor](ctx, u, phase, theme, raining);
  ctx.restore();
}

export type MinuteMoverPainter = (
  ctx: CanvasRenderingContext2D,
  R: number,
  tipX: number,
  tipY: number,
  t: number,
) => void;

const sparrowMover: MinuteMoverPainter = (ctx, R, tipX, tipY, t) => {
  const u = R * 0.048;
  const sx = tipX + (t - 0.5) * R * 0.42;
  const sy = tipY - Math.abs(t - 0.5) * R * 0.28;
  ctx.translate(sx, sy);
  ctx.fillStyle = "#8c694a";
  ctx.beginPath();
  ctx.ellipse(0, 0, u * 0.62, u * 0.32, -0.2, 0, TAU);
  ctx.fill();
  const wing = Math.sin(t * 20) * u * 0.45;
  ctx.strokeStyle = "#5c432d";
  ctx.lineWidth = Math.max(1.4, u * 0.16);
  ctx.beginPath();
  ctx.moveTo(-u * 0.2, 0);
  ctx.lineTo(0, -u * 0.5 + wing);
  ctx.lineTo(u * 0.3, 0);
  ctx.stroke();
};

const raindropPlopMover: MinuteMoverPainter = (ctx, R, tipX, tipY, t) => {
  const u = R * 0.044;
  ctx.translate(tipX, tipY - Math.max(0, 0.55 - t) * R * 0.38);
  ctx.fillStyle = COBALT;
  ctx.beginPath();
  ctx.arc(0, 0, u * 0.36, 0, TAU);
  ctx.fill();
  if (t > 0.5) {
    const spread = (t - 0.5) * 2;
    ctx.strokeStyle = `rgba(74,143,231,${1 - spread})`;
    ctx.lineWidth = 1.4;
    ctx.beginPath();
    ctx.arc(0, 0, u * (0.4 + spread * 1.4), 0, TAU);
    ctx.stroke();
  }
};

const watchmakerMalletMover: MinuteMoverPainter = (ctx, R, tipX, tipY, t) => {
  const u = R * 0.048;
  ctx.translate(tipX + (1 - t) * u * 1.1, tipY - Math.sin(t * Math.PI) * u * 0.75);
  ctx.fillStyle = GOLD;
  ctx.fillRect(-u * 0.45, -u * 0.22, u * 0.9, u * 0.44);
  ctx.strokeStyle = `rgba(196,161,90,${0.7 * (1 - t)})`;
  ctx.lineWidth = 1.5;
  ctx.beginPath();
  ctx.arc(0, 0, u * (0.4 + t * 1.6), 0, TAU);
  ctx.stroke();
};

/** Registry for v1 Minute-Hand Movers (spec §8b.1); Phase 2 appends remaining 10 movers here. */
export const MINUTE_MOVER_REGISTRY: Record<MinuteHandMover, MinuteMoverPainter> = {
  sparrow: sparrowMover,
  raindropPlop: raindropPlopMover,
  watchmakerMallet: watchmakerMalletMover,
};

export function drawMinuteMover(
  ctx: CanvasRenderingContext2D,
  R: number,
  C: number,
  minDeg: number,
  anim: MinuteMoverAnimation,
): void {
  if (anim.progress <= 0 || anim.progress >= 1) return;
  const a = (minDeg - 90) * DEG;
  const tipX = C + R * 0.68 * Math.cos(a);
  const tipY = C + R * 0.68 * Math.sin(a);
  ctx.save();
  ctx.globalAlpha = Math.sin(anim.progress * Math.PI);
  MINUTE_MOVER_REGISTRY[anim.mover](ctx, R, tipX, tipY, anim.progress);
  ctx.restore();
}
