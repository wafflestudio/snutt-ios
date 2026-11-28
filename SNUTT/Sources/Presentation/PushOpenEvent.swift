//
//  PushOpenEvent.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import AnalyticsInterface
import Foundation

/// Logged once per notification tap. Join with the server's `push_history` on `push_id` to see the push type.
struct PushOpenEvent: AnalyticsLogEvent {
    /// Missing for pushes sent by older servers.
    let pushID: String?
    /// Host and path of `url_scheme`. The query is dropped because it may carry lecture titles.
    let path: String?

    init(userInfo: [AnyHashable: Any]) {
        pushID = (userInfo[Keys.pushID] as? String).flatMap { $0.isEmpty ? nil : $0 }
        path = (userInfo[Keys.urlScheme] as? String).flatMap(Self.extractPath)
    }

    var eventName: String { "push_open" }

    var parameters: [String: AnalyticsParameterValue]? {
        var parameters = [String: AnalyticsParameterValue]()
        parameters["push_id"] = pushID.map { .string($0) }
        parameters["path"] = path.map { .string($0) }
        return parameters
    }

    /// `snutt://diary?lectureId=..` → `diary`, `https://host/a/b?x=1#y` → `host/a/b`
    /// Only the host and path are kept; user info, query and fragment are dropped.
    static func extractPath(from urlScheme: String) -> String? {
        guard let components = URLComponents(string: urlScheme, encodingInvalidCharacters: true) else { return nil }
        let path = ((components.host ?? "") + components.path).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        return path.isEmpty ? nil : path
    }

    private enum Keys {
        static let pushID = "push_id"
        static let urlScheme = "url_scheme"
    }
}
