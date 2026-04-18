import Foundation
import SwiftData
import Observation

struct ChatMessage: Identifiable {
    let id = UUID()
    let content: String
    let isUser: Bool
    let entries: [ScriblEntry]
    let timestamp: Date

    init(content: String, isUser: Bool, entries: [ScriblEntry] = []) {
        self.content = content
        self.isUser = isUser
        self.entries = entries
        self.timestamp = Date()
    }
}

@Observable
final class InsightsViewModel {
    var messages: [ChatMessage] = []
    var inputText = ""
    var isQuerying = false

    private var queryService: DataQueryService?
    private let repository: EntryRepository

    init(repository: EntryRepository) {
        self.repository = repository
    }

    func setupService(llm: LocalLLMClassifier) {
        queryService = DataQueryService(repository: repository, llm: llm)
    }

    var quickQuestions: [String] {
        [
            "이번 달 소비 얼마?",
            "이번 주 뭐 먹었어?",
            "운동 얼마나 자주 해?",
            "오늘 기록 보여줘",
            "지난 달 소비 합계",
        ]
    }

    func sendQuestion() {
        let question = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty else { return }

        messages.append(ChatMessage(content: question, isUser: true))
        inputText = ""

        isQuerying = true
        Task { @MainActor in
            let result = await queryService?.query(question)
                ?? DataQueryResult(answer: "질의 서비스를 준비 중이에요.", entries: [])

            messages.append(ChatMessage(
                content: result.answer,
                isUser: false,
                entries: result.entries
            ))
            isQuerying = false
        }
    }

    func askQuickQuestion(_ question: String) {
        inputText = question
        sendQuestion()
    }
}
