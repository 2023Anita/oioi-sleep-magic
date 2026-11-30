import Foundation
import HealthKit

/// Read-only HealthKit access. The app never writes to Health.
final class HealthService {
    static let shared = HealthService()
    let store = HKHealthStore()

    static var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    /// Permission is asked per category in onboarding.
    enum Category: String, CaseIterable, Identifiable {
        case sleep, activity, body, age
        var id: String { rawValue }
    }

    func readTypes(_ c: Category) -> Set<HKObjectType> {
        switch c {
        case .sleep:
            return [HKCategoryType(.sleepAnalysis)]
        case .activity:
            return [HKQuantityType(.stepCount), HKQuantityType(.appleExerciseTime), HKQuantityType(.timeInDaylight)]
        case .body:
            return [HKQuantityType(.restingHeartRate), HKQuantityType(.heartRateVariabilitySDNN),
                    HKQuantityType(.respiratoryRate), HKQuantityType(.appleSleepingWristTemperature),
                    HKQuantityType(.oxygenSaturation)]
        case .age:
            return [HKCharacteristicType(.dateOfBirth)]
        }
    }

    func requestAuthorization(_ c: Category) async throws {
        guard Self.isAvailable else { return }
        try await store.requestAuthorization(toShare: Set<HKSampleType>(), read: readTypes(c))
    }

    // MARK: Reading

    /// Age in whole years from the Health date of birth, if the user shared it.
    func age(now: Date = Date(), calendar: Calendar = .current) -> Int? {
        guard Self.isAvailable, let comps = try? store.dateOfBirthComponents(),
              let dob = calendar.date(from: comps) else { return nil }
        return calendar.dateComponents([.year], from: dob, to: now).year
    }

    /// Sleep samples between two dates. Asleep/awake samples come from one source (the one with
    /// the most staged sleep, usually Apple Watch) so overlapping devices are not double-counted;
    /// in-bed samples are kept from every source.
    func sleepSegments(from start: Date, to end: Date) async -> [SleepSegment] {
        guard Self.isAvailable else { return [] }
        let type = HKCategoryType(.sleepAnalysis)
        let pred = HKQuery.predicateForSamples(withStart: start, end: end, options: [])
        let samples: [HKCategorySample] = await withCheckedContinuation { cont in
            let q = HKSampleQuery(sampleType: type, predicate: pred, limit: HKObjectQueryNoLimit,
                                  sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]) { _, s, _ in
                cont.resume(returning: (s as? [HKCategorySample]) ?? [])
            }
            store.execute(q)
        }
        var bySource: [String: (stageMin: Double, asleepMin: Double)] = [:]
        var converted: [(String, SleepSegment)] = []
        for s in samples {
            guard let stage = Self.stage(s.value) else { continue }
            let src = s.sourceRevision.source.bundleIdentifier
            let seg = SleepSegment(start: s.startDate, end: s.endDate, stage: stage)
            converted.append((src, seg))
            let min = seg.duration / 60
            var acc = bySource[src] ?? (0, 0)
            if stage == .core || stage == .deep || stage == .rem { acc.stageMin += min }
            if stage.isAsleep { acc.asleepMin += min }
            bySource[src] = acc
        }
        let best = bySource.max { a, b in
            (a.value.stageMin * 2 + a.value.asleepMin) < (b.value.stageMin * 2 + b.value.asleepMin)
        }?.key
        return converted.compactMap { src, seg in
            if seg.stage == .inBed { return seg }
            return src == best ? seg : nil
        }
    }

    static func stage(_ raw: Int) -> SleepStage? {
        guard let v = HKCategoryValueSleepAnalysis(rawValue: raw) else { return nil }
        switch v {
        case .inBed: return .inBed
        case .awake: return .awake
        case .asleepCore: return .core
        case .asleepDeep: return .deep
        case .asleepREM: return .rem
        case .asleepUnspecified: return .asleep
        @unknown default: return nil
        }
    }

    /// One value per local day (sum or average).
    func daily(_ id: HKQuantityTypeIdentifier, unit: HKUnit, sum: Bool, from start: Date, to end: Date,
               calendar: Calendar = .current) async -> [Date: Double] {
        guard Self.isAvailable else { return [:] }
        let type = HKQuantityType(id)
        let anchor = calendar.startOfDay(for: start)
        let pred = HKQuery.predicateForSamples(withStart: anchor, end: end, options: [])
        let options: HKStatisticsOptions = sum ? .cumulativeSum : .discreteAverage
        return await withCheckedContinuation { cont in
            let q = HKStatisticsCollectionQuery(quantityType: type, quantitySamplePredicate: pred, options: options,
                                                anchorDate: anchor, intervalComponents: DateComponents(day: 1))
            q.initialResultsHandler = { _, collection, _ in
                var out: [Date: Double] = [:]
                collection?.enumerateStatistics(from: anchor, to: end) { stat, _ in
                    let quantity = sum ? stat.sumQuantity() : stat.averageQuantity()
                    if let quantity {
                        out[calendar.startOfDay(for: stat.startDate)] = quantity.doubleValue(for: unit)
                    }
                }
                cont.resume(returning: out)
            }
            store.execute(q)
        }
    }

    /// Reads everything the engine needs for the last `days` days.
    func snapshot(days: Int = 42, now: Date = Date(), fallbackAge: Int?) async -> HealthSnapshot {
        let cal = Calendar.current
        let start = cal.date(byAdding: .day, value: -days, to: cal.startOfDay(for: now)) ?? now
        let perMinute = HKUnit.count().unitDivided(by: .minute())
        async let segs = sleepSegments(from: cal.date(byAdding: .hour, value: -12, to: start) ?? start, to: now)
        async let steps = daily(.stepCount, unit: .count(), sum: true, from: start, to: now)
        async let exercise = daily(.appleExerciseTime, unit: .minute(), sum: true, from: start, to: now)
        async let daylight = daily(.timeInDaylight, unit: .minute(), sum: true, from: start, to: now)
        async let rhr = daily(.restingHeartRate, unit: perMinute, sum: false, from: start, to: now)
        async let hrv = daily(.heartRateVariabilitySDNN, unit: .secondUnit(with: .milli), sum: false, from: start, to: now)
        async let resp = daily(.respiratoryRate, unit: perMinute, sum: false, from: start, to: now)
        async let temp = daily(.appleSleepingWristTemperature, unit: .degreeCelsius(), sum: false, from: start, to: now)
        async let spo2 = daily(.oxygenSaturation, unit: .percent(), sum: false, from: start, to: now)
        var snap = HealthSnapshot()
        snap.segments = await segs
        snap.steps = await steps
        snap.exerciseMinutes = await exercise
        snap.daylightMinutes = await daylight
        snap.restingHR = await rhr
        snap.hrv = await hrv
        snap.respiratoryRate = await resp
        snap.wristTemperature = await temp
        snap.oxygenSaturation = (await spo2).mapValues { $0 * 100 }
        snap.age = age(now: now) ?? fallbackAge
        return snap
    }
}
