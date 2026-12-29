---
id: "061"
title: "Reconcile Wave-1 launch playbook, asset production spec, and manual upload checklist handoff"
parent: map-009
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by:
  - "057"
  - "058"
  - "059"
  - "060"
---

## Question

Reconcile all resolved `map-009` tickets ([Wave-1 story arc, dual-platform copy, Mandarin TTS narration script, and 30-45s Douyin storyboard](./057-wave1-story-copy-tts-script-and-douyin-storyboard.md), [Real-iPad shot list, deterministic Simulator weather-staging matrix, and hybrid asset assembly contract](./058-shot-list-weather-staging-and-assembly-contract.md), [Interactive HTML visual prototype for Xiaohongshu cover, carousel slides, and Douyin 9:16 safe-zone frame](./059-xhs-carousel-and-douyin-safezone-prototype.md), and [Comment-section FAQ playbook, GitHub self-build onboarding bridge, and App Store demand capture](./060-comment-faq-github-bridge-and-launch-cadence.md)) into a single self-contained, execution-ready launch specification and asset-production handoff document (`docs/launch/wave1-xhs-douyin.md`), verifying:

1. **Zero contradictions across tickets**: Cover/carousel copy, Douyin storyboard, TTS narration script, real-iPad shot list, Simulator weather-staging matrix, winning HTML prototype variant, and comment FAQ all align on the same 4 hero scenes, demo cities, Chinese terminology, and durations.
2. **Compliance & privacy audit**: Confirm zero external URLs, zero QR codes, zero sponsor/tip codes, zero personal coordinates/device IDs, verified safe-zone margins, and exact AI/TTS disclosure checkboxes for manual upload on both platforms.
3. **Clean execution handoff**: Provide a step-by-step post-map checklist (1. User records 3–5 real iPad clips -> 2. Agent renders Simulator captures, generates Mandarin TTS + subtitles, assembles Douyin `9:16` MP4 + XHS `3:4` PNG slides + copy pack -> 3. User manually uploads and pins FAQ comment).

## Resolution

Reconciled all `map-009` tickets (`055`–`060`) into the single execution-ready launch playbook [`docs/launch/wave1-xhs-douyin.md`](../../docs/launch/wave1-xhs-douyin.md) and closed `map-009`:

1. **Cross-ticket alignment & resolved nuance**:
   - Unified `058` and `059` onto **Variant B (温暖书桌手记)**: XHS `3:4` uses warm paper `#F5F0E6` + `Songti SC` / `PingFang SC` + terracotta `#B86B35` with a bright natural-light desk cover (`01-cover-desk.jpg` placing the iPad in the upper-middle 70% above the `y: 1086..1378` frosted-paper card); Douyin `9:16` uses warm dark obsidian `#1E1B18 → #12100E`, Dial showcase inside `x: 96..984, y: 330..1218`, scene pill `y: 252..308`, and frosted-paper subtitles at `y: 1352..1470` (`width <= 636px`).
   - Verified consistent public demo anchors (Shanghai `31.23, 121.47` + Beijing `39.90, 116.40` with `2027-02-04 立春`), canonical Chinese public vocabulary, 9-scene staging matrix (`S1`–`S9`, `"quarterHours": null`), and plain-Mandarin Gemini TTS (`gemini-3.8-flash-tts`, `Achird`) rules across all sections.
2. **Compliance & privacy audit passed**:
   - Confirmed zero URLs, zero bare domains, zero QR/sponsor codes, zero indirect diversion CTAs, and zero personal device IDs or coordinates across titles (`XHS 19 chars <= 20`, `Douyin 26 chars <= 30`), body copy, 7 carousel slides, 40 s TTS script, subtitles, bio, pinned comment, and Top-8 FAQ bank.
   - Locked explicit per-post AI self-disclosure switches: XHS carousel = unchecked; Douyin video = checked (`内容由AI生成`); Day 3–5 XHS video cut = checked (`笔记含AI合成内容`).
3. **Clean 3-step execution handoff**:
   - Step 1: User captures 1 bright-desk `3:4` photo + 4 short `9:16` clips into gitignored `launch-output/wave1/raw-ipad/` (or lets the agent pre-render Simulator/TTS/templates first).
   - Step 2: Agent adds `launch-output/` to `.gitignore`, renders `S1`–`S9`, synthesizes `Achird` `.wav` narration, composites `rsvg-convert` RGBA subtitles into `upload-douyin/pangmiclock-wave1-douyin-9x16.mp4`, exports `2160×2880` XHS slides `01.png`–`07.png` via headless Chrome, and visually inspects every output.
   - Step 3: User manually uploads both bundles on Day 0 (`19:30–21:30`), sets the exact AI disclosure flags, posts the pinned comment, and tracks the 7-day App Store escalation threshold (`>=30` explicit requests or `>=500` saves).
