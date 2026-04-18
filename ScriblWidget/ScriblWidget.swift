import WidgetKit
import SwiftUI
import AppIntents

// MARK: - Timeline Provider

struct ScriblEntryProvider: TimelineProvider {
    func placeholder(in context: Context) -> ScriblWidgetEntry {
        ScriblWidgetEntry(date: Date(), todayCount: 0, recentEntries: [])
    }

    func getSnapshot(in context: Context, completion: @escaping (ScriblWidgetEntry) -> ()) {
        completion(loadEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ScriblWidgetEntry>) -> ()) {
        let entry = loadEntry()
        // 15분마다 갱신
        let nextUpdate = Calendar.current.date(byAdding: .minute, value: 15, to: Date())!
        completion(Timeline(entries: [entry], policy: .after(nextUpdate)))
    }

    private func loadEntry() -> ScriblWidgetEntry {
        let shared = WidgetDataStore.load()
        return ScriblWidgetEntry(
            date: Date(),
            todayCount: shared.todayCount,
            recentEntries: shared.recentEntries
        )
    }
}

struct ScriblWidgetEntry: TimelineEntry {
    let date: Date
    let todayCount: Int
    let recentEntries: [WidgetEntryItem]
}

struct WidgetEntryItem: Codable, Identifiable {
    let id: String
    let content: String
    let categoryName: String
    let categoryColorHex: String
    let time: Date
}

// MARK: - 공유 데이터

enum WidgetDataStore {
    static let appGroupID = "group.com.scribl.app"
    static let dataKey = "widget_data"

    struct Snapshot: Codable {
        let todayCount: Int
        let recentEntries: [WidgetEntryItem]
    }

    static func save(_ snapshot: Snapshot) {
        guard let defaults = UserDefaults(suiteName: appGroupID),
              let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults.set(data, forKey: dataKey)
    }

    static func load() -> Snapshot {
        guard let defaults = UserDefaults(suiteName: appGroupID),
              let data = defaults.data(forKey: dataKey),
              let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data) else {
            return Snapshot(todayCount: 0, recentEntries: [])
        }
        return snapshot
    }
}

// MARK: - 위젯 뷰

struct ScriblWidgetView: View {
    var entry: ScriblEntryProvider.Entry
    @Environment(\.widgetFamily) var family

    var body: some View {
        switch family {
        case .systemSmall:
            smallView
        case .systemMedium:
            mediumView
        default:
            smallView
        }
    }

    @ViewBuilder
    private var smallView: some View {
        VStack(alignment: .leading, spacing: 6) {
            // 상단: 앱 이름 + 카운트
            HStack {
                Image(systemName: "pencil.and.scribble")
                    .font(.caption)
                    .foregroundStyle(.tint)
                Text("끄적")
                    .font(.caption)
                    .fontWeight(.semibold)
                Spacer()
                Text("\(entry.todayCount)")
                    .font(.title3)
                    .fontWeight(.bold)
                    .foregroundStyle(.tint)
            }

            Spacer()

            // 빠른 입력 버튼들
            VStack(spacing: 4) {
                Button(intent: QuickWidgetEntryIntent(template: "")) {
                    HStack {
                        Image(systemName: "plus.circle.fill")
                            .font(.caption)
                        Text("끄적이기")
                            .font(.caption)
                            .fontWeight(.medium)
                        Spacer()
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(Color.accentColor.opacity(0.15))
                    .foregroundStyle(Color.accentColor)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(12)
    }

    @ViewBuilder
    private var mediumView: some View {
        VStack(alignment: .leading, spacing: 8) {
            // 헤더
            HStack {
                Image(systemName: "pencil.and.scribble")
                    .font(.caption)
                    .foregroundStyle(.tint)
                Text("끄적")
                    .font(.caption)
                    .fontWeight(.semibold)
                Spacer()
                Text("오늘 \(entry.todayCount)건")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            // 최근 기록 3건
            if entry.recentEntries.isEmpty {
                Spacer()
                Text("아직 기록이 없어요")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                Spacer()
            } else {
                ForEach(entry.recentEntries.prefix(2)) { item in
                    HStack(spacing: 4) {
                        Circle()
                            .fill(Color(hex: item.categoryColorHex))
                            .frame(width: 6, height: 6)
                        Text(item.content)
                            .font(.caption)
                            .lineLimit(1)
                        Spacer()
                    }
                }
            }

            // 빠른 입력 버튼 3개 (미리 정의된 템플릿)
            HStack(spacing: 6) {
                quickButton(icon: "plus.circle.fill", label: "기록", template: "")
                quickButton(icon: "wonsign", label: "소비", template: "#소비 ")
                quickButton(icon: "calendar", label: "일정", template: "#일정 ")
            }
        }
        .padding(12)
    }

    @ViewBuilder
    private func quickButton(icon: String, label: String, template: String) -> some View {
        Button(intent: QuickWidgetEntryIntent(template: template)) {
            HStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.caption2)
                Text(label)
                    .font(.caption2)
                    .fontWeight(.medium)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .background(Color.accentColor.opacity(0.15))
            .foregroundStyle(Color.accentColor)
            .clipShape(RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 위젯 선언

struct ScriblWidget: Widget {
    let kind: String = "ScriblWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ScriblEntryProvider()) { entry in
            ScriblWidgetView(entry: entry)
                .containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("끄적")
        .description("빠른 기록 + 오늘 요약")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - 위젯 번들

@main
struct ScriblWidgetBundle: WidgetBundle {
    var body: some Widget {
        ScriblWidget()
    }
}

// MARK: - Color 헬퍼

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255.0
        let g = Double((int >> 8) & 0xFF) / 255.0
        let b = Double(int & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
}
