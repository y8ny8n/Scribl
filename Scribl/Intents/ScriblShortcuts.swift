import AppIntents

struct ScriblShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AddEntryIntent(),
            phrases: [
                "\(.applicationName)에 기록해",
                "\(.applicationName)에 메모해",
                "\(.applicationName) 기록",
            ],
            shortTitle: "끄적 기록",
            systemImageName: "pencil.and.scribble"
        )

        AppShortcut(
            intent: SearchEntryIntent(),
            phrases: [
                "\(.applicationName)에서 오늘 기록 보여줘",
                "\(.applicationName) 오늘 뭐 기록했어",
                "\(.applicationName) 확인",
            ],
            shortTitle: "오늘 기록 보기",
            systemImageName: "list.bullet"
        )
    }
}
