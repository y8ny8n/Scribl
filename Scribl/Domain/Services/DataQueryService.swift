import Foundation
import SwiftData

struct DataQueryResult {
    let answer: String
    let entries: [ScriblEntry]
}

final class DataQueryService {
    private let repository: EntryRepository
    private let llm: LocalLLMClassifier

    init(repository: EntryRepository, llm: LocalLLMClassifier) {
        self.repository = repository
        self.llm = llm
    }

    // MARK: - 자연어 질의

    func query(_ question: String) async -> DataQueryResult {
        // 1단계: 질문에서 쿼리 파라미터 추출
        let params = parseQuestionLocally(question)

        // 2단계: SwiftData 쿼리 실행
        let entries = executeQuery(params: params)

        // 3단계: 결과 포맷팅
        let answer = formatAnswer(question: question, params: params, entries: entries)

        return DataQueryResult(answer: answer, entries: entries)
    }

    // MARK: - 질문 파싱 (로컬, LLM 없이 빠르게)

    private func parseQuestionLocally(_ question: String) -> QueryParams {
        let lowered = question.lowercased()
        var params = QueryParams()

        // 기간 파싱
        let calendar = Calendar.current
        let now = Date()

        if lowered.contains("이번 달") || lowered.contains("이달") {
            params.startDate = calendar.date(from: calendar.dateComponents([.year, .month], from: now))
            params.endDate = calendar.date(byAdding: .month, value: 1, to: params.startDate!)
        } else if lowered.contains("지난 달") || lowered.contains("저번 달") {
            let lastMonth = calendar.date(byAdding: .month, value: -1, to: now)!
            params.startDate = calendar.date(from: calendar.dateComponents([.year, .month], from: lastMonth))
            params.endDate = calendar.date(from: calendar.dateComponents([.year, .month], from: now))
        } else if lowered.contains("이번 주") || lowered.contains("이주") {
            params.startDate = calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: now))
            params.endDate = calendar.date(byAdding: .weekOfYear, value: 1, to: params.startDate!)
        } else if lowered.contains("지난 주") || lowered.contains("저번 주") {
            let lastWeek = calendar.date(byAdding: .weekOfYear, value: -1, to: now)!
            params.startDate = calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: lastWeek))
            params.endDate = calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: now))
        } else if lowered.contains("오늘") {
            params.startDate = calendar.startOfDay(for: now)
            params.endDate = calendar.date(byAdding: .day, value: 1, to: params.startDate!)
        } else if lowered.contains("어제") {
            let yesterday = calendar.date(byAdding: .day, value: -1, to: now)!
            params.startDate = calendar.startOfDay(for: yesterday)
            params.endDate = calendar.startOfDay(for: now)
        } else {
            // 기본: 이번 달
            params.startDate = calendar.date(from: calendar.dateComponents([.year, .month], from: now))
            params.endDate = calendar.date(byAdding: .month, value: 1, to: params.startDate!)
        }

        // 카테고리 파싱
        let categoryKeywords: [(CategoryType, [String])] = [
            (.spending, ["소비", "지출", "돈", "얼마", "썼"]),
            (.food, ["음식", "먹", "밥", "식사", "뭐 먹"]),
            (.habit, ["운동", "습관", "얼마나"]),
            (.emotion, ["감정", "기분"]),
            (.schedule, ["일정", "약속", "예정"]),
            (.record, ["기록", "뭐 했"]),
            (.idea, ["아이디어"]),
        ]

        for (type, keywords) in categoryKeywords {
            if keywords.contains(where: { lowered.contains($0) }) {
                params.categoryType = type
                break
            }
        }

        // 태그 파싱 (#태그 또는 키워드)
        let tagPattern = try? NSRegularExpression(pattern: "#(\\S+)")
        if let regex = tagPattern {
            let matches = regex.matches(in: question, range: NSRange(question.startIndex..., in: question))
            for match in matches {
                if let range = Range(match.range(at: 1), in: question) {
                    params.tagName = String(question[range])
                }
            }
        }

        // 일반 키워드에서 태그 추정 (카페, 외식 등)
        let commonTags = ["카페", "외식", "배달", "교통", "쇼핑", "병원", "의료"]
        for tag in commonTags {
            if lowered.contains(tag) {
                params.tagName = tag
                break
            }
        }

        // 집계 방식
        if lowered.contains("얼마") || lowered.contains("합계") || lowered.contains("총") {
            params.aggregation = .sum
        } else if lowered.contains("몇 번") || lowered.contains("몇 회") || lowered.contains("자주") || lowered.contains("몇 건") {
            params.aggregation = .count
        } else {
            params.aggregation = .list
        }

        return params
    }

    // MARK: - 쿼리 실행

    private func executeQuery(params: QueryParams) -> [ScriblEntry] {
        guard let start = params.startDate, let end = params.endDate else { return [] }

        var descriptor = FetchDescriptor<ScriblEntry>(
            predicate: #Predicate<ScriblEntry> {
                $0.recordDate >= start && $0.recordDate < end
            },
            sortBy: [SortDescriptor(\.recordDate, order: .reverse)]
        )
        descriptor.fetchLimit = 200

        guard var entries = try? repository.fetchEntries() else { return [] }

        // 기간 필터 (repository가 날짜 필터 없이 반환할 수 있으므로)
        entries = entries.filter { $0.recordDate >= start && $0.recordDate < end }

        // 카테고리 필터
        if let type = params.categoryType {
            entries = entries.filter { entry in
                entry.categories.contains { $0.categoryType == type }
            }
        }

        // 태그 필터
        if let tagName = params.tagName {
            entries = entries.filter { entry in
                entry.tags.contains { $0.name.localizedCaseInsensitiveContains(tagName) }
            }
        }

        return entries
    }

    // MARK: - 결과 포맷팅

    private func formatAnswer(question: String, params: QueryParams, entries: [ScriblEntry]) -> String {
        if entries.isEmpty {
            return "해당 기간에 기록이 없어요."
        }

        let periodStr = formatPeriod(start: params.startDate, end: params.endDate)

        switch params.aggregation {
        case .sum:
            let total = entries.compactMap(\.amount).reduce(0, +)
            let tagStr = params.tagName.map { " #\($0)" } ?? ""
            let catStr = params.categoryType.map { categoryName(for: $0) } ?? ""
            return "\(periodStr) \(catStr)\(tagStr) 총 \(total.wonString) (\(entries.count)건)"

        case .count:
            let catStr = params.categoryType.map { categoryName(for: $0) } ?? "기록"
            return "\(periodStr) \(catStr) \(entries.count)건"

        case .list:
            let items = entries.prefix(10).map { entry in
                let date = entry.recordDate.shortDateString
                let cats = entry.categories.map(\.name).joined(separator: ",")
                var line = "[\(date)] \(entry.content)"
                if !cats.isEmpty { line += " (\(cats))" }
                if let amount = entry.amount { line += " \(amount.wonString)" }
                return line
            }.joined(separator: "\n")

            let more = entries.count > 10 ? "\n... 외 \(entries.count - 10)건" : ""
            return "\(periodStr) \(entries.count)건:\n\(items)\(more)"
        }
    }

    private func formatPeriod(start: Date?, end: Date?) -> String {
        guard let start else { return "" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ko_KR")
        formatter.dateFormat = "M월 d일"
        let startStr = formatter.string(from: start)
        if let end {
            let endStr = formatter.string(from: Calendar.current.date(byAdding: .day, value: -1, to: end) ?? end)
            return "\(startStr) ~ \(endStr)"
        }
        return startStr
    }

    private func categoryName(for type: CategoryType) -> String {
        switch type {
        case .spending: "소비"
        case .emotion: "감정"
        case .schedule: "일정"
        case .todo: "할일"
        case .bucket: "버킷리스트"
        case .record: "기록"
        case .habit: "습관"
        case .food: "음식"
        case .idea: "아이디어"
        case .custom: ""
        }
    }
}

// MARK: - 쿼리 파라미터

struct QueryParams {
    var startDate: Date?
    var endDate: Date?
    var categoryType: CategoryType?
    var tagName: String?
    var aggregation: Aggregation = .list

    enum Aggregation {
        case sum    // 금액 합계
        case count  // 건수
        case list   // 목록
    }
}
