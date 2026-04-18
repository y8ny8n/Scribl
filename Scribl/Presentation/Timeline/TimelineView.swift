import SwiftUI
import SwiftData

struct MainView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var viewModel: TimelineViewModel?

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if let vm = viewModel {
                    timelineContent(vm)
                } else {
                    ProgressView()
                }

                ChatInputBar {
                    viewModel?.loadEntries()
                }
            }
            .onTapGesture {
                UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            }
            .navigationTitle("끄적")
            .onAppear {
                if viewModel == nil {
                    viewModel = TimelineViewModel(
                        repository: EntryRepository(modelContext: modelContext)
                    )
                }
                viewModel?.loadEntries()
            }
        }
    }

    @ViewBuilder
    private func timelineContent(_ vm: TimelineViewModel) -> some View {
        VStack(spacing: 0) {
            // 헤더 - 오늘 요약
            HStack {
                let spending = vm.todaySpending()
                if spending > 0 {
                    Text("오늘 소비 \(spending.wonString)")
                        .font(.caption)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color(hex: "#FF6B6B").opacity(0.15))
                        .foregroundStyle(Color(hex: "#FF6B6B"))
                        .clipShape(Capsule())
                }
                Spacer()
                Text("총 \(vm.totalCount)건")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal)
            .padding(.vertical, 8)

            // 카테고리 필터
            CategoryPicker(
                categories: vm.categories,
                selected: Binding(
                    get: { vm.filterCategory },
                    set: {
                        vm.filterCategory = $0
                        vm.loadEntries()
                    }
                )
            )
            .padding(.bottom, 8)

            // 무한 스크롤 리스트 (날짜별 그룹)
            if vm.entries.isEmpty {
                Spacer()
                VStack(spacing: 12) {
                    Image(systemName: "pencil.and.scribble")
                        .font(.system(size: 48))
                        .foregroundStyle(.secondary.opacity(0.5))
                    Text("아직 기록이 없어요")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text("아래에서 아무거나 끄적여보세요!")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
                Spacer()
            } else {
                ScrollViewReader { proxy in
                    List {
                        // 상단 로딩 (과거 더 불러오기)
                        if vm.isLoadingMore {
                            HStack {
                                Spacer()
                                ProgressView()
                                Spacer()
                            }
                            .listRowSeparator(.hidden)
                        }

                        ForEach(vm.groupedEntries, id: \.date) { group in
                            Section {
                                ForEach(group.entries) { entry in
                                    NavigationLink {
                                        EntryDetailView(entry: entry, onSave: {
                                            vm.loadEntries()
                                        })
                                    } label: {
                                        EntryCard(entry: entry)
                                    }
                                    .swipeActions(edge: .trailing) {
                                        Button(role: .destructive) {
                                            vm.deleteEntry(entry)
                                        } label: {
                                            Label("삭제", systemImage: "trash")
                                        }
                                    }
                                    .onAppear {
                                        // 리스트의 첫 번째(가장 오래된) 아이템이 보이면 과거 더 로드
                                        if let first = group.entries.first, first.id == entry.id,
                                           group.date == vm.groupedEntries.first?.date {
                                            vm.loadMoreIfNeeded(currentItem: entry)
                                        }
                                    }
                                }
                            } header: {
                                dateHeader(for: group.date)
                                    .id(Calendar.current.startOfDay(for: group.date))
                            }
                        }
                    }
                    .listStyle(.plain)
                    .onAppear {
                        // 앱 열 때 오늘 날짜로 자동 스크롤
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                            let today = Calendar.current.startOfDay(for: Date())
                            withAnimation {
                                proxy.scrollTo(today, anchor: .top)
                            }
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func dateHeader(for date: Date) -> some View {
        let calendar = Calendar.current
        let isToday = calendar.isDateInToday(date)
        let isYesterday = calendar.isDateInYesterday(date)
        let isTomorrow = calendar.isDateInTomorrow(date)
        let isFuture = date > calendar.startOfDay(for: Date())

        let formatter: DateFormatter = {
            let f = DateFormatter()
            f.locale = Locale(identifier: "ko_KR")
            f.dateFormat = "M월 d일 (E)"
            return f
        }()

        HStack(spacing: 6) {
            if isToday {
                Text("오늘")
                    .font(.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Color.accentColor)
                    .clipShape(Capsule())
            } else if isYesterday {
                Text("어제")
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundStyle(.secondary)
            } else if isTomorrow {
                Text("내일")
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundStyle(Color.accentColor.opacity(0.8))
            } else if isFuture {
                Image(systemName: "calendar.badge.clock")
                    .font(.caption2)
                    .foregroundStyle(Color.accentColor.opacity(0.7))
            }
            Text(formatter.string(from: date))
                .font(.caption)
                .fontWeight(isToday ? .semibold : .regular)
                .foregroundStyle(isToday ? .primary : .secondary)
        }
    }
}
