//
//  ErrorDecodingMiddleware.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import APIClientInterface
import Foundation
import HTTPTypes
import OpenAPIRuntime

public struct ErrorDecodingMiddleware: ClientMiddleware {
    public init() {}

    public func intercept(
        _ request: HTTPRequest,
        body: HTTPBody?,
        baseURL: URL,
        operationID _: String,
        next: @Sendable (HTTPRequest, HTTPBody?, URL) async throws -> (HTTPResponse, HTTPBody?)
    ) async throws -> (HTTPResponse, HTTPBody?) {
        let (response, body) = try await next(request, body, baseURL)
        if response.status.code >= 500 {
            throw LocalizedErrorCode.serverFault
        }
        guard response.status.kind != .successful, let body else { return (response, body) }
        let data = try await Data(collecting: body, upTo: .max)
        guard let problem = try? JSONDecoder().decode(ServerProblem.self, from: data) else {
            return (response, HTTPBody(data))
        }
        throw problem
    }
}
