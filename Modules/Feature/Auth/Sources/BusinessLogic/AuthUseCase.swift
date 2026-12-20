//
//  AuthUseCase.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import APIClientInterface
import AuthInterface
import Dependencies
import DependenciesUtility
import Foundation
import os

public struct AuthUseCase: AuthUseCaseProtocol {
    @Dependency(\.authRepository) private var authRepository
    @Dependency(\.authState) private var authState
    @Dependency(\.authSecureRepository) private var secureRepository
    @Dependency(\.analyticsLogger) private var analyticsLogger
    @Dependency(\.socialAuthServiceProvider) private var socialAuthServiceProvider

    private let tokenRefresher = AuthTokenRefresher()

    public init() {}

    public func syncAuthState() {
        if let userID = authState.get(.userID) {
            // If userID exists in userDefaults, store it into in-memory store
            authState.set(.userID, value: userID)
        } else {
            // The user has never logged in, clear the keychain
            authState.clear()
            try? secureRepository.clear()
            return
        }
        if let refreshToken = secureRepository.getRefreshToken() {
            authState.set(.refreshToken, value: refreshToken.rawValue)
        }
        if let accessToken = secureRepository.getAccessToken() {
            authState.set(.accessToken, value: accessToken.rawValue)
        }
    }

    public func sessionAccessToken() async throws -> AccessToken? {
        try await tokenRefresher.sessionAccessToken()
    }

    public func refreshAccessToken(rejectedToken: AccessToken) async throws -> AccessToken {
        try await tokenRefresher.refreshAccessToken(rejectedToken: rejectedToken)
    }

    public func loginWithLocalID(localID: Username, localPassword: String) async throws {
        let response = try await authRepository.loginWithLocalID(localID: localID, localPassword: localPassword)
        try await storeLogin(response)
    }

    public func registerWithLocalID(localID: Username, localPassword: String, email: String) async throws {
        let response = try await authRepository.registerWithLocalID(
            localID: localID,
            localPassword: localPassword,
            email: email
        )
        try await storeLogin(response)
    }

    public func loginWithSocialProvider(_ provider: SocialAuthProvider) async throws {
        let providerToken = try await socialAuthServiceProvider.provider(for: provider).authenticate()
        let response = try await authRepository.loginWithSocial(provider: provider, providerToken: providerToken)
        try await storeLogin(response)
    }

    public func logout() async throws {
        analyticsLogger.logEvent(AnalyticsAction.logout)
        let fcmToken = authState.fcmToken
        if fcmToken == nil {
            Logger.auth.warning("FCM token is not found. Check your firebase settings.")
        }
        if let refreshToken = authState.refreshToken {
            try? await authRepository.logout(refreshToken: refreshToken, fcmToken: fcmToken)
        }

        try secureRepository.clear()
        authState.clear()
    }

    public func registerFCMToken(_ token: FCMToken) async throws {
        authState.set(.fcmToken, value: token.rawValue)
        // register fcm token only when `accessToken` exists
        guard authState.get(.accessToken) != nil else { return }
        try await authRepository.addDevice(fcmToken: token)
    }

    public func deleteAccount() async throws {
        try await authRepository.deleteAccount()

        try secureRepository.clear()
        authState.clear()
    }

    private func storeLogin(_ response: LoginResponse) async throws {
        authState.setTokens(accessToken: response.accessToken, refreshToken: response.refreshToken)
        authState.setUserID(response.userID)
        try await registerPendingFCMTokenIfNeeded()
    }

    private func registerPendingFCMTokenIfNeeded() async throws {
        guard authState.get(.accessToken) != nil else { return }
        guard let fcmToken = authState.fcmToken else { return }
        try await authRepository.addDevice(fcmToken: fcmToken)
    }
}

extension AuthUseCase {
    public func migrateV3AuthIfNeeded() {
        guard let suiteName = legacySuiteName(),
            let legacyDefaults = UserDefaults(suiteName: suiteName)
        else { return }

        let accessToken = legacyDefaults.decodedString(forKey: "accessToken")
        let userID = legacyDefaults.decodedString(forKey: "userId")
        let fcmToken = legacyDefaults.decodedString(forKey: "fcmToken")

        guard let accessToken, let userID else { return }

        authState.set(.userID, value: userID)
        authState.set(.accessToken, value: accessToken)
        if let fcmToken {
            authState.set(.fcmToken, value: fcmToken)
        }

        legacyDefaults.removeObject(forKey: "accessToken")
        legacyDefaults.removeObject(forKey: "userId")
        legacyDefaults.removeObject(forKey: "fcmToken")
    }

    private func legacySuiteName() -> String? {
        guard let bundleIdentifier = Bundle.main.bundleIdentifier else { return nil }
        return "group.\(bundleIdentifier)"
    }
}

extension UserDefaults {
    fileprivate func decodedString(forKey key: String) -> String? {
        guard let data = data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(String.self, from: data)
    }
}
