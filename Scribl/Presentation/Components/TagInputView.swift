import SwiftUI
import SwiftData

struct TagInputView: View {
    @Binding var selectedTags: [Tag]
    @Environment(\.modelContext) private var modelContext
    @State private var inputText = ""
    @State private var suggestions: [Tag] = []
    @State private var showSuggestions = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Selected tags
            if !selectedTags.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(selectedTags) { tag in
                            HStack(spacing: 3) {
                                Text("#\(tag.name)")
                                    .font(.caption2)
                                Button {
                                    selectedTags.removeAll { $0.id == tag.id }
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.caption2)
                                }
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.accentColor.opacity(0.1))
                            .foregroundStyle(Color.accentColor)
                            .clipShape(Capsule())
                        }
                    }
                }
            }

            // Tag input
            HStack {
                Image(systemName: "tag")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField("태그 추가 (예: 카페, 외식)", text: $inputText)
                    .font(.caption)
                    .textInputAutocapitalization(.never)
                    .onChange(of: inputText) { _, newValue in
                        updateSuggestions(query: newValue)
                    }
                    .onSubmit {
                        addTag(name: inputText)
                    }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color(.systemGray6))
            .clipShape(RoundedRectangle(cornerRadius: 8))

            // Suggestions dropdown
            if showSuggestions && !suggestions.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(suggestions) { tag in
                            Button {
                                selectTag(tag)
                            } label: {
                                Text("#\(tag.name)")
                                    .font(.caption2)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Color(.systemGray5))
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
    }

    private func updateSuggestions(query: String) {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else {
            showSuggestions = false
            suggestions = []
            return
        }

        let repository = EntryRepository(modelContext: modelContext)
        if let allTags = try? repository.fetchTags(limit: 20) {
            suggestions = allTags.filter { tag in
                tag.name.localizedCaseInsensitiveContains(trimmed) &&
                !selectedTags.contains(where: { $0.id == tag.id })
            }
            showSuggestions = !suggestions.isEmpty
        }
    }

    private func selectTag(_ tag: Tag) {
        if !selectedTags.contains(where: { $0.id == tag.id }) {
            selectedTags.append(tag)
        }
        inputText = ""
        showSuggestions = false
    }

    private func addTag(name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
        guard !trimmed.isEmpty else { return }

        let repository = EntryRepository(modelContext: modelContext)
        let tag = repository.findOrCreateTag(name: trimmed)
        if !selectedTags.contains(where: { $0.id == tag.id }) {
            selectedTags.append(tag)
        }
        inputText = ""
        showSuggestions = false
    }
}
