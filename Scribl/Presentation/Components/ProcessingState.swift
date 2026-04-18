import SwiftUI
import Observation

/// 앱 전역 백그라운드 AI 분석 상태
@Observable
final class ProcessingState {
    var processingIDs: Set<UUID> = []

    func isProcessing(_ id: UUID) -> Bool {
        processingIDs.contains(id)
    }

    func start(_ id: UUID) {
        processingIDs.insert(id)
    }

    func finish(_ id: UUID) {
        processingIDs.remove(id)
    }
}
