//
//  EvaluationValidation.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

/// The rules an evaluation must meet before the server accepts it.
enum EvaluationValidation {
    /// The fewest characters the content may hold, not counting surrounding whitespace.
    static let minimumContentLength = 20
    /// The ratings a user can give, in whole stars, for the overall rating and each criterion.
    static let ratingRange = 1.0...5.0

    static func isValidRating(_ rating: Double) -> Bool {
        ratingRange.contains(rating) && rating == rating.rounded()
    }
}
