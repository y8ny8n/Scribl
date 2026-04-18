import SwiftUI
import SwiftData

struct ScriblCalendarView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var viewModel: CalendarViewModel?

    var body: some View {
        NavigationStack {
            Group {
                if let vm = viewModel {
                    calendarContent(vm)
                } else {
                    ProgressView()
                }
            }
            .navigationTitle("캘린더")
            .onAppear {
                if viewModel == nil {
                    viewModel = CalendarViewModel(
                        repository: EntryRepository(modelContext: modelContext)
                    )
                }
                viewModel?.loadMonth()
            }
        }
    }

    @ViewBuilder
    private func calendarContent(_ vm: CalendarViewModel) -> some View {
        VStack(spacing: 0) {
            // 월 네비게이션
            HStack {
                Button { vm.previousMonth() } label: {
                    Image(systemName: "chevron.left")
                        .font(.title3)
                }
                Spacer()
                Text(vm.monthTitle)
                    .font(.headline)
                Spacer()
                Button { vm.nextMonth() } label: {
                    Image(systemName: "chevron.right")
                        .font(.title3)
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)

            // 요일 헤더
            HStack(spacing: 0) {
                ForEach(["일", "월", "화", "수", "목", "금", "토"], id: \.self) { day in
                    Text(day)
                        .font(.caption2)
                        .fontWeight(.medium)
                        .foregroundStyle(day == "일" ? .red : day == "토" ? .blue : .secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 4)

            // 캘린더 그리드
            let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)
            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(Array(vm.daysInMonth.enumerated()), id: \.offset) { _, date in
                    if let date {
                        dayCell(date: date, vm: vm)
                    } else {
                        Color.clear.frame(height: 44)
                    }
                }
            }
            .padding(.horizontal, 8)

            Divider().padding(.top, 8)

            // 선택된 날짜 기록 목록
            if let selected = vm.selectedDate {
                HStack {
                    Text(selected.dateString)
                        .font(.subheadline)
                        .fontWeight(.medium)
                    Spacer()
                    Text("\(vm.entriesForSelectedDate.count)건")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal)
                .padding(.top, 8)

                if vm.entriesForSelectedDate.isEmpty {
                    Spacer()
                    Text("이 날은 기록이 없어요")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Spacer()
                } else {
                    List {
                        ForEach(vm.entriesForSelectedDate) { entry in
                            NavigationLink {
                                EntryDetailView(entry: entry, onSave: {
                                    vm.selectDate(selected)
                                    vm.loadMonth()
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
                        }
                    }
                    .listStyle(.plain)
                }
            } else {
                Spacer()
                Text("날짜를 선택해주세요")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
            }
        }
    }

    @ViewBuilder
    private func dayCell(date: Date, vm: CalendarViewModel) -> some View {
        let calendar = Calendar.current
        let isToday = calendar.isDateInToday(date)
        let isSelected = vm.selectedDate.map { calendar.isDate($0, inSameDayAs: date) } ?? false
        let dayStart = calendar.startOfDay(for: date)
        let dots = vm.datesWithEntries[dayStart] ?? []

        Button {
            vm.selectDate(date)
        } label: {
            VStack(spacing: 2) {
                Text("\(calendar.component(.day, from: date))")
                    .font(.subheadline)
                    .fontWeight(isToday ? .bold : .regular)
                    .foregroundStyle(isSelected ? .white : isToday ? Color.accentColor : .primary)
                    .frame(width: 32, height: 32)
                    .background(isSelected ? Color.accentColor : Color.clear)
                    .clipShape(Circle())

                // 카테고리 도트
                HStack(spacing: 2) {
                    ForEach(dots.prefix(3), id: \.self) { colorHex in
                        Circle()
                            .fill(Color(hex: colorHex))
                            .frame(width: 5, height: 5)
                    }
                }
                .frame(height: 6)
            }
        }
        .buttonStyle(.plain)
        .frame(height: 44)
    }
}
