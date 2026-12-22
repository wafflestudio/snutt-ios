//
//  EvaluationHomeContent.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import TimetableInterface

/// Everything the evaluation home screen renders.
struct EvaluationHomeContent: Equatable, Sendable {
    var selectedSort: EvaluationSort
    /// The sort ``mainFeed`` is in. It lags ``selectedSort`` while a new sort is loading.
    var feedSort: EvaluationSort
    var mainFeed: [EvaluationWithLecture]
    var takenLectureGroups: [TakenLectureGroup]
}

/// Lectures the current user took in one semester.
struct TakenLectureGroup: Equatable, Identifiable, Sendable {
    let quarter: Quarter
    var lectures: [TakenLecture]

    var id: Quarter { quarter }
}

/// A lecture that the current user has taken and can evaluate.
struct TakenLecture: Equatable, Identifiable, Sendable {
    let info: EvaluationLectureInfo
    let takenQuarter: Quarter
    /// The lecture's average rating, or `nil` when nobody has evaluated it yet.
    let averageRating: Double?
    /// The lecture's most recent evaluations by anyone, including the current user.
    var recentEvaluations: [LectureEvaluation]
    /// Whether the current user evaluated this lecture for ``takenQuarter``.
    let hasMyEvaluation: Bool

    var id: EvaluationLectureID { info.id }
}
