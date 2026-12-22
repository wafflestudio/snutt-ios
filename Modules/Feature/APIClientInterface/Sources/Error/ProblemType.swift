//
//  ProblemType.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

/// The `type` of an RFC 9457 problem detail, which identifies the kind of error.
///
/// Gives readable names to the generated values the app handles. A value the app doesn't know is kept as it is.
public struct ProblemType: RawRepresentable, Hashable, Decodable, Sendable {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    private init(_ documented: Components.Schemas.ProblemType.Value1Payload) {
        self.init(rawValue: documented.rawValue)
    }
}

extension ProblemType {
    public static let lectureTimeOverlap = Self(._sol_problems_sol_lecture_hyphen_time_hyphen_overlap)
    public static let duplicateEmail = Self(._sol_problems_sol_duplicate_hyphen_email)
    public static let emailAlreadyVerified = Self(._sol_problems_sol_email_hyphen_already_hyphen_verified)
    public static let duplicateEvaluationLike = Self(._sol_problems_sol_duplicate_hyphen_evaluation_hyphen_like)
    public static let evaluationNotLiked = Self(._sol_problems_sol_evaluation_hyphen_not_hyphen_liked)

    public static let missingAccessToken = Self(._sol_problems_sol_missing_hyphen_access_hyphen_token)
    public static let invalidAccessToken = Self(._sol_problems_sol_invalid_hyphen_access_hyphen_token)
    public static let expiredAccessToken = Self(._sol_problems_sol_expired_hyphen_access_hyphen_token)
    public static let invalidRefreshToken = Self(._sol_problems_sol_invalid_hyphen_refresh_hyphen_token)
    public static let invalidLegacyToken = Self(._sol_problems_sol_invalid_hyphen_legacy_hyphen_token)
}
