//
//  EvaluationLikeToggle.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import APIClientInterface
import AnalyticsInterface
import Dependencies
import Foundation

/// Toggles likes on a screen's evaluations: at once on screen, then with the state the server reports,
/// which the other screens showing the evaluation are told about.
@MainActor
final class EvaluationLikeToggle {
    @Dependency(\.evaluationRepository) private var repository
    @Dependency(\.analyticsLogger) private var analyticsLogger
    @Dependency(\.notificationCenter) private var notificationCenter

    private var pendingIDs: Set<EvaluationID> = []

    /// - Parameters:
    ///   - sender: The screen's view model, which the other screens' copies are updated for.
    ///   - apply: Writes a like state into the screen's copy of the evaluation.
    func toggle(
        _ evaluation: LectureEvaluation,
        from sender: AnyObject,
        apply: (EvaluationLike) -> Void
    ) async throws {
        // A tap that arrives before the server answers would send a second request racing the first.
        guard pendingIDs.insert(evaluation.id).inserted else { return }
        defer { pendingIDs.remove(evaluation.id) }

        let toggledLike = evaluation.like.toggled()
        apply(toggledLike)
        do {
            let serverLike = try await repository.setLiked(toggledLike.isLiked, evaluationID: evaluation.id)
            apply(serverLike)
            notificationCenter.post(.liked(evaluation.id, serverLike), from: sender)
            analyticsLogger.logEvent(
                AnalyticsAction.likeReview(evaluationID: evaluation.id, isLiked: toggledLike.isLiked)
            )
        } catch {
            guard error.isLikeOutOfDate, let serverLike = try? await fetchLike(of: evaluation.id) else {
                apply(evaluation.like)
                throw error
            }
            apply(serverLike)
            notificationCenter.post(.liked(evaluation.id, serverLike), from: sender)
        }
    }

    private func fetchLike(of id: EvaluationID) async throws -> EvaluationLike {
        try await repository.fetchEvaluation(id: id).like
    }
}

extension Error {
    /// Whether the server refused because the evaluation is already in the state the user asked for. The screen was
    /// out of date, for example after a like on another device or an edit by the author, which resets the likes.
    fileprivate var isLikeOutOfDate: Bool {
        guard let serverProblem else { return false }
        return [.duplicateEvaluationLike, .evaluationNotLiked].contains(serverProblem.type)
    }
}
