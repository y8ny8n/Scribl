import AppIntents
import Foundation

/// 위젯에서 탭 시 앱 열고 입력 모드로 전환
struct QuickWidgetEntryIntent: AppIntent {
    static var title: LocalizedStringResource = "빠른 기록"
    static var description = IntentDescription("위젯에서 바로 끄적이기")
    static var openAppWhenRun: Bool = true

    @Parameter(title: "템플릿", default: "")
    var template: String

    init() {
        self.template = ""
    }

    init(template: String) {
        self.template = template
    }

    func perform() async throws -> some IntentResult {
        let appGroupID = "group.com.scribl.app"
        if let defaults = UserDefaults(suiteName: appGroupID) {
            defaults.set(template, forKey: "widget_pending_template")
            defaults.set(Date().timeIntervalSince1970, forKey: "widget_pending_timestamp")
            defaults.synchronize()
            print("[Scribl Widget] ✏️ 템플릿 저장: '\(template)'")
        } else {
            print("[Scribl Widget] ❌ App Group UserDefaults 접근 실패")
        }
        return .result()
    }
}
