//
//  NotificationCenterDependency.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import Dependencies
import Foundation

extension DependencyValues {
    public var notificationCenter: NotificationCenter {
        get { self[NotificationCenterKey.self] }
        set { self[NotificationCenterKey.self] = newValue }
    }
}

private enum NotificationCenterKey: DependencyKey {
    static let liveValue = NotificationCenter.default
    static var testValue: NotificationCenter { NotificationCenter() }
}

extension NotificationCenter {
    public protocol TypedMessage: Sendable {
        static var name: Notification.Name { get }
    }

    public func messages<Message: TypedMessage>(of messageType: Message.Type) -> AsyncStream<Message> {
        AsyncStream(bufferingPolicy: .bufferingNewest(0)) { continuation in
            let observer = addObserver(forName: messageType.name, object: nil, queue: nil) { notification in
                if let message = notification.userInfo?[messageType.name] as? Message {
                    continuation.yield(message)
                }
            }
            let token = UncheckedSendable(observer)
            continuation.onTermination = { [weak self] _ in
                self?.removeObserver(token.value)
            }
        }
    }

    public func post<Message: TypedMessage>(_ message: Message) {
        let name = type(of: message).name
        post(name: name, object: nil, userInfo: [name: message])
    }
}
