//
//  OnboardViewModel.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import AuthInterface
import Combine
import Dependencies
import UIKit

import struct SwiftUI.NavigationPath

@MainActor
@Observable
final class OnboardViewModel {
    @ObservationIgnored
    @Dependency(\.authUseCase) private var authUseCase

    @ObservationIgnored
    @Dependency(\.authRepository) private var authRepository

    @ObservationIgnored
    @Dependency(\.authState) private var authState

    @ObservationIgnored
    @Dependency(\.analyticsLogger) private var analyticsLogger

    var paths = [OnboardDetailSceneTypes]()

    var isAuthenticated: Bool {
        authState.isAuthenticated
    }

    func loginWithLocalId(localID: Username, localPassword: String) async throws {
        analyticsLogger.logEvent(AnalyticsAction.login(.init(provider: .local)))
        try await authUseCase.loginWithLocalID(localID: localID, localPassword: localPassword)
    }

    func registerWithLocalID(localID: Username, localPassword: String, email: String) async throws {
        analyticsLogger.logEvent(AnalyticsAction.signUp)
        try await authUseCase.registerWithLocalID(
            localID: localID,
            localPassword: localPassword,
            email: email
        )
    }

    func loginWithSocialProvider(provider: SocialAuthProvider) async throws {
        analyticsLogger.logEvent(AnalyticsAction.login(.init(provider: provider.logValue)))
        do {
            try await authUseCase.loginWithSocialProvider(provider)
        } catch let error as SocialAuthError where error.reason.isCancelled {
            return
        }
    }

    func sendVerificationCode(email: String) async throws {
        try await authRepository.sendVerificationCode(email: email)
    }

    func requestPasswordReset(localID: Username) async throws -> String {
        try await authRepository.requestPasswordReset(localID: localID)
    }

    func verifyPasswordResetCode(code: String, localID: Username) async throws -> String {
        try await authRepository.verifyPasswordResetCode(localID: localID, code: code)
    }

    func resetPassword(resetToken: String, password: String) async throws {
        try await authRepository.resetPassword(resetToken: resetToken, password: password)
    }

    func findLocalID(email: String) async throws {
        try await authRepository.findLocalID(email: email)
    }

    func sendFeedback(email: String?, message: String) async throws {
        try await authRepository.sendFeedback(email: email, message: message)
    }
}

enum OnboardDetailSceneTypes: Hashable {
    case loginLocal
    case registerLocal
    case findLocalID
    case resetLocalPassword
    case termsOfService
    case verificationCode(email: String, mode: VerificationMode, localID: Username? = nil)
    case enterNewPassword(resetToken: String)
    case emailVerification(email: String)
    case userSupport

    enum VerificationMode: Hashable {
        case signup
        case resetPassword
    }
}
