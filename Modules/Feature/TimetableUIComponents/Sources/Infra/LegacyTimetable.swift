//
//  LegacyTimetable.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import Foundation
import ThemesInterface
import TimetableInterface

/// A timetable stored before the `v2` API, whose IDs are strings instead of numbers.
///
/// The widget draws it after an app update until the user opens the app, which then stores a new timetable.
/// Remove this once versions from before `v2` are no longer in use.
public struct LegacyTimetable: Decodable {
    private let title: String
    private let quarter: Quarter
    private let lectures: [LegacyLecture]
    private let theme: LegacyThemeType
    private let isPrimary: Bool

    /// The IDs are negative placeholders, which the server never uses. They only tell the lectures apart.
    public func toTimetable() -> Timetable {
        Timetable(
            id: -1,
            title: title,
            quarter: quarter,
            lectures: lectures.enumerated().map { index, lecture in lecture.toLecture(placeholderID: -Int64(index + 1))
            },
            userID: nil,
            theme: theme.toThemeType(),
            isPrimary: isPrimary
        )
    }
}

private struct LegacyLecture: Decodable {
    let courseTitle: String
    let timePlaces: [TimePlace]
    let lectureNumber: String?
    let instructor: String?
    let credit: Int64?
    let courseNumber: String?
    let department: String?
    let academicYear: String?
    let remark: String?
    let evLecture: EvLecture?
    let colorIndex: Int
    let customColor: LectureColor?
    let classification: String?
    let category: String?
    let wasFull: Bool
    let registrationCount: Int32
    let quota: Int32?
    let freshmenQuota: Int32?
    let categoryPre2025: String?

    func toLecture(placeholderID: Int64) -> Lecture {
        Lecture(
            id: LectureID(rawValue: placeholderID),
            timetableLectureID: TimetableLectureID(rawValue: placeholderID),
            courseTitle: courseTitle,
            timePlaces: timePlaces,
            lectureNumber: lectureNumber,
            instructor: instructor,
            credit: credit,
            courseNumber: courseNumber,
            department: department,
            academicYear: academicYear,
            remark: remark,
            evLecture: evLecture,
            colorIndex: colorIndex,
            customColor: customColor,
            classification: classification,
            category: category,
            wasFull: wasFull,
            registrationCount: registrationCount,
            quota: quota,
            freshmenQuota: freshmenQuota,
            categoryPre2025: categoryPre2025
        )
    }
}

/// The case and label names are part of the stored format.
private enum LegacyThemeType: Decodable {
    case builtInTheme(LegacyTheme)
    case customTheme(themeID: String)

    func toThemeType() -> ThemeType {
        switch self {
        case .builtInTheme(let theme):
            .builtInTheme(Theme(id: -1, name: theme.name, colors: theme.colors, status: .builtIn))
        case .customTheme:
            .customTheme(themeID: -1)
        }
    }
}

private struct LegacyTheme: Decodable {
    let name: String
    let colors: [LectureColor]
}
