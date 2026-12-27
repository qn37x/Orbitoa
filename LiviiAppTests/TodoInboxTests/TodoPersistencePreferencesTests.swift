import Foundation
import Testing

@testable import LiviiApp

@Suite("View Preference Persistence")
struct TodoPersistencePreferencesTests {
    @Test("TodoGroupingOption round-trips through UserDefaults raw values")
    func todoGroupingOptionRoundTrip() {
        let suiteName = "livii.tests.todoGrouping.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        for option in TodoGroupingOption.allCases {
            defaults.set(option.rawValue, forKey: "livii.todo.groupOption")
            let restored = defaults.string(forKey: "livii.todo.groupOption")
                .flatMap(TodoGroupingOption.init(rawValue:))
            #expect(restored == option)
        }
    }

    @Test("TodoSortOption round-trips through UserDefaults raw values")
    func todoSortOptionRoundTrip() {
        let suiteName = "livii.tests.todoSort.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        for option in TodoSortOption.allCases {
            defaults.set(option.rawValue, forKey: "livii.todo.sortOption")
            let restored = defaults.string(forKey: "livii.todo.sortOption")
                .flatMap(TodoSortOption.init(rawValue:))
            #expect(restored == option)
        }
    }

    @Test("TodayPlanner, FocusTimer, and AICompanion preference enums round-trip cleanly")
    func crossFeaturePreferenceEnumsRoundTrip() {
        let suiteName = "livii.tests.crossFeature.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        for mode in TodayGroupingMode.allCases {
            defaults.set(mode.rawValue, forKey: "livii.today.groupingMode")
            #expect(TodayGroupingMode(rawValue: defaults.string(forKey: "livii.today.groupingMode") ?? "") == mode)
        }

        for sort in TaskSortOption.allCases {
            defaults.set(sort.rawValue, forKey: "livii.today.sortOption")
            #expect(TaskSortOption(rawValue: defaults.string(forKey: "livii.today.sortOption") ?? "") == sort)
        }

        for soundscape in SoundscapeKind.allCases {
            defaults.set(soundscape.rawValue, forKey: "livii.focus.soundscape")
            #expect(SoundscapeKind(rawValue: defaults.string(forKey: "livii.focus.soundscape") ?? "") == soundscape)
        }

        for lang in AICompanionLanguageOption.allCases {
            defaults.set(lang.rawValue, forKey: "livii.ai.selectedLanguage")
            #expect(AICompanionLanguageOption(rawValue: defaults.string(forKey: "livii.ai.selectedLanguage") ?? "") == lang)
        }
    }
}
