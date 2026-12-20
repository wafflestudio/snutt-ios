//
//  TimetablePainter+Theme.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import ThemesInterface
import TimetableInterface

extension TimetablePainter {
    @MainActor
    public func resolveColor(for lecture: Lecture) -> LectureColor {
        let lectureIndex = currentTimetable?.lectures.firstIndex { $0.id == lecture.id }
        // A lecture being created isn't in the timetable yet, but its color already comes from the timetable's theme.
        guard lectureIndex != nil || lecture.id == .draft else {
            return lecture.customColor ?? Theme.snutt.colors.first ?? .temporary
        }
        if let preferredTheme, let lectureIndex {
            return preferredTheme.color(at: lectureIndex)
        }
        if lecture.colorIndex == 0 {
            return lecture.customColor ?? .temporary
        }
        // The server assigns each lecture a color of the theme, whether built in or custom.
        let theme: Theme? =
            switch currentTimetable?.theme ?? .builtInTheme(.snutt) {
            case .builtInTheme(let theme):
                theme
            case .customTheme(let themeID):
                availableThemes.first { $0.id == themeID }
            }
        // The available themes are the user's own, so a friend's custom theme isn't among them.
        guard let theme else {
            return lecture.serverColor ?? Theme.snutt.color(at: lecture.colorIndex - 1)
        }
        return theme.color(at: lecture.colorIndex - 1)
    }
}

extension Theme {
    fileprivate func color(at index: Int) -> LectureColor {
        guard !colors.isEmpty else { return .temporary }
        return colors.get(at: index % colors.count) ?? .temporary
    }
}
