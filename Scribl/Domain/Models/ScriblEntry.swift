import Foundation
import SwiftData

@Model
final class ScriblEntry {
    var id: UUID
    var content: String
    var categories: [Category]
    var tags: [Tag]
    var keywords: [String]
    var mood: String?
    var amount: Double?
    var recordDate: Date
    var createdAt: Date
    var updatedAt: Date
    var isFromSiri: Bool
    var aiClassificationAccepted: Bool

    // 일정 관련 (Schedule 카테고리일 때만)
    var scheduleTitle: String?
    var isAllDay: Bool
    var scheduleEndDate: Date?

    init(
        content: String,
        categories: [Category] = [],
        tags: [Tag] = [],
        keywords: [String] = [],
        mood: String? = nil,
        amount: Double? = nil,
        recordDate: Date? = nil,
        isFromSiri: Bool = false
    ) {
        self.id = UUID()
        self.content = content
        self.categories = categories
        self.tags = tags
        self.keywords = keywords
        self.mood = mood
        self.amount = amount
        self.recordDate = recordDate ?? Date()
        self.createdAt = Date()
        self.updatedAt = Date()
        self.isFromSiri = isFromSiri
        self.aiClassificationAccepted = true
        self.scheduleTitle = nil
        self.isAllDay = false
        self.scheduleEndDate = nil
    }
}
