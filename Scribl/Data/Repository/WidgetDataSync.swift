import Foundation
import WidgetKit

/// 앱에서 위젯용 데이터를 App Group에 저장
enum WidgetDataSync {
    static let appGroupID = "group.com.scribl.app"
    static let dataKey = "widget_data"
    static let templateKey = "widget_pending_template"
    static let timestampKey = "widget_pending_timestamp"

    struct Snapshot: Codable {
        let todayCount: Int
        let recentEntries: [RecentItem]

        struct RecentItem: Codable, Identifiable {
            let id: String
            let content: String
            let categoryName: String
            let categoryColorHex: String
            let time: Date
        }
    }

    /// 앱에서 최신 데이터를 위젯용으로 저장
    static func push(todayCount: Int, recent: [ScriblEntry]) {
        guard let defaults = UserDefaults(suiteName: appGroupID) else { return }
        let items = recent.prefix(5).map { entry in
            Snapshot.RecentItem(
                id: entry.id.uuidString,
                content: entry.content,
                categoryName: entry.categories.first?.name ?? "",
                categoryColorHex: entry.categories.first?.colorHex ?? "#8395A7",
                time: entry.createdAt
            )
        }
        let snapshot = Snapshot(todayCount: todayCount, recentEntries: Array(items))
        if let data = try? JSONEncoder().encode(snapshot) {
            defaults.set(data, forKey: dataKey)
        }
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// 위젯에서 전달한 템플릿 읽기 (앱 열릴 때)
    static func consumePendingTemplate() -> String? {
        guard let defaults = UserDefaults(suiteName: appGroupID) else { return nil }
        let timestamp = defaults.double(forKey: timestampKey)
        guard timestamp > 0 else { return nil }

        // 10초 이내의 템플릿만 유효 (오래된 건 무시)
        let age = Date().timeIntervalSince1970 - timestamp
        guard age < 10 else {
            defaults.removeObject(forKey: templateKey)
            defaults.removeObject(forKey: timestampKey)
            return nil
        }

        let template = defaults.string(forKey: templateKey)
        defaults.removeObject(forKey: templateKey)
        defaults.removeObject(forKey: timestampKey)
        return template
    }
}
