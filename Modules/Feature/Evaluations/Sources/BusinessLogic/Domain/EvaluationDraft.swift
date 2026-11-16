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
    /// The ratings the server accepts, for the overall rating and each criterion.
    static let ratingRange = 1.0...5.0

    var semesterLectureID: SemesterLectureID?
    var rating: Double?
    var scores: [EvaluationCriterion: Double] = [:]
    var content = ""

    init() {}

    /// A draft filled in from an existing evaluation. Its semester is resolved once the offered semesters load.
    init(editing evaluation: LectureEvaluation) {
        rating = evaluation.rating
        if let scores = evaluation.scores {
            self.scores = Dictionary(uniqueKeysWithValues: EvaluationCriterion.allCases.map { ($0, scores[$0]) })
        }
        content = evaluation.content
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
            [rating, gradeSatisfaction, teachingSkill, gains, lifeBalance].allSatisfy(Self.ratingRange.contains),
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
