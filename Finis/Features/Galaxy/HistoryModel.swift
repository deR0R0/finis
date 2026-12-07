import Foundation
import FinisCore
import Observation

/// Observable mirror of `SessionHistoryStore.records` for the views.
@MainActor
@Observable
final class HistoryModel {
    private(set) var records: [SessionRecord]
    let calendar: Calendar

    init(store: SessionHistoryStore, calendar: Calendar = .autoupdatingCurrent) {
        self.calendar = calendar
        records = store.records
        store.onChange = { [weak self] records in
            self?.records = records
        }
    }

    func records(inMonthOf date: Date) -> [SessionRecord] {
        records.records(inMonthOf: date, calendar: calendar)
    }

    func summary(inMonthOf date: Date) -> SessionSummary {
        records.summary(inMonthOf: date, calendar: calendar)
    }
}
