//
//  EvaluationDraft.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import Foundation

/// The in-progress state of the evaluation form.
struct EvaluationDraft: Equatable, Sendable {
    static let minimumContentLength = 20
    /// The ratings a user can give, in whole stars, for the overall rating and each criterion.
    static let ratingRange = 1.0...5.0

    static func isValidRating(_ rating: Double) -> Bool {
        ratingRange.contains(rating) && rating == rating.rounded()
    }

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
        isValidRating(rating) ? rating : nil
    }

    var meetsMinimumContentLength: Bool {
        Self.meetsMinimumContentLength(content)
    }

    /// The length the server counts, which leaves out surrounding whitespace.
    static func contentLength(of content: String) -> Int {
        content.trimmingCharacters(in: .whitespacesAndNewlines).count
    }

    static func meetsMinimumContentLength(_ content: String) -> Bool {
        contentLength(of: content) >= minimumContentLength
    }

    /// A validated request, or `nil` while any required field is missing.
    var submission: EvaluationSubmission? {
        guard let semesterLectureID,
            let rating,
            let gradeSatisfaction = scores[.gradeSatisfaction],
            let teachingSkill = scores[.teachingSkill],
            let gains = scores[.gains],
            let lifeBalance = scores[.lifeBalance],
            [rating, gradeSatisfaction, teachingSkill, gains, lifeBalance].allSatisfy(Self.isValidRating),
            meetsMinimumContentLength
        else { return nil }
        return EvaluationSubmission(
            semesterLectureID: semesterLectureID,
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

/// A complete evaluation ready to be sent to the server.
struct EvaluationSubmission: Equatable, Sendable {
    let semesterLectureID: SemesterLectureID
    let rating: Double
    let scores: EvaluationScores
    let content: String
}
