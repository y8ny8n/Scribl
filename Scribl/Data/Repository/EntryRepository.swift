import Foundation
import SwiftData

final class EntryRepository {
    private let modelContext: ModelContext
    private static let pageSize = 50

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
    }

    // MARK: - Entry CRUD

    func addEntry(_ entry: ScriblEntry) {
        modelContext.insert(entry)
        try? modelContext.save()
    }

    func deleteEntry(_ entry: ScriblEntry) {
        modelContext.delete(entry)
        try? modelContext.save()
    }

    func saveContext() {
        try? modelContext.save()
    }

    func fetchEntries(for date: Date? = nil, page: Int = 0) throws -> [ScriblEntry] {
        var descriptor = FetchDescriptor<ScriblEntry>(
            sortBy: [SortDescriptor(\.recordDate, order: .reverse)]
        )

        if let date {
            let calendar = Calendar.current
            let start = calendar.startOfDay(for: date)
            let end = calendar.date(byAdding: .day, value: 1, to: start)!
            descriptor.predicate = #Predicate<ScriblEntry> {
                $0.recordDate >= start && $0.recordDate < end
            }
        } else {
            descriptor.fetchOffset = page * Self.pageSize
            descriptor.fetchLimit = Self.pageSize
        }

        return try modelContext.fetch(descriptor)
    }

    func fetchEntries(for category: Category, page: Int = 0) throws -> [ScriblEntry] {
        var descriptor = FetchDescriptor<ScriblEntry>(
            sortBy: [SortDescriptor(\.recordDate, order: .reverse)]
        )
        descriptor.fetchLimit = Self.pageSize * (page + 1)
        let all = try modelContext.fetch(descriptor)
        let filtered = all.filter { entry in
            entry.categories.contains { $0.id == category.id }
        }
        let start = page * Self.pageSize
        return Array(filtered.dropFirst(start).prefix(Self.pageSize))
    }

    func fetchEntriesForMonth(year: Int, month: Int) throws -> [ScriblEntry] {
        let calendar = Calendar.current
        guard let start = calendar.date(from: DateComponents(year: year, month: month, day: 1)),
              let end = calendar.date(byAdding: .month, value: 1, to: start) else {
            return []
        }
        var descriptor = FetchDescriptor<ScriblEntry>(
            predicate: #Predicate<ScriblEntry> {
                $0.recordDate >= start && $0.recordDate < end
            },
            sortBy: [SortDescriptor(\.recordDate, order: .reverse)]
        )
        return try modelContext.fetch(descriptor)
    }

    func searchEntries(query: String, page: Int = 0) throws -> [ScriblEntry] {
        var descriptor = FetchDescriptor<ScriblEntry>(
            predicate: #Predicate<ScriblEntry> { $0.content.localizedStandardContains(query) },
            sortBy: [SortDescriptor(\.recordDate, order: .reverse)]
        )
        descriptor.fetchOffset = page * Self.pageSize
        descriptor.fetchLimit = Self.pageSize
        return try modelContext.fetch(descriptor)
    }

    func entryCount(for date: Date? = nil) throws -> Int {
        var descriptor = FetchDescriptor<ScriblEntry>()
        if let date {
            let calendar = Calendar.current
            let start = calendar.startOfDay(for: date)
            let end = calendar.date(byAdding: .day, value: 1, to: start)!
            descriptor.predicate = #Predicate<ScriblEntry> {
                $0.recordDate >= start && $0.recordDate < end
            }
        }
        return try modelContext.fetchCount(descriptor)
    }

    // MARK: - Category CRUD

    func fetchCategories() throws -> [Category] {
        let descriptor = FetchDescriptor<Category>(
            sortBy: [SortDescriptor(\.sortOrder)]
        )
        return try modelContext.fetch(descriptor)
    }

    func addCategory(_ category: Category) {
        modelContext.insert(category)
        try? modelContext.save()
    }

    func deleteCategory(_ category: Category) {
        modelContext.delete(category)
        try? modelContext.save()
    }

    func findCategory(byType type: CategoryType) -> Category? {
        let typeRaw = type.rawValue
        let descriptor = FetchDescriptor<Category>(
            predicate: #Predicate<Category> { $0.categoryTypeRaw == typeRaw }
        )
        return try? modelContext.fetch(descriptor).first
    }

    func seedDefaultCategoriesIfNeeded() {
        let descriptor = FetchDescriptor<Category>()
        let count = (try? modelContext.fetchCount(descriptor)) ?? 0
        guard count == 0 else { return }

        for (index, def) in Category.defaultCategories.enumerated() {
            let category = Category(
                name: def.name,
                icon: def.icon,
                colorHex: def.colorHex,
                isDefault: true,
                sortOrder: index,
                keywords: def.keywords,
                categoryType: def.type
            )
            modelContext.insert(category)
        }
        try? modelContext.save()
    }

    // MARK: - Tag CRUD

    func fetchTags(limit: Int = 20) throws -> [Tag] {
        var descriptor = FetchDescriptor<Tag>(
            sortBy: [SortDescriptor(\.usageCount, order: .reverse)]
        )
        descriptor.fetchLimit = limit
        return try modelContext.fetch(descriptor)
    }

    func findOrCreateTag(name: String) -> Tag {
        let descriptor = FetchDescriptor<Tag>(
            predicate: #Predicate<Tag> { $0.name == name }
        )
        if let existing = try? modelContext.fetch(descriptor).first {
            existing.usageCount += 1
            return existing
        }
        let tag = Tag(name: name)
        tag.usageCount = 1
        modelContext.insert(tag)
        return tag
    }

    // MARK: - UserCorrection CRUD

    func addCorrection(_ correction: UserCorrection) {
        modelContext.insert(correction)

        // FIFO: 500건 초과 시 오래된 것 삭제
        let descriptor = FetchDescriptor<UserCorrection>(
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        )
        if let all = try? modelContext.fetch(descriptor), all.count > 500 {
            for old in all.dropFirst(500) {
                modelContext.delete(old)
            }
        }
        try? modelContext.save()
    }

    func fetchRecentCorrections(limit: Int = 5) throws -> [UserCorrection] {
        var descriptor = FetchDescriptor<UserCorrection>(
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        )
        descriptor.fetchLimit = limit
        return try modelContext.fetch(descriptor)
    }
}
