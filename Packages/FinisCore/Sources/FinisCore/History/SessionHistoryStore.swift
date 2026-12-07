import Foundation

/// The single owner of the completed-session history and its persistence. Records are kept
/// in completion order and are unique by session id, so re-appending a session is a no-op.
@MainActor
public final class SessionHistoryStore {
    public static let key = "finis.history.v1"

    public private(set) var records: [SessionRecord]
    public var onChange: (@MainActor ([SessionRecord]) -> Void)?

    private let repository: CodableRepository<[SessionRecord]>

    public init(repository: CodableRepository<[SessionRecord]>) {
        self.repository = repository
        records = repository.load().sorted { $0.completedAt < $1.completedAt }
    }

    public func append(_ record: SessionRecord) throws {
        try append(contentsOf: [record])
    }

    public func append(contentsOf newRecords: [SessionRecord]) throws {
        var ids = Set(records.map(\.id))
        let additions = newRecords.filter { ids.insert($0.id).inserted }
        guard !additions.isEmpty else { return }
        try commit((records + additions).sorted { $0.completedAt < $1.completedAt })
    }

    public func removeAll() throws {
        guard !records.isEmpty else { return }
        try commit([])
    }

    public func records(inMonthOf date: Date, calendar: Calendar) -> [SessionRecord] {
        records.records(inMonthOf: date, calendar: calendar)
    }

    public func summary(inMonthOf date: Date, calendar: Calendar) -> SessionSummary {
        records.summary(inMonthOf: date, calendar: calendar)
    }

    private func commit(_ next: [SessionRecord]) throws {
        try repository.save(next)
        records = next
        onChange?(next)
    }
}
