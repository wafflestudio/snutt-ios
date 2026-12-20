//
//  AuthKeychainRepository.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import APIClientInterface
import AuthInterface
import Foundation
import Security

public struct AuthKeychainRepository: AuthSecureRepository {
    private let accessTokenKey = "accessToken"
    private let refreshTokenKey = "refreshToken"

    public init() {}

    public func saveAccessToken(_ token: AccessToken) throws {
        try save(token.rawValue, key: accessTokenKey)
    }

    public func getAccessToken() -> AccessToken? {
        value(key: accessTokenKey).map(AccessToken.init(rawValue:))
    }

    public func saveRefreshToken(_ token: RefreshToken) throws {
        try save(token.rawValue, key: refreshTokenKey)
    }

    public func getRefreshToken() -> RefreshToken? {
        value(key: refreshTokenKey).map(RefreshToken.init(rawValue:))
    }

    public func clear() throws {
        for key in [accessTokenKey, refreshTokenKey] {
            let query: [String: Any] = [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrAccount as String: key,
            ]
            let status = SecItemDelete(query as CFDictionary)
            if status != errSecSuccess && status != errSecItemNotFound {
                throw AuthEncryptError.deleteFailed
            }
        }
    }

    private func save(_ token: String, key: String) throws {
        guard let data = token.data(using: .utf8) else { throw AuthEncryptError.encryptFailed }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecValueData as String: data,
        ]
        SecItemDelete(query as CFDictionary)
        let status = SecItemAdd(query as CFDictionary, nil)
        if status != errSecSuccess {
            throw AuthEncryptError.encryptFailed
        }
    }

    private func value(key: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecReturnData as String: kCFBooleanTrue!,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var dataTypeRef: AnyObject?
        let status: OSStatus = SecItemCopyMatching(query as CFDictionary, &dataTypeRef)
        if status == errSecSuccess, let data = dataTypeRef as? Data {
            return String(data: data, encoding: .utf8)
        }
        return nil
    }
}
