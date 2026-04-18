import AppIntents
import SwiftData

struct SearchEntryIntent: AppIntent {
    static var title: LocalizedStringResource = "끄적에서 오늘 기록 보기"
    static var description = IntentDescription("오늘 끄적한 기록을 확인합니다.")
    static var openAppWhenRun: Bool = false

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let container = try ModelContainer(for: ScriblEntry.self, Category.self, Tag.self, UserCorrection.self)
        let context = container.mainContext
        let repository = EntryRepository(modelContext: context)

        let entries = try repository.fetchEntries(for: Date())

        if entries.isEmpty {
            return .result(dialog: "오늘은 아직 기록이 없어요. 뭐든 끄적여보세요!")
        }

        let summary = entries.prefix(5).map { entry in
            let cats = entry.categories.map(\.name).joined(separator: ",")
            let label = cats.isEmpty ? "미분류" : cats
            var line = "[\(label)] \(entry.content)"
            if let amount = entry.amount {
                line += " (\(amount.wonString))"
            }
            return line
        }.joined(separator: "\n")

        let countInfo = entries.count > 5 ? " (외 \(entries.count - 5)건)" : ""
        return .result(dialog: IntentDialog(stringLiteral: "오늘 \(entries.count)건 기록했어요\(countInfo):\n\(summary)"))
    }
}
