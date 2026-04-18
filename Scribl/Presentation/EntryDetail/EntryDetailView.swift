import SwiftUI
import SwiftData

struct EntryDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Bindable var entry: ScriblEntry
    var onSave: () -> Void

    @State private var content: String = ""
    @State private var selectedMood: String?
    @State private var amount: String = ""
    @State private var recordDate: Date = Date()
    @State private var selectedTags: [Tag] = []
    @State private var categories: [Category] = []
    @State private var selectedCategoryIDs: Set<UUID> = []

    var body: some View {
        Form {
            Section("내용") {
                TextEditor(text: $content)
                    .frame(minHeight: 80)
            }

            Section("카테고리") {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(categories) { category in
                            Button {
                                if selectedCategoryIDs.contains(category.id) {
                                    selectedCategoryIDs.remove(category.id)
                                } else {
                                    selectedCategoryIDs.insert(category.id)
                                }
                            } label: {
                                HStack(spacing: 3) {
                                    Image(systemName: category.icon)
                                        .font(.caption2)
                                    Text(category.name)
                                        .font(.caption)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(
                                    selectedCategoryIDs.contains(category.id)
                                    ? Color(hex: category.colorHex).opacity(0.2)
                                    : Color(.systemGray6)
                                )
                                .foregroundStyle(
                                    selectedCategoryIDs.contains(category.id)
                                    ? Color(hex: category.colorHex)
                                    : Color.secondary
                                )
                                .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            Section("태그") {
                TagInputView(selectedTags: $selectedTags)
            }

            Section("금액") {
                TextField("금액 (없으면 비워두세요)", text: $amount)
                    .keyboardType(.numberPad)
            }

            Section("기분") {
                MoodPicker(selectedMood: $selectedMood)
            }

            Section("기록 날짜") {
                DatePicker("날짜", selection: $recordDate, displayedComponents: [.date, .hourAndMinute])
            }

            Section {
                Button("기록 삭제", role: .destructive) {
                    let repo = EntryRepository(modelContext: modelContext)
                    repo.deleteEntry(entry)
                    onSave()
                    dismiss()
                }
            }
        }
        .navigationTitle("기록 편집")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("저장") {
                    saveChanges()
                    dismiss()
                }
            }
        }
        .onAppear {
            content = entry.content
            selectedMood = entry.mood
            amount = entry.amount.map { String(Int($0)) } ?? ""
            recordDate = entry.recordDate
            selectedTags = entry.tags
            selectedCategoryIDs = Set(entry.categories.map(\.id))

            let repo = EntryRepository(modelContext: modelContext)
            categories = (try? repo.fetchCategories()) ?? []
        }
    }

    private func saveChanges() {
        entry.content = content
        entry.mood = selectedMood
        entry.amount = Double(amount)
        entry.recordDate = recordDate
        entry.tags = selectedTags
        entry.categories = categories.filter { selectedCategoryIDs.contains($0.id) }
        entry.aiClassificationAccepted = false
        entry.updatedAt = Date()

        let repo = EntryRepository(modelContext: modelContext)
        repo.saveContext()
        onSave()
    }
}
