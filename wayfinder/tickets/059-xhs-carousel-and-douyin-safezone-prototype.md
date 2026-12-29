---
id: "059"
title: "Interactive HTML visual prototype for Xiaohongshu cover, carousel slides, and Douyin 9:16 safe-zone frame"
parent: map-009
labels:
  - wayfinder:prototype
status: closed
assignee: lingda_tang
blocked_by:
  - "055"
  - "057"
---

## Question

Build a throwaway, zero-build interactive HTML prototype under `prototypes/059-social-launch/` (using verified dimensions/safe zones from [Xiaohongshu and Douyin 2026 platform specs, open-source GitHub mention compliance, and AI voiceover disclosure rules](./055-xhs-douyin-specs-compliance-and-tts-rules-research.md) and locked copy/storyboard from [Wave-1 story arc, dual-platform copy, Mandarin TTS narration script, and 30-45s Douyin storyboard](./057-wave1-story-copy-tts-script-and-douyin-storyboard.md)) so the user can visually compare and lock the Wave-1 visual identity before generating final assets:

1. **Xiaohongshu cover & 7–9 slide carousel mockup (`3:4`)**:
   - Render 2–3 distinct visual variants (`?variant=A|B|C`, e.g., warm minimalist desk editorial vs dark horological gallery vs crisp magazine callout cards) with both a **feed-grid thumbnail preview** (~170px width to stress-test scroll-stopping cover legibility) and full slide-by-slide browsing.
   - Verify Chinese typography hierarchy, minimal pointer callouts (temperature plaque, rain glass, Solar Term printing), and zero clutter over the Dial.
2. **Douyin `9:16` vertical frame & safe-zone simulator**:
   - Render a `1080x1920`-scaled preview toggling verified Douyin and Xiaohongshu UI overlays (right-side engagement column, bottom caption/music bar, top navigation) so subtitle size, line wrap, and iPad framing are visually confirmed unobstructed.
3. Review with the user, refine spacing/typography, and lock the winning variant.

## Resolution

**Selected: Variant B — 温暖书桌手记 (Warm Desk Editorial)** ([`prototypes/059-social-launch/index.html?variant=B`](../../prototypes/059-social-launch/index.html?variant=B)).

Validated visual system and safe-zone findings carried into Wave-1 asset production:

1. **Xiaohongshu `3:4` (`1080×1440`, `@2x` `2160×2880`) Editorial System (Variant B)**:
   - **Palette & typography**: Warm paper-ivory canvas (`#F5F0E6`) with hairline outer editorial frame (`rgba(28,27,25,0.12)`), deep ink (`#1C1B19`), muted stone (`#6E655A`), and terracotta accent (`#B86B35`). Pair `Songti SC` Bold for slide headlines and `NO.01..07` index rules with `PingFang SC` for body copy and callouts.
   - **Slide 1 Cover (Feed-Grid Validated at ~170 px)**: Bright natural-light / warm desk real-iPad photo filling the upper ~75% uninterrupted, anchored by a bottom frosted-paper editorial card (`rgba(246,241,231,0.94)`, `y: 1086..1378`) carrying `01 / 07 · DESK CLOCK NOTE`, `闲置 iPad 拯救计划`, and `会穿衣服的桌面天气时钟 · 开源免费`. Stands out cleanly in Xiaohongshu's light 2-column discovery feed without triggering "低劣大字报" or collage penalties.
   - **Shot-composition note carried to final playbook**: Shoot `01-cover-desk.jpg` in bright daylight/warm desk lighting with the iPad positioned in the upper-middle 70% of the `3:4` frame so the bottom frosted-paper band clears the iPad stand cleanly.
   - **Interior slides (Slides 2–7)**: Dark rounded horological Dial showcase panels (`#14171F`) mounted on the `#F5F0E6` editorial paper with crisp numbered side/bottom annotations (Slide 2 3-point rows, Slide 3 3-column Keeper outfit strip + tap note, Slide 4 2×2 glass weather/sky grid, Slide 5 Rehaut scrub + `立春` macro loupe, Slide 6 `inkBrush` + `pangmiCat` teaser, Slide 7 crisp white open-source fact card + warm closing prompt).
2. **Douyin & Xiaohongshu `9:16` (`1080×1920`) Safe-Zone Lock**:
   - Verified visually against both Douyin UI overlays (top nav, right engagement column, lower-left `作者声明：包含AI生成` + caption) and the `research/009` red-line danger grid:
     - Scene tag pill sits at `y: 252..308` (clear of `y <= 240` top danger).
     - Framed Simulator Dial showcase sits inside `x: 96..984`, `y: 330..1218` on warm dark obsidian (`#1E1B18 → #12100E`), well above the `y = 1330` iPad floor and clear of `20:9` horizontal crop margins.
     - Warm frosted-paper subtitle pill (`rgba(245,240,230,0.94)`, `#1C1B19` primary / `#8A4C20` secondary) sits at `y: 1352..1470`, width `636 px <= 640 px`, safely above the `y = 1490` (`bottom 430 px`) subtitle floor.
