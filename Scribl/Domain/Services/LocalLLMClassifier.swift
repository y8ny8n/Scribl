import Foundation
import MLXLMCommon
import MLXLLM

final class LocalLLMClassifier: @unchecked Sendable {

    private var modelContainer: ModelContainer?

    // MARK: - 번들에서 모델 로드

    func loadModelIfNeeded(onProgress: @escaping @Sendable (Double) -> Void) async throws {
        guard modelContainer == nil else { return }

        guard let modelPath = Bundle.main.path(forResource: "MLXModel", ofType: nil) else {
            throw LLMError.modelNotFound
        }

        let modelURL = URL(fileURLWithPath: modelPath)
        let config = ModelConfiguration(directory: modelURL)

        let container = try await loadModelContainer(configuration: config) { progress in
            onProgress(progress.fractionCompleted)
        }

        modelContainer = container
    }

    var isModelLoaded: Bool {
        modelContainer != nil
    }

    // MARK: - 텍스트 분류

    func classify(
        text: String,
        categoryInfos: [(name: String, keywords: [String])],
        today: Date = Date()
    ) async throws -> LLMClassifyResult {
        guard let container = modelContainer else {
            throw LLMError.modelNotLoaded
        }

        // 매번 새 세션 생성 (KV 캐시 누적 방지)
        let session = ChatSession(
            container,
            generateParameters: GenerateParameters(
                maxKVSize: 512,
                kvBits: 4,
                kvGroupSize: 64,
                temperature: 0.1
            )
        )

        let userTagsList = categoryInfos.map(\.name).joined(separator: ", ")

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let todayStr = formatter.string(from: today)
        let tomorrow = tomorrowStr(from: today)

        let prompt = """
        /no_think
        너는 메모 분석기다. 사용자가 정의한 태그 목록을 참고하여 텍스트를 분석하고 오직 JSON으로만 응답해라.

        [사용자 태그 목록]
        \(userTagsList)

        [분류 규칙]
        1. tags: 위 [사용자 태그 목록] 중에서 문맥에 맞는 것을 모두 찾아 배열로 출력해라 (최대 3개). 목록에 없으면 빈 배열 []을 출력해라.
        2. keywords: 텍스트에 포함된 핵심 단어를 배열로 추출해라 (최대 3개).
        3. amount: 금액은 숫자만 기입해라 (월급 400=4000000, 커피 5=5000, 치킨 2=20000, 1.5=15000). 없으면 null.
        4. mood: 명시적인 감정 표현이 있을 때만 이모지 1개를 기입해라. 없으면 null.
        5. date: 날짜 정보가 있다면 'YYYY-MM-DD' 형식으로 기입해라 (오늘: \(todayStr) 기준). 없으면 null.
        6. newTag: 사용자 태그 목록에 어울리는게 없으면 새 태그 이름을 제안해라(예: 건강, 수입, 구독, 교통). 없으면 null.

        [일정 vs 할일 vs 버킷리스트 구분 규칙]
        - 일정: 구체적 날짜/시간 있는 약속. "내일 3시 회의", "4/20 병원"
        - 할일: 해야 할 작업. 시간 고정 없음. "세금 납부", "책 반납", "장보기", "벚꽃 보기"
        - 버킷리스트: 욕구/꿈. "~싶다"/"싶어" 포함. "제주도 가고싶다", "피아노 배우고싶어"
        - 애매하면 할일 우선. "싶다/싶어" 있으면 버킷리스트.

        입력: "월급 400 들어옴! 바로 적금 넣어야지"
        출력: {"tags":["기록"],"keywords":["월급","적금"],"amount":4000000,"mood":"😊","date":null,"newTag":"수입"}

        입력: "내일 장애인들모임 7시"
        출력: {"tags":["일정"],"keywords":["모임","7시"],"amount":null,"mood":null,"date":"\(tomorrow)","newTag":null}

        입력: "피곤해 죽겠네 진짜"
        출력: {"tags":["감정"],"keywords":["피곤"],"amount":null,"mood":"😴","date":null,"newTag":null}

        입력: "치킨 18000원 맛있다"
        출력: {"tags":["소비","음식"],"keywords":["치킨"],"amount":18000,"mood":"😊","date":null,"newTag":null}

        입력: "내일 3시 병원 예방접종"
        출력: {"tags":["일정"],"keywords":["병원","예방접종"],"amount":null,"mood":null,"date":"\(tomorrow)","newTag":"건강"}

        입력: "5/28일 동호회 모임"
        출력: {"tags":["일정"],"keywords":["동호회","모임"],"amount":null,"mood":null,"date":"2026-05-28","newTag":null}

        입력: "4/20 연차"
        출력: {"tags":["일정"],"keywords":["연차"],"amount":null,"mood":null,"date":"2026-04-20","newTag":null}

        입력: "다음주 월요일 미팅"
        출력: {"tags":["일정"],"keywords":["미팅"],"amount":null,"mood":null,"date":null,"newTag":null}

        입력: "세금 납부 까먹지 말자"
        출력: {"tags":["할일"],"keywords":["세금","납부"],"amount":null,"mood":null,"date":null,"newTag":null}

        입력: "벚꽃 보기"
        출력: {"tags":["할일"],"keywords":["벚꽃"],"amount":null,"mood":null,"date":null,"newTag":null}

        입력: "제주도 여행 가고싶어"
        출력: {"tags":["버킷리스트"],"keywords":["제주도","여행"],"amount":null,"mood":null,"date":null,"newTag":null}

        입력: "피아노 배우고싶다"
        출력: {"tags":["버킷리스트"],"keywords":["피아노"],"amount":null,"mood":null,"date":null,"newTag":null}

        입력: "\(text)"
        출력:
        """

        var response = try await session.respond(to: prompt)
        await session.clear() // KV 캐시 즉시 해제

        // <think>...</think> 블록 제거
        if let thinkEnd = response.range(of: "</think>") {
            response = String(response[thinkEnd.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
        }

        print("[Scribl] LLM 응답: \(response)")
        return parseJSONResponse(response, validNames: categoryInfos.map(\.name), today: today)
    }

    // MARK: - 일정 여부 재검증 (YES/NO)

    /// LLM에게 "이 문장이 진짜 일정인지" 물어봄
    func verifyIsSchedule(text: String) async throws -> Bool {
        guard let container = modelContainer else {
            throw LLMError.modelNotLoaded
        }

        let session = ChatSession(
            container,
            generateParameters: GenerateParameters(
                maxKVSize: 256,
                kvBits: 4,
                kvGroupSize: 64,
                temperature: 0.0  // 확정적 답변
            )
        )

        let prompt = """
        /no_think
        다음 한국어 문장이 '일정'인지 판단해라.

        [일정의 정의]
        - 미래의 특정 시점에 할 약속/계획/예정된 이벤트
        - 날짜나 시간이 언급된 경우
        - 예: "내일 3시 미팅", "5/28 동호회 모임", "다음주 병원"

        [일정이 아닌 것]
        - 과거 기록: "어제 친구 만남"
        - 단순 할일: "세금 납부하기"
        - 감정/상태: "피곤하다"
        - 단순 기록: "점심 먹었다"

        [답변 형식]
        오직 YES 또는 NO 한 단어로만 답해. 설명 하지 마.

        문장: "치킨 18000원 맛있다"
        답: NO

        문장: "5/28 동호회 모임"
        답: YES

        문장: "피곤해"
        답: NO

        문장: "내일 3시 병원"
        답: YES

        문장: "\(text)"
        답:
        """

        var response = try await session.respond(to: prompt)
        await session.clear()

        if let thinkEnd = response.range(of: "</think>") {
            response = String(response[thinkEnd.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
        }

        let cleaned = response.uppercased().trimmingCharacters(in: .whitespacesAndNewlines)
        print("[Scribl] 일정 검증 응답: \(cleaned)")

        // "YES"가 포함되고 "NO"가 없으면 일정
        return cleaned.contains("YES") && !cleaned.hasPrefix("NO")
    }

    // MARK: - 일정 추출 (2단계 프롬프트)

    func extractSchedule(text: String, today: Date = Date()) async throws -> ScheduleInfo? {
        guard let container = modelContainer else {
            throw LLMError.modelNotLoaded
        }

        let session = ChatSession(
            container,
            generateParameters: GenerateParameters(
                maxKVSize: 512,
                kvBits: 4,
                kvGroupSize: 64,
                temperature: 0.1
            )
        )

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let todayStr = formatter.string(from: today)
        let calendar = Calendar.current
        let tomorrow = formatter.string(from: calendar.date(byAdding: .day, value: 1, to: today)!)
        let dayAfter = formatter.string(from: calendar.date(byAdding: .day, value: 2, to: today)!)

        // 날짜 참조표 계산 (한국식: 월요일이 주 시작, 일요일이 주 마지막)
        let weekdayNames = ["월", "화", "수", "목", "금", "토", "일"]
        // calendar.component(.weekday): 일=1, 월=2, ..., 토=7
        // Monday-first index로 변환: 월=0, 화=1, ..., 일=6
        let sunFirst = calendar.component(.weekday, from: today)  // 1~7
        let todayWeekday = (sunFirst == 1) ? 6 : (sunFirst - 2)  // 월요일 시작

        // 이번 주 각 요일 날짜 (월~일)
        var thisWeekDates: [String] = []
        for i in 0..<7 {
            let diff = i - todayWeekday
            let date = calendar.date(byAdding: .day, value: diff, to: today)!
            thisWeekDates.append("\(weekdayNames[i])=\(formatter.string(from: date))")
        }
        // 다음 주 각 요일
        var nextWeekDates: [String] = []
        for i in 0..<7 {
            let diff = (7 - todayWeekday) + i
            let date = calendar.date(byAdding: .day, value: diff, to: today)!
            nextWeekDates.append("다음주\(weekdayNames[i])=\(formatter.string(from: date))")
        }

        // 이번 달 / 다음 달 "N일" 참조
        let thisMonth = calendar.component(.month, from: today)
        let thisYear = calendar.component(.year, from: today)
        let dayOfMonth = calendar.component(.day, from: today)

        let monthRefDate: String
        let monthRefComment: String
        // 예: "15일"이 오늘 이전이면 다음 달 15일, 이후면 이번 달 15일
        let sampleDay = 15
        if dayOfMonth >= sampleDay {
            let next = calendar.date(byAdding: .month, value: 1, to: today)!
            let comp = DateComponents(year: calendar.component(.year, from: next), month: calendar.component(.month, from: next), day: sampleDay)
            monthRefDate = formatter.string(from: calendar.date(from: comp)!)
            monthRefComment = "(다음달)"
        } else {
            let comp = DateComponents(year: thisYear, month: thisMonth, day: sampleDay)
            monthRefDate = formatter.string(from: calendar.date(from: comp)!)
            monthRefComment = "(이번달)"
        }

        let saturdayStr = thisWeekDates[5].components(separatedBy: "=").last ?? todayStr
        let sundayStr = thisWeekDates[6].components(separatedBy: "=").last ?? todayStr
        let fridayStr = thisWeekDates[4].components(separatedBy: "=").last ?? todayStr

        let prompt = """
        /no_think
        너는 한국어 구어체에 특화된 일정 추출 전문가다. 사용자의 문장에서 날짜와 시간을 추론하여 오직 아래의 JSON 형식으로만 출력해라.

        [현재 기준 시간]
        - 오늘 날짜: \(todayStr)
        - 오늘 요일: \(weekdayNames[todayWeekday])요일

        [이번 주 요일별 날짜]
        \(thisWeekDates.joined(separator: ", "))

        [다음 주 요일별 날짜]
        \(nextWeekDates.joined(separator: ", "))

        [규칙 1: 날짜(Date) 추론]
        - 명시적 날짜: "4/18", "4월 18일" -> 해당 년도의 YYYY-MM-DD로 변환.
        - 상대적 날짜: "오늘"(기준일), "내일"(+1일), "모레"(+2일).
        - 요일 표현: "이번주 토요일", "다음주 수요일" -> 기준일 바탕으로 가장 가까운 해당 요일.
        - 주말: "이번 주말" -> 다가오는 토요일.
        - 날짜 언급이 아예 없으면 '오늘'로 간주.

        [규칙 2: 시간(Time) 추론 및 isAllDay 설정]
        - 시간 정보 없음 (예: "내일 본가 가기", "4/20 연차")
          -> isAllDay: true, startTime: "YYYY-MM-DDT00:00", endTime: "YYYY-MM-DDT23:59"
        - 시간 범위 (예: "2시~4시 회의", "오후 1시부터 3시")
          -> isAllDay: false, startTime과 endTime을 입력에 맞춰 각각 설정
        - 시작 시간만 (예: "저녁 7시 약속", "내일 3시 미용실")
          -> isAllDay: false, startTime: 입력 시간, endTime: +1시간
        - 시간대 힌트: "아침"(09:00), "점심"(12:00), "저녁"(18:00), "밤"(21:00)
        - 오전/오후 모호한 숫자(예: "7시 약속"): 약속/모임은 보통 오후(19:00)로 간주.

        [출력 형식]
        오직 JSON만 출력하고 다른 설명은 하지 마라.

        입력: "4/20 7시 강남역 약속"
        출력: {"title":"강남역 약속","isAllDay":false,"startTime":"2026-04-20T19:00","endTime":"2026-04-20T20:00"}

        입력: "내일 친구랑 점심 먹기"
        출력: {"title":"친구랑 점심 먹기","isAllDay":false,"startTime":"\(tomorrow)T12:00","endTime":"\(tomorrow)T13:00"}

        입력: "이번주 일요일 2시부터 4시 스터디"
        출력: {"title":"스터디","isAllDay":false,"startTime":"\(sundayStr)T14:00","endTime":"\(sundayStr)T16:00"}

        입력: "모레 하루종일 비온대 집콕"
        출력: {"title":"집콕","isAllDay":true,"startTime":"\(dayAfter)T00:00","endTime":"\(dayAfter)T23:59"}

        입력: "오늘 저녁 7시 운동"
        출력: {"title":"운동","isAllDay":false,"startTime":"\(todayStr)T19:00","endTime":"\(todayStr)T20:00"}

        입력: "이번 주말 캠핑"
        출력: {"title":"캠핑","isAllDay":true,"startTime":"\(saturdayStr)T00:00","endTime":"\(saturdayStr)T23:59"}

        입력: "다음주 수요일 점심 12시 약속"
        출력: {"title":"점심 약속","isAllDay":false,"startTime":"\(nextWeekDates[2].components(separatedBy: "=").last ?? todayStr)T12:00","endTime":"\(nextWeekDates[2].components(separatedBy: "=").last ?? todayStr)T13:00"}

        입력: "이번주 금요일 회의"
        출력: {"title":"회의","isAllDay":true,"startTime":"\(fridayStr)T00:00","endTime":"\(fridayStr)T23:59"}

        입력: "15일에 카드값 결제"
        출력: {"title":"카드값 결제","isAllDay":true,"startTime":"\(monthRefDate)T00:00","endTime":"\(monthRefDate)T23:59"}

        입력: "\(text)"
        출력:
        """

        var response = try await session.respond(to: prompt)
        await session.clear()

        if let thinkEnd = response.range(of: "</think>") {
            response = String(response[thinkEnd.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
        }

        print("[Scribl] 일정 LLM 응답: \(response)")
        var info = parseScheduleJSON(response)

        // 요일/주 표현 코드에서 직접 보정 (LLM 불안정성 대응)
        if var corrected = info {
            corrected = overrideWithCodeCalculation(info: corrected, text: text, today: today)
            info = corrected
        }
        return info
    }

    /// 사용자 텍스트에서 요일/주 표현을 파싱해 LLM 결과를 덮어씀
    private func overrideWithCodeCalculation(info: ScheduleInfo, text: String, today: Date) -> ScheduleInfo {
        let calendar = Calendar.current

        // Monday-first index
        let sunFirst = calendar.component(.weekday, from: today)
        let todayWeekday = (sunFirst == 1) ? 6 : (sunFirst - 2)

        let weekdayMap: [(pattern: String, index: Int)] = [
            ("월요일", 0), ("화요일", 1), ("수요일", 2), ("목요일", 3),
            ("금요일", 4), ("토요일", 5), ("일요일", 6),
            ("월욜", 0), ("화욜", 1), ("수욜", 2), ("목욜", 3),
            ("금욜", 4), ("토욜", 5), ("일욜", 6),
        ]

        var targetDate: Date? = nil

        // "이번 주말" → 다가오는 토요일
        if text.contains("주말") {
            let diff = 5 - todayWeekday  // 토요일 = idx 5
            let offset = diff >= 0 ? diff : diff + 7  // 이미 지났으면 다음 주 토요일
            targetDate = calendar.date(byAdding: .day, value: offset, to: today)
        }

        if targetDate == nil {
            for (pattern, idx) in weekdayMap {
                if text.contains(pattern) {
                    let isNextWeek = text.contains("다음주") || text.contains("담주") || text.contains("내주") || text.contains("다다음주")
                    if isNextWeek {
                        let diff = (7 - todayWeekday) + idx
                        targetDate = calendar.date(byAdding: .day, value: diff, to: today)
                    } else {
                        // 이번주 또는 요일만
                        let diff = idx - todayWeekday
                        targetDate = calendar.date(byAdding: .day, value: diff, to: today)
                    }
                    break
                }
            }
        }

        // "오늘", "내일", "모레", "4/18" 등은 LLM에 맡김

        guard let target = targetDate else { return info }

        // 날짜만 바꾸고 시간은 원본 유지
        let startTime = combineDateTime(date: target, time: info.startTime)
        let endTime = combineDateTime(date: target, time: info.endTime)

        print("[Scribl] 요일 보정: LLM→\(info.startTime) / 코드→\(startTime)")

        return ScheduleInfo(
            title: info.title,
            isAllDay: info.isAllDay,
            startTime: startTime,
            endTime: endTime
        )
    }

    private func combineDateTime(date: Date, time: Date) -> Date {
        let calendar = Calendar.current
        let dateComp = calendar.dateComponents([.year, .month, .day], from: date)
        let timeComp = calendar.dateComponents([.hour, .minute], from: time)
        var combined = DateComponents()
        combined.year = dateComp.year
        combined.month = dateComp.month
        combined.day = dateComp.day
        combined.hour = timeComp.hour
        combined.minute = timeComp.minute
        return calendar.date(from: combined) ?? date
    }

    private func parseScheduleJSON(_ response: String) -> ScheduleInfo? {
        guard let jsonStr = extractFirstJSON(response) else { return nil }
        guard let data = jsonStr.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }

        let title = json["title"] as? String ?? "일정"
        let isAllDay = json["isAllDay"] as? Bool ?? false

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm"

        guard let startStr = json["startTime"] as? String,
              let startTime = formatter.date(from: startStr) else {
            return nil
        }

        let endTime: Date
        if let endStr = json["endTime"] as? String, let parsed = formatter.date(from: endStr) {
            endTime = parsed
        } else {
            endTime = Calendar.current.date(byAdding: .hour, value: 1, to: startTime) ?? startTime
        }

        return ScheduleInfo(title: title, isAllDay: isAllDay, startTime: startTime, endTime: endTime)
    }

    // MARK: - JSON 응답 파싱

    private func parseJSONResponse(_ response: String, validNames: [String], today: Date) -> LLMClassifyResult {
        // 응답에서 첫 번째 { ... } 블록 추출
        guard let jsonStr = extractFirstJSON(response) else {
            print("[Scribl] JSON 블록 추출 실패")
            return emptyResult()
        }

        print("[Scribl] 파싱할 JSON: \(jsonStr)")

        guard let data = jsonStr.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            print("[Scribl] JSON 파싱 실패")
            return emptyResult()
        }

        // tags → 우리 앱의 categories
        var categoryNames: [String] = []
        if let tagsArray = json["tags"] as? [String] {
            categoryNames = tagsArray.filter { validNames.contains($0) }
        }

        // keywords
        var keywords: [String] = []
        if let kwArray = json["keywords"] as? [String] {
            keywords = kwArray
        }

        // amount (숫자 또는 null)
        var amount: Double? = nil
        if let num = json["amount"] as? Double {
            amount = num
        } else if let num = json["amount"] as? Int {
            amount = Double(num)
        }

        // mood (이모지 또는 null)
        var mood: String? = nil
        if let moodStr = json["mood"] as? String, !moodStr.isEmpty {
            let emoji = moodStr.unicodeScalars.filter { s in
                (0x1F600...0x1F64F).contains(s.value) || (0x1F300...0x1F5FF).contains(s.value) ||
                (0x1F680...0x1F6FF).contains(s.value) || (0x1F900...0x1F9FF).contains(s.value) ||
                (0x2600...0x26FF).contains(s.value) || (0x2700...0x27BF).contains(s.value)
            }
            if !emoji.isEmpty { mood = String(String.UnicodeScalarView(emoji)) }
        }

        // date (YYYY-MM-DD 또는 null)
        var recordDate: Date? = nil
        if let dateStr = json["date"] as? String, !dateStr.isEmpty {
            let formatter = DateFormatter()
            for format in ["yyyy-MM-dd", "yyyy-M-d"] {
                formatter.dateFormat = format
                if let date = formatter.date(from: dateStr) {
                    recordDate = date
                    break
                }
            }
        }

        // newTag (기존 newCategory 자리)
        var newCategory: String? = nil
        if let newTag = json["newTag"] as? String, !newTag.isEmpty, newTag.count <= 10 {
            newCategory = newTag
        }

        return LLMClassifyResult(
            keywords: keywords,
            categoryNames: categoryNames,
            tagNames: [],  // 새 프롬프트에서 태그는 LLM이 제안 안 함
            mood: mood,
            amount: amount,
            recordDate: recordDate,
            newCategory: newCategory,
            success: !categoryNames.isEmpty
        )
    }

    private func extractFirstJSON(_ text: String) -> String? {
        guard let startIdx = text.firstIndex(of: "{") else { return nil }

        var depth = 0
        var endIdx: String.Index? = nil

        for idx in text[startIdx...].indices {
            let char = text[idx]
            if char == "{" { depth += 1 }
            else if char == "}" {
                depth -= 1
                if depth == 0 {
                    endIdx = idx
                    break
                }
            }
        }

        guard let end = endIdx else { return nil }
        return String(text[startIdx...end])
    }

    private func emptyResult() -> LLMClassifyResult {
        LLMClassifyResult(
            keywords: [], categoryNames: [], tagNames: [],
            mood: nil, amount: nil, recordDate: nil,
            newCategory: nil, success: false
        )
    }

    // 응답에서 "key:" 뒤의 값을 모두 찾아 반환 (마지막 비어있지 않은 값 사용)
    private func findAllValues(for key: String, in response: String) -> [String] {
        var results: [String] = []
        let pattern = "(?i)(?:\\*\\*)?\(key)(?:\\*\\*)?\\s*:"
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let matches = regex.matches(in: response, range: NSRange(response.startIndex..., in: response))

        for match in matches {
            guard let range = Range(match.range, in: response) else { continue }
            let after = String(response[range.upperBound...])
            let value = extractUntilPipeOrNewline(after)
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                results.append(trimmed)
            }
        }
        return results
    }

    private func extractUntilPipeOrNewline(_ text: String) -> String {
        if let i = text.firstIndex(of: "|") { return String(text[..<i]) }
        if let i = text.firstIndex(where: { $0.isNewline }) { return String(text[..<i]) }
        return text
    }

    private func tomorrowStr(from today: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: Calendar.current.date(byAdding: .day, value: 1, to: today)!)
    }

    private func dayAfterTomorrowStr(from today: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: Calendar.current.date(byAdding: .day, value: 2, to: today)!)
    }
}

struct LLMClassifyResult {
    let keywords: [String]
    let categoryNames: [String]
    let tagNames: [String]
    let mood: String?
    let amount: Double?
    let recordDate: Date?
    let newCategory: String?
    let success: Bool
}

enum LLMError: Error {
    case modelNotLoaded
    case modelNotFound
}

struct ScheduleInfo {
    let title: String
    let isAllDay: Bool
    let startTime: Date
    let endTime: Date
}
