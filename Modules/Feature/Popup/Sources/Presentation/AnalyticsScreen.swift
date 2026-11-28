//
//  AnalyticsScreen.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import AnalyticsInterface

enum AnalyticsScreen: AnalyticsLogEvent {
    case popup

    var eventName: String {
        switch self {
        case .popup:
            "popup"
        }
    }

    var parameters: [String: AnalyticsParameterValue]? { nil }
}
