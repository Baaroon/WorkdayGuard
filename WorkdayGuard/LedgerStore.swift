import Foundation

final class LedgerStore {
    private let fileURL: URL
    private(set) var ledger: DailyLedger

    init(fileManager: FileManager = .default) throws {
        let applicationSupport = try fileManager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let directory = applicationSupport.appendingPathComponent("WorkdayGuard", isDirectory: true)
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        fileURL = directory.appendingPathComponent("daily-totals.json")

        if fileManager.fileExists(atPath: fileURL.path) {
            ledger = try JSONDecoder().decode(DailyLedger.self, from: Data(contentsOf: fileURL))
        } else {
            ledger = DailyLedger()
        }
    }

    func add(_ interval: DateInterval) {
        ledger.add(interval)
    }

    func merge(maximumTotals: [String: TimeInterval]) {
        ledger.merge(maximumTotals: maximumTotals)
    }

    func save() throws {
        let data = try JSONEncoder().encode(ledger)
        try data.write(to: fileURL, options: .atomic)
    }
}
