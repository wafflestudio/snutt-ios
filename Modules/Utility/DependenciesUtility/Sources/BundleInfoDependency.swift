//
//  BundleInfoDependency.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import Dependencies
import Foundation

extension DependencyValues {
    public var bundleInfo: BundleInfo {
        get { self[BundleInfo.self] }
        set { self[BundleInfo.self] = newValue }
    }
}

public struct BundleInfo: Sendable {
    public var bundleIdentifier: String
    public var shortVersion: String
    public var version: String

    public init(bundleIdentifier: String, shortVersion: String, version: String) {
        self.bundleIdentifier = bundleIdentifier
        self.shortVersion = shortVersion
        self.version = version
    }
}

extension BundleInfo: DependencyKey {
    public static var liveValue: BundleInfo {
        func value(_ key: String) -> String { Bundle.main.object(forInfoDictionaryKey: key) as? String ?? "" }
        return BundleInfo(
            bundleIdentifier: value("CFBundleIdentifier"),
            shortVersion: value("CFBundleShortVersionString"),
            version: value("CFBundleVersion")
        )
    }
}
