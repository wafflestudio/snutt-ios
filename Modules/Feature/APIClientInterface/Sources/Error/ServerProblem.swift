//
//  ServerProblem.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import Foundation
import OpenAPIRuntime

/// An error the server describes as an RFC 9457 problem detail.
public struct ServerProblem: LocalizedError, Decodable {
    public let type: ProblemType
    /// A short, localized summary.
    public let title: String?
    /// A localized explanation for the user.
    public let detail: String?

    public var errorDescription: String? { title }
    public var failureReason: String? { detail }
}

extension Error {
    /// The problem the server responded with, if that is why the request failed.
    public var serverProblem: ServerProblem? {
        self as? ServerProblem ?? (self as? ClientError)?.underlyingError as? ServerProblem
    }
}
