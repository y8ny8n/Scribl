import SwiftUI

struct EntryCard: View {
    let entry: ScriblEntry
    @Environment(ProcessingState.self) private var processingState

    private var isProcessing: Bool {
        processingState.isProcessing(entry.id)
    }

    private var animationKey: String {
        // 카테고리/태그 변경 시 애니메이션 트리거
        let cats = entry.categories.map(\.id.uuidString).joined()
        let tags = entry.tags.map(\.id.uuidString).joined()
        return "\(cats)|\(tags)|\(entry.mood ?? "")|\(entry.amount ?? 0)"
    }

    private var scheduleTimeText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ko_KR")

        if entry.isAllDay {
            formatter.dateFormat = "M월 d일 (E) 하루 종일"
            return formatter.string(from: entry.recordDate)
        } else {
            formatter.dateFormat = "M월 d일 HH:mm"
            let startStr = formatter.string(from: entry.recordDate)
            if let end = entry.scheduleEndDate {
                formatter.dateFormat = "HH:mm"
                return "\(startStr) ~ \(formatter.string(from: end))"
            }
            return startStr
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            // Category icons (first one as main)
            if let first = entry.categories.first {
                Image(systemName: first.icon)
                    .font(.title3)
                    .foregroundStyle(Color(hex: first.colorHex))
                    .frame(width: 36, height: 36)
                    .background(Color(hex: first.colorHex).opacity(0.15))
                    .clipShape(Circle())
            } else {
                Image(systemName: "square.and.pencil")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .frame(width: 36, height: 36)
                    .background(Color.secondary.opacity(0.1))
                    .clipShape(Circle())
            }

            // Content
            VStack(alignment: .leading, spacing: 4) {
                // 일정이면 제목 먼저
                if let schedTitle = entry.scheduleTitle {
                    HStack(spacing: 4) {
                        Image(systemName: "calendar")
                            .font(.caption2)
                            .foregroundStyle(Color(hex: "#4834D4"))
                        Text(schedTitle)
                            .font(.subheadline)
                            .fontWeight(.medium)
                    }
                }

                Text(entry.content)
                    .font(.body)
                    .lineLimit(2)

                HStack(spacing: 6) {
                    // 일정이면 시간 표시, 아니면 작성 시각
                    if entry.scheduleTitle != nil {
                        Text(scheduleTimeText)
                            .font(.caption)
                            .foregroundStyle(Color(hex: "#4834D4"))
                    } else {
                        Text(entry.createdAt.timeString)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    // All category badges
                    ForEach(entry.categories) { cat in
                        Text(cat.name)
                            .font(.caption2)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color(hex: cat.colorHex).opacity(0.15))
                            .foregroundStyle(Color(hex: cat.colorHex))
                            .clipShape(Capsule())
                    }

                    if let mood = entry.mood {
                        Text(mood)
                            .font(.caption)
                    }

                    if entry.isFromSiri {
                        Image(systemName: "mic.fill")
                            .font(.caption2)
                            .foregroundStyle(.purple)
                    }

                    if isProcessing {
                        Image(systemName: "sparkles")
                            .font(.caption2)
                            .foregroundStyle(.tint)
                            .symbolEffect(.pulse, options: .repeating)
                    }
                }
            }

            Spacer()

            // Amount
            if let amount = entry.amount {
                Text(amount.wonString)
                    .font(.subheadline.monospacedDigit())
                    .fontWeight(.medium)
                    .foregroundStyle(Color(hex: "#FF6B6B"))
            }
        }
        .padding(.vertical, 4)
        .animation(.easeInOut(duration: 0.3), value: animationKey)
    }
}
