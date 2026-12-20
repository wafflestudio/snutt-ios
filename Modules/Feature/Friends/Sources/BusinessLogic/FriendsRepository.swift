//
//  FriendsRepository.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import APIClientInterface
import Foundation
import Spyable
import SwiftUI
import TimetableInterface

@Spyable
protocol FriendsRepository: Sendable {
    func getFriends(state: FriendState) async throws -> [Friend]
    func requestFriend(nickname: String) async throws
    func acceptFriend(friendID: FriendID) async throws
    func declineFriend(friendID: FriendID) async throws
    func breakFriend(friendID: FriendID) async throws
    func updateFriendDisplayName(friendID: FriendID, displayName: String) async throws
    func getFriendCoursebooks(friendID: FriendID) async throws -> [Quarter]
    func getFriendPrimaryTable(friendID: FriendID, quarter: Quarter) async throws -> Timetable
    func generateFriendLink() async throws -> FriendRequestLink
    func acceptFriendByLink(requestToken: String) async throws -> Friend
}
