//
//  NotificationCenterDependency.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import Combine
import Dependencies
import DependenciesAdditions
import Foundation

extension NotificationCenter {
    public protocol TypedMessage: Sendable {
        static var name: Notification.Name { get }
    }
}

extension NotificationCenter.Dependency {
    /// Messages of `messageType` posted from now on, in the order they were posted.
    ///
    /// Messages are kept until the subscriber reads them. `notifications(named:)` keeps none, so it drops
    /// whatever arrives before its subscriber starts listening or while it is busy with the last one.
    public func messages<Message: NotificationCenter.TypedMessage>(of messageType: Message.Type) -> AsyncStream<Message>
    {
        AsyncStream { continuation in
            let subscription = publisher(for: messageType.name)
                .compactMap { $0.userInfo?[messageType.name] as? Message }
                .sink { continuation.yield($0) }
            let uncheckedSubscription = UncheckedSendable(subscription)
            continuation.onTermination = { _ in
                uncheckedSubscription.wrappedValue.cancel()
            }
        }
    }

    public func post<Message: NotificationCenter.TypedMessage>(_ message: Message) {
        let name = type(of: message).name
        self.post(name: name, userInfo: [name: message])
    }
}
