---
id: map-009
title: "Xiaohongshu & Douyin Wave-1 Launch: Idle iPad Desk Clock Story, Assets, and Playbook"
labels:
  - wayfinder:map
status: closed
tracker: local-markdown
---

## Destination

Produce a locked, execution-ready Wave-1 launch specification, interactive visual layout prototype (cover, carousel slides, and `9:16` safe-zone frame), beat-by-beat TTS-narrated Douyin storyboard, hybrid real-iPad + Simulator capture/assembly contract, and comment-section FAQ playbook for launching **胖咪时钟 (PangmiClock)** on **Xiaohongshu (小红书)** and **Douyin (抖音)** around the **"idle iPad rescue" (拯救吃灰 iPad)** story, ready for immediate asset production and manual upload by the user.

## Notes

- **Domain**: Consumer-facing Chinese social media launch (Xiaohongshu 7–9 slide high-save carousel + Douyin 30–45s `9:16` TTS-narrated short video), platform compliance (anti-diversion / open-source GitHub discovery / AI-TTS disclosure), hybrid physical-iPad + deterministic Simulator capture, local TTS + subtitle video assembly, and comment-driven community & App Store interest collection.
- **Public Chinese vocabulary (canonical for external copy)**:
  - Product name: **胖咪时钟** (mention `PangmiClock` only when guiding GitHub repo search).
  - Core concepts: **温度小人** (`Temperature Keeper`), **表盘** (`Dial`), **滑动表圈** (`Almanac Scrub` / `Rehaut`), **体感换装** (feels-like outfit), **二十四节气与农历** (`Solar Term` & Chinese lunisolar calendar).
  - Internal code/spec terms still follow [`../GLOSSARY.md`](../GLOSSARY.md).
- **Execution boundary**: Plan, don't do. This map ends at locked copy, storyboard, visual prototype, capture/assembly spec, and FAQ playbook. Finished PNG/MP4 asset production happens immediately after this map closes; final publishing on Xiaohongshu and Douyin is always manual by the user.
- **Locked product & launch guardrails**:
  - **Primary hook & device focus**: Wave 1 focuses strictly on turning an **idle iPad (iPadOS 18+)** into a living desk weather timepiece, highlighting 4 hero moments (idle iPad desk makeover, Temperature Keeper feels-like outfits + tap interaction, glass rain/snow + real astronomical day/night sky, outer-rehaut scrub for lunar calendar/Solar Terms + 1-year forecast/history).
  - **Distribution reality**: Publish in current open-source state (GitHub free self-build via Mac + Xcode + free Apple Account with 7-day renewal; iPadOS 18+ required). Do not block on App Store or TestFlight; collect App Store / TestFlight demand organically in comments.
  - **KPI priority**: Primary = mass-appeal reach, saves, and comments ("拯救吃灰 iPad"); secondary = GitHub Stars and developer feedback.
  - **Voice & format**: Authentic personal maker voice. Xiaohongshu leads with a 7–9 slide carousel (optional follow-up video cut); Douyin leads with a 30–45s `9:16` vertical video using **TTS / AI voiceover + rhythm subtitles + BGM/foley**.
  - **Hybrid footage**: Combine 3–5 short real desk iPad clips (user's iPadOS 18+ device) with crisp Simulator / `DialRenderer` weather-staged captures.
  - **Privacy & zero-violation rules**: Show public demo cities only (e.g., Shanghai, Beijing, Tokyo — never personal coordinates); zero external URLs, zero QR codes, and zero sponsor/tip codes in any post, image, or video frame.
- **Skills every session should consult**: `grilling`, `domain-modeling`, `research`, `prototype`, and `humanize`.
- **Execution-ready handoff**: [`../docs/launch/wave1-xhs-douyin.md`](../docs/launch/wave1-xhs-douyin.md). Reference prototype: [`../prototypes/059-social-launch/index.html?variant=B`](../prototypes/059-social-launch/index.html?variant=B).

## Decisions so far

<!-- the index: one line per closed ticket, enough to judge relevance, then zoom the link for the detail the ticket holds -->

- [Xiaohongshu and Douyin 2026 platform specs, open-source GitHub mention compliance, and AI voiceover disclosure rules](./tickets/055-xhs-douyin-specs-compliance-and-tts-rules-research.md): XHS uses `3:4` (`1080×1440`/`2160×2880`) clean scene-first covers, `<=20` char titles, and `4–6` native hashtags; Douyin/XHS `9:16` uses `1080×1920` H.264 30fps with foreground floor `y<=1330 px` and subtitles `y<=1490 px`; zero URLs/domains/QR/indirect CTAs (`看主页`/`私信`/`看置顶`) across OCR/ASR/comments—mention `胖咪时钟 (PangmiClock)` + `"免费开源"` factually only; Mandarin TTS requires proactive AI self-disclosure on both platforms (no reach penalty; undeclared AI gets throttled); export clean voiceover (`-14..-16 LUFS`) + CC0 foley without baked commercial music and layer `可商用` in-app BGM at `10–18%` on upload.
- [Local iPad capture, deterministic weather staging, TTS voiceover, and vertical video assembly toolchain audit](./tickets/056-local-capture-tts-and-video-toolchain-research.md): 7 `#if DEBUG` launch args (`-debugPlace` disables GPS overwrite) + `quarterHours: null` in `wx_<lat>_<lon>.json` deterministically stage all Keeper/glass/Solar Term scenes on `iPad Pro 13-inch (M5)` Simulator (`iOS 26.5`) and physical iPad; local `tts` CLI (Gemini TTS `.wav`) handles Mandarin narration; `ffmpeg 9.1_1` lacks `libass`/`libfreetype` so Chinese subtitles render as transparent RGBA PNGs via `rsvg-convert` + `ffmpeg overlay`, and `3:4` carousel slides export at `2160x2880` via headless Google Chrome with native `PingFang SC`/`Songti SC`.
- [Wave-1 story arc, dual-platform copy, Mandarin TTS narration script, and 30-45s Douyin storyboard](./tickets/057-wave1-story-copy-tts-script-and-douyin-storyboard.md): Locked compliant XHS title (`闲置iPad吃灰，我给它写了个桌面时钟`, 19 chars, 5 native tags), 7-slide `3:4` carousel script & ~230-char personal-maker body, Douyin 40 s 6-beat `9:16` storyboard with ~170-syllable Gemini TTS narration & `<=12`-char `PingFang SC` safe-zone subtitles (proactive AI disclosure, clean voiceover + CC0 foley without baked commercial BGM), and Shanghai/Beijing (`立春`) public demo anchors.
- [Real-iPad shot list, deterministic Simulator weather-staging matrix, and hybrid asset assembly contract](./tickets/058-shot-list-weather-staging-and-assembly-contract.md): Locked minimal user shoot (1 `3:4` desk photo + 4 `9:16` 5–10 s clips on plugged-in Shanghai `18°C` iPad), 9 deterministic Simulator/`DialPreview` scenes (`S1`–`S9`, `"quarterHours": null`), `#0B0D12` horological `9:16` showcase framing (`y: 260..1240` + `rsvg-convert` subtitles at `y: 1360..1470`), Gemini TTS lock (`gemini-3.8-flash-tts`, `Achird`, **plain Mandarin text only** to avoid spoken prompt prefixes, `-15 LUFS` + `-28 LUFS` foley), and gitignored `launch-output/wave1/` bundle layout.
- [Interactive HTML visual prototype for Xiaohongshu cover, carousel slides, and Douyin 9:16 safe-zone frame](./tickets/059-xhs-carousel-and-douyin-safezone-prototype.md): Selected **Variant B (温暖书桌手记 / Warm Desk Editorial)** (`prototypes/059-social-launch/index.html?variant=B`); locked `#F5F0E6` warm-paper editorial cards with `Songti SC` + `PingFang SC` & terracotta `#B86B35` accents, bright desk Cover with bottom frosted-paper band (`y: 1086..1378`, iPad framed in upper 70%), and warm dark `#1E1B18` Douyin `9:16` frame with frosted-paper subtitles verified unobstructed inside `y: 1352..1470` (`width 636px`).
- [Comment-section FAQ playbook, GitHub self-build onboarding bridge, and App Store demand capture](./tickets/060-comment-faq-github-bridge-and-launch-cadence.md): Locked zero-link bio, engagement-only pinned comment, natural on-demand `PangmiClock` repo reply, 8-item FAQ bank (iPadOS 18, no-Mac, free Debug build, 7-day re-sign, burn-in, iPhone/Watch, Open-Meteo privacy, 5 styles), App Store follow-up threshold (`>=30` explicit requests or `>=500` saves in 7 days), and Day 0 (`19:30–21:30` XHS carousel then Douyin video w/ proactive AI disclosure) + Day 3–5 XHS video cut cadence.
- [Reconcile Wave-1 launch playbook, asset production spec, and manual upload checklist handoff](./tickets/061-reconcile-wave1-launch-playbook-and-handoff.md): Consolidated all locked decisions (`055`–`060`) into [`docs/launch/wave1-xhs-douyin.md`](../docs/launch/wave1-xhs-douyin.md), aligned `058` framing onto Variant B (`#1E1B18` warm obsidian + frosted-paper subtitles + bright desk cover composition), verified zero compliance/privacy violations, and locked the 3-step post-map asset production & manual upload handoff.

## Not yet specified

<!-- Empty: all Wave-1 launch decisions are locked in docs/launch/wave1-xhs-douyin.md. Wave-2/3 follow-ups and potential App Store escalation (>=30 requests or >=500 saves in 7 days) belong to fresh maps after Wave-1 comment signals arrive. -->

## Out of scope

- Automated browser login, credential handling, or unattended auto-posting to Xiaohongshu or Douyin (user uploads manually to avoid platform anti-automation risk).
- Completing App Store submission or public TestFlight rollout before Wave-1 social launch.
- Backporting PangmiClock to iPadOS 17 or earlier.
- Placing external URLs, QR codes, WeChat/Alipay sponsor codes, or personal home location data inside any social post, carousel image, or video frame.
- Producing final rendered PNG/MP4 Wave-1 assets inside this planning map, or producing Wave-2 (Dial Companions / Living Hands) and Wave-3 (iPhone StandBy / Apple Watch) content.
