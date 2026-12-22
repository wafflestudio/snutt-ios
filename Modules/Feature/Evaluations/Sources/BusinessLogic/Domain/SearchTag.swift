//
//  SearchTag.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import TimetableInterface

/// A filter that narrows lecture search results, such as "3학점".
///
/// Names such as a department's are in the app's language, which is the only one the server matches them in.
enum SearchTag: Codable, Hashable, Identifiable, Sendable {
    case academicYear(String)
    case classification(String)
    case credit(Int)
    case department(String)
    case category(String)
    case semester(Quarter)

    var id: Self { self }

    /// The category a filter belongs to, in the order categories are listed.
    enum Kind: Hashable, Sendable {
        case academicYear, classification, credit, department, category, semester

        /// The server searches one semester at a time.
        var allowsMultipleSelection: Bool {
            self != .semester
        }
    }

    var kind: Kind {
        switch self {
        case .academicYear: .academicYear
        case .classification: .classification
        case .credit: .credit
        case .department: .department
        case .category: .category
        case .semester: .semester
        }
    }
}

/// The filters of one kind.
struct SearchTagGroup: Equatable, Identifiable, Sendable {
    let kind: SearchTag.Kind
    let tags: [SearchTag]

    var id: SearchTag.Kind { kind }
}
