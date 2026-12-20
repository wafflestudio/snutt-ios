//
//  AuthUseCaseProtocol.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import APIClientInterface
import Dependencies
import Spyable

@Spyable
public protocol AuthUseCaseProtocol: Sendable {
    /// Syncs the auth state from the local storage to the in-memory store
    func syncAuthState()
    /// Migrates legacy v3 auth storage into v4 storage if needed.
    func migrateV3AuthIfNeeded()
    /// The access token to send, after trading a token from before the `v2` API for a token pair if needed.
    func sessionAccessToken() async throws -> AccessToken?
    /// Issues a new access token after the server rejects `rejectedToken`. Concurrent calls share one refresh.
    func refreshAccessToken(rejectedToken: AccessToken) async throws -> AccessToken
    func loginWithLocalID(localID: Username, localPassword: String) async throws
    func registerWithLocalID(localID: Username, localPassword: String, email: String) async throws
    func loginWithSocialProvider(_ provider: SocialAuthProvider) async throws
    func logout() async throws
    func registerFCMToken(_ token: FCMToken) async throws
    func deleteAccount() async throws
}

public enum AuthUseCaseKey: TestDependencyKey {
    public static let testValue: any AuthUseCaseProtocol = AuthUseCaseProtocolSpy()
    public static let previewValue: any AuthUseCaseProtocol = AuthUseCaseProtocolSpy()
}

extension DependencyValues {
    public var authUseCase: any AuthUseCaseProtocol {
        get { self[AuthUseCaseKey.self] }
        set { self[AuthUseCaseKey.self] = newValue }
    }
}
