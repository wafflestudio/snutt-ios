//
//  Lecture.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import APIClientInterface
import AuthInterface
import FoundationUtility
import MemberwiseInit
import SwiftUI
import Tagged
import ThemesInterface

@MemberwiseInit(.public)
public struct Lecture: Identifiable, Equatable, Sendable, Codable {
    /// 과목(강의) 식별 ID
    ///
    /// 시간표 추가 여부에 관계없이 과목 자체를 식별한다.
    public let id: LectureID

    /// 시간표 항목 ID
    ///
    /// 시간표에 추가된 강의면 값이 존재하고, 검색 결과 등 시간표에 속하지 않는 강의면 `nil`이다.
    public let timetableLectureID: TimetableLectureID?
    public var courseTitle: String
    public var timePlaces: [TimePlace]
    public var lectureNumber: String?
    public var instructor: String?
    public var credit: Int64?
    public var courseNumber: String?
    public var department: String?
    public var academicYear: String?
    public var remark: String?
    public let evLecture: EvLecture?

    /// 0이면 `customColor`에 설정된 색상을 사용하고, 1 이상이면 테마에서 `colorIndex`에 해당하는 색상을 사용한다.
    ///
    /// - SeeAlso: `TimetablePainter.resolveColor(for:)`
    public var colorIndex: Int
    public var customColor: LectureColor?

    /// 서버가 시간표의 테마로 계산한 색상
    ///
    /// 친구의 커스텀 테마처럼 앱이 테마를 모를 때 사용한다.
    @Init(default: nil) public var serverColor: LectureColor?

    /// "분류" (전공, 전선, 전필, 일선, 교양, ...)
    public var classification: String?
    public var category: String?

    public let wasFull: Bool
    public let registrationCount: Int32
    public let quota: Int32?
    public let freshmenQuota: Int32?

    @Init(default: nil) public var categoryPre2025: String?
}

@MemberwiseInit(.public)
public struct EvLecture: Sendable, Equatable, Codable {
    public let evLectureID: Int
    public let avgRating: Double?
    public let evaluationCount: Int?
}

extension Lecture {
    public var isCustom: Bool {
        courseNumber == nil || courseNumber == ""
    }
}

// MARK: - LectureDto 변환

extension Components.Schemas.LectureResponse {
    public func toLecture() throws -> Lecture {
        Lecture(
            id: LectureID(rawValue: id),
            timetableLectureID: nil,
            courseTitle: courseTitle,
            timePlaces: try classPlaceAndTimes.toTimePlaces(isCustom: false),
            lectureNumber: lectureNumber,
            instructor: instructor,
            credit: Int64(credit),
            courseNumber: courseNumber,
            department: department,
            academicYear: academicYear,
            remark: remark,
            evLecture: courseId.map {
                EvLecture(
                    evLectureID: Int($0),
                    avgRating: evaluationSummary?.avgRating,
                    evaluationCount: evaluationSummary.map { Int($0.evalCount) }
                )
            },
            colorIndex: 0,
            customColor: .temporary,
            classification: classification,
            category: category,
            wasFull: false,
            registrationCount: 0,
            quota: quota,
            freshmenQuota: freshmanQuota,
            categoryPre2025: categoryPre2025
        )
    }
}

extension Components.Schemas.TimetableLectureResponse {
    public func toLecture() throws -> Lecture {
        let isCustom = lectureId == nil
        return Lecture(
            // A custom lecture isn't in the course book. Negative, so it never equals the ID of one that is.
            id: LectureID(rawValue: lectureId ?? -id),
            timetableLectureID: TimetableLectureID(rawValue: id),
            courseTitle: courseTitle,
            timePlaces: try classPlaceAndTimes.toTimePlaces(isCustom: isCustom),
            lectureNumber: lectureNumber,
            instructor: instructor,
            credit: credit.map(Int64.init),
            courseNumber: courseNumber,
            department: department,
            academicYear: academicYear,
            remark: remark,
            evLecture: courseId.map { EvLecture(evLectureID: Int($0), avgRating: nil, evaluationCount: nil) },
            // `colorIndex` counts the theme's colors from 1, and 0 means `customColor`.
            colorIndex: customColor == nil ? Int(paletteIndex) + 1 : 0,
            customColor: customColor.map(LectureColor.init(dto:)),
            serverColor: LectureColor(dto: color),
            classification: classification,
            category: category,
            wasFull: false,
            registrationCount: 0,
            quota: quota,
            freshmenQuota: freshmanQuota,
            categoryPre2025: categoryPre2025
        )
    }
}

extension Components.Schemas.TimetableResponse {
    /// - Parameter userID: The timetable's owner, which the response doesn't include. `nil` for a friend's timetable.
    public func toTimetable(userID: UserID?) throws -> Timetable {
        try Timetable(
            id: TimetableID(rawValue: id),
            title: title,
            quarter: Quarter(year: Int(year), semester: require(Semester(rawValue: semester.rawValue))),
            lectures: lectures.map { try $0.toLecture() },
            userID: userID,
            // The theme may be built in or custom. Painting resolves it against the available themes.
            theme: .customTheme(themeID: ThemeID(rawValue: themeId)),
            isPrimary: isPrimary
        )
    }
}

extension [Components.Schemas.ClassPlaceAndTime] {
    func toTimePlaces(isCustom: Bool) throws -> [TimePlace] {
        try enumerated().map { index, dto in
            let weekday = try require(Weekday(rawValue: dto.day.rawValue))
            let start = Int(dto.startMinute).quotientAndRemainder(dividingBy: 60)
            let end = Int(dto.endMinute).quotientAndRemainder(dividingBy: 60)
            return TimePlace(
                id: "\(index)-\(start)-\(end)-\(dto.place)-\(isCustom)",
                day: weekday,
                startTime: .init(hour: start.quotient, minute: start.remainder),
                endTime: .init(hour: end.quotient, minute: end.remainder),
                place: dto.place,
                isCustom: isCustom
            )
        }
    }
}

extension [TimePlace] {
    public func toDTO() throws -> [Components.Schemas.ClassPlaceAndTime] {
        try map {
            try Components.Schemas.ClassPlaceAndTime(
                day: require(.init(rawValue: $0.day.rawValue)),
                endMinute: Int32($0.endTime.hour * 60 + $0.endTime.minute),
                place: $0.place,
                startMinute: Int32($0.startTime.hour * 60 + $0.startTime.minute)
            )
        }
    }
}

extension LectureColor {
    public init(dto: Components.Schemas.ColorSet) {
        self.init(fgHex: dto.foregroundColor, bgHex: dto.backgroundColor)
    }

    public var dto: Components.Schemas.ColorSet {
        .init(backgroundColor: bgHex, foregroundColor: fgHex)
    }
}
