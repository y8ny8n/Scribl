import Foundation

/// 0.1초 이내에 끝나는 가벼운 규칙 기반 1차 분류기
/// NSDataDetector + 정규식 + 키워드 매칭
/// LLM 완료 전까지 사용자에게 "가승인" 결과를 즉시 보여주기 위함
struct FastRuleResult {
    var categoryType: CategoryType? = nil
    var amount: Double? = nil
    var detectedDate: Date? = nil
    var mood: String? = nil
}

enum FastRuleClassifier {

    static func analyze(_ text: String) -> FastRuleResult {
        var result = FastRuleResult()

        // 1. NSDataDetector로 날짜/금액 빠르게 감지
        detectDateAndAmount(in: text, into: &result)

        // 2. 정규식 보완 (한국어 금액 표현)
        if result.amount == nil {
            result.amount = extractKoreanAmount(from: text)
        }

        // 3. 카테고리 힌트 (키워드 기반 - 아주 가벼운 수준만)
        result.categoryType = detectCategoryType(text: text, hasAmount: result.amount != nil, hasDate: result.detectedDate != nil)

        // 4. 기분 (이모지 키워드)
        result.mood = detectMood(text: text)

        return result
    }

    // MARK: - NSDataDetector

    private static func detectDateAndAmount(in text: String, into result: inout FastRuleResult) {
        let types: NSTextCheckingResult.CheckingType = [.date, .phoneNumber]
        guard let detector = try? NSDataDetector(types: types.rawValue) else { return }

        let range = NSRange(text.startIndex..., in: text)
        let matches = detector.matches(in: text, range: range)

        for match in matches {
            if match.resultType == .date, let date = match.date {
                result.detectedDate = date
            }
        }
    }

    // MARK: - 한국식 금액 추출

    private static func extractKoreanAmount(from text: String) -> Double? {
        // "5500원", "3만원", "1.5만원", "400 만원"
        let patterns: [(regex: String, multiplier: Double)] = [
            (#"(\d+(?:\.\d+)?)\s*만\s*원"#, 10_000),
            (#"(\d{1,3}(?:,\d{3})+)\s*원"#, 1),
            (#"(\d+)\s*원"#, 1),
        ]

        for (pattern, multiplier) in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern),
               let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
               let range = Range(match.range(at: 1), in: text) {
                let numStr = String(text[range]).replacingOccurrences(of: ",", with: "")
                if let value = Double(numStr) {
                    return value * multiplier
                }
            }
        }
        return nil
    }

    // MARK: - 카테고리 힌트

    private static func detectCategoryType(text: String, hasAmount: Bool, hasDate: Bool) -> CategoryType? {
        let lowered = text.lowercased()

        // 1. 명확한 일정 패턴 (날짜/시간 + 미래 표현)
        let futureHints = ["내일", "모레", "다음주", "담주", "예약", "약속", "미팅", "회의"]
        if futureHints.contains(where: { lowered.contains($0) }) {
            return .schedule
        }
        if hasDate && containsTimePattern(text) {
            return .schedule
        }

        // 2. 금액 있음 → 소비
        if hasAmount {
            return .spending
        }

        // 3. 감정 키워드
        let emotionHints = ["피곤", "슬프", "행복", "짜증", "신나", "우울", "화나", "좋았", "힘들"]
        if emotionHints.contains(where: { lowered.contains($0) }) {
            return .emotion
        }

        // 4. 음식 키워드
        let foodHints = ["먹었", "맛있", "점심", "저녁", "아침", "간식", "배달"]
        if foodHints.contains(where: { lowered.contains($0) }) {
            return .food
        }

        // 5. 할일 키워드
        let todoHints = ["해야", "까먹지", "잊지", "납부", "반납"]
        if todoHints.contains(where: { lowered.contains($0) }) {
            return .todo
        }

        // 6. 버킷리스트 키워드
        let bucketHints = ["싶다", "싶어", "가보고싶", "해보고싶"]
        if bucketHints.contains(where: { lowered.contains($0) }) {
            return .bucket
        }

        return nil  // LLM이 최종 판단
    }

    private static func containsTimePattern(_ text: String) -> Bool {
        if text.range(of: #"\d{1,2}\s*시"#, options: .regularExpression) != nil { return true }
        return text.contains("오전") || text.contains("오후") || text.contains("아침")
            || text.contains("저녁") || text.contains("밤")
    }

    // MARK: - 기분 감지

    private static func detectMood(text: String) -> String? {
        let patterns: [(keywords: [String], emoji: String)] = [
            (["행복", "기쁘", "좋았", "좋다", "신나", "최고"], "😊"),
            (["슬프", "우울", "눈물", "힘들", "속상"], "😢"),
            (["화나", "짜증", "열받", "빡치"], "😡"),
            (["피곤", "졸리", "지치"], "😴"),
            (["설레", "두근", "기대"], "🥰"),
            (["뿌듯", "성취", "해냈"], "💪"),
            (["ㅋㅋ", "ㅎㅎ", "꿀잼"], "🎉"),
        ]
        let lowered = text.lowercased()
        for (keywords, emoji) in patterns {
            if keywords.contains(where: { lowered.contains($0) }) {
                return emoji
            }
        }
        return nil
    }
}
