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
    private var isLoadingMore = false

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

    /// Pagination is driven by scrolling, so failures stay silent and the next scroll retries.
    func loadMoreIfNeeded(after item: EvaluationWithLecture) async {
        guard case .loaded(let content) = evaluationsState,
            let cursor = content.nextCursor,
            content.items.suffix(5).contains(where: { $0.id == item.id }),
            !isLoadingMore
        else { return }

        isLoadingMore = true
        defer { isLoadingMore = false }

        guard let page = try? await repository.fetchMyEvaluations(cursor: cursor),
            case .loaded(let currentContent) = evaluationsState,
            currentContent.nextCursor == cursor
        else { return }
        evaluationsState = .loaded(currentContent.appending(page))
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
        guard case .loaded(var content) = evaluationsState else { return }
        content.remove(id)
        evaluationsState = .loaded(content)
    }

    private func updateEvaluation(_ id: EvaluationID, _ transform: (inout LectureEvaluation) -> Void) {
        guard case .loaded(var content) = evaluationsState else { return }
        content.update(id) { transform(&$0.evaluation) }
        evaluationsState = .loaded(content)
    }
}
