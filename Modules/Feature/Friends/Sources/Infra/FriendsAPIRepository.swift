//
//  FriendsAPIRepository.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import APIClientInterface
import AuthInterface
import Dependencies
import Foundation
import FoundationUtility
import Tagged
import ThemesInterface
import TimetableInterface

struct FriendsAPIRepository: FriendsRepository {
    @Dependency(\.apiClient) private var apiClient

    init() {}

    func getFriends(state: FriendState) async throws -> [Friend] {
        let response = try await apiClient.getFriends(query: .init(state: require(.init(rawValue: state.rawValue))))
            .ok.body.json
        return response.map(Friend.init(dto:))
    }

    /// - Parameter nickname: The full nickname with its tag, such as `와플#1234`.
    func requestFriend(nickname: String) async throws {
        let components = nickname.split(separator: "#", maxSplits: 1).map(String.init)
        let request = try Components.Schemas.FriendRequest(
            nickname: require(components.first),
            nicknameTag: require(components.last)
        )
        _ = try await apiClient.requestFriend(body: .json(request)).ok
    }

    func acceptFriend(friendID: FriendID) async throws {
        _ = try await apiClient.acceptFriend(path: .init(friendId: friendID.rawValue)).ok
    }

    func declineFriend(friendID: FriendID) async throws {
        _ = try await apiClient.declineFriend(path: .init(friendId: friendID.rawValue)).ok
    }

    func breakFriend(friendID: FriendID) async throws {
        _ = try await apiClient.breakFriend(path: .init(friendId: friendID.rawValue)).ok
    }

    func updateFriendDisplayName(friendID: FriendID, displayName: String) async throws {
        let updateRequest = Components.Schemas.UpdateFriendDisplayNameRequest(displayName: displayName)
        _ = try await apiClient.updateFriendDisplayName(
            path: .init(friendId: friendID.rawValue),
            body: .json(updateRequest)
        ).ok
    }

    // MARK: - Friend's Timetable

    func getFriendCoursebooks(friendID: FriendID) async throws -> [Quarter] {
        let coursebooks = try await apiClient.getFriendCoursebooks(path: .init(friendId: friendID.rawValue)).ok
            .body.json
        return coursebooks.map { dto in
            let semester = Semester(rawValue: dto.semester.rawValue) ?? .first
            return Quarter(year: Int(dto.year), semester: semester)
        }
    }

    func getFriendPrimaryTable(friendID: FriendID, quarter: Quarter) async throws -> Timetable {
        let timetableDto = try await apiClient.getPrimaryTable(
            path: .init(friendId: friendID.rawValue),
            query: .init(
                year: Int32(quarter.year),
                semester: require(.init(rawValue: quarter.semester.rawValue))
            )
        ).ok.body.json
        return try timetableDto.toTimetable(userID: nil)
    }

    // MARK: - Kakao Link

    func generateFriendLink() async throws -> FriendRequestLink {
        let response = try await apiClient.generateFriendLink().ok.body.json
        return FriendRequestLink(requestToken: response.requestToken)
    }

    func acceptFriendByLink(requestToken: String) async throws -> Friend {
        let response = try await apiClient.acceptFriendByLink(
            path: .init(requestToken: requestToken)
        ).ok.body.json
        return Friend(dto: response)
    }
}

extension Friend {
    fileprivate init(dto: Components.Schemas.FriendResponse) {
        self.init(
            id: FriendID(rawValue: dto.id),
            userId: UserID(rawValue: dto.userId),
            nickname: dto.nickname,
            tag: dto.nicknameTag,
            displayName: dto.displayName
        )
    }
}
