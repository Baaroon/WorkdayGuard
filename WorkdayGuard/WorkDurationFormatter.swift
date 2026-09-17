import Foundation

enum WorkDurationFormatter {
    static func hoursAndMinutes(_ duration: TimeInterval) -> String {
        let totalMinutes = Int(duration / 60)
        return String(format: "%d:%02d", totalMinutes / 60, totalMinutes % 60)
    }
}
