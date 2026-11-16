//
//  EvaluationLectureDetailViewModel.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import AnalyticsInterface
import Dependencies
import Observation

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
    private var isLoadingMore = false

    init(lectureID: EvaluationLectureID, highlightedEvaluationID: EvaluationID? = nil) {
        self.lectureID = lectureID
        self.highlightedEvaluationID = highlightedEvaluationID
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

    /// Pagination is driven by scrolling, so failures stay silent and the next scroll retries.
    func loadMoreIfNeeded(after evaluation: LectureEvaluation) async {
        guard case .loaded(let content) = contentState,
            let cursor = content.evaluations.nextCursor,
            content.evaluations.items.suffix(5).contains(where: { $0.id == evaluation.id }),
            !isLoadingMore
        else { return }

        isLoadingMore = true
        defer { isLoadingMore = false }

        let sort = content.sort
        guard
            let page = try? await repository.fetchLectureEvaluations(lectureID: lectureID, sort: sort, cursor: cursor),
            case .loaded(var currentContent) = contentState,
            currentContent.sort == sort,
            currentContent.evaluations.nextCursor == cursor
        else { return }
        currentContent.evaluations = currentContent.evaluations.appending(page)
        contentState = .loaded(currentContent)
    }

    func toggleLike(_ evaluation: LectureEvaluation) async throws {
        let toggledLike = evaluation.like.toggled()
        updateEvaluation(evaluation.id) { $0.like = toggledLike }
        do {
            let serverLike = try await repository.setLiked(toggledLike.isLiked, evaluationID: evaluation.id)
            updateEvaluation(evaluation.id) { $0.like = serverLike }
            analyticsLogger.logEvent(
                AnalyticsAction.likeReview(evaluationID: evaluation.id, isLiked: toggledLike.isLiked)
            )
        } catch {
            updateEvaluation(evaluation.id) { $0.like = evaluation.like }
            throw error
        }
    }

    func deleteEvaluation(_ id: EvaluationID) async throws {
        try await repository.deleteEvaluation(id: id)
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

    private func updateEvaluation(_ id: EvaluationID, _ transform: (inout LectureEvaluation) -> Void) {
        guard case .loaded(var content) = contentState else { return }
        content.evaluations.update(id, transform)
        contentState = .loaded(content)
    }
}
