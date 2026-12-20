//
//  SearchPredicate.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

enum SearchPredicate: Sendable, Hashable {
    case sortCriteria(SortCriterion)
    case classification(String)
    case department(String)
    case academicYear(String)
    case credit(Int)
    case instructor(String)
    case category(String)
    case categoryPre2025(String)
    case timeInclude(SearchTimeRange)
    case timeExclude(SearchTimeRange)
    case etc(EtcType)
}

struct SortCriterion: Hashable, Sendable {
    let label: String
    /// The value the server sorts by, such as `RATING_DESC`.
    let value: String
}

struct SearchTimeRange: Codable, Hashable, Sendable {
    let day: Int
    let startMinute: Int
    let endMinute: Int
}

enum EtcType: String, Sendable {
    case english
    case army
    case recommended

    var code: String {
        switch self {
        case .english:
            return "E"
        case .army:
            return "MO"
        case .recommended:
            return "R"
        }
    }
}
