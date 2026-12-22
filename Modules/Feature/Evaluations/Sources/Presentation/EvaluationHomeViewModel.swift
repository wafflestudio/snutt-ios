//
//  EvaluationHomeViewModel.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import AnalyticsInterface
import Dependencies
import Foundation
import Observation
import SwiftUtility

@MainActor
@Observable
final class EvaluationHomeViewModel {
    private(set) var homeState: LoadState<EvaluationHomeContent> = .loading
    var path: [EvaluationDestination] = []
    var writeRequest: EvaluationWriteRequest?
    /// Whether an evaluation changed after the taken lectures were requested, which only a reload can bring in.
    private(set) var areTakenLecturesOutdated = false

    @ObservationIgnored
    @Dependency(\.evaluationRepository) private var repository

    @ObservationIgnored
    @Dependency(\.analyticsLogger) private var analyticsLogger

    @ObservationIgnored
    @Dependency(\.notificationCenter) private var notificationCenter

    @ObservationIgnored
    private let likeToggle = EvaluationLikeToggle()

    /// Counts the changes applied to the screen, to notice one made while a request was in flight.
    @ObservationIgnored
    private var changeCount = 0

    private var useCase: EvaluationHomeUseCase {
        EvaluationHomeUseCase(repository: repository)
    }

    init() {
        Task.scoped(
            to: self,
            subscribing: notificationCenter.messages(of: EvaluationChangedMessage.self)
        ) { @MainActor viewModel, message in
            guard message.sender != ObjectIdentifier(viewModel) else { return }
            viewModel.apply(message.change)
            guard message.change.affectsLecture else { return }
            viewModel.areTakenLecturesOutdated = true
            guard viewModel.homeState.value != nil else { return }
            // Not awaited, so the next change shows without waiting for this request. If the request fails,
            // the lectures stay outdated and reload when the home appears again.
            Task { try? await viewModel.reloadTakenLectures() }
        }
    }

    func load() async throws {
        if homeState.isFailed { homeState = .loading }
        do {
            let content = try await fetchingTakenLectures {
                try await useCase.loadHome()
            }
            homeState = .loaded(content)
        } catch {
            homeState = homeState.afterFailedLoad()
            throw error
        }
    }

    func reloadTakenLectures() async throws {
        let groups = try await fetchingTakenLectures {
            try await useCase.loadTakenLectureGroups()
        }
        guard case .loaded(var content) = homeState else { return }
        content.takenLectureGroups = groups
        homeState = .loaded(content)
    }

    /// Reloads the feed and taken lectures in place, keeping the selected sort, to pick up
    /// evaluations written, deleted, or liked on pushed screens. Loads the home when it isn't shown yet.
    func refresh() async throws {
        guard case .loaded(let content) = homeState else { return try await load() }
        let sort = content.selectedSort
        let response = try await fetchingTakenLectures {
            async let page = repository.fetchEvaluations(sort: sort, cursor: nil)
            async let groups = useCase.loadTakenLectureGroups()
            return try await (mainFeed: page.items, takenLectureGroups: groups)
        }
        guard case .loaded(var currentContent) = homeState else { return }
        // The user may have picked another sort meanwhile, whose own request brings its feed.
        if currentContent.selectedSort == sort {
            currentContent.mainFeed = response.mainFeed
            currentContent.feedSort = sort
        }
        currentContent.takenLectureGroups = response.takenLectureGroups
        homeState = .loaded(currentContent)
    }

    /// Selects the sort at once, keeping the feed until the new one arrives. If the request fails, the selection
    /// goes back to the sort the feed is in.
    func selectSort(_ sort: EvaluationSort) async throws {
        guard case .loaded(var content) = homeState, content.selectedSort != sort else { return }
        content.selectedSort = sort
        homeState = .loaded(content)

        do {
            let page = try await fetchUnchanged(
                since: { changeCount },
                fetch: {
                    try await repository.fetchEvaluations(sort: sort, cursor: nil)
                }
            )
            guard case .loaded(var currentContent) = homeState, currentContent.selectedSort == sort else { return }
            currentContent.mainFeed = page.items
            currentContent.feedSort = sort
            homeState = .loaded(currentContent)
        } catch {
            guard case .loaded(var currentContent) = homeState, currentContent.selectedSort == sort else { return }
            currentContent.selectedSort = currentContent.feedSort
            homeState = .loaded(currentContent)
            throw error
        }
    }

    func toggleLike(_ evaluation: LectureEvaluation) async throws {
        try await likeToggle.toggle(evaluation, from: self) { like in
            apply(.liked(evaluation.id, like))
        }
    }

    func deleteEvaluation(_ id: EvaluationID) async throws {
        try await repository.deleteEvaluation(id: id)
        apply(.deleted(id))
        notificationCenter.post(.deleted(id), from: self)
        analyticsLogger.logEvent(AnalyticsAction.deleteReview(evaluationID: id))
        try await reloadTakenLectures()
    }

    func reportEvaluation(_ id: EvaluationID, reason: String) async throws {
        try await repository.reportEvaluation(id: id, reason: reason)
        analyticsLogger.logEvent(AnalyticsAction.reportReview(evaluationID: id))
    }

    /// Shows the new evaluation in its lecture's detail and refreshes the taken lecture section.
    func didCreateEvaluation(_ evaluationID: EvaluationID, for lectureID: EvaluationLectureID) async throws {
        path.append(.lectureDetail(lectureID, highlighting: evaluationID, referrer: .write))
        try await reloadTakenLectures()
    }

    // MARK: Navigation

    func openAllEvaluations() {
        guard case .loaded(let content) = homeState else { return }
        path.append(.allEvaluations(initialSort: content.selectedSort))
    }

    private func apply(_ change: EvaluationChange) {
        changeCount += 1
        guard case .loaded(var content) = homeState else { return }
        content.apply(change)
        homeState = .loaded(content)
    }

    /// Runs a request that includes the taken lectures, which are up to date again unless it fails
    /// or another change arrives before it ends.
    private func fetchingTakenLectures<Response: Sendable>(
        _ fetch: () async throws -> Response
    ) async throws -> Response {
        areTakenLecturesOutdated = false
        do {
            return try await fetchUnchanged(since: { changeCount }, fetch: fetch)
        } catch {
            areTakenLecturesOutdated = true
            throw error
        }
    }
}

extension EvaluationHomeContent {
    fileprivate mutating func apply(_ change: EvaluationChange) {
        let id = change.evaluationID
        mainFeed = mainFeed.compactMap { $0.id == id ? change.applied(to: $0) : $0 }
        for groupIndex in takenLectureGroups.indices {
            for lectureIndex in takenLectureGroups[groupIndex].lectures.indices {
                let evaluations = takenLectureGroups[groupIndex].lectures[lectureIndex].recentEvaluations
                takenLectureGroups[groupIndex].lectures[lectureIndex].recentEvaluations = evaluations.compactMap {
                    $0.id == id ? change.applied(to: $0) : $0
                }
            }
        }
    }
}
