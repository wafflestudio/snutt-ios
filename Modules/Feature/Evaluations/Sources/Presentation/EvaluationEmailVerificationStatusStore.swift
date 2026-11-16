//
//  EvaluationEmailVerificationStatusStore.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import AuthInterface
import Dependencies
import Observation

/// Whether the signed-in user has a verified SNU email, which the evaluation server requires.
///
/// The status belongs to the account, not to a screen, so every evaluation entry point reads this one store:
/// verifying from one of them opens the others too.
@MainActor
@Observable
final class EvaluationEmailVerificationStatusStore {
    enum Status: Equatable {
        case checking
        case unverified
        case verified
        /// The check itself failed, so the status is still unknown and can be checked again.
        case failed
    }

    /// A status together with the session it was established for.
    private struct Record {
        let accessToken: String?
        let status: Status
    }

    private var record: Record?

    @ObservationIgnored
    @Dependency(\.authRepository) private var authRepository

    @ObservationIgnored
    @Dependency(\.authState) private var authState

    nonisolated init() {}

    /// The current session's status. A status established for an earlier session doesn't carry over.
    var status: Status {
        guard let record, record.accessToken == authState.get(.accessToken) else { return .checking }
        return record.status
    }

    /// Asks the server, unless the user is already known to be verified.
    func check() async {
        guard status != .verified else { return }
        let accessToken = authState.get(.accessToken)
        record = nil
        do {
            let isVerified = try await authRepository.fetchIsEmailVerified()
            record = Record(accessToken: accessToken, status: isVerified ? .verified : .unverified)
        } catch {
            // A cancelled check proves nothing, so the status stays unknown until it is checked again.
            guard !Task.isCancelled else { return }
            record = Record(accessToken: accessToken, status: .failed)
        }
    }

    func markVerified() {
        record = Record(accessToken: authState.get(.accessToken), status: .verified)
    }
}
