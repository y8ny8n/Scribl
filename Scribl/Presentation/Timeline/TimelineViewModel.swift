import Foundation
import SwiftData
import Observation

@Observable
final class TimelineViewModel {
    var entries: [ScriblEntry] = []
    var filterCategory: Category?
    var isLoadingMore = false
    var hasMore = true

    private let repository: EntryRepository
    private var currentPage = 0
    private static let pageSize = 50

    init(repository: EntryRepository) {
        self.repository = repository
    }

    func loadEntries() {
        currentPage = 0
        hasMore = true
        do {
            var allEntries = try repository.fetchEntries(page: 0)
            if let filter = filterCategory {
                allEntries = allEntries.filter { entry in
                    entry.categories.contains { $0.id == filter.id }
                }
            }
            entries = allEntries
            hasMore = allEntries.count >= Self.pageSize

            // 위젯 데이터 동기화
            syncWidget()
        } catch {
            entries = []
        }
    }

    private func syncWidget() {
        let calendar = Calendar.current
        let todayEntries = entries.filter { calendar.isDateInToday($0.recordDate) }
        WidgetDataSync.push(todayCount: todayEntries.count, recent: todayEntries)
    }

    func loadMoreIfNeeded(currentItem: ScriblEntry) {
        guard hasMore, !isLoadingMore else { return }
        guard let lastIdx = entries.lastIndex(where: { $0.id == currentItem.id }) else { return }

        // 마지막에서 5번째 아이템이 보이면 다음 페이지 로드
        let threshold = entries.count - 5
        guard lastIdx >= threshold else { return }

        isLoadingMore = true
        currentPage += 1

        Task { @MainActor in
            do {
                let next = try repository.fetchEntries(page: currentPage)
                var filtered = next
                if let filter = filterCategory {
                    filtered = next.filter { entry in
                        entry.categories.contains { $0.id == filter.id }
                    }
                }
                entries.append(contentsOf: filtered)
                hasMore = next.count >= Self.pageSize
            } catch {
                hasMore = false
            }
            isLoadingMore = false
        }
    }

    // 날짜별 그룹화 (오래된 순 → 최신 순 → 미래 일정)
    var groupedEntries: [(date: Date, entries: [ScriblEntry])] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: entries) { entry in
            calendar.startOfDay(for: entry.recordDate)
        }
        // 오름차순 정렬: 오래된 날짜가 위, 미래가 아래
        return grouped.sorted { $0.key < $1.key }.map { (date: $0.key, entries: $0.value) }
    }

    var categories: [Category] {
        (try? repository.fetchCategories()) ?? []
    }

    func deleteEntry(_ entry: ScriblEntry) {
        repository.deleteEntry(entry)
        loadEntries()
    }

    func todaySpending() -> Double {
        let calendar = Calendar.current
        let todayStart = calendar.startOfDay(for: Date())
        return entries
            .filter { calendar.isDate($0.recordDate, inSameDayAs: todayStart) }
            .filter { entry in entry.categories.contains { $0.isSpending } }
            .compactMap(\.amount)
            .reduce(0, +)
    }

    var totalCount: Int { entries.count }
}
