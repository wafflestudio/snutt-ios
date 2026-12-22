//
//  EvaluationDraft.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import Foundation

/// The in-progress state of the evaluation form.
struct EvaluationDraft: Equatable, Sendable {
    var semesterLectureID: SemesterLectureID?
    var rating: Double?
    var scores: [EvaluationCriterion: Double] = [:]
    var content = ""

    init() {}

    /// A draft filled in from an existing evaluation. Its semester is resolved once the offered semesters load.
    ///
    /// Older evaluations may hold half stars, which can no longer be given. Those ratings start unset,
    /// so the form asks for them again instead of keeping a value it would refuse to submit.
    init(editing evaluation: LectureEvaluation) {
        rating = Self.validRating(evaluation.rating)
        if let scores = evaluation.scores {
            self.scores = EvaluationCriterion.allCases.reduce(into: [:]) { scoresByCriterion, criterion in
                scoresByCriterion[criterion] = Self.validRating(scores[criterion])
            }
        }
        content = evaluation.content
    }

    private static func validRating(_ rating: Double) -> Double? {
        EvaluationValidation.isValidRating(rating) ? rating : nil
    }

    /// The length the server counts, which leaves out surrounding whitespace.
    var contentLength: Int {
        content.trimmingCharacters(in: .whitespacesAndNewlines).count
    }

    var meetsMinimumContentLength: Bool {
        contentLength >= EvaluationValidation.minimumContentLength
    }

    /// The validated ratings and content, or `nil` while any of them is missing.
    var submission: EvaluationSubmission? {
        guard let rating,
            let gradeSatisfaction = scores[.gradeSatisfaction],
            let teachingSkill = scores[.teachingSkill],
            let gains = scores[.gains],
            let lifeBalance = scores[.lifeBalance],
            [rating, gradeSatisfaction, teachingSkill, gains, lifeBalance].allSatisfy(
                EvaluationValidation.isValidRating
            ),
            meetsMinimumContentLength
        else { return nil }
        return EvaluationSubmission(
            rating: rating,
            scores: EvaluationScores(
                gradeSatisfaction: gradeSatisfaction,
                teachingSkill: teachingSkill,
                gains: gains,
                lifeBalance: lifeBalance
            ),
            content: content.trimmingCharacters(in: .whitespacesAndNewlines)
        )
    }
}

/// What an evaluation says, ready to be sent to the server along with the semester it is for.
struct EvaluationSubmission: Equatable, Sendable {
    let rating: Double
    let scores: EvaluationScores
    let content: String
}
