//
//  EvaluationSeeAllViewModel.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import Dependencies
import DependenciesAdditions
import Observation
import SwiftUtility

@MainActor
@Observable
final class EvaluationSeeAllViewModel {
    private(set) var feedState: LoadState<PagedContent<EvaluationWithLecture>> = .loading
    private(set) var selectedSort: EvaluationSort
    /// The sort `feedState` shows. It lags `selectedSort` while a new sort is loading.
    private(set) var feedSort: EvaluationSort
    let availableSorts: [EvaluationSort]

    @ObservationIgnored
    @Dependency(\.evaluationRepository) private var repository

    @ObservationIgnored
    @Dependency(\.notificationCenter) private var notificationCenter

    @ObservationIgnored
    private let likeToggle = EvaluationLikeToggle()

    @ObservationIgnored
    private let pageLoader = EvaluationPageLoader()

    init(initialSort: EvaluationSort, availableSorts: [EvaluationSort]) {
        self.selectedSort = initialSort
        self.feedSort = initialSort
        self.availableSorts = availableSorts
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
            let page = try await repository.fetchEvaluations(sort: sort, cursor: nil)
            guard selectedSort == sort else { return }
            feedState = .loaded(PagedContent(page))
            feedSort = sort
        } catch {
            feedState = feedState.afterFailedLoad()
            throw error
        }
    }

    /// Switches sorts optimistically, keeping the previous feed visible until the new one arrives.
    func selectSort(_ sort: EvaluationSort) async throws {
        guard selectedSort != sort else { return }
        let previousSort = selectedSort
        selectedSort = sort
        do {
            try await load()
        } catch {
            if selectedSort == sort { selectedSort = previousSort }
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
        guard case .loaded(var content) = feedState else { return }
        content.replace(change.evaluationID, with: change.applied)
        feedState = .loaded(content)
    }
}
