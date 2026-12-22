import Foundation
import Testing

@testable import NebliiApp

@Suite("View Preference Persistence")
struct TodoPersistencePreferencesTests {
    @Test("TodoGroupingOption round-trips through UserDefaults raw values")
    func todoGroupingOptionRoundTrip() {
        let suiteName = "neblii.tests.todoGrouping.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        for option in TodoGroupingOption.allCases {
            defaults.set(option.rawValue, forKey: "neblii.todo.groupOption")
            let restored = defaults.string(forKey: "neblii.todo.groupOption")
                .flatMap(TodoGroupingOption.init(rawValue:))
            #expect(restored == option)
        }
    }

    @Test("TodoSortOption round-trips through UserDefaults raw values")
    func todoSortOptionRoundTrip() {
        let suiteName = "neblii.tests.todoSort.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        for option in TodoSortOption.allCases {
            defaults.set(option.rawValue, forKey: "neblii.todo.sortOption")
            let restored = defaults.string(forKey: "neblii.todo.sortOption")
                .flatMap(TodoSortOption.init(rawValue:))
            #expect(restored == option)
        }
    }

    @Test("TodayPlanner, FocusTimer, and AICompanion preference enums round-trip cleanly")
    func crossFeaturePreferenceEnumsRoundTrip() {
        let suiteName = "neblii.tests.crossFeature.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        for mode in TodayGroupingMode.allCases {
            defaults.set(mode.rawValue, forKey: "neblii.today.groupingMode")
            #expect(TodayGroupingMode(rawValue: defaults.string(forKey: "neblii.today.groupingMode") ?? "") == mode)
        }

        for sort in TaskSortOption.allCases {
            defaults.set(sort.rawValue, forKey: "neblii.today.sortOption")
            #expect(TaskSortOption(rawValue: defaults.string(forKey: "neblii.today.sortOption") ?? "") == sort)
        }

        for soundscape in SoundscapeKind.allCases {
            defaults.set(soundscape.rawValue, forKey: "neblii.focus.soundscape")
            #expect(SoundscapeKind(rawValue: defaults.string(forKey: "neblii.focus.soundscape") ?? "") == soundscape)
        }

        for lang in AICompanionLanguageOption.allCases {
            defaults.set(lang.rawValue, forKey: "neblii.ai.selectedLanguage")
            #expect(AICompanionLanguageOption(rawValue: defaults.string(forKey: "neblii.ai.selectedLanguage") ?? "") == lang)
        }
    }
}
