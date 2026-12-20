//
//  SNUTTWidgetDataSource.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import Dependencies
import DependenciesUtility
import Foundation
import ThemesInterface
import TimetableInterface
import TimetableUIComponents

final class SNUTTWidgetDataSource {
    private let userDefaults: UserDefaults.Dependency
    init() {
        @Dependency(\.bundleInfo) var bundleInfo
        let appGroupSuiteName = "group.\(bundleInfo.bundleIdentifier.replacingOccurrences(of: ".widget", with: ""))"
        userDefaults = .init(suitename: appGroupSuiteName) ?? .standard
    }

    var currentTimetable: Timetable? {
        guard let data = userDefaults.data(forKey: TimetableUserDefaultsKeys.currentTimetable.rawValue) else {
            return nil
        }
        let decoder = JSONDecoder()
        return (try? decoder.decode(Timetable.self, from: data))
            ?? (try? decoder.decode(LegacyTimetable.self, from: data))?.toTimetable()
    }

    var timetableConfiguration: TimetableConfiguration {
        guard let data = userDefaults.data(forKey: TimetableUserDefaultsKeys.timetableConfiguration.rawValue),
            let configuration = try? JSONDecoder().decode(TimetableConfiguration.self, from: data)
        else { return .init() }
        return configuration
    }

    var availableThemes: [Theme] {
        guard let data = userDefaults.data(forKey: ThemeUserDefaultsKeys.availableThemes.rawValue),
            let themes = try? JSONDecoder().decode([Theme].self, from: data)
        else { return [] }
        return themes
    }
}
