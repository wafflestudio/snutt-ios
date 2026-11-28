//
//  AnalyticsAction.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import AnalyticsInterface
import FoundationUtility
import TimetableInterface

enum AnalyticsAction: AnalyticsLogEvent {
    case searchLecture(SearchLectureParameter)
    case addToBookmark(AddToBookmarkParameter)
    case addToTimetable(AddToTimetableParameter)
    case addToVacancy(AddToVacancyParameter)

    var eventName: String {
        switch self {
        case .searchLecture:
            "search_lecture"
        case .addToBookmark:
            "add_to_bookmark"
        case .addToTimetable:
            "add_to_timetable"
        case .addToVacancy:
            "add_to_vacancy"
        }
    }

    var parameters: [String: AnalyticsParameterValue]? {
        switch self {
        case .searchLecture(let parameter):
            parameter.stringDictionary.analyticsParameters
        case .addToBookmark(let parameter):
            parameter.stringDictionary.analyticsParameters
        case .addToTimetable(let parameter):
            parameter.stringDictionary.analyticsParameters
        case .addToVacancy(let parameter):
            parameter.stringDictionary.analyticsParameters
        }
    }
}

public struct AddToBookmarkParameter: Encodable, Sendable {
    typealias Referrer = LectureActionReferrer
    let lectureID: LectureID
    let referrer: Referrer
}

public struct AddToTimetableParameter: Encodable, Sendable {
    typealias Referrer = LectureActionReferrer
    let lectureID: LectureID
    let timetableID: TimetableID?
    let referrer: Referrer
}

public struct AddToVacancyParameter: Encodable, Sendable {
    typealias Referrer = LectureActionReferrer
    let lectureID: LectureID
    let referrer: Referrer
}

enum LectureActionReferrer: Encodable, Sendable {
    case search(query: String)
    case lectureDetail
    case bookmark
    func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .search(let query):
            try container.encode("search=\(query)")
        case .lectureDetail:
            try container.encode("lectureDetail")
        case .bookmark:
            try container.encode("bookmark")
        }
    }
}

public struct SearchLectureParameter: Encodable, Sendable {
    let query: String

    /// 예: "2022년 겨울학기"
    let quarter: String
}
