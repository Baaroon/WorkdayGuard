import Foundation

#if WORKDAYGUARD_LOCAL

enum CloudHistorySyncError: LocalizedError {
    case disabledInLocalBuild

    var errorDescription: String? {
        "iCloud sync is disabled in local builds."
    }
}

actor CloudHistorySync {
    func synchronize(localTotals: [String: TimeInterval]) async throws -> [String: TimeInterval] {
        throw CloudHistorySyncError.disabledInLocalBuild
    }
}

#else

import CloudKit
import Foundation

actor CloudHistorySync {
    private enum SyncError: LocalizedError {
        case accountUnavailable
        case repeatedConflict

        var errorDescription: String? {
            switch self {
            case .accountUnavailable:
                "Sign in to iCloud to sync work history."
            case .repeatedConflict:
                "iCloud history changed repeatedly. Sync will retry later."
            }
        }
    }

    private static let containerIdentifier = "iCloud.com.zaghajani.WorkdayGuard"
    private static let recordType = "DailyWorkTotal"
    private static let durationField = "durationSeconds"

    private let container: CKContainer
    private let database: CKDatabase

    init() {
        let container = CKContainer(identifier: Self.containerIdentifier)
        self.container = container
        database = container.privateCloudDatabase
    }

    func synchronize(localTotals: [String: TimeInterval]) async throws -> [String: TimeInterval] {
        guard try await container.accountStatus() == .available else {
            throw SyncError.accountUnavailable
        }

        let cloudTotals = try await fetchAllTotals()
        var mergedTotals = localTotals
        for (day, duration) in cloudTotals {
            mergedTotals[day] = max(mergedTotals[day, default: 0], duration)
        }
        for (day, duration) in mergedTotals {
            try await push(day: day, duration: duration)
        }
        return mergedTotals
    }

    func push(day: String, duration: TimeInterval) async throws {
        let recordID = CKRecord.ID(recordName: day)

        for _ in 0..<3 {
            let record: CKRecord
            do {
                record = try await database.record(for: recordID)
            } catch let error as CKError where error.code == .unknownItem {
                record = CKRecord(recordType: Self.recordType, recordID: recordID)
            }

            let cloudDuration = (record[Self.durationField] as? NSNumber)?.doubleValue ?? 0
            guard duration > cloudDuration else { return }
            record[Self.durationField] = NSNumber(value: duration)

            do {
                _ = try await database.save(record)
                return
            } catch let error as CKError where error.code == .serverRecordChanged {
                continue
            }
        }

        throw SyncError.repeatedConflict
    }

    private func fetchAllTotals() async throws -> [String: TimeInterval] {
        var totals: [String: TimeInterval] = [:]
        let query = CKQuery(recordType: Self.recordType, predicate: NSPredicate(value: true))

        do {
            var page = try await database.records(
                matching: query,
                desiredKeys: [Self.durationField]
            )
            try merge(page.matchResults, into: &totals)

            while let cursor = page.queryCursor {
                page = try await database.records(
                    continuingMatchFrom: cursor,
                    desiredKeys: [Self.durationField]
                )
                try merge(page.matchResults, into: &totals)
            }
        } catch let error as CKError where error.code == .unknownItem {
            return [:]
        }

        return totals
    }

    private func merge(
        _ results: [(CKRecord.ID, Result<CKRecord, Error>)],
        into totals: inout [String: TimeInterval]
    ) throws {
        for (recordID, result) in results {
            let record = try result.get()
            guard let duration = (record[Self.durationField] as? NSNumber)?.doubleValue else {
                continue
            }
            totals[recordID.recordName] = duration
        }
    }
}

#endif
