# 依据表（2026-11-30 逐条打开原文核实）

| # | 规则 | 核实后的阈值（原文） | 出处 | 状态 |
|---|---|---|---|---|
| 1 | 成人睡眠时长 | 18–60 岁：规律地每晚 ≥7 小时；>9 小时可能适合年轻人、补觉或患病者，其他人是否有害不确定 | Watson NF et al. AASM/SRS 联合共识, SLEEP 2015;38(6):843–844 https://pmc.ncbi.nlm.nih.gov/articles/PMC4434546/ | 已核实 |
| 2 | 分年龄睡眠时长 | 14–17 岁 8–10 h；18–64 岁 7–9 h；≥65 岁 7–8 h；上下各 1–2 h 可能也合适 | NSF「How Much Sleep Do You Really Need?」(2026-06-08 更新) https://www.thensf.org/how-many-hours-of-sleep-do-you-really-need/ | 已核实（NSF 科普页；原始论文 Hirshkowitz 2015 Sleep Health 未打开） |
| 3 | 每周运动 | 成人至少 150–300 分钟中等强度，或 75–150 分钟高强度，或等量组合；任何活动都比没有好 | WHO Guidelines on physical activity and sedentary behaviour, 2020 https://www.who.int/publications/i/item/9789240015128 （PDF 原文） | 已核实 |
| 4 | 每日步数 | 死亡风险随步数增加而下降，平台期：≥60 岁约 6000–8000 步/天；<60 岁约 8000–10000 步/天；15 项研究、47471 人 | Paluch AE et al. Lancet Public Health 2022 https://www.thelancet.com/journals/lanpub/article/PIIS2468-2667(21)00302-9/fulltext | 已核实（关联研究，非因果） |
| 5 | 睡眠规律指数 SRI | 相隔 24 h 的两个时间点处于同一状态（睡/醒）的概率，换算到 −100~100；完全规律=100，随机=0。论文没有给出“正常”分界值 | Phillips AJK et al. Sci Rep 2017;7:3216 https://www.nature.com/articles/s41598-017-03171-4 | 已核实（公式）；分档阈值 未核实 |
| 6 | 静息心率 | 多数成人 60–100 次/分正常；运动员可低至 40；“越低通常越好” | AHA Target Heart Rates Chart (Last reviewed 2024-08-12) https://www.heart.org/en/healthy-living/fitness/fitness-basics/target-heart-rates | 已核实 |
| 7 | HealthKit 可读数据 | 已核到：sleepAnalysis（inBed/awake/asleepCore/Deep/REM/Unspecified）、restingHeartRate、heartRateVariabilitySDNN、respiratoryRate、oxygenSaturation、appleSleepingWristTemperature、stepCount、distanceWalkingRunning、flightsClimbed、appleExerciseTime、appleStandTime/appleStandHour、activeEnergyBurned、vo2Max、appleWalkingSteadiness、timeInDaylight（iOS 17+）、environmentalAudioExposure、mindfulSession、bodyMass | https://developer.apple.com/documentation/healthkit/data-types ；https://developer.apple.com/documentation/healthkit/hkcategoryvaluesleepanalysis ；https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/timeindaylight | 已核实 |
| 8 | App 审核 5.1.3 健康数据 | (i) HealthKit 数据不得用于广告、营销或数据挖掘，须披露收集的具体健康数据；(ii) 不得写入虚假数据，且不得把个人健康信息存到 iCloud | App Review Guidelines（2026-10-16 更新）https://developer.apple.com/app-store/review/guidelines/ | 已核实 |
| 9 | 睡眠质量（NSF 共识） | 睡眠效率 ≥85% 为好，≤74% 不算好（18–25 岁为 ≤64%）；入睡 ≤30 分钟为好（≤15 最佳），>60 分钟差；夜醒(>5 分钟) ≤1 次为好（≥65 岁 ≤2 次），≥4 次不算好；入睡后清醒 ≤20 分钟为好，成人 ≥41 分钟不算好；成人 REM 占 21–30% 为好、≥41% 不算好；深睡/N3 专家未达成共识 | Ohayon M et al. NSF sleep quality recommendations, Sleep Health 2017;3(1):6–19（全文 PDF）https://fatiguemanagersnetwork.org/wp-content/uploads/Ohayon-et-al.2017_National-Sleep-Foundations-Sleep-Quality-Recommendations.pdf | 已核实 |
| 10 | 社会性时差 | 定义：休息日睡眠中点与工作日睡眠中点之差的绝对值 |MSF−MSW|；原文没有给“正常/异常”分界 | Wittmann M, Dinich J, Merrow M, Roenneberg T. Chronobiol Int 2006;23:497–509（全文 PDF）https://schoolstarttime.org/wp-content/uploads/2011/05/wittmann-dinich-merrow-roenneberg-social-jetlag-misalignment-of-biological-and-social-time.pdf | 已核实（定义）；分界 未核实，App 只显示小时数 |
| 11 | FDA 一般健康类 / 日本薬機法 | — | 方案定为上线前核实 | 未核实 |

## 对方案的影响
- 5.1.1(ix)：医疗等受监管领域的 App“应由提供服务的法人提交，而不是个人开发者”。需确认上架主体（个人账号还是机构），定位必须守住“生活方式”而非医疗服务。
- 5.1.3(ii)：SwiftData 不能开 CloudKit/iCloud 同步个人健康信息，只存本机。
- 1.4.1：要清楚披露数据和方法、提醒用户就医前咨询医生；血氧只展示 Apple 的读数，不自测。
- 2.5.1：App 描述里要写明与 HealthKit / 健康 App 的集成。
- NSF ≥65 岁为 7–8 h，AASM 共识只覆盖 18–60 岁：引擎按年龄分档时以 NSF 为主，AASM 作成人下限佐证。
- SRI 原文无分档：只和自己比或给描述性区间，不说“正常/异常”。
- Paluch 是死亡率关联：文案只说“走得越多越好，到某个量后好处趋平”，不说“能延寿”。

## 我们自定的规则（非标准，需在“为什么这么说”里写明）
- 个人基线异常：近 7 天均值相对前 28 天基线 |z| ≥ 2 判为“和平时不一样”。这是产品设计选择，不是医学标准。
- 社会性时差 ≥ 1 小时用“周末倒时差”文案：只是提醒，不是医学分界。
- 日光时间、步行稳定性、噪音、正念、体重：一期只展示和个人趋势，不做好坏判断。
