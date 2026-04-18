import Foundation
import SwiftData
import Observation

@Observable
final class CalendarViewModel {
    var currentMonth: Date = Date()
    var selectedDate: Date? = nil
    var entriesForSelectedDate: [ScriblEntry] = []
    var datesWithEntries: [Date: [String]] = [:]  // date → [colorHex]

    private let repository: EntryRepository

    init(repository: EntryRepository) {
        self.repository = repository
    }

    func loadMonth() {
        let calendar = Calendar.current
        let year = calendar.component(.year, from: currentMonth)
        let month = calendar.component(.month, from: currentMonth)

        guard let entries = try? repository.fetchEntriesForMonth(year: year, month: month) else {
            datesWithEntries = [:]
            return
        }

        var map: [Date: [String]] = [:]
        for entry in entries {
            let day = calendar.startOfDay(for: entry.recordDate)
            let colors = entry.categories.prefix(3).map(\.colorHex)
            if map[day] != nil {
                // 최대 3개 색상만 유지
                let existing = map[day]!
                let merged = Array(Set(existing + colors)).prefix(3)
                map[day] = Array(merged)
            } else {
                map[day] = Array(colors)
            }
        }
        datesWithEntries = map
    }

    func selectDate(_ date: Date) {
        selectedDate = date
        entriesForSelectedDate = (try? repository.fetchEntries(for: date)) ?? []
    }

    func previousMonth() {
        currentMonth = Calendar.current.date(byAdding: .month, value: -1, to: currentMonth) ?? currentMonth
        selectedDate = nil
        entriesForSelectedDate = []
        loadMonth()
    }

    func nextMonth() {
        currentMonth = Calendar.current.date(byAdding: .month, value: 1, to: currentMonth) ?? currentMonth
        selectedDate = nil
        entriesForSelectedDate = []
        loadMonth()
    }

    var monthTitle: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ko_KR")
        formatter.dateFormat = "yyyy년 M월"
        return formatter.string(from: currentMonth)
    }

    var daysInMonth: [Date?] {
        let calendar = Calendar.current
        guard let range = calendar.range(of: .day, in: .month, for: currentMonth),
              let firstDay = calendar.date(from: calendar.dateComponents([.year, .month], from: currentMonth))
        else { return [] }

        let weekday = calendar.component(.weekday, from: firstDay)
        // 일요일=1 기준, 빈 셀 채우기
        let emptyDays = weekday - 1
        var days: [Date?] = Array(repeating: nil, count: emptyDays)

        for day in range {
            if let date = calendar.date(byAdding: .day, value: day - 1, to: firstDay) {
                days.append(date)
            }
        }
        return days
    }

    func deleteEntry(_ entry: ScriblEntry) {
        repository.deleteEntry(entry)
        if let date = selectedDate {
            selectDate(date)
        }
        loadMonth()
    }
}
