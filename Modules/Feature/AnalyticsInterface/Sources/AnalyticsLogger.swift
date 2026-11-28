//
//  AnalyticsLogger.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import Dependencies
import Spyable

@Spyable
public protocol AnalyticsLogger: Sendable {
    func logEvent(_ event: any AnalyticsLogEvent)
    func logScreen(_ screen: any AnalyticsLogEvent)
}

public protocol AnalyticsLogEvent: Sendable {
    var eventName: String { get }
    var parameters: [String: AnalyticsParameterValue]? { get }
}

/// A parameter value sent to analytics.
/// Measures such as counts must be `.int` so they are stored as numbers (e.g. BigQuery `int_value`), matching Android.
public enum AnalyticsParameterValue: Sendable, Equatable, ExpressibleByStringLiteral, ExpressibleByIntegerLiteral {
    case string(String)
    case int(Int)

    public init(stringLiteral value: String) {
        self = .string(value)
    }

    public init(integerLiteral value: Int) {
        self = .int(value)
    }

    /// The value passed to the analytics SDK.
    public var sdkValue: any Sendable {
        switch self {
        case .string(let value): value
        case .int(let value): value
        }
    }
}

extension Dictionary where Key == String, Value == String {
    public var analyticsParameters: [String: AnalyticsParameterValue] {
        mapValues { .string($0) }
    }
}

public struct SimpleLogEvent: AnalyticsLogEvent {
    public var eventName: String
    public var parameters: [String: AnalyticsParameterValue]?
    public init(eventName: String, parameters: [String: AnalyticsParameterValue]? = nil) {
        self.eventName = eventName
        self.parameters = parameters
    }
}

public enum AnalyticsLoggerKey: TestDependencyKey {
    public static let testValue: any AnalyticsLogger = AnalyticsLoggerSpy()
}

extension DependencyValues {
    public var analyticsLogger: any AnalyticsLogger {
        get { self[AnalyticsLoggerKey.self] }
        set { self[AnalyticsLoggerKey.self] = newValue }
    }
}
