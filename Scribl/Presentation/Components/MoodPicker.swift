import SwiftUI

struct MoodPicker: View {
    @Binding var selectedMood: String?

    private let moods = ["😊", "😐", "😢", "😡", "🥰", "😴", "🤔", "🎉", "😰", "💪"]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(moods, id: \.self) { mood in
                    Button {
                        if selectedMood == mood {
                            selectedMood = nil
                        } else {
                            selectedMood = mood
                        }
                    } label: {
                        Text(mood)
                            .font(.title2)
                            .padding(6)
                            .background(selectedMood == mood ? Color.accentColor.opacity(0.2) : Color.clear)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
