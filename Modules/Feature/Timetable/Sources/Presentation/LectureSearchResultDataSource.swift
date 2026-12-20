//
//  LectureSearchResultDataSource.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import APIClientInterface
import Combine
import Dependencies
import Observation
import TimetableInterface

@Observable
@MainActor
class LectureSearchResultDataSource {
    enum SearchState: Equatable {
        case initial
        case searched([Lecture])
    }

    @ObservationIgnored
    @Dependency(\.lectureSearchRepository) private var searchRepository

    private var quarter: Quarter?
    private var searchQuery = ""
    private let pageLimit = 20
    private var nextCursor: PageCursor?
    private var isLoading = false
    private var canFetchMore = true
    private var predicates: [SearchPredicate]?
    private(set) var searchState: SearchState = .initial

    private func fetchSearchResult(
        query: String,
        after cursor: PageCursor?,
        quarter: Quarter,
        predicates: [SearchPredicate]
    ) async throws -> [Lecture] {
        let page = try await searchRepository.fetchSearchResult(
            query: query,
            quarter: quarter,
            predicates: predicates,
            cursor: cursor,
            limit: pageLimit
        )
        nextCursor = page.nextCursor
        canFetchMore = page.nextCursor != nil
        return page.lectures
    }

    func fetchInitialSearchResult(query: String, quarter: Quarter, predicates: [SearchPredicate]) async throws {
        guard !isLoading else { return }
        isLoading = true
        defer {
            isLoading = false
        }
        let lectures = try await fetchSearchResult(query: query, after: nil, quarter: quarter, predicates: predicates)
        searchQuery = query
        self.quarter = quarter
        self.predicates = predicates
        searchState = .searched(lectures.removingDuplicateIDs())
    }

    func fetchMoreSearchResult() async throws {
        guard !isLoading, canFetchMore, let quarter, let predicates else { return }
        guard case .searched(let currentLectures) = searchState else { return }
        isLoading = true
        defer {
            isLoading = false
        }
        let lectures = try await fetchSearchResult(
            query: searchQuery,
            after: nextCursor,
            quarter: quarter,
            predicates: predicates
        )
        searchState = .searched((currentLectures + lectures).removingDuplicateIDs())
    }

    func reset() {
        searchState = .initial
        nextCursor = nil
        canFetchMore = true
        searchQuery = ""
        quarter = nil
    }
}

extension Array where Element == Lecture {
    fileprivate func removingDuplicateIDs() -> [Lecture] {
        var seenIDs = Set<Lecture.ID>()
        return filter { seenIDs.insert($0.id).inserted }
    }
}
