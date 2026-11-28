//
//  EvaluationChangedMessage.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import DependenciesAdditions
import DependenciesUtility
import Foundation

/// Tells the screens showing an evaluation that another screen changed it.
///
/// Each screen keeps its own copy of the evaluations it loaded and stays alive under the screens pushed
/// over it, so a like, edit, or deletion made on one would otherwise be missing from the others.
struct EvaluationChangedMessage: NotificationCenter.TypedMessage {
    static let name = Notification.Name("evaluationChanged")

    let change: EvaluationChange
    /// The view model that made the change. It applies the change itself, so it skips its own message.
    let sender: ObjectIdentifier
}

/// A change to an evaluation, as the server confirmed it.
enum EvaluationChange: Equatable, Sendable {
    case liked(EvaluationID, EvaluationLike)
    case created(EvaluationID)
    /// The evaluation as the server holds it after the edit.
    case edited(LectureEvaluation)
    case deleted(EvaluationID)

    var evaluationID: EvaluationID {
        switch self {
        case .liked(let id, _), .created(let id), .deleted(let id): id
        case .edited(let evaluation): evaluation.id
        }
    }

    /// A screen's copy of the evaluation after the change, or `nil` when the change deleted it.
    func applied(to evaluation: LectureEvaluation) -> LectureEvaluation? {
        switch self {
        case .liked(_, let like):
            var evaluation = evaluation
            evaluation.like = like
            return evaluation
        case .created:
            return evaluation
        case .edited(let editedEvaluation):
            return editedEvaluation
        case .deleted:
            return nil
        }
    }

    func applied(to item: EvaluationWithLecture) -> EvaluationWithLecture? {
        applied(to: item.evaluation).map { EvaluationWithLecture(evaluation: $0, lecture: item.lecture) }
    }
}

extension NotificationCenter.Dependency {
    /// Tells the other screens about a change `sender` made to an evaluation.
    func post(_ change: EvaluationChange, from sender: AnyObject) {
        post(EvaluationChangedMessage(change: change, sender: ObjectIdentifier(sender)))
    }
}
