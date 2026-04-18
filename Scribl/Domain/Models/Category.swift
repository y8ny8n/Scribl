import Foundation
import SwiftData

enum CategoryType: String, Codable {
    case spending = "spending"
    case emotion = "emotion"
    case schedule = "schedule"
    case todo = "todo"              // 할일
    case bucket = "bucket"          // 버킷리스트
    case record = "record"
    case habit = "habit"
    case food = "food"
    case idea = "idea"
    case custom = "custom"
}

@Model
final class Category {
    var id: UUID
    var name: String
    var icon: String
    var colorHex: String
    var isDefault: Bool
    var sortOrder: Int
    var keywords: [String]
    var categoryTypeRaw: String

    @Relationship(deleteRule: .nullify, inverse: \ScriblEntry.categories)
    var entries: [ScriblEntry]

    var categoryType: CategoryType {
        get { CategoryType(rawValue: categoryTypeRaw) ?? .custom }
        set { categoryTypeRaw = newValue.rawValue }
    }

    var isSpending: Bool { categoryType == .spending }
    var isSchedule: Bool { categoryType == .schedule }
    var isFood: Bool { categoryType == .food }

    init(
        name: String,
        icon: String,
        colorHex: String,
        isDefault: Bool = false,
        sortOrder: Int = 0,
        keywords: [String] = [],
        categoryType: CategoryType = .custom
    ) {
        self.id = UUID()
        self.name = name
        self.icon = icon
        self.colorHex = colorHex
        self.isDefault = isDefault
        self.sortOrder = sortOrder
        self.keywords = keywords
        self.categoryTypeRaw = categoryType.rawValue
        self.entries = []
    }

    static let defaultCategories: [(name: String, icon: String, colorHex: String, type: CategoryType, keywords: [String])] = [
        ("소비", "wonsign.circle.fill", "#FF6B6B", .spending,
         ["원", "만원", "천원", "결제", "구매", "샀", "지출", "카드", "비용"]),
        ("감정", "heart.circle.fill", "#FF9FF3", .emotion,
         ["기분", "좋다", "슬프다", "짜증", "행복", "우울", "화나", "즐겁", "힘들", "피곤", "신나"]),
        ("일정", "calendar.circle.fill", "#4834D4", .schedule,
         ["약속", "미팅", "회의", "시에", "내일", "모레", "예약", "병원", "예방접종", "까지"]),
        ("할일", "checklist", "#00B894", .todo,
         ["해야", "하기", "납부", "반납", "결제", "주문", "예약", "신청", "까먹지", "잊지"]),
        ("버킷리스트", "star.circle.fill", "#FDCB6E", .bucket,
         ["싶다", "싶어", "보고싶", "가보고싶", "해보고싶", "언젠가", "나중에", "죽기전"]),
        ("기록", "note.text", "#54A0FF", .record,
         ["했다", "갔다", "봤다", "완료", "마침", "다녀왔", "끝났"]),
        ("습관", "checkmark.circle.fill", "#5F27CD", .habit,
         ["운동", "물", "잔", "걸음", "독서", "명상", "공부", "수면", "스트레칭"]),
        ("음식", "fork.knife.circle.fill", "#FF9F43", .food,
         ["먹었", "맛있", "점심", "저녁", "아침", "간식", "커피", "치킨", "식사", "배달"]),
        ("아이디어", "lightbulb.circle.fill", "#10AC84", .idea,
         ["아이디어", "생각났", "생각해", "떠올랐", "떠올림", "영감", "번뜩", "해보면", "만들면"]),
    ]
}
