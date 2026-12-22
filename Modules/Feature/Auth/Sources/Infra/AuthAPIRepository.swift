//
//  AuthAPIRepository.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import APIClientInterface
import AuthInterface
import Dependencies

public struct AuthAPIRepository: AuthRepository {
    @Dependency(\.apiClient) private var apiClient

    public init() {}

    public func fetchUser() async throws -> User {
        let result = try await apiClient.getMe()
        let json = try result.ok.body.json
        return .init(dto: json)
    }

    public func changeNickname(to nickname: String) async throws -> User {
        let result = try await apiClient.updateMe(body: .json(.init(nickname: nickname)))
        let json = try result.ok.body.json
        return .init(dto: json)
    }

    public func changePassword(oldPassword: String, newPassword: String) async throws -> TokenResponse {
        let result = try await apiClient.changePassword(
            body: .json(.init(currentPassword: oldPassword, newPassword: newPassword))
        )
        let json = try result.ok.body.json
        return .init(
            accessToken: AccessToken(rawValue: json.accessToken),
            refreshToken: RefreshToken(rawValue: json.refreshToken)
        )
    }

    public func registerWithLocalID(
        localID: Username,
        localPassword: String,
        email: String
    ) async throws -> LoginResponse {
        let result = try await apiClient.registerLocal(
            body: .json(.init(email: email, localId: localID.rawValue, password: localPassword))
        )
        return try .init(dto: result.ok.body.json)
    }

    public func loginWithLocalID(localID: Username, localPassword: String) async throws -> LoginResponse {
        let result = try await apiClient.loginLocal(
            body: .json(.init(localId: localID.rawValue, password: localPassword))
        )
        return try .init(dto: result.ok.body.json)
    }

    public func loginWithSocial(provider: SocialAuthProvider, providerToken: String) async throws -> LoginResponse {
        let result = try await apiClient.loginSocial(
            path: .init(provider: .init(provider)),
            body: .json(.init(token: providerToken))
        )
        return try .init(dto: result.ok.body.json)
    }

    public func refreshTokens(refreshToken: RefreshToken) async throws -> LoginResponse {
        let result = try await apiClient.refresh(body: .json(.init(refreshToken: refreshToken.rawValue)))
        return try .init(dto: result.ok.body.json)
    }

    public func exchangeLegacyToken(_ legacyToken: AccessToken) async throws -> LoginResponse {
        let result = try await apiClient.exchangeLegacyToken(body: .json(.init(legacyToken: legacyToken.rawValue)))
        return try .init(dto: result.ok.body.json)
    }

    public func linkSocial(provider: SocialAuthProvider, providerToken: String) async throws -> TokenResponse {
        let result = try await apiClient.attachSocial(
            path: .init(provider: .init(provider)),
            body: .json(.init(token: providerToken))
        )
        let json = try result.ok.body.json
        return .init(
            accessToken: AccessToken(rawValue: json.accessToken),
            refreshToken: RefreshToken(rawValue: json.refreshToken)
        )
    }

    public func unlinkSocial(provider: SocialAuthProvider) async throws -> TokenResponse {
        let result = try await apiClient.detachSocial(path: .init(provider: .init(provider)))
        let json = try result.ok.body.json
        return .init(
            accessToken: AccessToken(rawValue: json.accessToken),
            refreshToken: RefreshToken(rawValue: json.refreshToken)
        )
    }

    public func attachLocalID(localID: Username, localPassword: String) async throws -> TokenResponse {
        let result = try await apiClient.attachLocal(
            body: .json(.init(localId: localID.rawValue, password: localPassword))
        )
        let json = try result.ok.body.json
        return .init(
            accessToken: AccessToken(rawValue: json.accessToken),
            refreshToken: RefreshToken(rawValue: json.refreshToken)
        )
    }

    public func addDevice(fcmToken: FCMToken) async throws {
        _ = try await apiClient.addRegistrationId(path: .init(registrationId: fcmToken.rawValue)).ok
    }

    public func logout(refreshToken: RefreshToken, fcmToken: FCMToken?) async throws {
        _ = try await apiClient.logout(
            body: .json(.init(fcmRegistrationId: fcmToken?.rawValue, refreshToken: refreshToken.rawValue))
        ).ok
    }

    public func deleteAccount() async throws {
        _ = try await apiClient.deleteMe().ok
    }

    public func fetchSocialAuthProviderState() async throws -> SocialAuthProviderState {
        let providers = try await apiClient.getMe().ok.body.json.authProviders
        func state(
            _ provider: Components.Schemas.UserResponse.authProvidersPayloadPayload
        )
            -> SocialAuthProviderState
            .State
        {
            providers.contains(provider) ? .linked : .unlinked
        }
        return .init(
            apple: state(.APPLE),
            facebook: state(.FACEBOOK),
            google: state(.GOOGLE),
            kakao: state(.KAKAO),
            local: state(.LOCAL)
        )
    }
}

// MARK: Password Reset & ID Recovery

extension AuthAPIRepository {
    public func requestPasswordReset(localID: Username) async throws -> String {
        let result = try await apiClient.requestPasswordReset(body: .json(.init(localId: localID.rawValue)))
        return try result.ok.body.json.email
    }

    public func verifyPasswordResetCode(localID: Username, code: String) async throws -> String {
        let result = try await apiClient.verifyPasswordResetCode(
            body: .json(.init(code: code, localId: localID.rawValue))
        )
        return try result.ok.body.json.resetToken
    }

    public func resetPassword(resetToken: String, password: String) async throws {
        _ = try await apiClient.confirmPasswordReset(
            body: .json(.init(newPassword: password, resetToken: resetToken))
        ).ok
    }

    public func sendVerificationCode(email: String) async throws {
        _ = try await apiClient.sendVerificationEmail(body: .json(.init(email: email))).ok
    }

    public func fetchIsEmailVerified() async throws -> Bool {
        try await apiClient.getMe().ok.body.json.isEmailVerified
    }

    public func confirmEmailVerification(code: String) async throws {
        _ = try await apiClient.confirmEmailVerification(body: .json(.init(code: code))).ok
    }

    public func findLocalID(email: String) async throws {
        _ = try await apiClient.findId(body: .json(.init(email: email))).ok
    }
}

// MARK: Feedback

extension AuthAPIRepository {
    public func sendFeedback(email: String?, message: String) async throws {
        _ = try await apiClient.postFeedback(body: .json(.init(email: email, message: message))).ok
    }
}

extension LoginResponse {
    fileprivate init(dto: Components.Schemas.TokenResponse) {
        self.init(
            accessToken: AccessToken(rawValue: dto.accessToken),
            refreshToken: RefreshToken(rawValue: dto.refreshToken),
            userID: UserID(rawValue: dto.userId)
        )
    }
}

/// Each operation that takes a provider generates its own copy of the same enum.
extension RawRepresentable where RawValue == String {
    fileprivate init(_ provider: SocialAuthProvider) {
        let rawValue =
            switch provider {
            case .kakao: "KAKAO"
            case .google: "GOOGLE"
            case .apple: "APPLE"
            case .facebook: "FACEBOOK"
            }
        self.init(rawValue: rawValue)!
    }
}
