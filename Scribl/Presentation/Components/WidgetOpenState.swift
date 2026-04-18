import SwiftUI
import Observation

/// 위젯에서 앱 열릴 때 전달받은 템플릿을 보관
@Observable
final class WidgetOpenState {
    var pendingTemplate: String?
    var shouldFocusInput: Bool = false

    func consume() {
        // 위젯에서 저장된 템플릿 확인
        if let template = WidgetDataSync.consumePendingTemplate() {
            pendingTemplate = template
            shouldFocusInput = true
        }
    }

    func reset() {
        pendingTemplate = nil
        shouldFocusInput = false
    }
}
