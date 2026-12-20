//
//  NotificationAPIRepository.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import APIClientInterface
import AuthInterface
import Dependencies
import Foundation
import FoundationUtility
import NotificationsInterface
import Tagged

struct NotificationAPIRepository: NotificationRepository, NotificationCountRepository {
    @Dependency(\.apiClient) private var apiClient

    func fetchNotifications(cursor: PageCursor?, limit: Int, markAsRead: Bool) async throws -> NotificationPage {
        let response = try await apiClient.getNotifications(
            query: .init(cursor: cursor?.rawValue, limit: Int32(limit), explicit: markAsRead)
        ).ok.body.json
        return try NotificationPage(
            notifications: response.content.map {
                try NotificationModel(
                    id: $0.id,
                    title: $0.title,
                    message: $0.message,
                    createdAt: Date(epochMilliseconds: $0.createdAt),
                    type: NotificationType(rawValue: $0._type.rawValue) ?? .normal,
                    userID: $0.userId.map { UserID(rawValue: $0) },
                    deeplink: $0.deeplink.flatMap { URL(string: $0) }
                )
            },
            nextCursor: response.last ? nil : response.cursor.map(PageCursor.init(rawValue:))
        )
    }

    func fetchUnreadNotificationCount() async throws -> Int {
        try await Int(apiClient.getUnreadCount().ok.body.json.count)
    }
}
