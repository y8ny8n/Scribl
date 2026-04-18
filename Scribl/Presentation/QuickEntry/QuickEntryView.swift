import SwiftUI
import SwiftData

struct ChatInputBar: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(ProcessingState.self) private var processingState
    @Environment(WidgetOpenState.self) private var widgetOpenState
    @State private var viewModel: QuickEntryViewModel?
    @FocusState private var isInputFocused: Bool
    var onSaved: () -> Void

    var body: some View {
        if let vm = viewModel {
            inputContent(vm)
        } else {
            Color.clear.onAppear {
                let vm = QuickEntryViewModel(
                    repository: EntryRepository(modelContext: modelContext)
                )
                vm.processingState = processingState
                viewModel = vm
                applyWidgetTemplateIfNeeded()
            }
        }
    }

    @ViewBuilder
    private func inputContent(_ vm: QuickEntryViewModel) -> some View {
        VStack(spacing: 0) {
            Divider()

            // 토스트 알림
            if vm.showToast, let result = vm.lastAIResult {
                ClassificationToast(
                    categoryNames: result.categories.map(\.name),
                    tagNames: result.tags.map(\.name),
                    mood: result.mood,
                    amount: result.amount,
                    onTap: {
                        // TODO: 수정 시트 열기 (Phase 3에서 EntryDetailView 연결)
                        vm.showToast = false
                    },
                    onDismiss: {
                        vm.showToast = false
                    }
                )
                .padding(.vertical, 4)
            }

            // 모델 로딩 / 분류 중
            if vm.isModelLoading {
                HStack(spacing: 6) {
                    ProgressView(value: vm.modelLoadProgress)
                        .frame(width: 60)
                    Text("AI 모델 준비 중... \(Int(vm.modelLoadProgress * 100))%")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .background(Color(.systemGray6))
            }

            if vm.isClassifying {
                HStack(spacing: 6) {
                    ProgressView().scaleEffect(0.7)
                    Text("AI가 분류하는 중...")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .background(Color(.systemGray6))
            }

            // 카테고리 선택 (기본 고정 노출)
            detailSection(vm)
                .padding(.top, 8)

            // AI 추천 미리보기
            if isInputFocused, (vm.suggestedMood != nil || vm.suggestedAmount != nil) {
                HStack(spacing: 5) {
                    if let amount = vm.suggestedAmount {
                        Text(amount.wonString)
                            .font(.caption2)
                            .foregroundStyle(Color(hex: "#FF6B6B"))
                    }
                    if let mood = vm.suggestedMood {
                        Text(mood).font(.caption2)
                    }
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 4)
            }

            // 입력바
            HStack(spacing: 8) {
                TextField("아무거나 끄적여보세요...", text: Binding(
                    get: { vm.inputText },
                    set: { vm.inputText = $0 }
                ), axis: .vertical)
                    .textFieldStyle(.plain)
                    .lineLimit(1...4)
                    .focused($isInputFocused)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color(.systemGray6))
                    .clipShape(RoundedRectangle(cornerRadius: 20))
                    .onChange(of: vm.inputText) {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            vm.classifyInput()
                        }
                    }

                Button {
                    withAnimation(.spring(duration: 0.25)) {
                        vm.saveEntry()
                        isInputFocused = false
                    }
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
        .background(Color(.systemBackground))
        .onChange(of: vm.isSaved) { _, saved in
            if saved { onSaved() }
        }
        .onChange(of: widgetOpenState.shouldFocusInput) { _, shouldFocus in
            if shouldFocus {
                applyWidgetTemplateIfNeeded()
            }
        }
        .onChange(of: vm.backgroundEnhanceCompleted) { _, done in
            if done {
                onSaved()
                vm.backgroundEnhanceCompleted = false
            }
        }
        // 새 카테고리 제안 Alert (이름 수정 가능)
        .alert("새 카테고리 추가", isPresented: Binding(
            get: { vm.showNewCategoryAlert },
            set: { vm.showNewCategoryAlert = $0 }
        )) {
            TextField("카테고리 이름", text: Binding(
                get: { vm.suggestedNewCategoryName ?? "" },
                set: { vm.suggestedNewCategoryName = $0 }
            ))
            Button("추가") { vm.acceptNewCategory() }
            Button("아니요", role: .cancel) { vm.rejectNewCategory() }
        } message: {
            Text("AI가 새 카테고리를 제안했어요. 이름을 확인하거나 수정해주세요.")
        }
    }

    @ViewBuilder
    private func detailSection(_ vm: QuickEntryViewModel) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            // 카테고리 다중 선택
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(vm.categories) { category in
                        Button {
                            vm.toggleCategory(category)
                        } label: {
                            HStack(spacing: 3) {
                                Image(systemName: category.icon)
                                    .font(.caption2)
                                Text(category.name)
                                    .font(.caption2)
                                    .fontWeight(vm.isCategorySelected(category) ? .semibold : .regular)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                vm.isCategorySelected(category)
                                ? Color(hex: category.colorHex).opacity(0.2)
                                : Color(.systemGray6)
                            )
                            .foregroundStyle(
                                vm.isCategorySelected(category)
                                ? Color(hex: category.colorHex)
                                : Color.secondary
                            )
                            .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12)
            }
        }
        .padding(.bottom, 4)
    }

    /// 위젯에서 전달된 템플릿을 입력창에 반영 + 포커스
    private func applyWidgetTemplateIfNeeded() {
        guard let template = widgetOpenState.pendingTemplate else { return }
        guard let vm = viewModel else {
            // vm 아직 없으면 잠시 후 재시도
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                applyWidgetTemplateIfNeeded()
            }
            return
        }
        vm.inputText = template
        widgetOpenState.reset()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            isInputFocused = true
        }
    }
}
