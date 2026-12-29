---
id: "055"
title: "Xiaohongshu and Douyin 2026 platform specs, open-source GitHub mention compliance, and AI voiceover disclosure rules"
parent: map-009
labels:
  - wayfinder:research
status: closed
assignee: research-agent
blocked_by: []
---

## Question

Investigate from official Xiaohongshu (小红书创作服务平台 / 社区规范) and Douyin (抖音创作者中心 / 社区自律公约 / AI内容标识规范) primary documentation and verified creator specifications the exact technical and compliance constraints for launching **胖咪时钟 (PangmiClock)** on both platforms:

1. **Image carousel and vertical video technical specs & UI safe zones**:
   - Xiaohongshu photo carousel: recommended aspect ratio (`3:4` vs `1:1` vs `9:16`), pixel dimensions, maximum image count, cover crop behavior in feed grid vs detail view, and text-overlay legibility limits.
   - Douyin (and XHS video) vertical `9:16` video: recommended resolution (`1080x1920`), frame rate (30 vs 60 fps), codec/bitrate, duration sweet spot for 30–45s tech/desk-setup videos, and exact UI overlay safe zones (top nav bar, right-side like/comment/save/share column, bottom author/caption/music bar) so subtitles and iPad framing are never occluded.
2. **Open-source / GitHub mention and anti-diversion (站外引流) compliance**:
   - What triggers traffic-diversion suppression or violation warnings on Xiaohongshu and Douyin when sharing a free open-source GitHub project (URLs, QR codes, "GitHub" string, "开源", "私信", "主页", pinned comment mentions, repo name `PangmiClock`)?
   - What are the verified safe conventions creators use on both platforms to let interested viewers find an open-source repo without triggering shadowbans or violation strikes?
3. **AI / TTS voiceover disclosure and BGM copyright rules**:
   - Under China's 2025–2026 AI-generated content labeling regulations and Douyin / Xiaohongshu creator rules, does a TTS / AI-synthesized Mandarin narration over real + screen-recorded footage require the platform's "AI生成/合成" self-disclosure tag? What is the exact policy impact?
   - Copyright-safe BGM handling on Douyin vs Xiaohongshu: baking royalty-free audio locally vs adding platform-library music during manual upload, and whether baked TTS + subtle ambient foley works cleanly with platform music.
4. **Title length, copy structure, and hashtag / search SEO rules**:
   - Exact title character limits, body length limits, recommended hashtag count, and current search-SEO rules on both platforms for "闲置iPad", "桌面时钟", and "独立开发" topics.

## Resolution

Verified against official Xiaohongshu creator/community policies (《交易导流违规管理细则》 effective 2026-09-18, 蒲公英导流规则 2025-10-13, 《用户服务协议》 §5.2 effective 2026-12-29, 薯管家 2026-02-12, `xhs.postNote` SDK), official Douyin policies (《社区自律公约》, 2025-12-04 & 2026-05-11 / 2026-08-31 AI self-declaration notices, 2026-02-13 enforcement notice, OpenAPI docs), CAC 《深度合成规定》 / 《人工智能生成合成内容标识办法》 (effective 2025-09-01) / GB 45438-2025, and 2026 real-device safe-zone measurements. Full findings and citations: [`009-xhs-douyin-launch-rules-and-specs.md`](../../research/009-xhs-douyin-launch-rules-and-specs.md).

### Key Verified Constraints & Decision Inputs

1. **Image carousel & `9:16` vertical video specs + unified safe zones**:
   - **Xiaohongshu carousel**: **`3:4` vertical** (`[Official]` recommended ratio; export `1080×1440` or `@2x` `2160×2880` / `1242×1656`), hard cap **1–18 images** (`[Official]`), recommended **5–7 slides** (still compatible with 7–9) with a clean, scene-based Slide 1 avoiding `"低劣大字报"` / multi-panel collage quality penalties (`[Official]`).
   - **Vertical `9:16` video (Douyin + XHS)**: **`1080×1920`** (or optional 2K `1440×2560` master via desktop web Creator Center), **MP4 H.264 (`yuv420p`, `bt709`), 30 fps, 2 s GOP (`-g 60`), CRF 15–18 / 10–15 Mbps, AAC 48 kHz 192 kbps**, **30–45 s** duration; upload a dedicated **`3:4` cover** on XHS (or keep cover subject inside `y: 240..1680`).
   - **Unified `1080×1920` UI safe zones** (`[Creator empirical]`): top danger `y: 0..240 px`; horizontal `20:9` crop margin `>= 96 px` left & right; right engagement column `x: 890..1080 px` from `y ≈ 820` down; lower-left Douyin badge/danmaku zone `x: 0..220 px` below `y = 1185`; foreground iPad/cards hard floor **`y <= 1330 px`**; subtitles (`>= 28 px`, width `<= 640 px`, opaque pill) above **`bottom >= 430 px`** (`y <= 1490 px`).
2. **Open-source / GitHub anti-diversion (站外引流) compliance**:
   - Strictly banned across title, body, images/OCR, subtitles, voiceover/ASR, bio, and comments (`[Official]`): full URLs, bare domains (`github.com/...`), QR codes, contact info/groups, third-party watermarks, and indirect CTAs (`"看我主页"`, `"主页链接"`, `"私信我"`, `"dd我"`, `"看我置顶"`, `"去官网搜"`).
   - Safe convention: present **`胖咪时钟 (PangmiClock)`** and `"免费开源"` factually as part of the personal build story; keep bio clean (`iOS 独立开发者｜胖咪时钟 PangmiClock 作者`); use the pinned comment for an in-platform engagement question; answer without URLs only when viewers ask (`"代码全开源，搜同名 PangmiClock 就能找到"`). Never delete-and-repost a throttled XHS note (switch to `仅自己可见` first).
3. **AI / TTS voiceover disclosure & BGM copyright**:
   - Under CAC 《深度合成规定》 Art. 17(1)(2) & 23(2), 《人工智能生成合成内容标识办法》 (effective 2025-09-01), and GB 45438-2025, Mandarin TTS voiceover **must be proactively declared**: Douyin `添加自主声明 → 内容由AI生成`; Xiaohongshu `高级选项 → 内容类型声明 → 笔记含AI合成内容` (`[Official]`). Proactive declaration does **not** restrict reach; undeclared AI audio risks explicit distribution throttling (`限制分发/传播`). (Human voiceover needs no AI badge.)
   - **BGM workflow**: Export MP4 with **baked narration (`-14 to -16 LUFS`) + subtle original/CC0 desk foley (`-26 to -30 LUFS`) and NO baked commercial music**, then optionally add a soft **`可商用`** in-app track at **10%–18%** volume (`原声` 100%) inside each platform during manual upload.
4. **Copy limits & Search SEO**:
   - **Xiaohongshu**: Title **`<= 20 chars`** `[Official]`, body **`<= 1,000 chars`** `[Official]` (sweet spot 150–400 chars, hook in first 2 lines), **4–6 native `#` hashtags** (`[Official]` 4–8).
   - **Douyin**: Web Creator Center **title `<= 30 chars` + body `<= 1,000 chars`** (OpenAPI hard cap `<= 1,000 chars` `[Official]`, feed collapses after ~20–35 chars), **3–5 tightly relevant hashtags**.
   - Align `"闲置iPad"`, `"桌面时钟"`, `"独立开发"`, and `"胖咪时钟"` across cover OCR, first 15 title chars, opening 2 body lines, first 10 s spoken ASR + subtitles, and native hashtags.
