//
//  TimetableAPIRepository.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import APIClientInterface
import AuthInterface
import Dependencies
import Foundation
import FoundationUtility
import Tagged
import ThemesInterface
import TimetableInterface

public struct TimetableAPIRepository: TimetableRepository {
    @Dependency(\.apiClient) private var apiClient

    public init() {}

    public func fetchTimetable(timetableID: TimetableID) async throws -> Timetable {
        try await apiClient.getTimetable(path: .init(timetableId: timetableID.rawValue)).ok.body.json.toTimetable()
    }

    public func fetchRecentTimetable() async throws -> Timetable {
        try await apiClient.getMostRecentlyUpdatedTimetables().ok.body.json.toTimetable()
    }

    public func fetchTimetableMetadataList() async throws -> [TimetableMetadata] {
        try await apiClient.getTimetableBriefs().ok.body.json.map { try $0.toTimetableMetadata() }
    }

    public func updateTimetableTitle(timetableID: TimetableID, title: String) async throws -> [TimetableMetadata] {
        try await apiClient.modifyTimetable(
            path: .init(timetableId: timetableID.rawValue),
            body: .json(.init(title: title))
        ).ok
            .body.json.map { try $0.toTimetableMetadata() }
    }

    public func updateTimetableTheme(timetableID: TimetableID, theme: Theme) async throws -> Timetable {
        let dto: Components.Schemas.TimetableModifyThemeRequestDto =
            switch theme.type {
            case .builtInTheme(let theme):
                .init(theme: .init(rawValue: theme.toPayload().rawValue))
            case .customTheme(let themeID):
                .init(theme: nil, themeId: themeID.rawValue)
            }
        return try await apiClient.modifyTimetableTheme(
            path: .init(timetableId: timetableID.rawValue),
            body: .json(dto)
        ).ok
            .body.json.toTimetable()
    }

    public func setPrimaryTimetable(timetableID: TimetableID) async throws {
        _ = try await apiClient.setPrimary(path: .init(timetableId: timetableID.rawValue)).ok
    }

    public func unsetPrimaryTimetable(timetableID: TimetableID) async throws {
        _ = try await apiClient.unSetPrimary(path: .init(timetableId: timetableID.rawValue)).ok
    }

    public func copyTimetable(timetableID: TimetableID) async throws -> [TimetableMetadata] {
        try await apiClient.copyTimetable(.init(path: .init(timetableId: timetableID.rawValue))).ok.body.json.map {
            try $0.toTimetableMetadata()
        }
    }

    public func deleteTimetable(timetableID: TimetableID) async throws -> [TimetableMetadata] {
        try await apiClient.deleteTimetable(.init(path: .init(timetableId: timetableID.rawValue))).ok.body.json.map {
            try $0.toTimetableMetadata()
        }
    }

    public func addLecture(
        timetableID: TimetableID,
        lectureID: LectureID,
        overrideOnConflict: Bool = false
    ) async throws -> Timetable {
        try await apiClient.addLecture(
            path: .init(timetableId: timetableID.rawValue, lectureId: lectureID.rawValue),
            query: .init(isForced: overrideOnConflict)
        ).ok.body.json.toTimetable()
    }

    public func removeLecture(timetableID: TimetableID, lectureID: TimetableLectureID) async throws -> Timetable {
        try await apiClient.deleteTimetableLecture(
            .init(
                path: .init(
                    timetableId: timetableID.rawValue,
                    timetableLectureId: lectureID.rawValue
                )
            )
        ).ok.body.json.toTimetable()
    }

    public func createTimetable(title: String, quarter: Quarter) async throws -> [TimetableMetadata] {
        try await apiClient.addTimetable(
            .init(
                body: .json(
                    .init(
                        semester: try require(
                            Components.Schemas.TimetableAddRequestDto.semesterPayload(
                                rawValue: quarter.semester.rawValue
                            )
                        ),
                        title: title,
                        year: Int32(quarter.year)
                    )
                )
            )
        ).ok.body.json.map { try $0.toTimetableMetadata() }
    }
}

extension Components.Schemas.TimetableLegacyDto {
    func toTimetable() throws -> Timetable {
        let builtInTheme: Theme =
            switch theme {
            case ._0: .snutt
            case ._1: .fall
            case ._2: .modern
            case ._3: .cherryBlossom
            case ._4: .ice
            case ._5: .lawn
            }
        let themeType: ThemeType =
            if let themeId {
                .customTheme(themeID: ThemeID(rawValue: themeId))
            } else {
                .builtInTheme(builtInTheme)
            }
        return try Timetable(
            id: TimetableID(rawValue: require(_id)),
            title: title,
            quarter: Quarter(year: Int(year), semester: require(Semester(rawValue: semester.rawValue))),
            lectures: lecture_list.map { try $0.toLecture() },
            userID: UserID(rawValue: user_id),
            theme: themeType,
            isPrimary: isPrimary
        )
    }
}

extension Theme {
    func toPayload() -> Components.Schemas.TimetableLegacyDto.themePayload {
        switch self {
        case .snutt:
            ._0
        case .fall:
            ._1
        case .modern:
            ._2
        case .cherryBlossom:
            ._3
        case .ice:
            ._4
        case .lawn:
            ._5
        default:
            ._0
        }
    }
}

extension Components.Schemas.TimetableBriefDto {
    fileprivate func toTimetableMetadata() throws -> TimetableMetadata {
        let semester = try require(Semester(rawValue: Int(semester)))
        let quarter = Quarter(year: Int(year), semester: semester)
        return TimetableMetadata(
            id: TimetableID(rawValue: _id),
            title: title,
            quarter: quarter,
            totalCredit: Int(total_credit),
            isPrimary: isPrimary
        )
    }
}

extension Components.Schemas.TimetableLectureLegacyDto {
    fileprivate func toLecture() throws -> Lecture {
        let isCustom = course_number == nil || course_number == ""
        let timePlaces = try class_time_json.enumerated().compactMap { index, json in
            try json.toTimePlace(index: index, isCustom: isCustom)
        }
        let evLecture: EvLecture? =
            if let snuttEvLecture {
                .init(evLectureID: Int(snuttEvLecture.evLectureId), avgRating: nil, evaluationCount: nil)
            } else {
                nil
            }
        let customColor: LectureColor? =
            if colorIndex == 0,
                let fg = color?.fg,
                let bg = color?.bg
            {
                .init(fgHex: fg, bgHex: bg)
            } else {
                nil
            }
        let entryID = try require(_id)
        return Lecture(
            id: LectureID(rawValue: lecture_id ?? entryID),
            timetableLectureID: TimetableLectureID(rawValue: entryID),
            courseTitle: course_title,
            timePlaces: timePlaces,
            lectureNumber: lecture_number,
            instructor: instructor,
            credit: credit,
            courseNumber: course_number,
            department: department,
            academicYear: academic_year,
            remark: remark,
            evLecture: evLecture,
            colorIndex: Int(colorIndex),
            customColor: customColor,
            classification: classification,
            category: category,
            wasFull: false,
            registrationCount: 0,
            quota: quota,
            freshmenQuota: freshman_quota,
            categoryPre2025: categoryPre2025
        )
    }
}
