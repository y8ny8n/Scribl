import Foundation
import SwiftData

final class ClassificationLearner {
    private let repository: EntryRepository

    init(repository: EntryRepository) {
        self.repository = repository
    }

    // MARK: - 수정 기록 저장

    func recordCorrection(
        content: String,
        aiCategories: [String],
        userCategories: [String],
        aiTags: [String],
        userTags: [String]
    ) {
        // AI와 사용자 선택이 같으면 기록할 필요 없음
        let catChanged = Set(aiCategories) != Set(userCategories)
        let tagChanged = Set(aiTags) != Set(userTags)
        guard catChanged || tagChanged else { return }

        let correction = UserCorrection(
            entryContent: content,
            aiSuggestedCategories: aiCategories,
            userSelectedCategories: userCategories,
            aiSuggestedTags: aiTags,
            userSelectedTags: userTags
        )
        repository.addCorrection(correction)

        // 키워드 자동 추가: 사용자가 수정한 카테고리에 관련 키워드 추가
        autoAddKeywords(content: content, userCategories: userCategories, aiCategories: aiCategories)
    }

    // MARK: - 수정 이력 기반 보정

    func adjustCategories(text: String, candidates: [String]) -> [String]? {
        guard let corrections = try? repository.fetchRecentCorrections(limit: 50) else { return nil }

        // 유사 텍스트 패턴 검색
        let tokens = extractTokens(from: text)
        var bestMatch: UserCorrection?
        var bestScore = 0

        for correction in corrections {
            let corrTokens = extractTokens(from: correction.entryContent)
            let overlap = Set(tokens).intersection(Set(corrTokens)).count
            if overlap > bestScore && overlap >= 2 {
                bestScore = overlap
                bestMatch = correction
            }
        }

        // 유사 패턴이 있으면 사용자가 선택했던 카테고리 반환
        if let match = bestMatch {
            return match.userSelectedCategories
        }
        return nil
    }

    // MARK: - few-shot 예시 생성 (LLM 프롬프트용)

    func fewShotExamples(limit: Int = 5) -> String {
        guard let corrections = try? repository.fetchRecentCorrections(limit: limit),
              !corrections.isEmpty else { return "" }

        let examples = corrections.map { c in
            let cats = c.userSelectedCategories.joined(separator: ", ")
            let tags = c.userSelectedTags.map { "#\($0)" }.joined(separator: " ")
            return "\"\(c.entryContent)\" → \(cats) \(tags)"
        }.joined(separator: "\n")

        return "Previous corrections:\n\(examples)\n"
    }

    // MARK: - 키워드 자동 추가

    private func autoAddKeywords(content: String, userCategories: [String], aiCategories: [String]) {
        let newCategories = Set(userCategories).subtracting(Set(aiCategories))
        guard !newCategories.isEmpty else { return }

        let tokens = extractTokens(from: content)
        guard !tokens.isEmpty else { return }

        for catName in newCategories {
            guard let category = findCategory(name: catName) else { continue }
            let existingKeywords = Set(category.keywords)
            let newKeywords = tokens.filter { !existingKeywords.contains($0) }

            for keyword in newKeywords.prefix(3) {
                if category.keywords.count < 50 {
                    category.keywords.append(keyword)
                }
            }
        }
        repository.saveContext()
    }

    private func findCategory(name: String) -> Category? {
        guard let categories = try? repository.fetchCategories() else { return nil }
        return categories.first { $0.name == name }
    }

    private func extractTokens(from text: String) -> [String] {
        text.split(separator: " ")
            .map { $0.trimmingCharacters(in: .punctuationCharacters) }
            .filter { $0.count >= 2 }
    }
}
