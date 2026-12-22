//
//  AuthRepository.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import APIClientInterface
import Dependencies
import Foundation
import MemberwiseInit
import Spyable

@Spyable
public protocol AuthRepository: Sendable {
    func fetchUser() async throws -> User
    func addDevice(fcmToken: FCMToken) async throws
    func registerWithLocalID(localID: Username, localPassword: String, email: String) async throws -> LoginResponse
    func loginWithLocalID(localID: Username, localPassword: String) async throws -> LoginResponse
    func loginWithSocial(provider: SocialAuthProvider, providerToken: String) async throws -> LoginResponse
    func linkSocial(provider: SocialAuthProvider, providerToken: String) async throws -> TokenResponse
    func unlinkSocial(provider: SocialAuthProvider) async throws -> TokenResponse
    func attachLocalID(localID: Username, localPassword: String) async throws -> TokenResponse
    func changePassword(oldPassword: String, newPassword: String) async throws -> TokenResponse
    func changeNickname(to nickname: String) async throws -> User
    func refreshTokens(refreshToken: RefreshToken) async throws -> LoginResponse
    /// Trades a token from before the `v2` API for a token pair.
    func exchangeLegacyToken(_ legacyToken: AccessToken) async throws -> LoginResponse
    func logout(refreshToken: RefreshToken, fcmToken: FCMToken?) async throws
    func deleteAccount() async throws
    func fetchSocialAuthProviderState() async throws -> SocialAuthProviderState

    // Password reset & ID recovery
    /// Sends a code to the account's email, and returns that email masked.
    func requestPasswordReset(localID: Username) async throws -> String
    /// Returns the token that authorizes the new password.
    func verifyPasswordResetCode(localID: Username, code: String) async throws -> String
    func resetPassword(resetToken: String, password: String) async throws
    func sendVerificationCode(email: String) async throws
    func findLocalID(email: String) async throws

    // Email verification (the code is requested with `sendVerificationCode(email:)`)
    func fetchIsEmailVerified() async throws -> Bool
    func confirmEmailVerification(code: String) async throws

    // Feedback
    func sendFeedback(email: String?, message: String) async throws
}

@MemberwiseInit(.public)
public struct LoginResponse: Sendable {
    public let accessToken: AccessToken
    public let refreshToken: RefreshToken
    /// Server-side id of user entity
    public let userID: UserID
}

@MemberwiseInit(.public)
public struct TokenResponse: Sendable {
    public let accessToken: AccessToken
    public let refreshToken: RefreshToken
}

public enum AuthRepositoryKey: TestDependencyKey {
    public static let testValue: any AuthRepository = {
        let spy = AuthRepositorySpy()
        spy.loginWithLocalIDLocalIDLocalPasswordReturnValue = .init(
            accessToken: "123",
            refreshToken: "123",
            userID: 123
        )
        spy.fetchUserReturnValue = User(
            id: 1,
            localID: "test",
            email: "test@test.com",
            nickname: Nickname(nickname: "test", tag: "0000")
        )
        spy.registerWithLocalIDLocalIDLocalPasswordEmailReturnValue = .init(
            accessToken: "123",
            refreshToken: "123",
            userID: 123
        )
        spy.loginWithSocialProviderProviderTokenReturnValue = .init(
            accessToken: "123",
            refreshToken: "123",
            userID: 123
        )
        spy.linkSocialProviderProviderTokenReturnValue = .init(accessToken: "123", refreshToken: "123")
        spy.unlinkSocialProviderReturnValue = .init(accessToken: "123", refreshToken: "123")
        spy.attachLocalIDLocalIDLocalPasswordReturnValue = .init(accessToken: "123", refreshToken: "123")
        spy.changePasswordOldPasswordNewPasswordReturnValue = .init(accessToken: "123", refreshToken: "123")
        spy.changeNicknameToReturnValue = User(
            id: 1,
            localID: "test",
            email: "test@test.com",
            nickname: Nickname(nickname: "test", tag: "0000")
        )
        spy.fetchSocialAuthProviderStateReturnValue = .init(
            apple: .unlinked,
            facebook: .unlinked,
            google: .unlinked,
            kakao: .unlinked,
            local: .unlinked
        )
        spy.requestPasswordResetLocalIDReturnValue = ""
        spy.verifyPasswordResetCodeLocalIDCodeReturnValue = ""
        spy.fetchIsEmailVerifiedReturnValue = true
        return spy
    }()
}

extension DependencyValues {
    public var authRepository: any AuthRepository {
        get { self[AuthRepositoryKey.self] }
        set { self[AuthRepositoryKey.self] = newValue }
    }
}
