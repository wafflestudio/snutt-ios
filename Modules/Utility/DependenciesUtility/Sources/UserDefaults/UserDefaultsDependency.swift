//
//  UserDefaultsDependency.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import Dependencies
import Foundation

extension DependencyValues {
    public var userDefaults: UserDefaults.Dependency {
        get { self[UserDefaults.Dependency.self] }
        set { self[UserDefaults.Dependency.self] = newValue }
    }
}

extension UserDefaults {
    public struct Dependency: Sendable {
        private let defaults: UncheckedSendable<UserDefaults>

        public init(_ defaults: UserDefaults = .standard) {
            self.defaults = UncheckedSendable(defaults)
        }

        public init?(suitename: String?) {
            guard let defaults = UserDefaults(suiteName: suitename) else { return nil }
            self.init(defaults)
        }

        public static var standard: Self { .init() }

        public func data(forKey key: String) -> Data? {
            defaults.value.data(forKey: key)
        }

        public func string(forKey key: String) -> String? {
            defaults.value.string(forKey: key)
        }

        public func set(_ value: Data?, forKey key: String) {
            defaults.value.set(value, forKey: key)
        }

        public func set(_ value: String?, forKey key: String) {
            defaults.value.set(value, forKey: key)
        }

        public func removeValue(forKey key: String) {
            defaults.value.removeObject(forKey: key)
        }

        public func dataValues(forKey key: String) -> AsyncStream<Data?> {
            let defaults = defaults
            return AsyncStream { continuation in
                let observer = KeyObserver { continuation.yield($0.data(forKey: key)) }
                defaults.value.addObserver(observer, forKeyPath: key, options: [.initial, .new], context: nil)
                continuation.onTermination = { _ in
                    defaults.value.removeObserver(observer, forKeyPath: key)
                }
            }
        }
    }
}

extension UserDefaults.Dependency: DependencyKey {
    public static var liveValue: Self { .standard }
}

private final class KeyObserver: NSObject, Sendable {
    private let onChange: @Sendable (UserDefaults) -> Void

    init(onChange: @escaping @Sendable (UserDefaults) -> Void) {
        self.onChange = onChange
    }

    override func observeValue(
        forKeyPath _: String?,
        of object: Any?,
        change _: [NSKeyValueChangeKey: Any]?,
        context _: UnsafeMutableRawPointer?
    ) {
        if let defaults = object as? UserDefaults {
            onChange(defaults)
        }
    }
}
