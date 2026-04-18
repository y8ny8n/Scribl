import SwiftUI

struct CategoryManageView: View {
    @Bindable var viewModel: SettingsViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var selectedIcon = "tag.circle.fill"
    @State private var selectedColor = "#54A0FF"
    @State private var keywordsText = ""

    private let iconOptions = [
        "tag.circle.fill", "cart.circle.fill", "book.circle.fill",
        "gamecontroller.fill", "heart.circle.fill", "star.circle.fill",
        "music.note", "film.circle.fill", "globe.americas.fill",
        "figure.walk.circle.fill", "cup.and.saucer.fill", "bed.double.circle.fill",
        "stethoscope.circle.fill", "car.circle.fill", "house.circle.fill",
        "gift.circle.fill", "creditcard.circle.fill", "airplane.circle.fill",
    ]

    private let colorOptions = [
        "#FF6B6B", "#FF9FF3", "#54A0FF", "#5F27CD",
        "#FF9F43", "#10AC84", "#EE5A24", "#0ABDE3",
        "#4834D4", "#8395A7",
    ]

    var body: some View {
        Form {
            Section("이름") {
                TextField("카테고리 이름", text: $name)
            }

            Section("아이콘") {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 12) {
                    ForEach(iconOptions, id: \.self) { icon in
                        Button {
                            selectedIcon = icon
                        } label: {
                            Image(systemName: icon)
                                .font(.title2)
                                .frame(width: 44, height: 44)
                                .background(selectedIcon == icon ? Color.accentColor.opacity(0.2) : Color.clear)
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Section("색상") {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 10), spacing: 12) {
                    ForEach(colorOptions, id: \.self) { color in
                        Button {
                            selectedColor = color
                        } label: {
                            Circle()
                                .fill(Color(hex: color))
                                .frame(width: 28, height: 28)
                                .overlay {
                                    if selectedColor == color {
                                        Image(systemName: "checkmark")
                                            .font(.caption2)
                                            .fontWeight(.bold)
                                            .foregroundStyle(.white)
                                    }
                                }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Section("자동 분류 키워드") {
                TextField("쉼표로 구분 (예: 운동, 헬스, 러닝)", text: $keywordsText)
                    .font(.subheadline)
            }
        }
        .navigationTitle("카테고리 추가")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("저장") {
                    let keywords = keywordsText
                        .split(separator: ",")
                        .map { $0.trimmingCharacters(in: .whitespaces) }
                        .filter { !$0.isEmpty }

                    viewModel.addCategory(
                        name: name,
                        icon: selectedIcon,
                        colorHex: selectedColor,
                        keywords: keywords
                    )
                    dismiss()
                }
                .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }
}

// MARK: - 카테고리 편집 뷰

struct CategoryEditView: View {
    @Bindable var category: Category
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var newKeyword = ""

    private let iconOptions = [
        "tag.circle.fill", "cart.circle.fill", "book.circle.fill",
        "gamecontroller.fill", "heart.circle.fill", "star.circle.fill",
        "music.note", "film.circle.fill", "globe.americas.fill",
        "figure.walk.circle.fill", "cup.and.saucer.fill", "bed.double.circle.fill",
        "stethoscope.circle.fill", "car.circle.fill", "house.circle.fill",
        "wonsign.circle.fill", "calendar.circle.fill", "note.text",
        "checkmark.circle.fill", "fork.knife.circle.fill", "lightbulb.circle.fill",
    ]

    private let colorOptions = [
        "#FF6B6B", "#FF9FF3", "#54A0FF", "#5F27CD",
        "#FF9F43", "#10AC84", "#EE5A24", "#0ABDE3",
        "#4834D4", "#8395A7",
    ]

    var body: some View {
        Form {
            Section("이름") {
                TextField("카테고리 이름", text: $category.name)
            }

            Section("아이콘") {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7), spacing: 10) {
                    ForEach(iconOptions, id: \.self) { icon in
                        Button {
                            category.icon = icon
                        } label: {
                            Image(systemName: icon)
                                .font(.title3)
                                .frame(width: 38, height: 38)
                                .background(category.icon == icon ? Color.accentColor.opacity(0.2) : Color.clear)
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Section("색상") {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 10), spacing: 10) {
                    ForEach(colorOptions, id: \.self) { color in
                        Button {
                            category.colorHex = color
                        } label: {
                            Circle()
                                .fill(Color(hex: color))
                                .frame(width: 28, height: 28)
                                .overlay {
                                    if category.colorHex == color {
                                        Image(systemName: "checkmark")
                                            .font(.caption2)
                                            .fontWeight(.bold)
                                            .foregroundStyle(.white)
                                    }
                                }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Section("자동 분류 키워드") {
                ForEach(category.keywords, id: \.self) { keyword in
                    Text(keyword)
                }
                .onDelete { indexSet in
                    category.keywords.remove(atOffsets: indexSet)
                }

                HStack {
                    TextField("키워드 추가", text: $newKeyword)
                        .font(.subheadline)
                    Button("추가") {
                        let trimmed = newKeyword.trimmingCharacters(in: .whitespaces)
                        guard !trimmed.isEmpty else { return }
                        if category.keywords.count < 50 {
                            category.keywords.append(trimmed)
                        }
                        newKeyword = ""
                    }
                    .disabled(newKeyword.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .navigationTitle("카테고리 편집")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("저장") {
                    try? modelContext.save()
                    dismiss()
                }
            }
        }
    }
}
