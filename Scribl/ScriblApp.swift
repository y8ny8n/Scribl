import SwiftUI
import SwiftData

@main
struct ScriblApp: App {
    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            ScriblEntry.self,
            Category.self,
            Tag.self,
            UserCorrection.self,
        ])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            return try ModelContainer(for: schema, configurations: [config])
        } catch {
            fatalError("ModelContainer 생성 실패: \(error)")
        }
    }()

    @State private var processingState = ProcessingState()
    @State private var widgetOpenState = WidgetOpenState()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(processingState)
                .environment(widgetOpenState)
                .onAppear {
                    widgetOpenState.consume()
                }
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .active {
                        // 앱이 포그라운드로 전환될 때마다 위젯 템플릿 확인
                        widgetOpenState.consume()
                    }
                }
        }
        .modelContainer(sharedModelContainer)
    }
}

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(WidgetOpenState.self) private var widgetOpenState
    @State private var selectedTab: Int = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            MainView()
                .tabItem {
                    Label("타임라인", systemImage: "clock.arrow.circlepath")
                }
                .tag(0)

            ScriblCalendarView()
                .tabItem {
                    Label("캘린더", systemImage: "calendar")
                }
                .tag(1)

            InsightsView()
                .tabItem {
                    Label("인사이트", systemImage: "chart.bar.xaxis")
                }
                .tag(2)

            SettingsView()
                .tabItem {
                    Label("설정", systemImage: "gearshape")
                }
                .tag(3)
        }
        .onAppear {
            let repository = EntryRepository(modelContext: modelContext)
            repository.seedDefaultCategoriesIfNeeded()
        }
        .onChange(of: widgetOpenState.shouldFocusInput) { _, shouldFocus in
            // 위젯에서 탭 → 타임라인 탭으로 자동 전환
            if shouldFocus {
                selectedTab = 0
            }
        }
    }
}
