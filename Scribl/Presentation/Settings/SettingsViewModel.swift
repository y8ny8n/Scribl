import Foundation
import SwiftData
import Observation

@Observable
final class SettingsViewModel {
    var categories: [Category] = []
    var defaultInputMode: InputMode = .quick
    var autoClassify: Bool = true

    private let repository: EntryRepository

    enum InputMode: String, CaseIterable {
        case quick = "Quick"
        case detail = "Detail"

        var displayName: String {
            switch self {
            case .quick: "빠른 입력"
            case .detail: "상세 입력"
            }
        }
    }

    init(repository: EntryRepository) {
        self.repository = repository
        loadSettings()
    }

    func loadCategories() {
        categories = (try? repository.fetchCategories()) ?? []
    }

    func addCategory(name: String, icon: String, colorHex: String, keywords: [String]) {
        let maxOrder = categories.map(\.sortOrder).max() ?? -1
        let category = Category(
            name: name,
            icon: icon,
            colorHex: colorHex,
            sortOrder: maxOrder + 1,
            keywords: keywords
        )
        repository.addCategory(category)
        loadCategories()
    }

    func deleteCategory(_ category: Category) {
        guard !category.isDefault else { return }
        repository.deleteCategory(category)
        loadCategories()
    }

    private func loadSettings() {
        let modeRaw = UserDefaults.standard.string(forKey: "defaultInputMode") ?? "quick"
        defaultInputMode = InputMode(rawValue: modeRaw) ?? .quick
        autoClassify = UserDefaults.standard.bool(forKey: "autoClassify")
        if !UserDefaults.standard.contains(key: "autoClassify") {
            autoClassify = true
        }
    }

    func saveSettings() {
        UserDefaults.standard.set(defaultInputMode.rawValue, forKey: "defaultInputMode")
        UserDefaults.standard.set(autoClassify, forKey: "autoClassify")
    }
}

extension UserDefaults {
    func contains(key: String) -> Bool {
        object(forKey: key) != nil
    }
}
