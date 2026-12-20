//
//  NotificationRepository.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import APIClientInterface
import Spyable

@Spyable
protocol NotificationRepository: Sendable {
    /// - Parameter cursor: Where the previous page ended, or `nil` for the first page.
    func fetchNotifications(cursor: PageCursor?, limit: Int, markAsRead: Bool) async throws -> NotificationPage
    func fetchUnreadNotificationCount() async throws -> Int
}

struct NotificationPage: Sendable {
    let notifications: [NotificationModel]
    /// `nil` when there are no more notifications.
    let nextCursor: PageCursor?
}
