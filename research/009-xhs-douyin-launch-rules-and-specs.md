# Research Report 009: Xiaohongshu & Douyin 2026 Platform Specs, Open-Source GitHub Compliance, AI Voiceover Disclosure, and Search SEO

- **Ticket**: `wayfinder/tickets/055-xhs-douyin-specs-compliance-and-tts-rules-research.md`
- **Parent map**: `map-009` (Xiaohongshu & Douyin Wave-1 Launch for 胖咪时钟 / PangmiClock)
- **Date**: 2026-12-29
- **Scope**: Authoritative 2025–2026 technical specifications, UI overlay safe zones, anti-diversion (`站外引流`) compliance for a free open-source GitHub repo (`PangmiClock`), CAC / GB 45438-2025 and platform AI/TTS disclosure rules, BGM copyright workflows, and title/copy/hashtag/SEO limits on **Xiaohongshu (小红书)** and **Douyin (抖音)**.
- **Primary sources**:
  - **Statutory / National Standard**: CAC et al. 《人工智能生成合成内容标识办法》 (国信办通字〔2025〕2号, effective 2025-09-01), SAMR/SAC mandatory standard **GB 45438-2025** (effective 2025-09-01), CAC 《互联网信息服务深度合成管理规定》 (Order No. 12, effective 2023-01-10), and 《中华人民共和国著作权法》 (2020 rev., effective 2021-06-01).
  - **Xiaohongshu (小红书)**: 《小红书用户服务协议》 (updated 2026-12-22, effective 2026-12-29), 《小红书社区公约2.0》 (2026-12-09), 《交易导流违规管理细则》 (effective 2026-09-18), 蒲公英帮助中心导流规范 (2025-10-13), 薯管家 AI 标识公告 (2026-02-12), 小红书电商学习中心规范 (`school.xiaohongshu.com`), and 小红书开放平台 / 小工具 `postNote` API docs (`miniapp.xiaohongshu.com`, `agora.xiaohongshu.com`).
  - **Douyin (抖音)**: 《抖音内容标识使用规范》 (revised 2026-05-11), 《抖音关于升级AI内容标识功能的公告》 (2025-09-01), 《抖音关于AI生成内容管理的答疑公告》 (2025-12-04), 《抖音关于加强AI生成内容管理的公告》 (2026-02-13), 《抖音关于落实〈标识办法〉一周年工作成效的公告》 (2026-08-31), 《抖音社区自律公约》, 抖音开放平台 `upload_video` / `create_video` OpenAPI docs (`partner.open-douyin.com`, `open.douyin.com`), and 巨量引擎 (`open.oceanengine.com`) / 巨量百应 rule center.
- **Provenance notation**:
  - **`[Official]`** — Directly verified in statutory text, national standard, official platform policy/agreement, or first-party API/creator documentation.
  - **`[Creator empirical]`** — Measured on real devices or documented in 2026 creator/engineering practice where platforms do not publish exact internal thresholds or pixel coordinates.

---

## Executive Summary & Decision Inputs

1. **Image carousel (Xiaohongshu)**: Lock every slide to **`3:4` vertical** (`[Official]` recommended cover & carousel ratio), exported at **`1080×1440` px** or **`1242×1656` px** (exact `3:4`; `1242×1660` is the common `0.748` Canva preset) `[Creator empirical]`. Hard API/app limit is **1–18 images** `[Official]`; official creator lessons recommend **4–6 cohesive slides** for product/tool showcases (for PangmiClock, 5–7 slides is ideal). Keep the cover photo **clean and scene-based** (desk + glowing iPad, minimal text) to avoid triggering XHS's `"低劣大字报"` / `"图片拼接过多"` quality penalties `[Official]`; put feature callouts on slides 2+.
2. **Vertical `9:16` video (Douyin + XHS)**: Master at **`1080×1920` (9:16)** — or optional native 2K `1440×2560` master uploaded via desktop web Creator Center to bypass mobile pre-compression `[Creator empirical]` — **MP4, H.264 (`yuv420p`, `bt709`), 30 fps, 2 s GOP (60 frames), high-bitrate master (CRF 15–18 / 8–15 Mbps), AAC 48 kHz 128–192 kbps**. Target **30–45 s** for Wave-1 desk-setup demos. For XHS video notes, **upload a dedicated `3:4` cover** (or verify hero title + iPad fit inside the centered `y: 240..1680` `3:4` crop window) so the 2-column discovery feed never clips the headline.
3. **Hard `1080×1920` UI safe-zone contract `[Creator empirical — 2026-12-11 real-device measurement]`**: Never shrink/letterbox a finished 9:16 video; render full-bleed background and place foreground iPad/cards/subtitles natively inside the 3-layer safe box:
   - **Top danger zone**: `y < 240 px` (top `12.5%` — status bar / Dynamic Island + platform nav/search bar).
   - **Right danger zone**: `x > 890 px` (right `17.6%` / `190 px` from `y ≈ 820` down — avatar/like/comment/bookmark/share column).
   - **Left/right `20:9` full-screen horizontal crop margin**: keep all foreground ≥ `96 px` (`8.9%`) from left and right edges (modern `19.5:9` / `20:9` screens aspect-fill crop `46–61 px` per side); below `y = 1185 px`, also avoid `x < 220 px` (`20.4%`) for Douyin's lower-left friend-like/danmaku overlay.
   - **Bottom hard floor**: Keep foreground iPad/UI cards at **`y ≤ 1330 px`** (`≥ 590 px` / `30.7%` above bottom). Place burned-in subtitles (width `≤ 640 px`, high-opacity pill, font `≥ 28 px`) above **`bottom ≥ 430 px`** (`y ≤ 1490 px`, clearing bottom `22.4%`: author handle, caption, AI label, music ticker, progress bar).
4. **Open-source / GitHub anti-diversion (`站外引流`) guardrails**: Both XHS (`《交易导流违规管理细则》`, effective 2026-09-18) and Douyin (`《抖音社区自律公约》`) apply anti-diversion rules to **all users** across **titles, body copy, images, video frames (OCR), subtitles, voiceover (ASR), bio, and comments** `[Official]`.
   - **Hard red lines `[Official]`**: Zero URLs (`https://github.com/...`), zero bare domains (`github.com/...`), zero QR codes, zero contact handles/WeChat/group names, and zero indirect CTAs (`"看我主页"`, `"主页链接"`, `"私信我"`, `"dd我"`, `"看我置顶"`, `"去官网下载"`).
   - **Safe Wave-1 convention `[Creator empirical]`**: Frame as a factual build story naming **`胖咪时钟 (PangmiClock)`** and `"免费开源"` without third-party download CTAs; show the app UI cleanly on the iPad without browser address bars or GitHub URL screenshots; keep bio link-free (`iOS 独立开发者｜胖咪时钟 PangmiClock 作者`); if viewers organically ask in comments, reply briefly and naturally without URLs (`"代码全开源，搜同名 PangmiClock 就能找到"`). Never delete-and-repost a throttled XHS note — set to `仅自己可见` first.
5. **AI / TTS voiceover disclosure is legally & policy-mandatory — and safe when declared `[Official]`**:
   - Under 《互联网信息服务深度合成管理规定》 Art. 17(1)(2) & Art. 23(2) + 《人工智能生成合成内容标识办法》 Art. 3 & Art. 10 (effective 2025-09-01) + GB 45438-2025, **TTS / AI-synthesized Mandarin narration over real + screen-recorded footage IS AI-synthesized content**.
   - **If using TTS**: You **must** toggle the platform's self-disclosure flag before posting:
     - **Douyin**: Level-1 publish screen → **`添加自主声明` → `内容由AI生成`** (`trust.douyin.com`, 2026-05-11 & 2026-08-31).
     - **Xiaohongshu**: Publish screen → **`设置 / 高级选项` → `内容类型声明` → 勾选 `笔记含AI合成内容`** (`agree.xiaohongshu.com` §5.2, 2026-12-29; 薯管家 2026-02-12).
   - **Traffic impact `[Official]`**: Douyin explicitly confirmed in writing (2025-12-04 Q&A Q4/Q5 & 2026-05-11 §2.3 Q2) that **proactively declaring AI does NOT throttle reach or penalize the account**; conversely, **both Douyin (2026-02-13) and Xiaohongshu (2026-02-12) explicitly throttle distribution (`限制分发/传播`) for undeclared AI content caught by platform detection** (and stamp `"疑似使用了AI生成技术，请谨慎甄别"` on Douyin).
   - **Zero-badge alternative**: Recording real human voiceover (with plain ASR subtitles) requires **no AI badge** and aligns with Douyin's stated preference for authentic human narration (`《社区自律公约》` §(三)(3)).
6. **BGM copyright workflow**: Never cross-post a video with platform-library music baked in, and never use untrusted `"免费无版权素材包"` compilations. **Recommended Wave-1 architecture**: Export the `MP4` with **clean voiceover (human or TTS) + subtle original/CC0 ambient desk foley** (`-24 to -30 LUFS`) and **no baked commercial music**; during manual upload on Douyin and XHS separately, optionally attach a soft in-app track tagged **`可商用`** at **10%–18% volume** while keeping `原声` at **100%**. (If a single self-contained audio master is required, bake only a documented CC0 / Non-PRO royalty-free track with retained license proof.)
7. **Copy, title & hashtag limits**:
   - **Xiaohongshu**: Title **≤ 20 chars** `[Official]`, body **≤ 1,000 chars** `[Official]` (sweet spot 150–400 chars with takeaway in first 2 lines), **4–6 native `#` hashtags** (`[Official]` range: `4–8`, must select via native topic picker).
   - **Douyin**: Web Creator Center **title ≤ 30 chars + body ≤ 1,000 chars** `[Creator empirical]` (OpenAPI `text` hard cap **≤ 1,000 chars** `[Official]`; some mobile clients allow up to ~2,200 chars, feed shows first ~20–35 chars before `展开`), **3–5 tightly relevant hashtags** `[Creator empirical]`.

---

## 1. Image Carousel & Vertical Video Technical Specs & UI Safe Zones

### 1.1 Xiaohongshu Photo Carousel Specifications

| Parameter | Official Rule / Limit | Recommended Wave-1 Spec | Provenance & Source |
|---|---|---|---|
| **Aspect ratio** | `3:4` vertical explicitly recommended ("占地面积最大，更容易被用户点击"); `1:1` and `4:3` also supported; all slides in a single note follow one uniform ratio. | **`3:4` vertical** for every slide (`1` cover + `4–6` inner slides). Avoid `9:16` stills in photo carousels (clipped to `3:4` in discovery feed). | `[Official]` `school.xiaohongshu.com/lesson/normal/af0fe7e97bb0433fac9da5d1df52b07f`, `7722204512f5438b9ba75b566f5757e5` |
| **Pixel dimensions** | Platform requires clear, non-defective imagery; no single mandatory pixel tuple published in public docs. | **`1080×1440` px** or **`1242×1656` px** (exact `3:4`; `1242×1660` px is the widely used `0.748` Canva/creator preset). Export PNG or high-quality sRGB JPEG (≥ 90%). | `[Creator empirical]` `canva.cn/sizes/little-red-book/`, `studio.yyj.moe/product/portrait-platform-adaptation` |
| **Image count** | **1–18 images** hard API/SDK limit (Live Photo `1–18` sets on client ≥ 9.43). Official product-note lesson recommends **4–6 images**. | **5–7 slides** for PangmiClock (Slide 1 clean hero desk shot; Slides 2–6 feature cards: celestial dial, weather ring, lunar/solar terms, dark/nightstand mode, open-source architecture/build story). | `[Official]` `miniapp.xiaohongshu.com/doc/DC604617`, `miniapp-sandbox.xiaohongshu.com/minitool/doc`, `agora.xiaohongshu.com/doc/android`, `school.xiaohongshu.com` |
| **Feed cover crop vs detail view** | 2-column Discovery / Search feed renders vertical cards at `3:4` aspect ratio. | Designing slides natively in `3:4` ensures **zero crop mismatch** between Discovery grid and detail swipe view. For `9:16` video notes, either upload a custom `3:4` cover or keep cover headline + iPad inside `y: 240..1680` (`1080×1440` center window). | `[Official]` (`3:4` feed card) + `[Creator empirical]` (`y: 240..1680` crop window, `studio.yyj.moe`) |
| **Text-overlay & visual quality limits** | Platform explicitly flags **"低劣大字报"** (low-info giant-text clickbait covers), **"图片拼接过多"** (over-collaged cluttered covers), and **"音画异常"** (blurry/defective rendering). Official lesson recommends **no cluttered text overlay on cover** and **no white-background cutouts**; place benefit callouts on slides 2+. | Keep Slide 1 clean (warm real-desk photo of iPad displaying PangmiClock, optional short 4–8 char subtle top-left/bottom badge at most). On Slides 2–6, keep text legible (`≥ 28 px` body, `≥ 22 px` labels on 1080-wide canvas), max 2–3 points per slide, high contrast. | `[Official]` `school.xiaohongshu.com/rule/detail/10105`, `school.xiaohongshu.com/lesson/normal/af0fe7e97bb0433fac9da5d1df52b07f`; `[Creator empirical]` (`≥ 28 px` floor, `studio.yyj.moe`) |

### 1.2 Vertical `9:16` Video Technical Specifications (Douyin & Xiaohongshu)

| Parameter | Douyin (`[Official]` / `[Creator empirical]`) | Xiaohongshu (`[Official]` / `[Creator empirical]`) | PangmiClock Wave-1 Master Target |
|---|---|---|---|
| **Aspect ratio & resolution** | `[Official]` OpenAPI recommends ≥ 720p vertical (note: OpenAPI doc contains a known typo reading "16:9 竖版" while returning `720×1280`; Android SDK enforces short side `< 2160`, long side `< 4096`). Ocean Engine vertical video spec: `9:16`, `720×1280` to `1440×2560`. | `[Creator empirical]` `9:16` `1080×1920` standard (4K accepted, re-encoded to 1080p); `3:4` (`1080×1440`) also supported for video notes. | **`1080×1920` (`9:16`)** baseline; optional **2K `1440×2560`** master uploaded via desktop web Creator Center to reduce mobile re-compression artifacts `[Creator empirical]`. |
| **Container & video codec** | `[Official]` MP4 / WebM (Android SDK: MP4 `YUV420P`/`YUVJ420P`). | `[Creator empirical]` MP4 / MOV, H.264 (`yuv420p`). | **MP4 (`.mp4`), H.264 (`libx264` / VideoToolbox High Profile), `yuv420p`, explicit `bt709` color metadata** (`color_space`, `color_transfer`, `color_primaries`). |
| **Frame rate** | `[Creator empirical]` 30 fps or 60 fps supported; platform re-encodes uploads. | `[Creator empirical]` 24 / 30 / 60 fps supported. | **30 fps** default (maximizes per-frame bits after platform transcoding and keeps iPad dial text razor-sharp; use 60 fps only if showcasing fast 60 Hz interactive gestures). |
| **Bitrate & GOP** | `[Creator empirical]` Platform re-encodes high-bitrate uploads (commonly ~3–6 Mbps delivered); uploading too low or with lossy intermediate frames causes banding/blur. | `[Creator empirical]` Same secondary transcode behavior; web upload preserves higher fidelity than mobile App upload. | **CRF 15–18** (or **10–15 Mbps VBR** @ 1080p30; 18–25 Mbps @ 2K30), **2 s GOP (`-g 60` @ 30 fps)**, `+faststart` moov atom, lossless PNG intermediate frames if composited `[Creator empirical]`. |
| **Audio** | `[Creator empirical]` AAC stereo, 44.1 / 48 kHz. | `[Creator empirical]` AAC stereo, 44.1 / 48 kHz. | **AAC-LC, 48 kHz, 192 kbps stereo**, voiceover normalized around **`-14 to -16 LUFS`**, true peak `≤ -1.0 dBTP`. |
| **Max file size & duration** | `[Official]` OpenAPI: ≤ 15 min, ≤ 4 GB (chunked > 128–300 MB). `[Creator empirical]` Web/PC Creator Center: up to 15–30 min depending on account tier; Android SDK ≤ 60 min. | `[Creator empirical]` Ordinary accounts commonly ≤ 5 min (≤ 500 MB–10 GB web); video-channel accounts up to 15 min. | **30–45 s** Wave-1 sweet spot (~40–80 MB @ 1080p master) — optimal completion rate on both Douyin and XHS `[Creator empirical]`. |
| **Watermarks & third-party logos** | `[Official]` OpenAPI & `《社区自律公约》` explicitly warn that third-party platform logos/watermarks trigger demotion, takedown, or bans. | `[Official]` `《交易导流违规管理细则》` & quality rules penalize third-party watermarks. | **Export completely clean, zero-watermark masters**; never cross-post a saved Douyin file to XHS or vice versa. |

### 1.3 Exact `1080×1920` UI Overlay Safe Zones (Douyin & Xiaohongshu)

Neither Douyin nor Xiaohongshu publishes a public fixed-pixel JSON specification for mobile chrome because overlays vary by device aspect ratio (`19.5:9` iPhone vs `20:9` Android) and account/viewer state. CapCut/剪映 exposes an in-app safe-zone guide, and **`[Creator empirical]`** real-device measurements (2026-12-11, `studio.yyj.moe/product/portrait-platform-adaptation`) establish a conservative **3-layer unified safe-zone contract** that avoids occlusion on both Douyin (viewer + author states) and Xiaohongshu across `19.5:9` and `20:9` screens:

```text
y = 0      ┌──────────────────────────────────────────────────┐
           │ TOP DANGER ZONE: status bar / Dynamic Island     │  top 0..240 px (12.5%)
           │ + top nav (<, 🔍, 推荐/关注 tabs)                 │
y = 240    ├──┬────────────────────────────────────────────┬──┤
           │  │        UPPER HERO ZONE (symmetric)         │  │  x: 96..984 px (w = 888 px)
           │96│  Hero iPad / title card; DO NOT cross y=820│96│  8.9% L/R clears 20:9 crop
y = 820    ├──┴───────┬──────────────────────────┬─────────┴──┤
           │          │ LOWER-MID AVOIDANCE ZONE │ RIGHT UI   │  x: 190..890 px (w = 700 px)
           │   190    │  Centered; clears right  │  190 px    │  Right 17.6%: avatar, like,
           │          │  engagement icon stack   │  (17.6%)   │  comment, save, share, disc
y = 1185   ├──────────┴──┬────────────────────┬──┴────────────┤
           │  LEFT UI    │  LOWER-SAFE ZONE   │   RIGHT UI    │  x: 220..860 px (w = 640 px)
           │ 220 px      │ Dual-side cleared  │   190 px      │  Clears Douyin author-mode
           │ (20.4%)     │                    │               │  friend-like + danmaku UI
y = 1330   ├─────────────┴────────────────────┴───────────────┤  ← HARD FLOOR for iPad / cards
           │     SUBTITLE ZONE (CaptionBar, y: 1330..1490)    │  width ≤ 640 px, bottom ≥ 430 px
y = 1490   ├──────────────────────────────────────────────────┤
           │ BOTTOM DANGER ZONE: author handle, 2-line caption│  bottom 430 px (22.4%)
           │ AI disclosure badge (bottom-left), BGM, scrubber │
y = 1920   └──────────────────────────────────────────────────┘
```

| Zone | Pixel Coordinates (`1080×1920`) | Percentage of Frame | Occluded By / Framing Rule |
|---|---|---|---|
| **Top chrome (avoid)** | `y: 0..240` | Top `12.5%` | iOS status bar / Dynamic Island (`0–120 px`) + Douyin/XHS top tabs & search bar (`168–230 px`). |
| **Horizontal `20:9` crop margin (avoid)** | `x: 0..96` and `x: 984..1080` | `8.9%` each side | `19.5:9` / `20:9` full-screen aspect-fill crops `46–61 px` (`4.3%–5.6%`) per side; `96 px` gives clean breathing room. |
| **Upper hero safe zone** | `x: 96..984`, `y: 240..820` | `w: 82.2%`, `y: 12.5%..42.7%` | Primary placement for **iPad on desk stand** (landscape iPad fills `888 px` width cleanly) and chapter/hook badges. |
| **Right engagement column (avoid)** | `x: 890..1080`, `y: 820..1920` | Right `17.6%` (`190 px`) | Creator avatar, like, comment, bookmark/collect, share buttons, and spinning audio disc. |
| **Lower-mid safe zone** | `x: 190..890`, `y: 820..1185` | `w: 64.8%`, `y: 42.7%..61.7%` | Secondary UI callouts, zoomed-in dial details, or bottom half of upright iPad framing. |
| **Lower-left overlay (avoid)** | `x: 0..220`, `y: 1185..1920` | Left `20.4%` (`220 px`) | Douyin lower-left friend-like avatars, danmaku toggle, and **bottom-left AI disclosure badge** (`trust.douyin.com/article/7151778480801102` §1.1). |
| **Subtitle band** | `x: 220..860`, `y: 1330..1490` | `w: 59.3%`, `bottom: 22.4%..30.7%` | Burned-in Mandarin subtitles (`≥ 28 px`, max 2 lines, high-opacity dark/light pill so desk details never bleed through). |
| **Bottom chrome (avoid)** | `y: 1490..1920` | Bottom `22.4%` (`430 px`) | Author `@handle`, 2–3 lines of caption + `#hashtags`, AI self-disclosure pill, scrolling BGM bar, playback scrubber. |
| **XHS `3:4` feed cover window** | `x: 0..1080`, `y: 240..1680` | Center `75%` height (`1080×1440`) | Portion of a `9:16` video shown in XHS's 2-column discovery feed when no custom `3:4` cover is uploaded. |

**Anti-Shrink rule (`[Creator empirical]`)**: Never scale down a finished `9:16` video with black/blurred pillarboxes to "fit" the safe zone; compose the real desk background full-bleed (`0..1080 × 0..1920`) and position the iPad, callout cards, and captions natively inside the safe coordinates above.

---

## 2. Open-Source / GitHub Mention & Anti-Diversion (`站外引流`) Compliance

### 2.1 Verified Official Platform Rules

- **Xiaohongshu (`[Official]`)**:
  - **《交易导流违规管理细则》** (revised 2026-09-11, **effective 2026-09-18**, `school.xiaohongshu.com/rule/detail/17/119931` & `119945`):
    - **Scope (§2)**: Applies to **all users** (`商家、买手和其他用户`), not only commercial stores.
    - **Scanned surfaces (§3.1)**: Profile (nickname, avatar, bio/signature, XHS ID, pinned notes, collections, album names), notes (title, body, images, video frames, comments), group chats, DMs, and livestreams.
    - **Explicitly banned behaviors (§3.2)**:
      1. Posting private contact info or third-party service info;
      2. **Inducing users to visit third-party websites or apps even for browsing/consultation** (`"诱导用户至第三方网站或客户端进行非平台经营场景的浏览与咨询的行为"`);
      3. Posting or inducing users to view/exchange third-party links, passcodes, screenshots, watermarks, QR codes, or mini-programs — **including obfuscated/deformed variants** (`直接、变形或植入`);
      4. Coordinated multi-account comment/collection jumping to divert users off-platform;
      5. Any other explicit or implicit off-platform diversion.
    - **Penalties (§5)**: Warning, note/account traffic throttling (`限流`), takedown or self-only visibility, **7-day ban** (posting/commenting/DM/group) on 1st offense, **14-day ban** on 2nd offense, permanent capability revocation / profile reset / account ban on 3rd+ offense.
  - **蒲公英平台导流规则** (effective 2025-10-13, `pgy.xiaohongshu.com/help/detail?id=d2027d1aa0ed8b75e76da4c2ca762e2d` & `6495c527d1eedeeb48fb18b1f875650e`):
    - Explicitly names banned **indirect CTA phrases** across images, video, body, tags, and topics: **`"看我主页"`、`"dd我"`、`"看我置顶"`**; also prohibits third-party app download guides or showing unauthorized third-party platform names/logos/event pages for promotion (natural traffic throttling).
- **Douyin (`[Official]`)**:
  - **《抖音社区自律公约》** (`lf3-cdn-tos.draftstatic.com/.../40db1b96-0eb0-4754-a052-16e8325af350.html`):
    - Section 一(一) `"不利于平台良好生态"` explicitly prohibits unauthorized commercial ads, **diversion content (`导流内容`)**, spam, and videos containing contact info, QR codes, links, or giveaway addresses. Section 二 authorizes deletion/hiding across **video, audio, images, comments, and text**, plus account suspension.
  - **Douyin OpenAPI & Commerce rules** (`open.douyin.com` upload/create docs; `buyin.jinritemai.com/rulecenter/5268`):
    - Anti-diversion enforcement explicitly inspects **spoken audio (`口播`), video frames, subtitles, titles, and comments**; bans URLs, QR codes, third-party platform watermarks/logos, and obfuscated phrases such as **`"私信我"`、`"V我"`、`"加我"`、`"看个性签名"`、`"主页有..."`**.

### 2.2 Risk Matrix for Sharing `PangmiClock` (Free Open-Source GitHub Project)

| Element / Action | Xiaohongshu Risk | Douyin Risk | Status & Reason |
|---|---|---|---|
| Full URL (`https://github.com/.../PangmiClock`) or bare domain (`github.com/...`) in title, body, image, video, bio, or comment | **Critical (Violation / 0-reach throttle)** | **Critical (Throttle / Takedown)** | `[Official]` Explicit third-party URL/link ban across all surfaces. |
| QR code (even pointing to free GitHub repo) in slides or video end-card | **Critical** | **Critical** | `[Official]` Automated OCR immediately flags any QR code as off-platform diversion. |
| `"私信我"` / `"看我主页"` / `"看置顶"` / `"主页链接"` / `"dd我"` / `"去官网搜"` | **Critical** | **High–Critical** | `[Official]` Explicitly enumerated as banned indirect diversion scripts in XHS Pugongying & Douyin Buyin rules. |
| Browser screenshot showing `github.com/...` address bar or GitHub mobile QR/download screen | **High** | **High** | `[Official]` + `[Creator empirical]` OCR reads domain strings & third-party platform UI/logos from frames. |
| Author pinned comment saying `"开源地址在 GitHub 搜 PangmiClock"` | **Medium–High** | **Medium** | `[Creator empirical]` Author pinned comments are heavily scanned on XHS; combining a third-party platform name (`GitHub`) with an imperative search/download CTA triggers automated diversion heuristics. |
| Writing `"GitHub"` in title/cover (`"GitHub 开源免费时钟"`) | **Medium** | **Low–Medium** | `[Creator empirical]` On XHS, naming an external platform in the title/cover can trigger silent search/feed demotion under `"第三方网站浏览引导"`; `"免费开源"` is safer in headlines. |
| Naming **`胖咪时钟 (PangmiClock)`** + **`免费开源`** / **`开源小工具`** / **`自己写的 iPad 桌面时钟`** | **Low (Safe)** | **Low (Safe)** | `[Creator empirical]` Factual self-built product/project description with zero external link or diversion CTA. |
| Replying organically when a commenter asks `"哪里找/怎么用？"` with a short, link-free factual answer (`"代码全开源，搜同名 PangmiClock 就能看到"`) | **Low** | **Low** | `[Creator empirical]` Avoid URLs, avoid `"私信"`, and do not paste identical boilerplate replies rapidly across dozens of comments (triggers anti-spam/diversion heuristics). |

### 2.3 Actionable Safe-Sharing Playbook for PangmiClock Wave-1

1. **Zero-link, zero-CTA content hygiene**: Keep title, cover, carousel slides, video frames, burned-in subtitles, voiceover script, and pinned comment **100% free of URLs, bare domains, QR codes, contact handles, group names, and `"主页/私信/置顶/去XX下载"` phrasing**.
2. **Make the repo name discoverable passively**: Display **`胖咪时钟 · PangmiClock`** cleanly in the app showcase / subtle intro caption and body text as the app's real name, alongside `"免费开源"` and `"独立开发"`. Tech-savvy viewers who want the repo immediately know to search `PangmiClock` without being told to leave the app.
3. **Clean profile bio**: Use a descriptive, link-free bio (e.g., `iOS/iPadOS 独立开发者｜胖咪时钟 PangmiClock 作者｜记录桌面效率小工具`). Do not stuff URLs, WeChat IDs, or email addresses into the bio or background banner.
4. **Comment-section discipline**:
   - Use the pinned comment for an **in-platform engagement question** (e.g., `"你抽屉里那台吃灰 iPad 是哪一代？最想在表盘上加什么功能？"`), **not** a download/GitHub pointer.
   - Only mention the repo name when replying naturally to viewers who ask, varying wording slightly and never dropping raw URLs.
5. **Throttling recovery rule (`[Creator empirical]`)**: If a Xiaohongshu note receives suspiciously low initial exposure (e.g., `< 100` views after several hours), **do not delete and immediately re-upload** (frequent deletions hurt account health). Switch the note to **`仅自己可见`** (private), audit OCR/copy for accidental trigger words, re-edit the cover/hook, and publish a fresh revision.

---

## 3. AI / TTS Voiceover Disclosure & BGM Copyright Rules

### 3.1 China Statutory Framework: CAC 《标识办法》 & GB 45438-2025

| Instrument | Effective Date | Key Clauses Governing TTS / AI Voiceover |
|---|---|---|
| **《互联网信息服务深度合成管理规定》** (CAC/MIIT/MPS Order No. 12) | 2023-01-10 | **Art. 23(2)**: Explicitly classifies **`文本转语音、语音转换、语音属性编辑`** (TTS & voice synthesis) as deep synthesis technology. **Art. 17(1)(2)**: Requires prominent labeling for **`合成人声、仿声等语音生成`** that may cause public confusion/misidentification. **Art. 18**: Prohibits deleting, tampering with, or concealing deep-synthesis labels. |
| **《人工智能生成合成内容标识办法》** (国信办通字〔2025〕2号) | **2025-09-01** | **Art. 3**: Covers AI-generated/synthesized text, images, **audio**, video, and virtual scenes; defines **explicit labels** (visible/audible) and **implicit labels** (file metadata / digital watermarks). **Art. 6**: Requires content platforms (Douyin, XHS) to (i) read metadata implicit labels → display `"属于生成合成内容"`, (ii) honor user self-declaration → display `"可能为生成合成内容"`, and (iii) run detection on undeclared uploads → display `"疑似生成合成内容"`. **Art. 9**: Allows tools to export files without baked-in explicit watermarks/prompts if user-agreement obligations are logged (≥ 6 months). **Art. 10(1)**: **Directly obligates publishing users** to proactively declare and use the platform's labeling tool (`"应当主动声明并使用服务提供者提供的标识功能进行标识"`). **Art. 10(2)**: Forbids maliciously stripping, tampering with, forging, or hiding AI metadata/labels. |
| **GB 45438-2025** 《网络安全技术 人工智能生成合成内容标识方法》 (Mandatory National Standard) | **2025-09-01** | **§5.3 (Audio explicit labels)**: Specifies spoken prompt containing (`"人工智能"` or `"AI"`) + (`"生成"` and/or `"合成"`) at normal Mandarin pace (120–160 chars/min), or Morse-code `"AI"` rhythm (`"短长 短短"`), at start/middle/end of synthesized audio — applies to AI generation service providers when exporting labeled audio. **§5.4 (Video explicit labels)**: Start-frame corner text ≥ `5%` of shortest edge, ≥ `2 s` duration for AI-generated video. **§6 (Implicit metadata)**: Standardizes `AIGC` file-header metadata fields (`Label`, `ContentProducer`, `ProduceID`, `ContentPropagator`, `PropagateID`). |

**Bottom line for PangmiClock**: Adding **TTS / AI-synthesized Mandarin narration** over real desk footage + iPad screen recordings **legally constitutes publishing AI-synthesized content under Art. 3 & Art. 10 of 《标识办法》 and Art. 17(1)(2) / 23(2) of 《深度合成规定》**. Because Wave-1 videos will export clean TTS narration without a spoken `"本音频由人工智能合成"` prefix (Art. 9 / local TTS), the publishing creator **must** fulfill Art. 10 by enabling each platform's AI self-disclosure toggle. Conversely, **real human voiceover** (even with automated speech-to-text captions, cuts, color grading, or templates) is **not** AI-generated/synthesized content and requires no AI badge `[Official]` (`95152.douyin.com/article/15741764841795469` Q2; `noobclaw.com` 10-stage clause mapping).

### 3.2 Platform-Specific AI Disclosure Rules & Distribution Impact

| Dimension | Douyin (`[Official]`) | Xiaohongshu (`[Official]`) |
|---|---|---|
| **Governing docs** | 《抖音内容标识使用规范》 (2026-05-11), 《关于升级AI内容标识功能的公告》 (2025-09-01), 《答疑公告》 (2025-12-04), 《加强AI生成内容管理的公告》 (2026-02-13), 《一周年成效公告》 (2026-08-31), 《抖音用户服务协议》 §4.5 (2026-02-20). | 《小红书用户服务协议》 **§5.2 人工智能内容** (updated 2026-12-22, effective 2026-12-29), 《小红书社区公约2.0》 (2026-12-09), 薯管家公告 (2026-02-12). |
| **Mandatory trigger** | Any video, image, text, or **audio** created with platform AI effects or third-party AIGC tools (explicitly includes audio synthesis). | Any AI-generated/synthesized text, image, **audio**, or video; Community Convention 2.0 also recommends disclosing AI-assisted text/media. |
| **Where to toggle at publish** | **Level-1 publish screen → `添加自主声明` → `内容由AI生成`** (promoted from `高级设置 → 发文助手自主声明` in 2026 product upgrade). Badge renders at **bottom-left** of video. | Publish screen → **`设置 / 高级选项` → `内容类型声明` → 勾选 `笔记含AI合成内容`**. Badge renders beside publish time / IP. |
| **Traffic impact when PROACTIVELY declared** | **No traffic restriction and no account penalty**: `"若用户自主声明或视频包含AI数字水印（前端显示为‘作品含AI生成内容’），不影响分发"` and `"不会因此限制分发或处罚账号"` (2025-12-04 Q&A Q4 & Q5; 2026-05-11 §2.3 Q2). | Community Convention 2.0 & 2026-02-12 notice explicitly state declaring AI `"不仅不会减损作品价值，反而能让交流更透明"`. No official penalty for honest declaration. |
| **Traffic impact when UNDECLARED & detected** | Platform adds **`"疑似使用了AI生成技术，请谨慎甄别"`** and **explicitly restricts distribution** (`"可能影响分发"`, 2025-12-04 Q4; `"对于未主动声明的AI视频内容，平台将限制传播"`, 2026-02-13). Repeated omission triggers account sanctions (§2.2). | Platform forcibly adds **`"笔记含AI生成内容"`** and **explicitly restricts distribution** (`"此类未主动标识的AI生成合成内容，平台将限制分发"`, 2026-02-12). §5.2 authorizes restriction or account ban for evasion/tampering. |
| **Metadata stripping** | Strictly prohibited; platform reads and appends propagation metadata (`AIGC` implicit label) and added a dedicated `"未进行AI标识"` user-report category in 2026. | Strictly prohibited under §5.2 (`不得恶意删除、篡改、伪造、隐匿此类AI标识`). |

**Decision input for PangmiClock Wave-1**:
- **If using TTS narration**: **Always check the AI self-disclosure toggle on both Douyin and Xiaohongshu** — honest self-disclosure carries zero official traffic penalty, whereas omitting it risks automated TTS voice-model detection, forced `"疑似AI"` badging, and explicit reach throttling.
- **If maximum organic trust & zero badge clutter is desired**: Record the creator's **own natural Mandarin voiceover** (30–45 s is only ~100–150 Chinese characters — 2 minutes to record on an iPhone/Mac mic). Real human narration needs **no AI badge** and avoids any viewer skepticism.

### 3.3 BGM Copyright Rules & Audio Mixing Strategy

- **Statutory basis (`[Official]`)**: Under 《中华人民共和国著作权法》 (2020 rev.) **Art. 10** (reproduction & information-network dissemination rights of musical works), **Art. 44** (sound recording producers' rights), and **Art. 52–53** (civil/administrative liability), unlicensed BGM in short videos is actionable regardless of clip length (even 5–10 s clips are caught by audio fingerprinting) or attribution in captions.
- **Platform in-app music library boundaries (`[Official]` / `[Verified practice]`)**:
  - Tracks in Douyin's and Xiaohongshu's built-in libraries are licensed **solely for playback inside that specific platform**. Exporting a video with Douyin library music and uploading it to Xiaohongshu (or vice versa) violates license scope and can trigger **automatic audio muting (`消音`)** or takedown.
  - Standard popular tracks in platform libraries cover **personal non-commercial organic posts only**. Any post with **paid promotion (DOU+ / 薯条), commercial brand partnerships (星图 / 蒲公英), shopping cart / product links, or commercial app monetization** requires tracks explicitly tagged **`可商用`** (Commercial Music Library) or independent commercial licensing.
  - Random `"无版权纯音乐网盘合集"` packs are high-risk: many are unauthorized scrapes whose underlying recordings are fingerprint-registered (`[Creator empirical]`).
- **Recommended Wave-1 audio architecture for PangmiClock**:
  1. **Primary recommendation — Clean Baked Voice + Subtle Foley, Optional In-App `"可商用"` BGM**:
     - Export the `MP4` with **baked voiceover (human or TTS, `-14 to -16 LUFS`) + subtle original/CC0 ambient desk foley** (e.g., quiet iPad stand click, subtle room tone at `-26 to -30 LUFS`), and **NO music baked into the file**.
     - During manual upload on Douyin and Xiaohongshu separately, optionally pick a quiet ambient/lo-fi track labeled **`可商用`** inside each app's uploader, keeping **`原声` (original audio) at 100%** and **`配乐` (platform music) at 10%–18%**.
     - *Why this works cleanly*: Both Douyin and XHS natively preserve baked narration/foley while mixing in-app music via separate volume sliders; zero cross-platform copyright risk; safe even if a Wave-1 post is later boosted or mentions paid App Store features; zero risk of audio-fingerprint false muting.
  2. **Alternative — Self-Contained Cross-Platform Royalty-Free Master**:
     - If identical beat-synced music across both platforms is required, bake **only a verified CC0 / public-domain / documented Non-PRO commercial-licensed track** (save the license receipt/URL in the project assets folder), sidechain-ducked `-22 to -26 dB` beneath the voiceover.

---

## 4. Title Length, Copy Structure, Hashtags & Search SEO Rules

### 4.1 Hard Limits & Structural Comparison

| Field | Xiaohongshu | Douyin |
|---|---|---|
| **Title limit** | **≤ 20 characters** (`[Official]` hard error cap in `xhs.postNote` & `school.xiaohongshu.com`). Put core search keyword in **first 12–15 chars**. | **Web Creator Center: ≤ 30 characters** (`[Creator empirical]`, verified Nov 2026); feed collapses captions to **~1–2 lines (~20–35 chars)** before `展开`. |
| **Body / description limit** | **≤ 1,000 characters** (`[Official]` hard cap in `xhs.postNote`). Official creator lesson advises keeping concise product notes crisp (front-load core takeaway in first 2 lines; **150–400 chars** sweet spot for scannable tech notes). | **OpenAPI `text` (title + tags + `@`): ≤ 1,000 characters** (`[Official]` `partner.open-douyin.com` `create_video`). Web Creator Center body validates **≤ 1,000 chars** (`[Creator empirical]`; some newer mobile clients allow up to ~2,200 chars total). |
| **Hashtag (`#话题`) count** | **`[Official]` recommendation: 4–8 hashtags** (`school.xiaohongshu.com`). **`[Creator empirical]` sweet spot: 4–6 tightly relevant tags**; **must bind via native `#` topic selector** (pasting plain text `#tag` without selecting the native pill weakens topic indexing). | **`[Creator empirical]` sweet spot: 3–5 tightly relevant hashtags** (standard upload UI soft/hard caps around 5 topic tags). `[Official]` OpenAPI warns irrelevant or diversionary hashtags hurt distribution. |
| **Copy tone & banned language** | `[Official]` Community Convention 2.0 penalizes **clickbait/exaggerated titles (`夸张、猎奇`)**, fake personas, and undeclared commercial pitches; Advertising Law flags absolute superlatives (`最`、`第一`、`顶级`). Authentic first-person experience wins. | `[Official]` `《社区自律公约》` §(三)(4) discourages typos and pinyin initialisms (`避免出现错别字、拼音首字母缩写`); §(二)(5) discourages `"点赞/关注/评论"` engagement-baiting (`诱导他人关注点赞或评论`). |

### 4.2 2026 Search SEO Rules for `"闲置iPad"` / `"桌面时钟"` / `"独立开发"`

Both Xiaohongshu and Douyin now run **multimodal semantic search indexing** (`[Creator empirical]`): they extract and cross-check keywords across **4–5 synchronized signals**:

1. **Cover / first-frame OCR** (short legible keyword on carousel Slide 1 or video cover)
2. **Title** (exact natural query phrase — e.g., `"把吃灰的闲置iPad，做成了开源桌面时钟"` = 18 chars, fits XHS ≤ 20 & Douyin ≤ 30!)
3. **Body opening (first 2 lines / ≤ 100 chars)** — state the problem, what you built (`胖咪时钟 PangmiClock`), and 3 concrete highlights (`24h 天文/太阳轨迹表盘`、`实时天气弧`、`农历与二十四节气`、`免费开源无广告`)
4. **Spoken audio (ASR) + burned-in video subtitles** — say `"闲置 iPad"`、`"桌面时钟"`、`"独立开发"`、`"胖咪时钟"` naturally in the opening 10 seconds so Douyin's ASR & `"小蓝词"` search engine and XHS's video search index the exact phrases
5. **Native `#话题` tags** — structure in a 3-tier pyramid (high-volume scenario + mid-volume category + niche identity), **never** stuffing unrelated trending tags:
   - **Xiaohongshu recommended 5–6 tags**: `#闲置iPad` `#桌面时钟` `#桌搭` `#独立开发` `#开源项目` `#iPad神仙软件` (verify live tag volume in XHS native `#` picker at upload)
   - **Douyin recommended 4–5 tags**: `#闲置iPad` `#桌面时钟` `#桌搭` `#独立开发` `#iPad改造`

**Official XHS title formula** (`school.xiaohongshu.com/lesson/normal/af0fe7e97bb0433fac9da5d1df52b07f`): **`「痛点」+「核心卖点」= 标题`**, e.g.:
- XHS Carousel (18 chars): `闲置iPad别吃灰！我写了个开源桌面时钟`
- XHS Video / Douyin (19 chars): `吃灰iPad秒变桌面时钟，免费开源不花钱`

---

## 5. Primary Sources & Citations

| # | Source / Document | Authority | Date / Status | URL |
|---|---|---|---|---|
| 1 | 《人工智能生成合成内容标识办法》 (国信办通字〔2025〕2号) | CAC, MIIT, MPS, NRTA | Issued 2025-03-14; effective 2025-09-01 | https://www.cac.gov.cn/2025-03/14/c_1743654684782215.htm |
| 2 | GB 45438-2025 《网络安全技术 人工智能生成合成内容标识方法》 | SAMR / SAC (Mandatory GB) | Issued 2025-02-28; effective 2025-09-01 | https://openstd.samr.gov.cn/bzgk/std/newGbInfo?hcno=F32EA2A561F1886CD8D606513512D547 |
| 3 | GB 45438-2025 Full Standard PDF (Customs Mirror) | CAC / SAC | Current | http://kjs.customs.gov.cn/kjs/fileDir/resource/cms/article/2596230/6906637/2025122418290565612.pdf |
| 4 | 《互联网信息服务深度合成管理规定》 (令第12号) | CAC, MIIT, MPS | Effective 2023-01-10 | https://www.cac.gov.cn/2022-12/11/c_1672221949354811.htm |
| 5 | 《小红书用户服务协议》 (§5.2 人工智能内容) | Xiaohongshu Official | Updated 2026-12-22; effective 2026-12-29 | https://agree.xiaohongshu.com/h5/terms/ZXXY20220331001/-1 |
| 6 | 《小红书社区公约2.0》 | Xiaohongshu Official (Pugongying Help) | 2026-12-09 | https://pgy.xiaohongshu.com/help/detail?id=1eda0a065dd894063c2e029a49e8f6a1&userType=4 |
| 7 | 《关于修订〈交易导流违规管理细则〉的公示通知》 | Xiaohongshu Rule Center | Announced 2026-09-11; effective 2026-09-18 | https://school.xiaohongshu.com/rule/detail/17/119931 |
| 8 | 《交易导流违规管理细则》 (§3.2, §5) | Xiaohongshu Rule Center | Effective 2026-09-18 | https://school.xiaohongshu.com/rule/detail/119945?jumpFrom=school |
| 9 | 蒲公英导流规则 & 细则表 | Xiaohongshu Official (Pugongying) | Effective 2025-10-13 | https://pgy.xiaohongshu.com/help/detail?id=d2027d1aa0ed8b75e76da4c2ca762e2d&userType=4 |
| 10 | 小红书薯管家 AI 标识公告 (Sina Tech coverage) | Xiaohongshu Official Announcement | 2026-02-12 | https://finance.sina.com.cn/tech/2026-02-12/doc-inhmqffz9646093.shtml |
| 11 | `xhs.postNote` & 小工具 `postNote` API Docs | Xiaohongshu Open Platform | Updated 2026-11-11 | https://miniapp.xiaohongshu.com/doc/DC604617 ; https://miniapp-sandbox.xiaohongshu.com/minitool/doc |
| 12 | 小红书分享 SDK Android 接入指南 (1–18 图) | Xiaohongshu Share Open Platform | Official SDK doc | https://agora.xiaohongshu.com/doc/android |
| 13 | 小红书电商学习中心《商品笔记运营手册》 & 内容质量规则 | Xiaohongshu Creator/Merchant School | 2026-02-11 | https://school.xiaohongshu.com/lesson/normal/af0fe7e97bb0433fac9da5d1df52b07f ; https://school.xiaohongshu.com/rule/detail/10105 |
| 14 | 《抖音内容标识使用规范》 | Douyin Trust & Safety Center | Revised 2026-05-11 | https://trust.douyin.com/article/7151778480801102 |
| 15 | 《抖音关于升级AI内容标识功能的公告》 | Douyin Trust & Safety Center | 2025-09-01 | https://trust.douyin.com/article/69831756697378034 |
| 16 | 《抖音关于AI生成内容管理的答疑公告》 | Douyin Trust & Safety Center | 2025-12-04 | https://95152.douyin.com/article/15741764841795469 |
| 17 | 《抖音关于加强AI生成内容管理的公告》 | Douyin Trust & Safety Center | 2026-02-13 | https://95152.douyin.com/article/98871770975704696 |
| 18 | 《抖音关于落实〈标识办法〉一周年工作成效的公告》 | Douyin Trust & Safety Center | 2026-08-31 | https://trust.douyin.com/article/4011788173291140 |
| 19 | 《抖音社区自律公约》 | Douyin Official | Current | https://lf3-cdn-tos.draftstatic.com/obj/ies-hotsoon-draft/douyin_creator/40db1b96-0eb0-4754-a052-16e8325af350.html |
| 20 | 抖音开放平台 `upload_video` / `create_video` OpenAPI Docs | Douyin Open Platform | Verified 2026 | https://partner.open-douyin.com/docs/resource/zh-CN/dop/develop/openapi/video-management/douyin/create-video/video-create ; https://open.douyin.com/platform/resource/docs/openapi/video-management/douyin/create/upload |
| 21 | 巨量引擎《上传视频素材》 & 巨量百应《私下交易及导流行为》 | ByteDance / Ocean Engine | Official API / Rule Center | https://open.oceanengine.com/docs/1697466676592651 ; https://buyin.jinritemai.com/rulecenter/5268/44230 |
| 22 | 《抖音与小红书竖屏适配与防限流指南》 (Real-Device 3-Layer Safe Zone Measurements) | YunYouJun Studio (`[Creator empirical]`) | 2026-12-11 | https://studio.yyj.moe/product/portrait-platform-adaptation |
| 23 | 《抖音、B站、小红书背景音乐怎么避免侵权消音与限流？》 & 《AI 生成内容怎么标识》 | Rospin Music / MVPData (`[Secondary synthesis citing statutory clauses]`) | 2026-12-26 / 2026-12-27 | https://rospin.cn/music/cn/zh-cn/guides/video-copyright-guide ; https://www.mvpdata.net/insights/ai-generated-content-labels |
