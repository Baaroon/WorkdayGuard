import Foundation

final class MeetingAllowanceStore {
    private let fileURL: URL
    private var durations: [String: TimeInterval]

    init(fileManager: FileManager = .default) throws {
        let applicationSupport = try fileManager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let directory = applicationSupport.appendingPathComponent("WorkdayGuard", isDirectory: true)
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        fileURL = directory.appendingPathComponent("meeting-allowances.json")

        if fileManager.fileExists(atPath: fileURL.path) {
            durations = try JSONDecoder().decode(
                [String: TimeInterval].self,
                from: Data(contentsOf: fileURL)
            )
        } else {
            durations = [:]
        }
    }

    func duration(on date: Date) -> TimeInterval {
        durations[CalendarDayKey.value(for: date), default: 0]
    }

    func setDuration(_ duration: TimeInterval, on date: Date) throws {
        var updatedDurations = durations
        updatedDurations[CalendarDayKey.value(for: date)] = max(duration, 0)
        let data = try JSONEncoder().encode(updatedDurations)
        try data.write(to: fileURL, options: .atomic)
        durations = updatedDurations
    }
}
