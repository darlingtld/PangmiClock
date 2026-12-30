import { GOLD, LUME, VERMILION, type DialTheme, type HandStyle } from "../core";
import { DEG, DIAL_LAYOUT, TAU } from "./layout";

export interface HandStylePainter {
  drawHalo(
    ctx: CanvasRenderingContext2D,
    R: number,
    C: number,
    secDeg: number,
    phase: number,
    theme: DialTheme,
  ): void;
  drawBlade(
    ctx: CanvasRenderingContext2D,
    R: number,
    len: number,
    tail: number,
    halfWidth: number,
    spineColor: string,
    theme: DialTheme,
    isHour: boolean,
  ): void;
}

function drawDropShadow(
  ctx: CanvasRenderingContext2D,
  len: number,
  tail: number,
  w: number,
  theme: DialTheme,
): void {
  ctx.fillStyle = theme.shadow;
  ctx.beginPath();
  ctx.moveTo(-tail + 2, -w * 0.45 + 3);
  ctx.lineTo(len + 2, 3);
  ctx.lineTo(-tail + 2, w * 0.45 + 3);
  ctx.closePath();
  ctx.fill();
}

function drawLumeFilament(
  ctx: CanvasRenderingContext2D,
  len: number,
  w: number,
  theme: DialTheme,
): void {
  if (theme.lume <= 0.05) return;
  ctx.save();
  ctx.strokeStyle = LUME;
  ctx.globalAlpha = 0.72 * theme.lume;
  ctx.lineWidth = Math.max(1, w * 0.14);
  ctx.lineCap = "round";
  ctx.beginPath();
  ctx.moveTo(len * 0.18, 0);
  ctx.lineTo(len * 0.76, 0);
  ctx.stroke();
  ctx.restore();
}

const observatoryPainter: HandStylePainter = {
  drawHalo(ctx, R, C, secDeg, phase, theme) {
    const breathe = 0.85 + 0.15 * Math.sin(phase * 0.8);
    const g = ctx.createRadialGradient(C, C, R * 0.97, C, C, R * 1.11);
    g.addColorStop(0, theme.isDark ? `rgba(110,168,245,${0.26 * breathe})` : `rgba(196,161,90,${0.26 * breathe})`);
    g.addColorStop(0.55, theme.isDark ? `rgba(74,143,231,${0.12 * breathe})` : `rgba(196,161,90,${0.09 * breathe})`);
    g.addColorStop(1, "rgba(0,0,0,0)");
    ctx.fillStyle = g;
    ctx.beginPath();
    ctx.arc(C, C, R * 1.11, 0, TAU);
    ctx.fill();

    // Fine astrolabe orbit with 12 starlight nodes brightening near the sweeping second hand
    ctx.strokeStyle = "rgba(196,161,90,0.18)";
    ctx.lineWidth = Math.max(0.7, R * 0.0022);
    ctx.beginPath();
    ctx.arc(C, C, R * 1.045, 0, TAU);
    ctx.stroke();
    for (let i = 0; i < 12; i++) {
      const deg = i * 30;
      const dist = Math.min(Math.abs(deg - secDeg), 360 - Math.abs(deg - secDeg));
      const glow = Math.max(0, 1 - dist / 45);
      const a = (deg - 90) * DEG;
      ctx.fillStyle = glow > 0.2 ? `rgba(246,228,176,${0.4 + 0.6 * glow})` : "rgba(196,161,90,0.32)";
      ctx.beginPath();
      ctx.arc(C + R * 1.045 * Math.cos(a), C + R * 1.045 * Math.sin(a), R * (0.006 + 0.006 * glow), 0, TAU);
      ctx.fill();
    }
  },
  drawBlade(ctx, R, len, tail, w, spineColor, theme) {
    drawDropShadow(ctx, len, tail, w, theme);
    ctx.fillStyle = theme.handEdgeA;
    ctx.beginPath();
    ctx.moveTo(-tail, 0);
    ctx.lineTo(0, -w);
    ctx.lineTo(len, 0);
    ctx.closePath();
    ctx.fill();

    ctx.fillStyle = theme.handEdgeB;
    ctx.beginPath();
    ctx.moveTo(-tail, 0);
    ctx.lineTo(0, w);
    ctx.lineTo(len, 0);
    ctx.closePath();
    ctx.fill();

    // Central Thermal Spine inlay (16%..78%)
    ctx.fillStyle = spineColor;
    ctx.beginPath();
    ctx.moveTo(len * 0.16, -w * 0.28);
    ctx.lineTo(len * 0.78, 0);
    ctx.lineTo(len * 0.16, w * 0.28);
    ctx.closePath();
    ctx.fill();
    drawLumeFilament(ctx, len, w, theme);
    void R;
  },
};

const inkBrushPainter: HandStylePainter = {
  drawHalo(ctx, R, C, secDeg, phase) {
    const g = ctx.createRadialGradient(C, C, R * 0.97, C, C, R * 1.11);
    g.addColorStop(0, "rgba(196,214,210,0.22)");
    g.addColorStop(0.6, "rgba(86,120,136,0.12)");
    g.addColorStop(1, "rgba(0,0,0,0)");
    ctx.fillStyle = g;
    ctx.beginPath();
    ctx.arc(C, C, R * 1.11, 0, TAU);
    ctx.fill();

    // Flowing ink-wash arc + vermilion chop seal tracking second hand
    ctx.strokeStyle = "rgba(180,204,200,0.24)";
    ctx.lineWidth = R * 0.012;
    ctx.lineCap = "round";
    const start = (secDeg - 130 + Math.sin(phase * 0.5) * 6) * DEG;
    ctx.beginPath();
    ctx.arc(C, C, R * 1.04, start, start + 1.4);
    ctx.stroke();

    const a = (secDeg - 90) * DEG;
    const sx = C + R * 1.04 * Math.cos(a);
    const sy = C + R * 1.04 * Math.sin(a);
    const sq = R * 0.022;
    ctx.fillStyle = VERMILION;
    ctx.fillRect(sx - sq / 2, sy - sq / 2, sq, sq);
  },
  drawBlade(ctx, _R, len, tail, w, spineColor, theme) {
    drawDropShadow(ctx, len, tail, w, theme);
    ctx.fillStyle = theme.isDark ? "#e1e7f0" : "#1c2026";
    ctx.beginPath();
    ctx.moveTo(-tail, -w * 0.35);
    ctx.quadraticCurveTo(len * 0.42, -w * 1.15, len, 0);
    ctx.quadraticCurveTo(len * 0.42, w * 0.98, -tail, w * 0.35);
    ctx.closePath();
    ctx.fill();
    // Square thermal chop seal near pinion
    const seal = w * 1.15;
    ctx.fillStyle = spineColor;
    ctx.fillRect(len * 0.16, -seal / 2, seal, seal);
    drawLumeFilament(ctx, len, w, theme);
  },
};

const oilPaintingPainter: HandStylePainter = {
  drawHalo(ctx, R, C, secDeg, phase, theme) {
    const g = ctx.createRadialGradient(C, C, R * 0.97, C, C, R * 1.11);
    g.addColorStop(0, theme.isDark ? "rgba(76,120,196,0.28)" : "rgba(226,164,74,0.30)");
    g.addColorStop(1, "rgba(0,0,0,0)");
    ctx.fillStyle = g;
    ctx.beginPath();
    ctx.arc(C, C, R * 1.11, 0, TAU);
    ctx.fill();

    // Swirling Starry-Night impasto brushstroke dashes
    ctx.lineCap = "round";
    for (let i = 0; i < 18; i++) {
      const a0 = ((i * 20 + phase * 4 + secDeg * 0.15) * DEG) % TAU;
      ctx.strokeStyle = i % 2 === 0
        ? (theme.isDark ? "rgba(116,158,230,0.35)" : "rgba(226,168,78,0.40)")
        : "rgba(244,218,136,0.28)";
      ctx.lineWidth = R * 0.011;
      ctx.beginPath();
      ctx.arc(C, C, R * (1.03 + (i % 3) * 0.018), a0, a0 + 0.18);
      ctx.stroke();
    }
  },
  drawBlade(ctx, _R, len, tail, w, spineColor, theme) {
    drawDropShadow(ctx, len, tail, w, theme);
    const g = ctx.createLinearGradient(0, -w, 0, w);
    g.addColorStop(0, "#e2a94b");
    g.addColorStop(0.5, theme.isDark ? "#c8d5e8" : "#5a422b");
    g.addColorStop(1, "#3b5e8f");
    ctx.fillStyle = g;
    ctx.beginPath();
    ctx.moveTo(-tail, -w * 0.85);
    ctx.quadraticCurveTo(len * 0.5, -w * 0.65, len, 0);
    ctx.quadraticCurveTo(len * 0.5, w * 0.72, -tail, w * 0.85);
    ctx.closePath();
    ctx.fill();
    // Painted thermal dab
    ctx.fillStyle = spineColor;
    ctx.beginPath();
    ctx.roundRect(len * 0.18, -w * 0.34, len * 0.56, w * 0.68, w * 0.32);
    ctx.fill();
    drawLumeFilament(ctx, len, w, theme);
  },
};

const artDecoPainter: HandStylePainter = {
  drawHalo(ctx, R, C, secDeg) {
    const g = ctx.createRadialGradient(C, C, R * 0.97, C, C, R * 1.11);
    g.addColorStop(0, "rgba(218,180,98,0.34)");
    g.addColorStop(1, "rgba(0,0,0,0)");
    ctx.fillStyle = g;
    ctx.beginPath();
    ctx.arc(C, C, R * 1.11, 0, TAU);
    ctx.fill();

    // Stepped brass sunburst rays shimmering near second hand
    for (let i = 0; i < 36; i++) {
      const deg = i * 10;
      const dist = Math.min(Math.abs(deg - secDeg), 360 - Math.abs(deg - secDeg));
      const boost = Math.max(0, 1 - dist / 50);
      const a = (deg - 90) * DEG;
      ctx.strokeStyle = `rgba(218,180,98,${0.18 + 0.52 * boost})`;
      ctx.lineWidth = Math.max(0.8, R * 0.004);
      ctx.beginPath();
      ctx.moveTo(C + R * 0.995 * Math.cos(a), C + R * 0.995 * Math.sin(a));
      ctx.lineTo(C + R * (1.035 + 0.045 * boost) * Math.cos(a), C + R * (1.035 + 0.045 * boost) * Math.sin(a));
      ctx.stroke();
    }
  },
  drawBlade(ctx, _R, len, tail, w, spineColor, theme) {
    drawDropShadow(ctx, len, tail, w, theme);
    ctx.fillStyle = GOLD;
    ctx.beginPath();
    ctx.moveTo(-tail, -w * 0.68);
    ctx.lineTo(len * 0.68, -w * 0.68);
    ctx.lineTo(len * 0.80, -w * 0.36);
    ctx.lineTo(len, 0);
    ctx.lineTo(len * 0.80, w * 0.36);
    ctx.lineTo(len * 0.68, w * 0.68);
    ctx.lineTo(-tail, w * 0.68);
    ctx.closePath();
    ctx.fill();
    // Middle tier enamel inlay
    ctx.fillStyle = spineColor;
    ctx.fillRect(len * 0.16, -w * 0.28, len * 0.54, w * 0.56);
    drawLumeFilament(ctx, len, w, theme);
  },
};

const bauhausPainter: HandStylePainter = {
  drawHalo(ctx, R, C, secDeg) {
    ctx.lineCap = "butt";
    const arcs: [string, number, number][] = [
      ["rgba(58,118,214,0.42)", 0, 1.3],
      ["rgba(217,74,54,0.38)", 2.2, 3.4],
      ["rgba(226,174,66,0.36)", 4.3, 5.5],
    ];
    for (const [col, a0, a1] of arcs) {
      ctx.strokeStyle = col;
      ctx.lineWidth = R * 0.015;
      ctx.beginPath();
      ctx.arc(C, C, R * 1.045, a0, a1);
      ctx.stroke();
    }
    const a = (secDeg - 90) * DEG;
    ctx.fillStyle = "#f4efe6";
    ctx.beginPath();
    ctx.arc(C + R * 1.045 * Math.cos(a), C + R * 1.045 * Math.sin(a), R * 0.014, 0, TAU);
    ctx.fill();
  },
  drawBlade(ctx, _R, len, tail, w, spineColor, theme, isHour) {
    drawDropShadow(ctx, len, tail, w, theme);
    ctx.fillStyle = theme.isDark ? "#f2ece2" : "#1c2028";
    ctx.fillRect(-tail * 0.75, -w * 0.72, len + tail * 0.75, w * 1.44);
    ctx.fillStyle = spineColor;
    ctx.fillRect(len * 0.14, -w * 0.30, len * 0.72, w * 0.60);
    if (isHour) {
      ctx.fillStyle = VERMILION;
      ctx.beginPath();
      ctx.arc(len * 0.86, 0, w * 0.56, 0, TAU);
      ctx.fill();
    } else {
      ctx.fillStyle = "#3a76d6";
      ctx.fillRect(len * 0.86, -w * 0.72, len * 0.14, w * 1.44);
    }
  },
};

export const HAND_STYLE_REGISTRY: Record<HandStyle, HandStylePainter> = {
  observatory: observatoryPainter,
  inkBrush: inkBrushPainter,
  oilPainting: oilPaintingPainter,
  artDeco: artDecoPainter,
  bauhaus: bauhausPainter,
};

/** Draws the engraved astrolabe Rehaut + 8 cardinal Solar Terms + rotating golden vernier jewel (spec §1). */
export function drawAstrolabeRehaut(
  ctx: CanvasRenderingContext2D,
  R: number,
  C: number,
  bezelRotationDeg: number,
  secDeg: number,
  theme: DialTheme,
  isChinese: boolean,
): void {
  const rMid = R * ((DIAL_LAYOUT.rehautOuter + DIAL_LAYOUT.rehautInner) / 2);
  ctx.save();
  ctx.translate(C, C);
  ctx.rotate(bezelRotationDeg * DEG);

  // 72 fine astrolabe degree ticks
  ctx.strokeStyle = theme.isDark ? "rgba(196,161,90,0.28)" : "rgba(31,36,45,0.20)";
  for (let i = 0; i < 72; i++) {
    const a = (i * 5 - 90) * DEG;
    const major = i % 9 === 0;
    const r0 = R * (major ? DIAL_LAYOUT.rehautInner + 0.008 : DIAL_LAYOUT.rehautInner + 0.018);
    const r1 = R * (DIAL_LAYOUT.rehautOuter - 0.006);
    ctx.lineWidth = Math.max(0.6, R * (major ? 0.003 : 0.0016));
    ctx.beginPath();
    ctx.moveTo(r0 * Math.cos(a), r0 * Math.sin(a));
    ctx.lineTo(r1 * Math.cos(a), r1 * Math.sin(a));
    ctx.stroke();
  }

  // 8 cardinal Solar Term micro-engravings
  const cardinals = isChinese
    ? ["冬至", "立春", "春分", "立夏", "夏至", "立秋", "秋分", "立冬"]
    : ["WS", "SSp", "VE", "SSu", "SmS", "SAu", "AE", "SW"];
  ctx.font = `600 ${Math.max(6.5, R * 0.018)}px -apple-system, BlinkMacSystemFont, "PingFang SC", sans-serif`;
  ctx.fillStyle = theme.isDark ? "rgba(218,194,138,0.52)" : "rgba(42,48,60,0.44)";
  ctx.textAlign = "center";
  ctx.textBaseline = "middle";
  for (let i = 0; i < 8; i++) {
    const a = (i * 45 - 90) * DEG;
    ctx.save();
    ctx.rotate(a + Math.PI / 2);
    ctx.fillText(cardinals[i] ?? "", 0, -rMid);
    ctx.restore();
  }

  ctx.restore();

  // Golden vernier jewel tracking second hand
  const va = (secDeg - 90) * DEG;
  ctx.save();
  ctx.fillStyle = GOLD;
  ctx.beginPath();
  ctx.arc(C + rMid * Math.cos(va), C + rMid * Math.sin(va), Math.max(2, R * 0.009), 0, TAU);
  ctx.fill();
  ctx.restore();
}
