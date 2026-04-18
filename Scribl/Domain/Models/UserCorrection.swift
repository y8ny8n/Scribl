import Foundation
import SwiftData

@Model
final class UserCorrection {
    var id: UUID
    var entryContent: String
    var aiSuggestedCategories: [String]
    var userSelectedCategories: [String]
    var aiSuggestedTags: [String]
    var userSelectedTags: [String]
    var createdAt: Date

    init(
        entryContent: String,
        aiSuggestedCategories: [String],
        userSelectedCategories: [String],
        aiSuggestedTags: [String] = [],
        userSelectedTags: [String] = []
    ) {
        self.id = UUID()
        self.entryContent = entryContent
        self.aiSuggestedCategories = aiSuggestedCategories
        self.userSelectedCategories = userSelectedCategories
        self.aiSuggestedTags = aiSuggestedTags
        self.userSelectedTags = userSelectedTags
        self.createdAt = Date()
    }
}
