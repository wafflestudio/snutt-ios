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
        // The server explains a `502`, such as a failed social login provider. Other server errors have no details.
        if response.status.code >= 500, response.status != .badGateway {
            throw LocalizedErrorCode.serverFault
        }
        guard response.status.kind != .successful, let body else { return (response, body) }
        let data = try await Data(collecting: body, upTo: .max)
        guard let problem = try? JSONDecoder().decode(ServerProblem.self, from: data) else {
            // A gateway in front of the server may also answer with a `502` of its own.
            if response.status == .badGateway { throw LocalizedErrorCode.serverFault }
            return (response, HTTPBody(data))
        }
        throw problem
    }
}
