import SwiftUI

struct CategoryPicker: View {
    let categories: [Category]
    @Binding var selected: Category?

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                // "전체" / 미분류 옵션
                CategoryChip(
                    name: "전체",
                    icon: "tray.full",
                    color: "#8395A7",
                    isSelected: selected == nil
                ) {
                    selected = nil
                }

                ForEach(categories) { category in
                    CategoryChip(
                        name: category.name,
                        icon: category.icon,
                        color: category.colorHex,
                        isSelected: selected?.id == category.id
                    ) {
                        selected = category
                    }
                }
            }
            .padding(.horizontal)
        }
    }
}

struct CategoryChip: View {
    let name: String
    let icon: String
    let color: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.caption)
                Text(name)
                    .font(.caption)
                    .fontWeight(isSelected ? .semibold : .regular)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(isSelected ? Color(hex: color).opacity(0.2) : Color(.systemGray6))
            .foregroundStyle(isSelected ? Color(hex: color) : .secondary)
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}
