# 끄적 (Scribl) - iOS 마이크로 저널 앱

## 📱 프로젝트 개요

일상의 소소한 것들을 빠르게 기록하고, **온디바이스 AI**가 자동으로 분류하며, 축적된 데이터를 활용할 수 있는 iOS 네이티브 앱.

**핵심 컨셉:**
- 카톡처럼 빠른 입력 (하단 고정 입력바)
- AI가 자동 분류 + 태그 추출 + 금액/시간 파싱
- 타임라인, 캘린더, 데이터 질의 (인사이트) 제공
- 홈 화면 위젯 + Siri/단축어 연동

---

## 🛠 기술 스택

| 항목 | 선택 | 비고 |
|------|------|------|
| UI | SwiftUI | iOS 18+ |
| 데이터 | SwiftData | 네이티브 ORM |
| 최소 타겟 | iOS 18.0 | |
| 아키텍처 | MVVM + Clean Architecture + DDD | SOLID 준수 |
| 온디바이스 LLM | MLX Swift + Qwen3-1.7B-4bit-DWQ (937MB 번들) | Apple Silicon 최적화 |
| 위젯 | WidgetKit + App Intents | 홈 화면 + 단축어 |
| 프로젝트 생성 | xcodegen | project.yml 기반 |

---

## 🏗 프로젝트 구조

```
Scribl/
├── Scribl/                          # 메인 앱
│   ├── ScriblApp.swift              # 진입점, TabView (4탭)
│   ├── Domain/                      # 도메인 레이어
│   │   ├── Models/
│   │   │   ├── ScriblEntry.swift    # 기록 엔티티
│   │   │   ├── Category.swift       # 카테고리 + CategoryType enum
│   │   │   ├── Tag.swift            # 태그 (N:M)
│   │   │   └── UserCorrection.swift # AI 학습 이력
│   │   └── Services/
│   │       ├── CategoryClassifier.swift    # 키워드 분류 (fallback)
│   │       ├── LocalLLMClassifier.swift    # LLM 분류 (메인)
│   │       ├── DataQueryService.swift      # 자연어 → DB 쿼리
│   │       └── ClassificationLearner.swift # 사용자 수정 학습
│   ├── Data/Repository/
│   │   ├── EntryRepository.swift    # CRUD (페이징)
│   │   └── WidgetDataSync.swift     # App Group 동기화
│   ├── Presentation/
│   │   ├── QuickEntry/              # 하단 입력바 (카톡 스타일)
│   │   ├── Timeline/                # 무한 스크롤 타임라인
│   │   ├── Calendar/                # 월간 캘린더
│   │   ├── EntryDetail/             # 기록 편집
│   │   ├── Insights/                # 데이터 질의 채팅
│   │   ├── Settings/                # 카테고리 관리
│   │   └── Components/              # 재사용 컴포넌트
│   ├── Intents/                     # Siri/Shortcuts
│   └── Resources/MLXModel/          # Qwen3 1.7B (번들 포함)
│
├── ScriblWidget/                    # 홈 화면 위젯
│   ├── ScriblWidget.swift           # Small/Medium 위젯
│   └── ScriblWidget.entitlements    # App Group
│
├── Shared/                          # 앱-위젯 공유
│   └── QuickWidgetEntryIntent.swift # App Intent
│
└── project.yml                      # xcodegen 설정
```

---

## 💾 데이터 모델

### ScriblEntry (기록)
```swift
@Model
class ScriblEntry {
    var id: UUID
    var content: String                  // 사용자 원본 텍스트
    var categories: [Category]           // N:M (카테고리)
    var tags: [Tag]                      // N:M (#카페, #외식 등)
    var keywords: [String]               // AI 추출 키워드
    var mood: String?                    // 이모지 (😊)
    var amount: Double?                  // 금액
    var recordDate: Date                 // 기록 대상 날짜
    var createdAt: Date                  // 생성 시각
    var updatedAt: Date
    var isFromSiri: Bool
    var aiClassificationAccepted: Bool   // AI 분류를 사용자가 유지했는지

    // 일정 정보 (Schedule 카테고리 시)
    var scheduleTitle: String?
    var isAllDay: Bool
    var scheduleEndDate: Date?
}
```

### Category (카테고리)
```swift
enum CategoryType: String, Codable {
    case spending   // 소비 💰
    case emotion    // 감정 💭
    case schedule   // 일정 📅
    case todo       // 할일 ✅
    case bucket     // 버킷리스트 ⭐
    case record     // 기록 📝
    case habit      // 습관
    case food       // 음식 🍽️
    case idea       // 아이디어 💡
    case custom     // 사용자 정의
}

@Model
class Category {
    var id: UUID
    var name: String
    var icon: String        // SF Symbol
    var colorHex: String
    var isDefault: Bool
    var sortOrder: Int
    var keywords: [String]  // 자동 분류용
    var categoryTypeRaw: String  // enum 저장
}
```

### Tag (태그)
```swift
@Model
class Tag {
    var id: UUID
    var name: String
    var usageCount: Int      // 자동완성 순위
    var createdAt: Date
}
```

### UserCorrection (학습 이력)
```swift
@Model
class UserCorrection {
    var entryContent: String
    var aiSuggestedCategories: [String]
    var userSelectedCategories: [String]
    var createdAt: Date
    // FIFO 500건 유지
}
```

---

## 🤖 AI/LLM 분류 시스템

### 사용 모델
- **mlx-community/Qwen3-1.7B-4bit-DWQ**
- 크기: **937MB** (앱 번들 내부 포함, 다운로드 불필요)
- iPhone 15 Pro 이상 권장

### 분류 흐름 (현재)

```
① 사용자 입력 + 전송
    ↓
② 즉시 저장 (키워드 분류기, 0초)
    ↓
③ 백그라운드 LLM 분석 (2~5초)
    - classify() 1번만 호출
    - 타임아웃 15초
    ↓
④ 엔트리 업데이트 + 타임라인 갱신
```

### LLM 프롬프트 (핵심)

```
/no_think
너는 메모 분석기다. 사용자가 정의한 태그 목록을 참고하여 텍스트를 분석하고 오직 JSON으로만 응답해라.

[사용자 태그 목록]
소비, 감정, 일정, 할일, 버킷리스트, 기록, 습관, 음식, 아이디어

[분류 규칙]
1. tags: 위 목록 중 최대 3개 배열
2. keywords: 핵심 단어 배열 (최대 3개)
3. amount: 금액 숫자 (만원→10000 변환, 월급400=4000000)
4. mood: 감정 이모지 1개 or null
5. date: YYYY-MM-DD or null
6. newTag: 기존 카테고리에 맞는 게 없으면 새 태그 제안

[일정 vs 할일 vs 버킷리스트 구분]
- 일정: 구체적 날짜/시간 있는 약속
- 할일: 시간 고정 없는 작업 ("세금 납부", "벚꽃 보기")
- 버킷리스트: "~싶다/싶어" 포함 ("제주도 가고싶다")
- 애매하면 할일 우선

[Few-shot 예시 8개]
입력: "월급 400 들어옴! 바로 적금 넣어야지"
출력: {"tags":["기록"],"keywords":["월급","적금"],"amount":4000000,"mood":"😊","date":null,"newTag":"수입"}
...
```

### 생성 파라미터
- `maxKVSize: 512` (메모리 제한)
- `kvBits: 4` (KV 캐시 양자화)
- `temperature: 0.1` (확정적 답변)

### 파이프라인
1. **학습 이력 매칭** — UserCorrection에서 유사 텍스트 찾기 (코드)
2. **LLM 분류** — Qwen3 1.7B로 카테고리/태그/금액/날짜 추출
3. **Fallback 키워드 분류** — LLM 실패 시 (NaturalLanguage + 키워드)

---

## 🎨 주요 기능

### 1. 카톡 스타일 입력 (기본 화면)
- 하단 고정 입력바 + 항상 보이는 카테고리 칩
- AI 실시간 미리보기 (금액, 기분)
- 전송 즉시 저장 + 백그라운드 AI 분석
- 사용자가 카테고리 선택 시 AI 건너뜀

### 2. 무한 스크롤 타임라인
- 과거(위) → 오늘(중간) → 미래(아래) 정렬
- 앱 열면 **오늘 날짜로 자동 스크롤**
- 날짜별 그룹화 (오늘/어제/날짜)
- 50개 단위 페이징
- 카테고리 필터 + 스와이프 삭제

### 3. 캘린더 뷰
- 월간 그리드 (월요일 시작)
- 날짜별 카테고리 색상 도트 (최대 3개)
- 날짜 탭 → 기록 목록
- 이전/다음 월 네비게이션

### 4. 인사이트 (데이터 질의)
- 자연어로 질문 → LLM이 파싱 → SwiftData 쿼리
- 예: "이번 달 소비 얼마?", "이번 주 뭐 먹었어?"
- 채팅형 UI + 퀵 질문 칩
- 집계 방식: 합계/건수/목록 자동 선택

### 5. 기록 편집
- EntryCard 탭 → 상세 편집 화면
- 내용/카테고리/태그/금액/기분/날짜 수정 가능
- 삭제

### 6. 카테고리 관리
- 기본 프리셋 9개 (소비/감정/일정/할일/버킷/기록/습관/음식/아이디어)
- 사용자 커스텀 추가
- 이름/아이콘(18개)/색상(10개)/키워드 편집
- AI가 새 카테고리 제안 → 사용자 확인 후 추가

### 7. AI 학습
- 사용자가 분류 수정 → UserCorrection 저장
- 다음 분류 시 유사 텍스트 매칭 → 우선 반영
- 키워드 자동 추가 (카테고리당 50개 제한)
- FIFO 500건 유지

### 8. 홈 화면 위젯
- **Small**: "끄적이기" 버튼
- **Medium**: 최근 2건 + 빠른 버튼 3개 (기록/소비/일정)
- 탭 시 앱 열리면서 입력창 자동 포커스 + 템플릿 입력
- App Group으로 데이터 공유

### 9. Siri / 단축어
- "Hey Siri, 끄적에 기록해 [내용]"
- iOS 단축어 앱에서 텍스트 입력 프롬프트 추가 가능
- 음성/단축어로 입력한 기록은 배지 표시 (`mic.fill`)

---

## ⚠️ 현재 문제점 / 개선 필요

### 1. **LLM 속도 이슈** ⚠️
- Qwen3 1.7B가 iPhone에서 단일 호출 **2~5초** 소요
- 과거 2단계 호출 (classify + extractSchedule) 시 **5~10초**
- 사용자가 "무한 로딩"으로 체감
- **현재 해결:** extractSchedule 제거, 15초 타임아웃, 1번만 호출

### 2. **0.6B 모델 한계 경험**
- 초기 Qwen3 0.6B 사용 → 한국어 정확도 낮음
- Gemma 4 E2B 시도 → 4.2GB로 iPhone 메모리 초과
- **현재:** 1.7B DWQ (937MB)가 한계선

### 3. **Foundation Models 한국어 미지원**
- iOS 26 Apple Intelligence → 한국어 locale 미지원
- 처음 시도했지만 실패 → MLX Swift로 전환

### 4. **날짜 인식 불안정**
- "5/28일", "다음주 월요일", "이번주 일요일" 등
- 한국식 월요일 시작 주 계산 필요 (iOS 기본 일요일 시작)
- 코드 레벨 보정 로직 필요

### 5. **AI 분석 투명성**
- 사용자는 왜 이 카테고리로 분류됐는지 모름
- 학습 효과가 체감 안 됨

---

## 🔄 고려 중인 개선안

### A. 서버 LLM 전환
- 현재 로컬 1.7B → 서버 Gemma 4 E4B/7B+
- Ollama 자체 서버 or Claude API
- 정확도 대폭 향상, 앱 용량 감소

### B. 하이브리드 분류
- 규칙 기반으로 1차 분류
- 애매한 것만 LLM 호출
- 속도 평균 <1초

### C. 카테고리별 특화 프롬프트
- 소비 → 결제수단/장소/세부분류
- 음식 → 메뉴/식당/평점
- 습관 → 종류/시간/강도
- 현재: 일정 관련만 시도했다가 제거

### D. 완전 백그라운드 UI
- "AI 분석 중" 표시 제거
- 사용자 기다림 0초

---

## 📊 현재 상태 체크리스트

- [x] 카테고리 9개 기본 프리셋
- [x] 태그 시스템 (N:M)
- [x] 키워드 분류기 + LLM 분류기
- [x] 학습 이력 (UserCorrection)
- [x] 카테고리 편집 (이름/아이콘/색상/키워드)
- [x] 새 카테고리 AI 제안
- [x] 무한 스크롤 타임라인
- [x] 월간 캘린더
- [x] 기록 편집
- [x] 자연어 데이터 질의 (인사이트)
- [x] 홈 화면 위젯 (Small/Medium)
- [x] Siri/단축어 연동
- [x] 앱 아이콘 (커스텀)
- [ ] 일정 상세 추출 (제거됨)
- [ ] 구글/애플 캘린더 연동 (미구현)
- [ ] 월간 리포트/통계 (미구현)
- [ ] iCloud 동기화 (미구현)
- [ ] 외부 LLM 서버 (검토 중)

---

## 🎯 사용자(개발자) 요구사항 요약

- **빠른 입력** 우선 (카톡 수준 스피드)
- **귀찮은 사용자 + 꼼꼼한 사용자 모두** 지원
- **확장 가능한 카테고리** (AI가 새 카테고리 제안)
- **학습하는 AI** (사용할수록 정확해짐)
- **한국어 특화** (월급 400 = 400만원 같은 구어체)
- **일정 관리와 통합** (나중에 캘린더 연동)

---

## 📝 대화 중 자주 나온 문제

1. LLM 응답 지연 → 사용자 체감 답답함
2. 한국어 모델 선택 어려움 (메모리 한계 vs 정확도)
3. 요일 계산 iOS 기본(일요일 시작) vs 한국식(월요일 시작)
4. LLM이 JSON 아닌 마크다운/설명 추가 → 파싱 실패
5. `<think>` 태그 처리 (Qwen 특성)
6. 새 카테고리 이름 AI가 엉뚱하게 제안 (예: "건강" vs "병원")
7. AI 분석 2회 호출로 속도 크게 저하
8. extractSchedule 프롬프트가 너무 길어서 모델 성능 저하

---

## 🤝 Gemini에게 조언 구하고 싶은 것

1. **iPhone에서 돌릴 수 있는 더 나은 한국어 LLM 추천** (1GB 이하)
2. **LLM 분류 속도 개선 방법** (프롬프트 엔지니어링 관점)
3. **Apple Foundation Models를 한국어로 사용하는 우회법**
4. **카테고리 자동 확장 UX** 개선 아이디어
5. **로컬 LLM vs 서버 LLM** 이 앱에 맞는 선택
6. **학습 효과 체감 UX** 개선
7. **일정/할일/버킷 자동 구분** 더 나은 휴리스틱
