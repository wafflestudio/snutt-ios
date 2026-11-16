//
//  EvaluationLikeToggle.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import AnalyticsInterface
import Dependencies

/// Toggles likes on a screen's evaluations: at once on screen, then with the state the server reports.
@MainActor
final class EvaluationLikeToggle {
    @Dependency(\.evaluationRepository) private var repository
    @Dependency(\.analyticsLogger) private var analyticsLogger

    private var pendingIDs: Set<EvaluationID> = []

    /// - Parameter apply: Writes a like state into the screen's copy of the evaluation.
    func toggle(
        _ evaluation: LectureEvaluation,
        apply: (EvaluationID, EvaluationLike) -> Void
    ) async throws {
        // A tap that arrives before the server answers would send a second request racing the first.
        guard pendingIDs.insert(evaluation.id).inserted else { return }
        defer { pendingIDs.remove(evaluation.id) }

        let toggledLike = evaluation.like.toggled()
        apply(evaluation.id, toggledLike)
        do {
            let serverLike = try await repository.setLiked(toggledLike.isLiked, evaluationID: evaluation.id)
            apply(evaluation.id, serverLike)
            analyticsLogger.logEvent(
                AnalyticsAction.likeReview(evaluationID: evaluation.id, isLiked: toggledLike.isLiked)
            )
        } catch {
            apply(evaluation.id, evaluation.like)
            throw error
        }
    }
}
