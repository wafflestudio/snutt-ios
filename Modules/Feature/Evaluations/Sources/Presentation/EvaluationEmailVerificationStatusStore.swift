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

    /// A status together with the user it was established for.
    ///
    /// The access token can't identify the session, because the app replaces it every time it expires.
    private struct Record {
        let userID: UserID?
        let status: Status
    }

    private var record: Record?

    @ObservationIgnored
    @Dependency(\.authRepository) private var authRepository

    @ObservationIgnored
    @Dependency(\.authState) private var authState

    nonisolated init() {}

    /// The current user's status. A status established for an earlier user doesn't carry over.
    var status: Status {
        guard let record, record.userID == authState.userID else { return .checking }
        return record.status
    }

    /// Asks the server, unless the user is already known to be verified.
    ///
    /// An unverified user is asked about again, since they may have verified on another device. They stay
    /// unverified meanwhile, so the form they may be filling in stays on screen.
    func check() async {
        let previousStatus = status
        guard previousStatus != .verified else { return }
        if previousStatus == .failed { record = nil }
        let requestingUserID = authState.userID
        do {
            let isVerified = try await authRepository.fetchIsEmailVerified()
            guard isCurrentUser(requestingUserID), status != .verified else { return }
            record = Record(userID: authState.userID, status: isVerified ? .verified : .unverified)
        } catch {
            // A cancelled check proves nothing, so the status stays unknown until it is checked again.
            guard !Task.isCancelled, isCurrentUser(requestingUserID), status == .checking else { return }
            record = Record(userID: authState.userID, status: .failed)
        }
    }

    /// Whether the user who started a request is still signed in. A user who signed in before the `v2` API
    /// has no ID until the request brings it.
    private func isCurrentUser(_ requestingUserID: UserID?) -> Bool {
        requestingUserID == nil || requestingUserID == authState.userID
    }

    func markVerified() {
        record = Record(userID: authState.userID, status: .verified)
    }
}
