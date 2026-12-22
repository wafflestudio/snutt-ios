//
//  EvaluationSeeAllViewModel.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import Dependencies
import Foundation
import Observation
import SwiftUtility

@MainActor
@Observable
final class EvaluationSeeAllViewModel {
    private(set) var feedState: LoadState<PagedContent<EvaluationWithLecture>> = .loading
    private(set) var selectedSort: EvaluationSort
    /// The sort `feedState` shows. It lags `selectedSort` while a new sort is loading.
    private(set) var feedSort: EvaluationSort

    @ObservationIgnored
    @Dependency(\.evaluationRepository) private var repository

    @ObservationIgnored
    @Dependency(\.notificationCenter) private var notificationCenter

    @ObservationIgnored
    private let likeToggle = EvaluationLikeToggle()

    @ObservationIgnored
    private let pageLoader = EvaluationPageLoader()

    /// Counts the changes applied to the screen, to notice one made while a request was in flight.
    @ObservationIgnored
    private var changeCount = 0

    init(initialSort: EvaluationSort) {
        self.selectedSort = initialSort
        self.feedSort = initialSort
        Task.scoped(
            to: self,
            subscribing: notificationCenter.messages(of: EvaluationChangedMessage.self)
        ) { @MainActor viewModel, message in
            guard message.sender != ObjectIdentifier(viewModel) else { return }
            viewModel.apply(message.change)
        }
    }

    func load() async throws {
        if feedState.isFailed { feedState = .loading }
        let sort = selectedSort
        do {
            let page = try await fetchUnchanged(
                since: { changeCount },
                fetch: {
                    try await repository.fetchEvaluations(sort: sort, cursor: nil)
                }
            )
            guard selectedSort == sort else { return }
            feedState = .loaded(PagedContent(page))
            feedSort = sort
        } catch {
            feedState = feedState.afterFailedLoad()
            throw error
        }
    }

    /// Selects the sort at once, keeping the feed until the new one arrives. If the request fails, the selection
    /// goes back to the sort the feed is in.
    func selectSort(_ sort: EvaluationSort) async throws {
        guard selectedSort != sort else { return }
        selectedSort = sort
        do {
            try await load()
        } catch {
            if selectedSort == sort { selectedSort = feedSort }
            throw error
        }
    }

    func loadMoreIfNeeded(after item: EvaluationWithLecture) async {
        guard case .loaded(let content) = feedState else { return }
        // The feed on screen pages with its own sort, which lags the selected one while a new sort loads.
        let sort = feedSort
        let loaded = await pageLoader.nextPage(after: item.id, of: content) { cursor in
            try await repository.fetchEvaluations(sort: sort, cursor: cursor)
        }
        guard let loaded,
            feedSort == sort,
            case .loaded(let currentContent) = feedState,
            currentContent.nextCursor == loaded.cursor
        else { return }
        feedState = .loaded(currentContent.appending(loaded.page))
    }

    func toggleLike(_ evaluation: LectureEvaluation) async throws {
        try await likeToggle.toggle(evaluation, from: self) { like in
            apply(.liked(evaluation.id, like))
        }
    }

    private func apply(_ change: EvaluationChange) {
        changeCount += 1
        guard case .loaded(var content) = feedState else { return }
        content.replace(change.evaluationID, with: change.applied)
        feedState = .loaded(content)
    }
}
