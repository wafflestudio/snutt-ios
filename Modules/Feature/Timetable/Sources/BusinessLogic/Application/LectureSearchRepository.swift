//
//  LectureSearchRepository.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import APIClientInterface
import Foundation
import Spyable
import TimetableInterface

@Spyable
protocol LectureSearchRepository: Sendable {
    func fetchSearchPredicates(quarter: Quarter) async throws -> [SearchPredicate]
    /// - Parameter cursor: Where the previous page ended, or `nil` for the first page.
    func fetchSearchResult(
        query: String,
        quarter: Quarter,
        predicates: [SearchPredicate],
        cursor: PageCursor?,
        limit: Int
    ) async throws -> LectureSearchPage
}

struct LectureSearchPage: Sendable {
    let lectures: [Lecture]
    /// `nil` when there are no more results.
    let nextCursor: PageCursor?
}
