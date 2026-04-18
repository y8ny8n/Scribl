import Foundation
import SwiftData
import Observation

@Observable
final class QuickEntryViewModel {
    // 입력 상태
    var inputText = ""
    var showDetail = false
    var selectedCategories: Set<UUID> = []
    var selectedMood: String?
    var selectedTags: [Tag] = []

    // AI 미리보기 (실시간, 키워드 기반)
    var suggestedCategories: [Category] = []
    var suggestedAmount: Double?
    var suggestedMood: String?

    // AI 분류 상태
    var isClassifying = false
    var isModelLoading = false
    var modelLoadProgress: Double = 0

    // 토스트 상태
    var showToast = false
    var lastSavedEntry: ScriblEntry?
    var lastAIResult: AIResult?
    var processingEntryIDs: Set<UUID> = []  // 백그라운드 AI 분석 중인 엔트리

    // 새 카테고리 제안
    var showNewCategoryAlert = false
    var suggestedNewCategoryName: String?
    var pendingSaveContent: String?
    var pendingAIResult: AIResult?

    // 저장 완료
    var isSaved = false

    private let classifier = CategoryClassifier()
    private let llm = LocalLLMClassifier()
    private let repository: EntryRepository
    var processingState: ProcessingState?
    private var _learner: ClassificationLearner?
    private var learner: ClassificationLearner {
        if let l = _learner { return l }
        let l = ClassificationLearner(repository: repository)
        _learner = l
        return l
    }
    private var classifyTask: DispatchWorkItem?
    private var cachedCategories: [Category]?

    init(repository: EntryRepository) {
        self.repository = repository
    }

    var categories: [Category] {
        if let cached = cachedCategories { return cached }
        let fetched = (try? repository.fetchCategories()) ?? []
        cachedCategories = fetched
        return fetched
    }

    func invalidateCategoryCache() {
        cachedCategories = nil
    }

    func toggleCategory(_ category: Category) {
        if selectedCategories.contains(category.id) {
            selectedCategories.remove(category.id)
        } else {
            selectedCategories.insert(category.id)
        }
    }

    func isCategorySelected(_ category: Category) -> Bool {
        selectedCategories.contains(category.id)
    }

    // MARK: - 실시간 키워드 미리보기

    func classifyInput() {
        classifyTask?.cancel()
        guard !inputText.trimmingCharacters(in: .whitespaces).isEmpty else {
            suggestedCategories = []
            suggestedAmount = nil
            suggestedMood = nil
            return
        }
        let task = DispatchWorkItem { [weak self] in
            guard let self, !self.inputText.trimmingCharacters(in: .whitespaces).isEmpty else { return }
            let result = self.classifier.classify(text: self.inputText, categories: self.categories)
            self.suggestedAmount = result.amount
            self.suggestedMood = result.mood
        }
        classifyTask = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: task)
    }

    // MARK: - 저장

    func saveEntry() {
        let trimmed = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        // 사용자가 직접 카테고리 선택한 경우 → 즉시 저장 (AI 건너뜀)
        if !selectedCategories.isEmpty {
            let finalCategories = categories.filter { selectedCategories.contains($0.id) }
            performSave(content: trimmed, aiResult: AIResult(
                categories: finalCategories, tags: selectedTags, keywords: [],
                mood: nil, amount: nil, recordDate: nil, newCategory: nil
            ))
            return
        }

        // ⚡️ Step 1: FastRuleClassifier로 0.1초 내 가승인 분류
        let fastResult = FastRuleClassifier.analyze(trimmed)
        let fastCategories = mapFastResultToCategories(fastResult)

        let quickAIResult = AIResult(
            categories: fastCategories,
            tags: selectedTags,
            keywords: [],
            mood: selectedMood ?? fastResult.mood,
            amount: fastResult.amount,
            recordDate: fastResult.detectedDate,
            newCategory: nil
        )

        // ⚡️ Step 2: 즉시 UI 반영 (SwiftData 저장)
        let savedEntry = performSave(content: trimmed, aiResult: quickAIResult)

        // ⚡️ Step 3: 백그라운드에서 LLM 딥 분석 (await 중엔 UI 블록 X)
        Task { @MainActor in
            await enhanceWithLLM(entry: savedEntry, text: trimmed)
        }
    }

    // FastRuleResult의 CategoryType을 실제 Category 엔티티로 매핑
    private func mapFastResultToCategories(_ result: FastRuleResult) -> [Category] {
        guard let type = result.categoryType else { return [] }
        return categories.filter { $0.categoryType == type }
    }

    // MARK: - 백그라운드 AI 개선

    @MainActor
    private func enhanceWithLLM(entry: ScriblEntry, text: String) async {
        print("[Scribl] 🔄 백그라운드 LLM 분석 시작")
        let entryID = entry.id
        processingState?.start(entryID)
        defer { processingState?.finish(entryID) }

        let aiResult = await classifyWithLLM(text: text)

        // LLM 결과로 엔트리 업데이트 (FastRule의 일정/소비 분류는 보존)
        if !aiResult.categories.isEmpty {
            var merged = aiResult.categories

            // ⭐ FastRule이 감지한 "일정"/"소비"는 LLM이 놓쳐도 유지
            let preservedTypes: [CategoryType] = [.schedule, .spending]
            for preserved in preservedTypes {
                if entry.categories.contains(where: { $0.categoryType == preserved })
                    && !merged.contains(where: { $0.categoryType == preserved }),
                   let keep = entry.categories.first(where: { $0.categoryType == preserved }) {
                    print("[Scribl] 🔒 FastRule의 \(preserved.rawValue) 카테고리 보존")
                    merged.insert(keep, at: 0)
                }
            }

            entry.categories = merged
            if !aiResult.tags.isEmpty {
                entry.tags = aiResult.tags
            }
            if !aiResult.keywords.isEmpty {
                entry.keywords = aiResult.keywords
            }
            if let mood = aiResult.mood, entry.mood == nil {
                entry.mood = mood
            }
            if let amount = aiResult.amount {
                entry.amount = amount
            }
            if let date = aiResult.recordDate {
                entry.recordDate = date
            }
            // 일정 정보
            if let schedule = aiResult.scheduleInfo {
                entry.scheduleTitle = schedule.title
                entry.isAllDay = schedule.isAllDay
                entry.scheduleEndDate = schedule.endTime
                entry.recordDate = schedule.startTime
            }
            entry.updatedAt = Date()
            repository.saveContext()

            // AI가 새 카테고리 제안하면 Alert 표시
            if let newCat = aiResult.newCategory, !newCat.isEmpty {
                suggestedNewCategoryName = newCat
                pendingSaveContent = text
                pendingAIResult = aiResult
                lastSavedEntry = entry
                showNewCategoryAlert = true
            }

            // 토스트 갱신
            lastSavedEntry = entry
            lastAIResult = aiResult
            backgroundEnhanceCompleted = true
            print("[Scribl] ✅ 백그라운드 분석 완료: \(aiResult.categories.map(\.name))")
        }
    }

    var backgroundEnhanceCompleted: Bool = false

    // MARK: - 새 카테고리 수락/거절

    func acceptNewCategory() {
        guard let name = suggestedNewCategoryName else { return }

        // 새 카테고리 생성
        let maxOrder = categories.map(\.sortOrder).max() ?? -1
        let newCategory = Category(
            name: name,
            icon: "tag.circle.fill",
            colorHex: "#8395A7",
            sortOrder: maxOrder + 1,
            keywords: [],
            categoryType: .custom
        )
        repository.addCategory(newCategory)
        invalidateCategoryCache()

        // 이미 저장된 엔트리에 새 카테고리 추가 (신규 저장 X)
        if let entry = lastSavedEntry {
            entry.categories.append(newCategory)
            entry.updatedAt = Date()
            repository.saveContext()
            backgroundEnhanceCompleted = true  // 리스트 갱신 트리거
        }

        clearPendingState()
    }

    func rejectNewCategory() {
        // 이미 저장돼있으므로 아무 것도 안 함
        clearPendingState()
    }

    private func clearPendingState() {
        suggestedNewCategoryName = nil
        pendingSaveContent = nil
        pendingAIResult = nil
        showNewCategoryAlert = false
    }

    // MARK: - 토스트에서 수정

    func updateLastEntry(categories: [Category], tags: [Tag]) {
        guard let entry = lastSavedEntry, let aiResult = lastAIResult else { return }

        // 학습 기록 저장
        learner.recordCorrection(
            content: entry.content,
            aiCategories: aiResult.categories.map(\.name),
            userCategories: categories.map(\.name),
            aiTags: aiResult.tags.map(\.name),
            userTags: tags.map(\.name)
        )

        // 엔트리 업데이트
        entry.categories = categories
        entry.tags = tags
        entry.aiClassificationAccepted = false
        entry.updatedAt = Date()
        repository.saveContext()
    }

    // MARK: - LLM 분류

    struct AIResult {
        let categories: [Category]
        let tags: [Tag]
        let keywords: [String]
        let mood: String?
        let amount: Double?
        let recordDate: Date?
        let newCategory: String?
        var scheduleInfo: ScheduleInfo? = nil
    }

    private func classifyWithLLM(text: String) async -> AIResult {
        print("[Scribl] ===== 분류 시작: \(text) =====")

        // 1단계: 학습 이력에서 유사 패턴 검색
        if let adjusted = learner.adjustCategories(text: text, candidates: categories.map(\.name)) {
            print("[Scribl] 1단계 학습 이력 매칭: \(adjusted)")
            let matched = categories.filter { adjusted.contains($0.name) }
            if !matched.isEmpty {
                return AIResult(
                    categories: matched, tags: selectedTags, keywords: [],
                    mood: nil, amount: nil, recordDate: nil, newCategory: nil
                )
            }
        } else {
            print("[Scribl] 1단계 학습 이력 없음 → LLM 진행")
        }

        // 2단계: LLM 분류
        print("[Scribl] 2단계 LLM - 모델 로드 상태: \(llm.isModelLoaded)")
        if !llm.isModelLoaded {
            isModelLoading = true
            do {
                try await llm.loadModelIfNeeded { [weak self] progress in
                    Task { @MainActor in self?.modelLoadProgress = progress }
                }
                print("[Scribl] LLM 모델 로드 완료!")
            } catch {
                print("[Scribl] LLM 모델 로드 실패: \(error)")
            }
            isModelLoading = false
        }

        if llm.isModelLoaded {
            do {
                let catInfo = categories.map { (name: $0.name, keywords: $0.keywords) }
                // 15초 타임아웃
                guard let result = await withTimeout(seconds: 15, operation: {
                    try? await self.llm.classify(text: text, categoryInfos: catInfo)
                }) else {
                    print("[Scribl] ⏱️ classify 타임아웃 → fallback")
                    throw NSError(domain: "Scribl", code: -1, userInfo: [NSLocalizedDescriptionKey: "Classify timeout"])
                }

                print("[Scribl] LLM result - categories: \(result.categoryNames), tags: \(result.tagNames), newCat: \(result.newCategory ?? "none")")

                if result.success {
                    let matched = categories.filter { cat in result.categoryNames.contains(cat.name) }
                    let tags = result.tagNames.map { repository.findOrCreateTag(name: $0) }

                    if !matched.isEmpty {
                        return AIResult(
                            categories: matched, tags: tags, keywords: result.keywords,
                            mood: result.mood, amount: result.amount,
                            recordDate: result.recordDate,
                            newCategory: result.newCategory,
                            scheduleInfo: nil
                        )
                    }
                }
            } catch {
                print("[Scribl] LLM 에러: \(error)")
            }
        }

        // 3단계: Fallback 키워드 분류기 (LLM 완전 실패 시에만)
        print("[Scribl] fallback 키워드 분류기 사용")
        let fallbackResult = classifier.classify(text: text, categories: categories)
        return AIResult(
            categories: fallbackResult.categories, tags: selectedTags, keywords: [],
            mood: fallbackResult.mood, amount: fallbackResult.amount,
            recordDate: nil, newCategory: nil
        )
    }

    /// 텍스트에 날짜/요일/시간 표현이 포함되었는지 확인 → 일정 카테고리 강제 추가 판단
    private func containsScheduleIndicator(text: String) -> Bool {
        // 1. 명시적 날짜 패턴: "5/28", "5/28일", "5월 28일", "3월 15일"
        let datePatterns = [
            #"\d{1,2}/\d{1,2}"#,          // 5/28, 12/3
            #"\d{1,2}월\s*\d{1,2}일"#,      // 5월 28일
            #"\d{1,2}일"#,                  // 15일 (단독)
        ]
        for pattern in datePatterns {
            if text.range(of: pattern, options: .regularExpression) != nil {
                return true
            }
        }

        // 2. 요일 표현
        let weekdayKeywords = ["월요일", "화요일", "수요일", "목요일", "금요일", "토요일", "일요일",
                               "월욜", "화욜", "수욜", "목욜", "금욜", "토욜", "일욜"]
        for kw in weekdayKeywords {
            if text.contains(kw) { return true }
        }

        // 3. 상대 날짜
        let relativeKeywords = ["내일", "모레", "글피", "다음주", "담주", "내주", "이번주", "다다음주", "주말"]
        for kw in relativeKeywords {
            if text.contains(kw) { return true }
        }

        // 4. 시간 표현 (3시, 오후 7시 등)
        if text.range(of: #"\d{1,2}\s*시"#, options: .regularExpression) != nil {
            return true
        }
        if text.contains("오전") || text.contains("오후") || text.contains("저녁") || text.contains("아침") {
            return true
        }

        return false
    }

    // MARK: - 저장 실행

    @discardableResult
    private func performSave(content: String, aiResult: AIResult) -> ScriblEntry {
        let mood = selectedMood ?? aiResult.mood ?? suggestedMood
        let amount = aiResult.amount ?? suggestedAmount
        let tags = aiResult.tags.isEmpty ? selectedTags : aiResult.tags

        let entry = ScriblEntry(
            content: content,
            categories: aiResult.categories,
            tags: tags,
            keywords: aiResult.keywords,
            mood: mood,
            amount: amount,
            recordDate: aiResult.recordDate
        )

        // 일정 정보 저장
        if let schedule = aiResult.scheduleInfo {
            entry.scheduleTitle = schedule.title
            entry.isAllDay = schedule.isAllDay
            entry.scheduleEndDate = schedule.endTime
            entry.recordDate = schedule.startTime
        }

        repository.addEntry(entry)

        // 토스트용 저장
        lastSavedEntry = entry
        lastAIResult = aiResult

        // Reset 입력
        inputText = ""
        selectedCategories = []
        selectedMood = nil
        selectedTags = []
        suggestedCategories = []
        suggestedAmount = nil
        suggestedMood = nil
        showDetail = false

        // 토스트 표시
        showToast = true
        isSaved = true

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            self?.isSaved = false
        }

        return entry
    }

    // MARK: - 타임아웃 헬퍼

    /// 지정된 시간 내에 operation이 완료되지 않으면 nil 반환
    private func withTimeout<T: Sendable>(
        seconds: TimeInterval,
        operation: @escaping @Sendable () async -> T?
    ) async -> T? {
        await withTaskGroup(of: T?.self) { group in
            group.addTask {
                await operation()
            }
            group.addTask {
                try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
                return nil
            }

            let result = await group.next() ?? nil
            group.cancelAll()
            return result ?? nil
        }
    }
}
