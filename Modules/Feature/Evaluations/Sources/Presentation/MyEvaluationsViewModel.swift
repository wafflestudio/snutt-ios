//
//  MyEvaluationsViewModel.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import AnalyticsInterface
import Dependencies
import Observation
import TimetableInterface

@MainActor
@Observable
final class MyEvaluationsViewModel {
    /// The user's evaluations written in one semester.
    struct Section: Equatable, Identifiable {
        let quarter: Quarter
        var items: [EvaluationWithLecture]

        var id: Quarter { quarter }
    }

    private(set) var evaluationsState: LoadState<PagedContent<EvaluationWithLecture>> = .loading

    @ObservationIgnored
    @Dependency(\.evaluationRepository) private var repository

    @ObservationIgnored
    @Dependency(\.analyticsLogger) private var analyticsLogger

    @ObservationIgnored
    private let likeToggle = EvaluationLikeToggle()

    @ObservationIgnored
    private let pageLoader = EvaluationPageLoader()

    /// Sections by semester, most recent first.
    ///
    /// The server returns evaluations in the order they were written, which need not follow their semesters:
    /// an evaluation written late for an old semester comes first. Each section keeps that order within itself.
    var sections: [Section]? {
        guard case .loaded(let content) = evaluationsState else { return nil }
        return Dictionary(grouping: content.items, by: \.evaluation.quarter)
            .map { Section(quarter: $0.key, items: $0.value) }
            .sorted { $0.quarter > $1.quarter }
    }

    func load() async throws {
        if evaluationsState.isFailed { evaluationsState = .loading }
        do {
            evaluationsState = .loaded(PagedContent(try await repository.fetchMyEvaluations(cursor: nil)))
        } catch {
            evaluationsState = evaluationsState.afterFailedLoad()
            throw error
        }
    }

    func loadMoreIfNeeded(after item: EvaluationWithLecture) async {
        guard case .loaded(let content) = evaluationsState else { return }
        let loaded = await pageLoader.nextPage(after: item.id, of: content) { cursor in
            try await repository.fetchMyEvaluations(cursor: cursor)
        }
        guard let loaded,
            case .loaded(let currentContent) = evaluationsState,
            currentContent.nextCursor == loaded.cursor
        else { return }
        evaluationsState = .loaded(currentContent.appending(loaded.page))
    }

    func toggleLike(_ evaluation: LectureEvaluation) async throws {
        try await likeToggle.toggle(evaluation) { id, like in
            updateEvaluation(id) { $0.like = like }
        }
    }

    func deleteEvaluation(_ id: EvaluationID) async throws {
        try await repository.deleteEvaluation(id: id)
        analyticsLogger.logEvent(AnalyticsAction.deleteReview(evaluationID: id))
        guard case .loaded(var content) = evaluationsState else { return }
        content.remove(id)
        evaluationsState = .loaded(content)
    }

    func reportEvaluation(_ id: EvaluationID, reason: String) async throws {
        try await repository.reportEvaluation(id: id, reason: reason)
        analyticsLogger.logEvent(AnalyticsAction.reportReview(evaluationID: id))
    }

    private func updateEvaluation(_ id: EvaluationID, _ transform: (inout LectureEvaluation) -> Void) {
        guard case .loaded(var content) = evaluationsState else { return }
        content.update(id) { transform(&$0.evaluation) }
        evaluationsState = .loaded(content)
    }
}
