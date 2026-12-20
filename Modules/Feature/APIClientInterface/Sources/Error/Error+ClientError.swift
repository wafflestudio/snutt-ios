//
//  Error+ClientError.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import Foundation
import OpenAPIRuntime

extension Error {
    public var isCancellationError: Bool {
        switch self {
        case is CancellationError:
            return true
        case let error as ClientError where error.underlyingError is CancellationError:
            return true
        case let error as ClientError:
            let nsError = error.underlyingError as NSError
            return nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled
        default:
            return false
        }
    }

    public var isNetworkUnavailableError: Bool {
        switch self {
        case let error as ClientError:
            let nsError = error.underlyingError as NSError
            return nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorNotConnectedToInternet
        default:
            return false
        }
    }

    public var isTimeoutError: Bool {
        switch self {
        case let error as ClientError:
            let nsError = error.underlyingError as NSError
            return nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorTimedOut
        default:
            return false
        }
    }
}
