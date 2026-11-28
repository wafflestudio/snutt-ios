//
//  EvaluationHomeViewModel.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import AnalyticsInterface
import Dependencies
import DependenciesAdditions
import Observation
import SwiftUtility

@MainActor
@Observable
final class EvaluationHomeViewModel {
    private(set) var homeState: LoadState<EvaluationHomeContent> = .loading
    var path: [EvaluationDestination] = []
    var writeRequest: EvaluationWriteRequest?

    @ObservationIgnored
    @Dependency(\.evaluationRepository) private var repository

    @ObservationIgnored
    @Dependency(\.analyticsLogger) private var analyticsLogger

    @ObservationIgnored
    @Dependency(\.notificationCenter) private var notificationCenter

    @ObservationIgnored
    private let likeToggle = EvaluationLikeToggle()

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
        }
    }

    func load() async throws {
        if homeState.isFailed { homeState = .loading }
        do {
            homeState = .loaded(try await useCase.loadHome())
        } catch {
            homeState = homeState.afterFailedLoad()
            throw error
        }
    }

    func reloadTakenLectures() async throws {
        let groups = try await useCase.loadTakenLectureGroups()
        guard case .loaded(var content) = homeState else { return }
        content.takenLectureGroups = groups
        homeState = .loaded(content)
    }

    /// Reloads the feed and taken lectures in place, keeping the selected sort, to pick up
    /// evaluations written, deleted, or liked on pushed screens. Loads the home when it isn't shown yet.
    func refresh() async throws {
        guard case .loaded(let content) = homeState else { return try await load() }
        let sort = content.selectedSort
        async let page = repository.fetchEvaluations(sort: sort, cursor: nil)
        async let groups = useCase.loadTakenLectureGroups()
        let (mainFeed, takenLectureGroups) = try await (page.items, groups)
        guard case .loaded(var currentContent) = homeState, currentContent.selectedSort == sort else { return }
        currentContent.mainFeed = mainFeed
        currentContent.takenLectureGroups = takenLectureGroups
        homeState = .loaded(currentContent)
    }

    /// Switches the feed optimistically and rolls back if the request fails.
    func selectSort(_ sort: EvaluationSort) async throws {
        guard case .loaded(let previousContent) = homeState, previousContent.selectedSort != sort else { return }

        var content = previousContent
        content.selectedSort = sort
        homeState = .loaded(content)

        do {
            let page = try await repository.fetchEvaluations(sort: sort, cursor: nil)
            guard case .loaded(var currentContent) = homeState, currentContent.selectedSort == sort else { return }
            currentContent.mainFeed = page.items
            homeState = .loaded(currentContent)
        } catch {
            guard case .loaded(let currentContent) = homeState, currentContent.selectedSort == sort else { return }
            homeState = .loaded(previousContent)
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
        path.append(.allEvaluations(initialSort: content.selectedSort, availableSorts: content.availableSorts))
    }

    private func apply(_ change: EvaluationChange) {
        guard case .loaded(var content) = homeState else { return }
        content.apply(change)
        homeState = .loaded(content)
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
