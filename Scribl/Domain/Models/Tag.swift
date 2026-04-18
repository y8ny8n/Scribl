import Foundation
import SwiftData

@Model
final class Tag {
    var id: UUID
    var name: String
    var usageCount: Int
    var createdAt: Date

    @Relationship(deleteRule: .nullify, inverse: \ScriblEntry.tags)
    var entries: [ScriblEntry]

    init(name: String) {
        self.id = UUID()
        self.name = name
        self.usageCount = 0
        self.createdAt = Date()
        self.entries = []
    }
}
