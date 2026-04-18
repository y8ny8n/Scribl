# 끄적 (Scribl)

일상의 소소한 것들을 빠르게 기록하고, 온디바이스 AI가 자동 분류하는 iOS 앱.

## 🎯 핵심 기능

- **카톡 스타일 빠른 입력** — 하단 고정 입력바
- **온디바이스 AI 분류** — Qwen3 1.7B (오프라인)
- **하이브리드 분석** — 빠른 규칙 분류 + 백그라운드 LLM 정밀 분석
- **타임라인 / 캘린더 / 인사이트** — 3가지 뷰
- **홈 화면 위젯** — Small/Medium
- **Siri / 단축어 연동**

## 🛠 기술 스택

- SwiftUI + SwiftData (iOS 18+)
- MLX Swift (Apple Silicon 최적화)
- WidgetKit + App Intents
- xcodegen (프로젝트 생성)

## 🚀 빌드 방법

### 1. 의존성 설치
```bash
brew install xcodegen
```

### 2. 모델 다운로드 (최초 1회)
```bash
pip3 install huggingface_hub
bash scripts/download_model.sh
```

### 3. Xcode 프로젝트 생성
```bash
xcodegen generate
```

### 4. Xcode에서 열기
```bash
open Scribl.xcodeproj
```

### 5. Signing 설정
- Targets → Scribl → Signing & Capabilities → Team 선택
- Targets → ScriblWidget → Signing & Capabilities → Team 선택
- 두 타겟 모두 **App Groups** capability 추가 (`group.com.scribl.app`)

### 6. Run (Cmd+R)

## 📁 프로젝트 구조

```
Scribl/
├── Scribl/                  # 메인 앱
│   ├── Domain/              # 도메인 레이어 (Models, Services)
│   ├── Data/                # Repository
│   ├── Presentation/        # SwiftUI Views
│   ├── Intents/             # Siri/Shortcuts
│   └── Resources/MLXModel/  # LLM 모델 (gitignore)
├── ScriblWidget/            # 홈 위젯
├── Shared/                  # 앱-위젯 공유
├── scripts/                 # 빌드 스크립트
└── project.yml              # xcodegen 설정
```

## 📝 카테고리

기본 9개 카테고리:
- 💰 소비
- 💭 감정
- 📅 일정
- ✅ 할일
- ⭐ 버킷리스트
- 📝 기록
- 🏃 습관
- 🍽️ 음식
- 💡 아이디어

## 🤖 AI 분류 파이프라인

```
사용자 입력 (0초)
   ↓
FastRuleClassifier (NSDataDetector + 정규식) - 0.1초
   ↓
즉시 UI 반영 + SwiftData 저장
   ↓
[백그라운드] Qwen3 1.7B LLM 분석 - 2~5초
   ↓
엔트리 업데이트 (스르륵 애니메이션)
```

## 📄 라이선스

MIT

## 🤝 기여

자세한 프로젝트 문서는 [PROJECT.md](./PROJECT.md) 참고
