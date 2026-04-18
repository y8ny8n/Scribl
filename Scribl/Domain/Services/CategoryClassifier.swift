import Foundation
import NaturalLanguage
import SwiftData

struct ClassificationResult {
    let categories: [Category]
    let amount: Double?
    let mood: String?
    let confidence: Double
}

final class CategoryClassifier {

    private let tagger = NLTagger(tagSchemes: [.sentimentScore, .tokenType])

    func classify(text: String, categories: [Category]) -> ClassificationResult {
        let amount = extractAmount(from: text)
        let detectedMood = detectMood(from: text)

        // 감정 분석 (NaturalLanguage sentiment)
        let sentiment = analyzeSentiment(text: text)
        let isEmotional = abs(sentiment) > 0.3 || detectedMood != nil

        // 각 카테고리별 점수 계산
        var scores: [(category: Category, score: Double)] = []

        for category in categories {
            var score = Double(keywordMatchScore(text: text, keywords: category.keywords))

            // 금액 패턴 → 소비 부스트
            if category.categoryType == .spending, let amount, amount > 0 {
                score += 3.0
            }

            // 감정 카테고리 부스트
            if category.categoryType == .emotion && isEmotional {
                score += 2.0
            }

            // 음식 관련 시간대 부스트 (11-13시, 17-20시)
            if category.categoryType == .food && isNearMealTime() && score > 0 {
                score += 0.5
            }

            // NLEmbedding 유사도 (의미 기반 매칭)
            let semanticScore = semanticSimilarity(text: text, keywords: category.keywords)
            score += semanticScore * 2.0

            if score > 0.5 {
                scores.append((category, score))
            }
        }

        // 점수 높은 순 정렬, 상위 카테고리들 반환 (점수 > 최고점의 40%)
        scores.sort { $0.score > $1.score }

        var matched: [Category] = []
        if let topScore = scores.first?.score {
            let threshold = topScore * 0.4
            matched = scores.filter { $0.score >= threshold }.map(\.category)
        }

        // 매칭 없으면 "기록"으로 fallback
        if matched.isEmpty, let record = categories.first(where: { $0.categoryType == .record }) {
            matched = [record]
        }

        let confidence = scores.first.map { min($0.score * 0.25, 0.95) } ?? 0.1
        return ClassificationResult(categories: matched, amount: amount, mood: detectedMood, confidence: confidence)
    }

    // MARK: - NaturalLanguage 감정 분석

    private func analyzeSentiment(text: String) -> Double {
        tagger.string = text
        let (sentiment, _) = tagger.tag(at: text.startIndex, unit: .paragraph, scheme: .sentimentScore)
        return Double(sentiment?.rawValue ?? "0") ?? 0
    }

    // MARK: - NLEmbedding 의미 유사도

    private func semanticSimilarity(text: String, keywords: [String]) -> Double {
        guard let embedding = NLEmbedding.wordEmbedding(for: .korean) else { return 0 }

        // 텍스트에서 명사/동사 토큰 추출
        let tokens = extractTokens(from: text)
        guard !tokens.isEmpty, !keywords.isEmpty else { return 0 }

        var totalSimilarity: Double = 0
        var comparisons = 0

        for token in tokens {
            guard embedding.contains(token) else { continue }
            for keyword in keywords {
                guard embedding.contains(keyword) else { continue }
                let distance = embedding.distance(between: token, and: keyword)
                // distance가 작을수록 유사 (0~2 범위) → 유사도로 변환
                let similarity = max(0, 1.0 - distance / 2.0)
                if similarity > 0.4 {
                    totalSimilarity += similarity
                }
                comparisons += 1
            }
        }

        return comparisons > 0 ? totalSimilarity / Double(comparisons) : 0
    }

    private func extractTokens(from text: String) -> [String] {
        let tokenizer = NLTokenizer(unit: .word)
        tokenizer.string = text
        var tokens: [String] = []
        tokenizer.enumerateTokens(in: text.startIndex..<text.endIndex) { range, _ in
            let token = String(text[range])
            if token.count >= 2 {
                tokens.append(token)
            }
            return true
        }
        return tokens
    }

    // MARK: - 기분 감지

    private func detectMood(from text: String) -> String? {
        let moodPatterns: [(keywords: [String], emoji: String)] = [
            (["행복", "기쁘", "좋았", "좋다", "신나", "최고", "대박", "굿"], "😊"),
            (["슬프", "우울", "눈물", "울었", "힘들", "속상", "서운"], "😢"),
            (["화나", "짜증", "열받", "빡치", "싫", "최악", "별로"], "😡"),
            (["피곤", "졸리", "지치", "녹초", "힘빠"], "😴"),
            (["설레", "두근", "기대", "사랑", "좋아해"], "🥰"),
            (["걱정", "불안", "초조", "긴장", "무서"], "😰"),
            (["뿌듯", "성취", "해냈", "완료", "성공", "운동"], "💪"),
            (["재밌", "웃기", "ㅋㅋ", "ㅎㅎ", "꿀잼", "축하"], "🎉"),
        ]

        let lowered = text.lowercased()
        for (keywords, emoji) in moodPatterns {
            for keyword in keywords {
                if lowered.contains(keyword) {
                    return emoji
                }
            }
        }
        return nil
    }

    // MARK: - 키워드 매칭

    // 오탐 방지용 제외 패턴: "생각보다", "생각외로" 등에서 "생각"이 잡히는 것 방지
    private let falsePositivePatterns: [String: [String]] = [
        "생각": ["생각보다", "생각외", "생각만큼", "생각처럼", "생각과는"],
        "먹": ["먹을만", "먹히"],
    ]

    private func keywordMatchScore(text: String, keywords: [String]) -> Int {
        let lowered = text.lowercased()
        var score = 0
        for keyword in keywords {
            let kw = keyword.lowercased()
            guard lowered.contains(kw) else { continue }

            // 제외 패턴 체크
            if let exclusions = falsePositivePatterns[kw] {
                let isFalsePositive = exclusions.contains { lowered.contains($0) }
                if isFalsePositive { continue }
            }

            score += 1
        }
        return score
    }

    // MARK: - 금액 추출

    private func extractAmount(from text: String) -> Double? {
        let patterns: [(regex: String, multiplier: Double)] = [
            (#"(\d+(?:\.\d+)?)\s*만\s*원?"#, 10_000),
            (#"(\d{1,3}(?:,\d{3})+)\s*원?"#, 1),
            (#"(\d+)\s*원"#, 1),
        ]

        for (pattern, multiplier) in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern),
               let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
               let range = Range(match.range(at: 1), in: text) {
                let numberStr = String(text[range]).replacingOccurrences(of: ",", with: "")
                if let value = Double(numberStr) {
                    return value * multiplier
                }
            }
        }
        return nil
    }

    // MARK: - 시간대 판별

    private func isNearMealTime() -> Bool {
        let hour = Calendar.current.component(.hour, from: Date())
        return (11...13).contains(hour) || (17...20).contains(hour)
    }
}
