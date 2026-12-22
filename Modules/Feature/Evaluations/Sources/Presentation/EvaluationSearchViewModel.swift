//
//  EvaluationSearchViewModel.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import AnalyticsInterface
import Dependencies
import Observation

@MainActor
@Observable
final class EvaluationSearchViewModel {
    /// What the search surface shows below the search field.
    enum ResultState: Equatable {
        /// Nothing has been searched yet for the current input.
        case idle
        case loading
        case loaded(SearchResults)
    }

    struct SearchResults: Equatable {
        let query: LectureSearchQuery
        var lectures: PagedContent<LectureSearchResult>
    }

    var queryText = "" {
        didSet {
            // Clearing the text, which cancelling the search also does, drops what was searched with it.
            guard queryText != oldValue, currentQuery.trimmedText.isEmpty,
                submittedQuery?.trimmedText.isEmpty == false
            else { return }
            clearResults()
        }
    }

    /// The query `resultState` is about, which stays the same while the user edits the text for another search.
    private(set) var submittedQuery: LectureSearchQuery?

    /// Whether the search field is active, which shows search results in place of the home feed.
    var isSearchActive = false
    private(set) var filterTags: [SearchTag]
    private(set) var resultState: ResultState = .idle

    @ObservationIgnored
    @Dependency(\.evaluationRepository) private var repository

    @ObservationIgnored
    @Dependency(\.analyticsLogger) private var analyticsLogger

    @ObservationIgnored
    @Dependency(\.evaluationSearchFilterStore) private var filterStore

    @ObservationIgnored
    private let pageLoader = EvaluationPageLoader()

    init() {
        @Dependency(\.evaluationSearchFilterStore) var filterStore
        filterTags = filterStore.loadTags()
    }

    var currentQuery: LectureSearchQuery {
        LectureSearchQuery(text: queryText, tags: filterTags)
    }

    func search() async throws {
        let query = currentQuery
        guard query.isSearchable else {
            clearResults()
            return
        }
        submittedQuery = query
        resultState = .loading
        analyticsLogger.logEvent(AnalyticsAction.searchReview(query))
        do {
            let page = try await repository.searchLectures(query: query, cursor: nil)
            guard submittedQuery == query else { return }
            resultState = .loaded(SearchResults(query: query, lectures: PagedContent(page)))
        } catch {
            if submittedQuery == query { resultState = .idle }
            throw error
        }
    }

    func loadMoreIfNeeded(after result: LectureSearchResult) async {
        guard case .loaded(let searchResults) = resultState else { return }
        let query = searchResults.query
        let loaded = await pageLoader.nextPage(after: result.id, of: searchResults.lectures) { cursor in
            try await repository.searchLectures(query: query, cursor: cursor)
        }
        guard let loaded,
            case .loaded(var currentResults) = resultState,
            currentResults.query == query,
            currentResults.lectures.nextCursor == loaded.cursor
        else { return }
        currentResults.lectures = currentResults.lectures.appending(loaded.page)
        resultState = .loaded(currentResults)
    }

    /// Applies filters and runs the search immediately, since filters only affect search results.
    func applyFilterTags(_ tags: [SearchTag]) async throws {
        updateFilterTags(tags)
        isSearchActive = true
        try await search()
    }

    func removeFilterTag(_ tag: SearchTag) async throws {
        updateFilterTags(filterTags.filter { $0 != tag })
        try await search()
    }

    private func clearResults() {
        submittedQuery = nil
        resultState = .idle
    }

    private func updateFilterTags(_ tags: [SearchTag]) {
        filterTags = tags
        filterStore.saveTags(tags)
    }
}
