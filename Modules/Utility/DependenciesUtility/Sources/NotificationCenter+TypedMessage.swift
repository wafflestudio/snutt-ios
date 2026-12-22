//
//  NotificationCenterDependency.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import Dependencies
import Foundation

extension NotificationCenter {
    public protocol TypedMessage: Sendable {
        static var name: Notification.Name { get }
    }

    /// Messages of `messageType` posted from now on, in the order they were posted.
    ///
    /// Messages are kept until the subscriber reads them, so none is dropped before the subscriber starts
    /// listening or while it is busy with the last one.
    public func messages<Message: TypedMessage>(of messageType: Message.Type) -> AsyncStream<Message> {
        AsyncStream { continuation in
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
