//
//  AuthenticationMiddleware.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import APIClientInterface
import Foundation
import HTTPTypes
import OpenAPIRuntime
import SharedAppMetadata

public struct AuthenticationMiddleware: ClientMiddleware {
    private let appMetadata: AppMetadata
    private let accessToken: @Sendable () async throws -> AccessToken?
    private let refreshAccessToken: @Sendable (_ rejectedToken: AccessToken) async throws -> AccessToken
    private let handleUnauthenticated: @Sendable () -> Void

    /// - Parameters:
    ///   - accessToken: The token to send. Called before every request, so it may swap out an outdated token first.
    ///   - refreshAccessToken: Issues a new token after the server rejects `rejectedToken`.
    ///   - handleUnauthenticated: Called when the session can't be recovered.
    public init(
        appMetadata: AppMetadata,
        accessToken: @escaping @Sendable () async throws -> AccessToken?,
        refreshAccessToken: @escaping @Sendable (_ rejectedToken: AccessToken) async throws -> AccessToken,
        handleUnauthenticated: @escaping @Sendable () -> Void
    ) {
        self.appMetadata = appMetadata
        self.accessToken = accessToken
        self.refreshAccessToken = refreshAccessToken
        self.handleUnauthenticated = handleUnauthenticated
    }

    public func intercept(
        _ request: HTTPRequest,
        body: HTTPBody?,
        baseURL: URL,
        operationID: String,
        next: @Sendable (HTTPRequest, HTTPBody?, URL) async throws -> (HTTPResponse, HTTPBody?)
    ) async throws -> (HTTPResponse, HTTPBody?) {
        let request = request.addingHeaders(from: appMetadata)
        // Operations that issue tokens are sent while other requests wait for the new token, so they must not wait
        // for it themselves.
        guard ![Operations.refresh.id, Operations.exchangeLegacyToken.id].contains(operationID),
            let token = try await handlingUnauthenticated({ try await accessToken() })
        else {
            return try await next(request, body, baseURL)
        }

        // The body is sent again after a refresh, and a streamed body can be read only once.
        let body = if let body { HTTPBody(try await Data(collecting: body, upTo: .max)) } else { HTTPBody?.none }
        let (response, responseBody) = try await next(request.addingAuthorization(token), body, baseURL)

        if response.status == .unauthorized, let responseBody {
            let responseData = try await Data(collecting: responseBody, upTo: .max)
            if needsRefresh(responseData) {
                let refreshedToken = try await handlingUnauthenticated { try await refreshAccessToken(token) }
                return try await next(request.addingAuthorization(refreshedToken), body, baseURL)
            }
            return (response, HTTPBody(responseData))
        }
        return (response, responseBody)
    }

    /// Whether the server rejected the access token, so the request can succeed with a new one.
    /// Other `401` responses, such as a failed social login, are not about the session.
    private func needsRefresh(_ responseData: Data) -> Bool {
        guard let problem = try? JSONDecoder().decode(ServerProblem.self, from: responseData) else { return false }
        return [.expiredAccessToken, .invalidAccessToken].contains(problem.type)
    }

    /// Calls `handleUnauthenticated` if the server rejects the session while `operation` gets a token.
    private func handlingUnauthenticated<T: Sendable>(
        _ operation: @Sendable () async throws -> T
    ) async throws -> T {
        do {
            return try await operation()
        } catch {
            if error.isUnauthorizedError {
                handleUnauthenticated()
            }
            throw error
        }
    }
}

extension HTTPRequest {
    fileprivate func addingHeaders(from appMetadata: AppMetadata) -> HTTPRequest {
        var request = self
        for item in AppMetadataKey.allCases {
            guard let key = item.keyForHeader,
                let headerKey = HTTPField.Name(key)
            else { continue }
            request.headerFields[headerKey] = appMetadata[item]
        }
        return request
    }

    fileprivate func addingAuthorization(_ token: AccessToken) -> HTTPRequest {
        var request = self
        request.headerFields[.authorization] = "Bearer \(token.rawValue)"
        return request
    }
}

extension Error {
    /// Whether the server rejected the session's tokens, as opposed to the request failing on the way.
    fileprivate var isUnauthorizedError: Bool {
        guard let serverProblem else { return false }
        return Self.unauthorizedProblemTypes.contains(serverProblem.type)
    }

    private static var unauthorizedProblemTypes: Set<ProblemType> {
        [.missingAccessToken, .invalidAccessToken, .expiredAccessToken, .invalidRefreshToken, .invalidLegacyToken]
    }
}
