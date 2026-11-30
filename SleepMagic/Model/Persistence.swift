import Foundation
import SwiftData

/// A small per-day summary cached on the device (SwiftData, local store only —
/// no CloudKit/iCloud). Health data itself stays in Apple Health.
@Model
final class DayRecord {
    @Attribute(.unique) var day: Date
    var asleepMinutes: Double?
    var score: Int?
    var deepMinutes: Double?
    var remMinutes: Double?
    var steps: Double?
    var exerciseMinutes: Double?
    var daylightMinutes: Double?
    var restingHR: Double?
    var updated: Date

    init(day: Date) {
        self.day = day
        self.updated = Date()
    }
}

enum Persistence {
    static func makeContainer(inMemory: Bool = false) -> ModelContainer {
        let schema = Schema([DayRecord.self])
        let config = ModelConfiguration("SleepMagic", schema: schema, isStoredInMemoryOnly: inMemory,
                                        allowsSave: true, groupContainer: .none, cloudKitDatabase: .none)
        do {
            return try ModelContainer(for: schema, configurations: [config])
        } catch {
            // A damaged local cache is not worth crashing for: fall back to memory.
            let mem = ModelConfiguration("SleepMagicMemory", schema: schema, isStoredInMemoryOnly: true,
                                         allowsSave: true, groupContainer: .none, cloudKitDatabase: .none)
            return try! ModelContainer(for: schema, configurations: [mem])
        }
    }
}
