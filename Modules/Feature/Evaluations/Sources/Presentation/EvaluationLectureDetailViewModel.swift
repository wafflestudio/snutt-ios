//
//  EvaluationLectureDetailViewModel.swift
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
final class EvaluationLectureDetailViewModel {
    struct Content: Equatable {
        var summary: LectureEvaluationSummary
        /// The lecture's evaluations in ``evaluationsSort`` order, with the current user's own on top.
        var evaluations: PagedContent<LectureEvaluation>
        var selectedSort: EvaluationSort
        /// The sort ``evaluations`` is in. It lags ``selectedSort`` while a new sort is loading.
        var evaluationsSort: EvaluationSort
    }

    let lectureID: EvaluationLectureID
    private(set) var contentState: LoadState<Content> = .loading
    /// An evaluation to scroll to and briefly highlight, such as one the user just wrote.
    private(set) var highlightedEvaluationID: EvaluationID?
    /// Whether another screen changed the lecture's evaluations in a way only a reload can bring in.
    private(set) var isOutdated = false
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

    /// Counts the changes applied to the screen, to notice one made while a request was in flight.
    @ObservationIgnored
    private var changeCount = 0

    init(lectureID: EvaluationLectureID, highlightedEvaluationID: EvaluationID? = nil) {
        self.lectureID = lectureID
        self.highlightedEvaluationID = highlightedEvaluationID
        Task.scoped(
            to: self,
            subscribing: notificationCenter.messages(of: EvaluationChangedMessage.self)
        ) { @MainActor viewModel, message in
            guard message.sender != ObjectIdentifier(viewModel) else { return }
            if viewModel.isLectureAffected(by: message.change) { viewModel.isOutdated = true }
            viewModel.apply(message.change)
        }
    }

    func load() async throws {
        if contentState.isFailed { contentState = .loading }
        let sort = contentState.value?.selectedSort ?? .recommended
        let wasOutdated = isOutdated
        isOutdated = false
        do {
            let response = try await fetchUnchanged(
                since: { changeCount },
                fetch: {
                    async let summary = repository.fetchLectureSummary(lectureID: lectureID)
                    async let page = repository.fetchLectureEvaluations(lectureID: lectureID, sort: sort, cursor: nil)
                    return try await (summary: summary, page: page)
                }
            )
            let evaluations = PagedContent(response.page)
            if case .loaded(var currentContent) = contentState {
                currentContent.summary = response.summary
                // The user may have picked another sort meanwhile, whose own request brings its evaluations.
                if currentContent.selectedSort == sort {
                    currentContent.evaluations = evaluations
                    currentContent.evaluationsSort = sort
                }
                contentState = .loaded(currentContent)
            } else {
                contentState = .loaded(
                    Content(
                        summary: response.summary,
                        evaluations: evaluations,
                        selectedSort: sort,
                        evaluationsSort: sort
                    )
                )
            }
        } catch {
            if wasOutdated { isOutdated = true }
            contentState = contentState.afterFailedLoad()
            throw error
        }
    }

    /// Selects the sort at once, keeping the evaluations until the reordered ones arrive. If the request fails,
    /// the selection goes back to the sort the evaluations are in.
    func selectSort(_ sort: EvaluationSort) async throws {
        guard case .loaded(var content) = contentState, content.selectedSort != sort else { return }
        content.selectedSort = sort
        contentState = .loaded(content)

        do {
            let page = try await fetchUnchanged(
                since: { changeCount },
                fetch: {
                    try await repository.fetchLectureEvaluations(lectureID: lectureID, sort: sort, cursor: nil)
                }
            )
            guard case .loaded(var currentContent) = contentState, currentContent.selectedSort == sort else { return }
            currentContent.evaluations = PagedContent(page)
            currentContent.evaluationsSort = sort
            contentState = .loaded(currentContent)
        } catch {
            guard case .loaded(var currentContent) = contentState, currentContent.selectedSort == sort else { return }
            currentContent.selectedSort = currentContent.evaluationsSort
            contentState = .loaded(currentContent)
            throw error
        }
    }

    func loadMoreIfNeeded(after evaluation: LectureEvaluation) async {
        guard case .loaded(let content) = contentState else { return }
        // The evaluations on screen page with their own sort, which lags the selected one while a new sort loads.
        let sort = content.evaluationsSort
        let loaded = await pageLoader.nextPage(after: evaluation.id, of: content.evaluations) { cursor in
            try await repository.fetchLectureEvaluations(lectureID: lectureID, sort: sort, cursor: cursor)
        }
        guard let loaded,
            case .loaded(var currentContent) = contentState,
            currentContent.evaluationsSort == sort,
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
        apply(.deleted(id))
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
        changeCount += 1
        guard case .loaded(var content) = contentState else { return }
        content.evaluations.replace(change.evaluationID, with: change.applied)
        contentState = .loaded(content)
    }

    private func isLectureAffected(by change: EvaluationChange) -> Bool {
        switch change {
        case .liked: false
        case .created(_, let changedLectureID): changedLectureID == lectureID
        case .edited(let evaluation): evaluation.lectureID == lectureID
        case .deleted(let id): contentState.value?.evaluations.items.contains { $0.id == id } ?? false
        }
    }
}
