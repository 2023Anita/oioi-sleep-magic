# OiOi Sleep Magic · OiOi 睡眠魔法师 · OiOi ねむりの魔法

An iPhone app that turns your Apple Health data into **one friendly, sourced line a day**, told by the OiOi capybara.
No AI guessing: a small, deterministic rules engine compares your numbers with published standards (or only with your own usual), and every line has a **“Why am I saying this?”** sheet with the numbers, the threshold and the source. Our own product rules are labelled as such and are not medical standards. It never diagnoses.

Created by an anesthesiologist, Lixin Yin. English · 简体中文 · 日本語 (in-app switch).

## Privacy
- **HealthKit read only.** The app never writes to Health.
- **No network calls, no accounts, no analytics, no iCloud.** Everything is calculated on the iPhone.
- A small per-day summary is cached locally with SwiftData (no CloudKit) for the Trends screen and the widget; *Settings → Delete data* removes it.
- **Reminders are local notifications only** (Settings → Reminders): “Moonrise” before bedtime (30/45/60 min; manual time or Auto = average sleep onset of the last 14 nights), “Today’s card is ready” in the morning, “This week’s moons” on Sunday 20:00. Permission is asked only when you turn one on (or say yes on the last onboarding step). At most one per type per day, default sound, normal interruption level (Focus is respected), and the text never contains health numbers.
- Privacy manifest: no data collected, no tracking. See [docs/privacy.html](docs/privacy.html).

## What it reads
Sleep analysis (in bed, awake, core, deep, REM), step count, Apple exercise time, time in daylight, resting heart rate, HRV (SDNN), respiratory rate, sleeping wrist temperature, blood oxygen (display only, not for medical use) and date of birth (age band; optional, can be chosen in onboarding instead). Metrics without data are hidden.

## Rules (thresholds in `SleepMagic/Resources/rules.json`)
| Rule | Decision | Source |
|---|---|---|
| S1 sleep duration | NSF age bands: 14–17 y 8–10 h, 18–64 y 7–9 h, 65+ 7–8 h | NSF; Watson et al. SLEEP 2015 (AASM/SRS) |
| S2 efficiency | ≥85 % good, 75–84 % okay, ≤74 % low (needs in-bed data) | Ohayon et al. Sleep Health 2017 (NSF) |
| S3 awakenings > 5 min | ≤1 good (≤2 if 65+), ≥4 many, in between no card | Ohayon 2017 |
| S4 REM | card when REM is 21–30 % of sleep | Ohayon 2017 |
| S4 deep | vs your last 28 nights only: ≥15 min and ≥1 SD = more/less *(own rule)* | no consensus (Ohayon 2017) |
| R1 Sleep Regularity Index | Phillips 2017 formula, 1-min epochs, last 7 days, compared with your previous week | Phillips et al. Sci Rep 2017 |
| R2 weekend jet lag | \|MSF − MSW\| ≥ 1 h *(the 1 h line is our own reminder)* | Wittmann et al. 2006 |
| A1 exercise | ≥150 min / 7 days | WHO 2020 |
| A2 steps | plateau 6,000–8,000 (60+) / 8,000–10,000 (<60) | Paluch et al. Lancet Public Health 2022 |
| A3 daylight | vs your 28-day average: ±20 % and ±10 min *(own rule)* | — |
| B1 body signals | 7-day mean vs prior 28 days, \|z\| ≥ 2 = “different” *(own rule)* | — |
| H1 resting HR | 60–100 bpm | AHA |

**Moonlight charge (score, own formula):** weighted mean of the parts with data — duration 50 (100 inside your range, −40 per hour outside), efficiency 25 (100 at ≥85 %, linear to 0 at 50 %), awakenings 15 (100 / 70 / 40), REM share 10 (100 at 21–30 %, else 70).

Lines come verbatim from the approved copy library `docs/copy-library/{en,zh,ja}.md` (4 lines per state; section 7 = the reminder notifications) via `python3 tools/build_copy.py` → `SleepMagic/Resources/copy.json`. Lines rotate deterministically (no repeat on consecutive days; every eligible line once per cycle). Full evidence table: `docs/evidence.md`.

## Build
Requirements: Xcode 26, [XcodeGen](https://github.com/yonaskolb/XcodeGen). iOS 17.0+, iPhone only, portrait.
```sh
brew install xcodegen
xcodegen generate
open SleepMagic.xcodeproj
```
- Unit tests (rules boundaries, SRI, copy library): `xcodebuild test -scheme SleepMagic -destination 'platform=iOS Simulator,name=iPhone 17'`.
- Demo data (Debug builds only, for simulator screenshots): launch with `-SMDemo 1 -SMScreen today|trends|weekly|settings|reminders|why|widget|onboarding` (+ `-SMPage n` for onboarding, `-SMScroll bottom`, `-SMEmpty 1` for no Health data, `-SMAutoTap 1` for the recording). Release builds contain no demo code (checked in CI).
- UI strings: edit `tools/strings_data.py`, run `python3 tools/build_strings.py`. Assets: `python3 tools/make_assets.py` (reads the original art outside this repo).

## CI / release
- `.github/workflows/ci.yml` — every push: catalog checks, simulator build, unit tests, Release-has-no-demo check.
- `.github/workflows/ios-testflight.yml` — tag `ios-v*`: fastlane imports the distribution certificate from the encrypted secrets `IOS_DIST_P12` / `IOS_DIST_P12_PASSWORD`, fetches App Store profiles with the App Store Connect API key (`ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8`), archives and uploads to TestFlight, then makes sure the internal group exists. **No signing material is stored in this repository.**
- `.github/workflows/screenshots.yml` — manual: QA screenshots (6.9" in 3 languages incl. scrolled ends, Why sheet, widget, empty states, onboarding; smallest iPhone; accessibility-extra-large text) and a short screen recording.

## Licence
Code: MIT © 2026 Lixin Yin (see `LICENSE`). **The artwork and the OiOi capybara character are © Lixin Yin, all rights reserved, and are not covered by the MIT licence.**

---
### 中文简介
OiOi 睡眠魔法师把 Apple 健康里的数据变成每天一句有依据的话：不用 AI 猜，用权威标准（NSF、AASM、WHO、Paluch 2022、AHA、Phillips 2017 等）或只和你自己平时比；每句话都能点「为什么这么说」看数字、标准和出处，自定规则会明确标注“不是医学标准”，从不诊断。只读 HealthKit，无网络、无账号、无统计、不用 iCloud，全部在 iPhone 本机计算。代码 MIT 许可；插画与 OiOi 水豚形象版权归 Lixin Yin 所有，不在 MIT 许可范围内。
