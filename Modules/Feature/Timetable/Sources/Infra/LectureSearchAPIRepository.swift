//
//  LectureSearchAPIRepository.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import APIClientInterface
import Dependencies
import Foundation
import TimetableInterface

struct LectureSearchAPIRepository: LectureSearchRepository {
    @Dependency(\.apiClient) private var apiClient

    func fetchSearchResult(
        query: String,
        quarter: Quarter,
        predicates: [SearchPredicate],
        cursor: PageCursor?,
        limit: Int
    ) async throws -> LectureSearchPage {
        var classification = [String]()
        var credit = [Int32]()
        var academicYear = [String]()
        var department = [String]()
        var category = [String]()
        var categoryPre2025 = [String]()
        var times = [Components.Schemas.SearchTime]()
        var timesToExclude = [Components.Schemas.SearchTime]()
        var sort = Components.Schemas.LectureSearchRequest.sortPayload.DEFAULT
        var etc = [String]()
        for predicate in predicates {
            switch predicate {
            case .sortCriteria(let criterion):
                sort = .init(rawValue: criterion.value) ?? .DEFAULT
            case .classification(let string):
                classification.append(string)
            case .department(let string):
                department.append(string)
            case .academicYear(let string):
                academicYear.append(string)
            case .credit(let int):
                credit.append(Int32(int))
            case .instructor:
                continue  // not supported
            case .categoryPre2025(let string):
                categoryPre2025.append(string)
            case .category(let string):
                category.append(string)
            case .timeInclude(let searchTimeRange):
                if let searchTime = Components.Schemas.SearchTime(searchTimeRange) {
                    times.append(searchTime)
                }
            case .timeExclude(let searchTimeRange):
                if let searchTime = Components.Schemas.SearchTime(searchTimeRange) {
                    timesToExclude.append(searchTime)
                }
            case .etc(let etcType):
                etc.append(etcType.code)
            }
        }

        let request = try Components.Schemas.LectureSearchRequest(
            academicYear: academicYear.nilIfEmpty(),
            category: category.nilIfEmpty(),
            categoryPre2025: categoryPre2025.nilIfEmpty(),
            classification: classification.nilIfEmpty(),
            credit: credit.nilIfEmpty(),
            cursor: cursor?.rawValue,
            department: department.nilIfEmpty(),
            etcTags: etc.nilIfEmpty(),
            limit: Int32(limit),
            query: query,
            semester: require(.init(rawValue: quarter.semester.rawValue)),
            sort: sort,
            times: times.nilIfEmpty(),
            timesToExclude: timesToExclude.nilIfEmpty(),
            year: Int32(quarter.year)
        )
        let response = try await apiClient.searchLectures(body: .json(request)).ok.body.json
        return try LectureSearchPage(
            lectures: response.content.map { try $0.toLecture() },
            nextCursor: response.last ? nil : response.cursor.map(PageCursor.init(rawValue:))
        )
    }

    func fetchSearchPredicates(quarter: Quarter) async throws -> [SearchPredicate] {
        let response = try await apiClient.getTagList(
            path: .init(
                year: Int32(quarter.year),
                semester: require(.init(rawValue: quarter.semester.rawValue))
            )
        )
        let json = try response.ok.body.json
        var searchPredicates: [SearchPredicate] = json.sortCriteria.map {
            .sortCriteria(SortCriterion(label: $0.label, value: $0.value))
        }
        searchPredicates.append(contentsOf: json.academicYear.map { .academicYear($0) })
        searchPredicates.append(contentsOf: json.category.map { .category($0) })
        searchPredicates.append(contentsOf: json.classification.map { .classification($0) })
        searchPredicates.append(contentsOf: json.categoryPre2025.map { .categoryPre2025($0) })
        searchPredicates.append(contentsOf: json.credit.map { .credit(Int($0)) })
        searchPredicates.append(contentsOf: json.department.map { .department($0) })
        searchPredicates.append(contentsOf: json.instructor.map { .instructor($0) })
        searchPredicates.append(.etc(.english))
        searchPredicates.append(.etc(.army))
        searchPredicates.append(.etc(.recommended))
        return searchPredicates
    }
}

extension Components.Schemas.SearchTime {
    fileprivate init?(_ range: SearchTimeRange) {
        guard let day = dayPayload(rawValue: range.day) else { return nil }
        self.init(day: day, endMinute: Int32(range.endMinute), startMinute: Int32(range.startMinute))
    }
}

extension Array {
    fileprivate func nilIfEmpty() -> Self? {
        isEmpty ? nil : self
    }
}
