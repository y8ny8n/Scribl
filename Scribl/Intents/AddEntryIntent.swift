import AppIntents
import SwiftData

struct AddEntryIntent: AppIntent {
    static var title: LocalizedStringResource = "끄적에 기록하기"
    static var description = IntentDescription("끄적 앱에 새로운 기록을 추가합니다. 자동으로 카테고리 분류됩니다.")
    static var openAppWhenRun: Bool = false

    @Parameter(
        title: "내용",
        description: "기록할 내용 (예: 커피 5000원, 내일 3시 병원)",
        inputOptions: String.IntentInputOptions(
            keyboardType: .default,
            capitalizationType: .none,
            multiline: true
        ),
        requestValueDialog: IntentDialog("뭘 끄적일까요?")
    )
    var content: String

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let container = try ModelContainer(for: ScriblEntry.self, Category.self, Tag.self, UserCorrection.self)
        let context = container.mainContext
        let repository = EntryRepository(modelContext: context)

        repository.seedDefaultCategoriesIfNeeded()

        let classifier = CategoryClassifier()
        let allCategories = try repository.fetchCategories()
        let result = classifier.classify(text: content, categories: allCategories)

        let entry = ScriblEntry(
            content: content,
            categories: result.categories,
            amount: result.amount,
            isFromSiri: true
        )
        repository.addEntry(entry)

        let categoryNames = result.categories.map(\.name).joined(separator: ", ")
        let label = categoryNames.isEmpty ? "미분류" : categoryNames
        var response = "\(label)(으)로 기록했어요: \(content)"
        if let amount = result.amount {
            response += " (\(amount.wonString))"
        }

        return .result(dialog: IntentDialog(stringLiteral: response))
    }
}
