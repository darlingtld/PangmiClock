---
id: "057"
title: "Wave-1 story arc, dual-platform copy, Mandarin TTS narration script, and 30-45s Douyin storyboard"
parent: map-009
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by:
  - "055"
  - "056"
---

## Question

Design and lock the complete Wave-1 editorial narrative, copy, TTS voiceover script, and Douyin video storyboard for **胖咪时钟 (PangmiClock)** around the **"idle iPad rescue" (拯救吃灰 iPad)** hook, grounded in [Xiaohongshu and Douyin 2026 platform specs, open-source GitHub mention compliance, and AI voiceover disclosure rules](./055-xhs-douyin-specs-compliance-and-tts-rules-research.md) and [Local iPad capture, deterministic weather staging, TTS voiceover, and vertical video assembly toolchain audit](./056-local-capture-tts-and-video-toolchain-research.md):

1. **Hook, titles, and hashtags**:
   - Lock the winning Xiaohongshu title (<= platform char limit, high curiosity + save trigger), Douyin caption, and separate curated hashtag lists for Xiaohongshu and Douyin.
2. **Xiaohongshu 7–9 slide carousel script & body copy**:
   - Lock the exact slide-by-slide outline (Cover + 6–8 interior slides covering the 4 hero moments: idle iPad desk makeover, Temperature Keeper feels-like outfits + tap vignettes, live glass rain/snow + real Sun/Moon day-night sky, outer-rehaut scrub for lunar calendar/Solar Terms + 1-year weather, plus a clean "open-source & honest requirements" closing slide).
   - Draft and lock the authentic personal-maker body copy using the canonical Chinese vocabulary (`胖咪时钟`, `温度小人`, `表盘`, `滑动表圈`, `体感换装`, `二十四节气与农历`) with zero external links or QR codes.
3. **Douyin 30–45s `9:16` storyboard & word-for-word Mandarin TTS narration**:
   - Lock the second-by-second beat sheet (0–3s physical iPad hook, 4 hero visual beats, closing CTA), specifying which beats use real-iPad footage vs crisp screen capture.
   - Lock the word-for-word Mandarin TTS voiceover script, target speaking pace/word count for 30–45s, TTS voice persona choice, subtitle chunking style, BGM/foley pairing, and AI-voice disclosure handling.

## Resolution

Locked the complete Wave-1 narrative, dual-platform titles/hashtags/copy, 7-slide Xiaohongshu carousel script, 40-second Douyin `9:16` storyboard, word-for-word Mandarin TTS narration, subtitle splits, and public demo city/Solar Term anchors:

1. **Titles, hashtags & SEO alignment**:
   - **Xiaohongshu title (19 chars, `<= 20` cap)**: `闲置iPad吃灰，我给它写了个桌面时钟`
   - **Xiaohongshu native hashtags (5)**: `#闲置iPad` `#桌面时钟` `#桌搭` `#独立开发` `#开源项目`
   - **Douyin title (26 chars, `<= 30` cap)**: `家里闲置iPad别吃灰，给它写了个会穿衣服的桌面时钟`
   - **Douyin caption**: `家里闲置iPad别吃灰，给它写了个会穿衣服的桌面时钟。个人独立开发，叫胖咪时钟（PangmiClock），免费开源，支持 iPadOS 18。#闲置iPad #桌面时钟 #桌搭 #独立开发`
   - **Douyin hashtags (4)**: `#闲置iPad` `#桌面时钟` `#桌搭` `#独立开发`
   - Core keywords (`闲置iPad`, `桌面时钟`, `独立开发`, `胖咪时钟`) align across cover OCR, title, body opening, first 10 s spoken TTS/subtitles, and native hashtags. Zero URLs, bare domains, QR codes, or engagement/diversion CTAs.

2. **Xiaohongshu 7-slide `3:4` carousel outline & body copy**:
   - **Slide 1 (Cover, real desk photo)**: Clean desk iPad on stand showing sunny 18°C Dial; minimal top-left title `闲置 iPad 拯救计划` / `会穿衣服的桌面天气时钟` (no heavy text wall or collage).
   - **Slide 2 (Origin & design)**: `不放方块小组件，把天气融进表盘` (light callouts: real astronomical sky / temperature in hands / frameless printing).
   - **Slide 3 (Temperature Keeper outfits)**: `看小人穿什么，就知道出门怎么穿` (3 states: `-8°C 雪人结霜`, `8°C 雨天打伞`, `35°C 草帽扇风`; note: tap to hop & switch action).
   - **Slide 4 (Glass weather & day/night sky)**: `雨雪落上玻璃，日月按真实位置升落` (4 states: thunderstorm lightning / winter snow frost / dusk golden hour / starry moonlight).
   - **Slide 5 (Outer-rehaut scrub & lunar/Solar Term)**: `顺着表圈一滑，看节气和未来天气` (rehaut drag arrow + zoomed 6 o'clock `农历 / 二十四节气` printing on `立春`).
   - **Slide 6 (Wave-2 teaser)**: `不止一种画风，表针里还藏着小动物` (close-up artistic style teaser).
   - **Slide 7 (Open-source & honest requirements)**: `胖咪时钟 · PangmiClock` — `个人独立开发 · 免费开源`, `系统要求：iPadOS 18 及以上`, `暂未上架 App Store，有 Mac 可自编译`, plus in-platform question `想要上架 App Store 吗？聊聊你的想法`.
   - **Xiaohongshu body copy (~230 chars)**:
     > 家里有台闲置 iPad 吃灰好久，摆在书桌上又不想看满屏冷冰冰的数字方块，索性自己给它写了个模拟桌面时钟，叫**胖咪时钟（PangmiClock）**。
     >
     > 想法很简单：不加多余小组件，把天气、昼夜和日历直接融进表盘里。
     > - **温度小人会体感换装**：站在时针上，冷了变雪人穿羽绒服，下雨撑伞，天热戴草帽扇风，轻点一下还会跳起来换动作。
     > - **表盘玻璃接住真实天气**：下雨挂雨滴、下雪起冰霜、天黑现星空，太阳和月亮按真实天文位置升落。
     > - **滑动表圈看农历与节气**：手指顺外圈一滑就能预览未来天气，6 点位直接印着农历和二十四节气。
     >
     > 个人独立开发，目前免费开源，需要 **iPadOS 18 及以上**，暂未上架 App Store（有 Mac 可以直接编译装到自己设备上）。
     >
     > 大家手头的闲置 iPad，平时都拿来做什么了？

3. **Douyin 40-second `9:16` storyboard, Mandarin TTS script & rhythm subtitles**:

   | Window | Visual Source | Word-for-Word Mandarin TTS Script | On-Screen Subtitles (`<= 12` chars/line, `y <= 1490 px`) |
   |---|---|---|---|
   | `0–5s` | Real iPad: place on desk stand & wake Dial | 家里闲置 iPad 一直吃灰，干脆给它写了个桌面时钟。 | `家里闲置 iPad 一直吃灰` / `干脆写了个桌面时钟` |
   | `5–14s` | Sim 3-cut (`-8°C` → `8°C rain` → `35°C`) + real tap hop | 时针上的温度小人会按体感换装，冷了变雪人，下雨打伞，天热摇扇子，点一下还会跳。 | `温度小人会按体感换装` / `冷了变雪人 · 下雨打伞` / `天热摇扇子 · 点一下还会跳` |
   | `14–23s` | Sim: storm drops/lightning → snow frost → dusk to starry night | 雨雪会直接落在表盘玻璃上，下雪起冰霜，太阳和月亮按真实位置升落，天黑亮起星空。 | `雨雪直接落在表盘玻璃上` / `下雪起冰霜` / `日月按真实位置升落` / `天黑亮起星空` |
   | `23–31s` | Real finger rehaut drag + Sim Solar Term close-up | 顺着外圈滑动表圈，能预览未来天气，底下直接印着农历和二十四节气。 | `顺着外圈滑动表圈` / `预览未来天气` / `底下印着农历和二十四节气` |
   | `31–37s` | Real wide desk ambiance shot | 这是我独立开发的小作品，叫胖咪时钟，免费开源，iPadOS 18 都能跑。 | `独立开发 · 胖咪时钟` / `免费开源 · 支持 iPadOS 18` |
   | `37–41s` | Real slow pan hold on Dial | 你家吃灰的闲置 iPad，现在都拿来干嘛了？ | `你家吃灰的闲置 iPad` / `现在都拿来干嘛了？` |

4. **Voiceover, audio layering, subtitles & compliance**:
   - **TTS engine & tone**: Local Gemini TTS (`tts` CLI, native `.wav`) in a warm, unhurried, conversational indie-maker Mandarin tone (`~170` syllables over `38–41 s`). Exact voice ID (`Achird`/`Kore`/`Algieba`) and style prompt graduated into [Real-iPad shot list, deterministic Simulator weather-staging matrix, and hybrid asset assembly contract](./058-shot-list-weather-staging-and-assembly-contract.md) for a 10 s sample audition.
   - **Mandatory AI disclosure**: Proactively check `内容由AI生成` on Douyin and `笔记含AI合成内容` on Xiaohongshu during manual upload.
   - **Audio layering**: Bake TTS (`-14..-16 LUFS`) + subtle original/CC0 desk/rain/tick foley (`-26..-30 LUFS`) with zero baked commercial BGM; optionally add a `可商用` in-app track at `10%–18%` volume during upload.
   - **Subtitle styling**: `PingFang SC` Medium/Semibold on a translucent dark rounded pill, `<= 12` chars per screen line, width `<= 640 px`, bottom `>= 430 px` (`y <= 1490 px`).

5. **Public demo cities & Solar Term anchors**:
   - **Shanghai (`31.23, 121.47`)**: sunny 18°C desk cover, 8°C spring rain + umbrella, thunderstorm lightning, dusk golden hour, starry night, and 35°C summer heat.
   - **Beijing (`39.90, 116.40`)**: `-8°C` winter Snowman + frost/snow drift, and outer-rehaut scrub landing on **`立春` (`2027-02-04`)** Solar Term entry day.
