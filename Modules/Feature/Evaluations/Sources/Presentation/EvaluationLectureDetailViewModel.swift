//
//  EvaluationLectureDetailViewModel.swift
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
final class EvaluationLectureDetailViewModel {
    struct Content: Equatable {
        var summary: LectureEvaluationSummary
        /// The lecture's evaluations in ``sort`` order, with the current user's own on top.
        var evaluations: PagedContent<LectureEvaluation>
        var sort: EvaluationSort.Kind
    }

    static let availableSorts: [EvaluationSort.Kind] = [.recommended, .latest]

    let lectureID: EvaluationLectureID
    private(set) var contentState: LoadState<Content> = .loading
    /// An evaluation to scroll to and briefly highlight, such as one the user just wrote.
    private(set) var highlightedEvaluationID: EvaluationID?
    var writeRequest: EvaluationWriteRequest?

    @ObservationIgnored
    @Dependency(\.evaluationRepository) private var repository

    @ObservationIgnored
    @Dependency(\.analyticsLogger) private var analyticsLogger

    @ObservationIgnored
    @Dependency(\.notificationCenter) private var notificationCenter

    @ObservationIgnored
    private let likeToggle = EvaluationLikeToggle()

    @ObservationIgnored
    private let pageLoader = EvaluationPageLoader()

    init(lectureID: EvaluationLectureID, highlightedEvaluationID: EvaluationID? = nil) {
        self.lectureID = lectureID
        self.highlightedEvaluationID = highlightedEvaluationID
        Task.scoped(
            to: self,
            subscribing: notificationCenter.messages(of: EvaluationChangedMessage.self)
        ) { @MainActor viewModel, message in
            guard message.sender != ObjectIdentifier(viewModel) else { return }
            viewModel.apply(message.change)
        }
    }

    func load() async throws {
        if contentState.isFailed { contentState = .loading }
        let sort = contentState.value?.sort ?? Self.availableSorts[0]
        async let summary = repository.fetchLectureSummary(lectureID: lectureID)
        async let firstPage = repository.fetchLectureEvaluations(lectureID: lectureID, sort: sort, cursor: nil)
        do {
            contentState = .loaded(
                Content(
                    summary: try await summary,
                    evaluations: PagedContent(try await firstPage),
                    sort: sort
                )
            )
        } catch {
            contentState = contentState.afterFailedLoad()
            throw error
        }
    }

    /// Switches the order optimistically and rolls back if the request fails.
    func selectSort(_ sort: EvaluationSort.Kind) async throws {
        guard case .loaded(let previousContent) = contentState, previousContent.sort != sort else { return }
        var content = previousContent
        content.sort = sort
        contentState = .loaded(content)

        do {
            let page = try await repository.fetchLectureEvaluations(lectureID: lectureID, sort: sort, cursor: nil)
            guard case .loaded(var currentContent) = contentState, currentContent.sort == sort else { return }
            currentContent.evaluations = PagedContent(page)
            contentState = .loaded(currentContent)
        } catch {
            guard case .loaded(let currentContent) = contentState, currentContent.sort == sort else { return }
            contentState = .loaded(previousContent)
            throw error
        }
    }

    func loadMoreIfNeeded(after evaluation: LectureEvaluation) async {
        guard case .loaded(let content) = contentState else { return }
        let sort = content.sort
        let loaded = await pageLoader.nextPage(after: evaluation.id, of: content.evaluations) { cursor in
            try await repository.fetchLectureEvaluations(lectureID: lectureID, sort: sort, cursor: cursor)
        }
        guard let loaded,
            case .loaded(var currentContent) = contentState,
            currentContent.sort == sort,
            currentContent.evaluations.nextCursor == loaded.cursor
        else { return }
        currentContent.evaluations = currentContent.evaluations.appending(loaded.page)
        contentState = .loaded(currentContent)
    }

    func toggleLike(_ evaluation: LectureEvaluation) async throws {
        try await likeToggle.toggle(evaluation, from: self) { like in
            apply(.liked(evaluation.id, like))
        }
    }

    func deleteEvaluation(_ id: EvaluationID) async throws {
        try await repository.deleteEvaluation(id: id)
        notificationCenter.post(.deleted(id), from: self)
        analyticsLogger.logEvent(AnalyticsAction.deleteReview(evaluationID: id))
        try await load()
    }

    func reportEvaluation(_ id: EvaluationID, reason: String) async throws {
        try await repository.reportEvaluation(id: id, reason: reason)
        analyticsLogger.logEvent(AnalyticsAction.reportReview(evaluationID: id))
    }

    /// Highlights only after reloading, so the scene scrolls to a row that already exists.
    func didSaveEvaluation(_ id: EvaluationID) async throws {
        try await load()
        highlightedEvaluationID = id
    }

    /// Clears the highlight on `id`, leaving a newer highlight on another evaluation in place.
    func clearHighlight(_ id: EvaluationID) {
        guard highlightedEvaluationID == id else { return }
        highlightedEvaluationID = nil
    }

    private func apply(_ change: EvaluationChange) {
        guard case .loaded(var content) = contentState else { return }
        content.evaluations.replace(change.evaluationID, with: change.applied)
        contentState = .loaded(content)
    }
}
