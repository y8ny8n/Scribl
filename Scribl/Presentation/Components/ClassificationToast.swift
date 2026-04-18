import SwiftUI

struct ClassificationToast: View {
    let categoryNames: [String]
    let tagNames: [String]
    let mood: String?
    let amount: Double?
    let onTap: () -> Void
    let onDismiss: () -> Void

    @State private var isVisible = true
    @State private var opacity: Double = 1.0

    var body: some View {
        if isVisible {
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .font(.caption)
                    .foregroundStyle(.yellow)

                Text(summary)
                    .font(.caption)
                    .lineLimit(1)

                Spacer()

                Text("수정")
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundStyle(Color.accentColor)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .shadow(color: .black.opacity(0.08), radius: 4, y: 2)
            .padding(.horizontal, 16)
            .opacity(opacity)
            .onTapGesture { onTap() }
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                    withAnimation(.easeOut(duration: 0.3)) {
                        opacity = 0
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        isVisible = false
                        onDismiss()
                    }
                }
            }
        }
    }

    private var summary: String {
        var parts: [String] = []

        if !categoryNames.isEmpty {
            parts.append(categoryNames.joined(separator: ", "))
        }
        if !tagNames.isEmpty {
            parts.append(tagNames.map { "#\($0)" }.joined(separator: " "))
        }
        if let mood {
            parts.append(mood)
        }
        if let amount {
            parts.append(amount.wonString)
        }

        return parts.isEmpty ? "분류 완료" : parts.joined(separator: " · ")
    }
}
