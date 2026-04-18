import SwiftUI
import SwiftData

struct InsightsView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var viewModel: InsightsViewModel?
    @FocusState private var isInputFocused: Bool

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if let vm = viewModel {
                    chatContent(vm)
                } else {
                    ProgressView()
                }
            }
            .navigationTitle("인사이트")
            .onAppear {
                if viewModel == nil {
                    let repo = EntryRepository(modelContext: modelContext)
                    let vm = InsightsViewModel(repository: repo)
                    vm.setupService(llm: LocalLLMClassifier())
                    viewModel = vm
                }
            }
        }
    }

    @ViewBuilder
    private func chatContent(_ vm: InsightsViewModel) -> some View {
        // 메시지가 없으면 퀵 질문 표시
        if vm.messages.isEmpty {
            Spacer()
            VStack(spacing: 16) {
                Image(systemName: "chart.bar.doc.horizontal")
                    .font(.system(size: 48))
                    .foregroundStyle(.secondary.opacity(0.5))
                Text("데이터에 대해 물어보세요!")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                // 퀵 질문 칩
                VStack(spacing: 8) {
                    ForEach(vm.quickQuestions, id: \.self) { question in
                        Button {
                            vm.askQuickQuestion(question)
                        } label: {
                            Text(question)
                                .font(.subheadline)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .frame(maxWidth: .infinity)
                                .background(Color(.systemGray6))
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 32)
            }
            Spacer()
        } else {
            // 채팅 메시지
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(vm.messages) { message in
                            messageBubble(message)
                                .id(message.id)
                        }

                        if vm.isQuerying {
                            HStack {
                                ProgressView()
                                    .scaleEffect(0.8)
                                Text("분석 중...")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Spacer()
                            }
                            .padding(.horizontal)
                        }
                    }
                    .padding(.vertical, 8)
                }
                .onChange(of: vm.messages.count) {
                    if let last = vm.messages.last {
                        withAnimation {
                            proxy.scrollTo(last.id, anchor: .bottom)
                        }
                    }
                }
            }
        }

        Divider()

        // 입력바
        HStack(spacing: 8) {
            TextField("질문을 입력하세요...", text: Binding(
                get: { vm.inputText },
                set: { vm.inputText = $0 }
            ))
                .textFieldStyle(.plain)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color(.systemGray6))
                .clipShape(RoundedRectangle(cornerRadius: 20))
                .focused($isInputFocused)
                .onSubmit { vm.sendQuestion() }

            Button {
                vm.sendQuestion()
                isInputFocused = false
            } label: {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.title)
                    .foregroundStyle(
                        vm.inputText.trimmingCharacters(in: .whitespaces).isEmpty
                        ? Color.secondary : Color.accentColor
                    )
            }
            .disabled(vm.inputText.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private func messageBubble(_ message: ChatMessage) -> some View {
        HStack {
            if message.isUser { Spacer() }

            VStack(alignment: message.isUser ? .trailing : .leading, spacing: 4) {
                Text(message.content)
                    .font(.subheadline)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(message.isUser ? Color.accentColor : Color(.systemGray5))
                    .foregroundStyle(message.isUser ? .white : .primary)
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                // 관련 기록 미리보기 (최대 3건)
                if !message.entries.isEmpty && !message.isUser {
                    VStack(spacing: 4) {
                        ForEach(message.entries.prefix(3)) { entry in
                            HStack(spacing: 6) {
                                if let cat = entry.categories.first {
                                    Image(systemName: cat.icon)
                                        .font(.caption2)
                                        .foregroundStyle(Color(hex: cat.colorHex))
                                }
                                Text(entry.content)
                                    .font(.caption)
                                    .lineLimit(1)
                                Spacer()
                                if let amount = entry.amount {
                                    Text(amount.wonString)
                                        .font(.caption2)
                                        .foregroundStyle(Color(hex: "#FF6B6B"))
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Color(.systemGray6))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                    }
                    .padding(.horizontal, 4)
                }
            }
            .frame(maxWidth: 280, alignment: message.isUser ? .trailing : .leading)

            if !message.isUser { Spacer() }
        }
        .padding(.horizontal)
    }
}
