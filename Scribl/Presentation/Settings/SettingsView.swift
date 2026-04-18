import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var viewModel: SettingsViewModel?

    var body: some View {
        NavigationStack {
            Group {
                if let vm = viewModel {
                    settingsContent(vm)
                } else {
                    ProgressView()
                }
            }
            .navigationTitle("설정")
            .onAppear {
                if viewModel == nil {
                    viewModel = SettingsViewModel(
                        repository: EntryRepository(modelContext: modelContext)
                    )
                }
                viewModel?.loadCategories()
            }
        }
    }

    @ViewBuilder
    private func settingsContent(_ vm: SettingsViewModel) -> some View {
        List {
            // Input mode
            Section("입력 모드") {
                Picker("기본 입력 모드", selection: Binding(
                    get: { vm.defaultInputMode },
                    set: {
                        vm.defaultInputMode = $0
                        vm.saveSettings()
                    }
                )) {
                    ForEach(SettingsViewModel.InputMode.allCases, id: \.self) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }

                Toggle("자동 분류", isOn: Binding(
                    get: { vm.autoClassify },
                    set: {
                        vm.autoClassify = $0
                        vm.saveSettings()
                    }
                ))
            }

            // Categories
            Section("카테고리") {
                ForEach(vm.categories) { category in
                    NavigationLink {
                        CategoryEditView(category: category)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: category.icon)
                                .foregroundStyle(Color(hex: category.colorHex))
                                .frame(width: 28)
                            Text(category.name)
                            Spacer()
                            if category.isDefault {
                                Text("기본")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .onDelete { indexSet in
                    for index in indexSet {
                        let category = vm.categories[index]
                        vm.deleteCategory(category)
                    }
                }

                NavigationLink {
                    CategoryManageView(viewModel: vm)
                } label: {
                    Label("카테고리 추가", systemImage: "plus.circle")
                }
            }

            // About
            Section("정보") {
                HStack {
                    Text("버전")
                    Spacer()
                    Text("1.0.0")
                        .foregroundStyle(.secondary)
                }

                HStack {
                    Text("Siri 단축어")
                    Spacer()
                    Text("\"끄적에 기록해\"")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}
