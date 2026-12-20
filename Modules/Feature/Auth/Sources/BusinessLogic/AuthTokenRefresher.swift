//
//  AuthTokenRefresher.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import APIClientInterface
import AuthInterface
import Dependencies

/// Issues new tokens one request at a time. The server revokes a refresh token as soon as it is used,
/// so two concurrent refreshes with the same token would log the user out.
actor AuthTokenRefresher {
    @Dependency(\.authRepository) private var authRepository
    @Dependency(\.authState) private var authState

    private var renewalTask: Task<AccessToken, any Error>?

    /// A token from before the `v2` API comes without a refresh token, and is traded for a token pair first.
    func sessionAccessToken() async throws -> AccessToken? {
        guard let accessToken = authState.accessToken else { return nil }
        guard authState.refreshToken == nil else { return accessToken }
        // From here on, `accessToken` is a legacy token: `v2` tokens are always stored with a refresh token.
        return try await renewAccessToken(accessToken) { [authRepository] in
            try await authRepository.exchangeLegacyToken(accessToken)
        }
    }

    func refreshAccessToken(rejectedToken: AccessToken) async throws -> AccessToken {
        guard let accessToken = authState.accessToken,
            let refreshToken = authState.refreshToken
        else {
            // The user logged out while the request was in flight.
            throw CancellationError()
        }
        if accessToken != rejectedToken {
            // Another request already refreshed the token.
            return accessToken
        }
        return try await renewAccessToken(accessToken) { [authRepository] in
            try await authRepository.refreshTokens(refreshToken: refreshToken)
        }
    }

    /// Replaces the stored tokens with the ones that `issue` returns.
    ///
    /// If a renewal is already in progress, waits for its result instead of calling `issue`.
    private func renewAccessToken(
        _ accessToken: AccessToken,
        using issue: @escaping @Sendable () async throws -> LoginResponse
    ) async throws -> AccessToken {
        if let renewalTask {
            return try await renewalTask.value
        }
        let task = Task { [authState] in
            let response = try await issue()
            // The user logged out or switched accounts while the tokens were being issued.
            guard authState.accessToken == accessToken else { throw CancellationError() }
            authState.setTokens(accessToken: response.accessToken, refreshToken: response.refreshToken)
            authState.setUserID(response.userID)
            return response.accessToken
        }
        renewalTask = task
        defer { renewalTask = nil }
        return try await task.value
    }
}
