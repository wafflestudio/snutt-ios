//
//  AuthState.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import APIClientInterface
import Combine
import Dependencies
import Foundation
import Spyable

@Spyable
public protocol AuthState: Sendable, AnyObject {
    var isAuthenticated: Bool { get }
    @MainActor var isAuthenticatedPublisher: AnyPublisher<Bool, Never> { get }
    func set(_ type: AuthStateType, value: String)
    func get(_ type: AuthStateType) -> String?
    func clear()
}

public enum AuthStateType: String, Sendable {
    case userID, accessToken, refreshToken, fcmToken
}

extension AuthState {
    /// Stores a token pair the server issued. The refresh token goes first, so the session is complete
    /// by the time `isAuthenticated` turns on.
    public func setTokens(accessToken: AccessToken, refreshToken: RefreshToken) {
        set(.refreshToken, value: refreshToken.rawValue)
        set(.accessToken, value: accessToken.rawValue)
    }

    public func setUserID(_ userID: UserID) {
        set(.userID, value: String(userID.rawValue))
    }

    /// `nil` if the ID was stored before the `v2` API, until the app receives the new one with its first tokens.
    public var userID: UserID? {
        self.get(.userID).flatMap(Int64.init).map(UserID.init(rawValue:))
    }

    public var accessToken: AccessToken? {
        self.get(.accessToken).map(AccessToken.init(rawValue:))
    }

    public var refreshToken: RefreshToken? {
        self.get(.refreshToken).map(RefreshToken.init(rawValue:))
    }

    public var fcmToken: FCMToken? {
        self.get(.fcmToken).map(FCMToken.init(rawValue:))
    }
}

public enum AuthStateKey: TestDependencyKey {
    public static let testValue: any AuthState = {
        let spy = AuthStateSpy()
        let subject = CurrentValueSubject<Bool, Never>(false)
        spy.underlyingIsAuthenticated = false
        spy.setValueClosure = { [weak spy] _, _ in
            spy?.underlyingIsAuthenticated = true
            subject.value = true
        }
        spy.underlyingIsAuthenticatedPublisher = subject.eraseToAnyPublisher()
        return spy
    }()

    public static let previewValue: any AuthState = {
        let spy = AuthStateSpy()
        let subject = CurrentValueSubject<Bool, Never>(false)
        spy.underlyingIsAuthenticated = false
        spy.setValueClosure = { [weak spy] _, _ in
            spy?.underlyingIsAuthenticated = true
            subject.value = true
        }
        spy.underlyingIsAuthenticatedPublisher = subject.eraseToAnyPublisher()
        return spy
    }()
}

extension DependencyValues {
    public var authState: any AuthState {
        get { self[AuthStateKey.self] }
        set { self[AuthStateKey.self] = newValue }
    }
}
