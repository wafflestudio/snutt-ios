//
//  FriendsUserDefaultsRepository.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import Dependencies
import DependenciesUtility
import Foundation

struct FriendsUserDefaultsRepository: FriendsLocalRepository {
    @Dependency(\.userDefaults) private var userDefaults

    func loadSelectedFriendID() -> FriendID? {
        // An ID stored before the `v2` API isn't a number, so the selection resets to the first friend once.
        userDefaults.string(forKey: Keys.selectedFriendID.rawValue).flatMap(Int64.init).map(FriendID.init(rawValue:))
    }

    func storeSelectedFriendID(_ friendID: FriendID?) {
        if let friendID {
            userDefaults.set(String(friendID.rawValue), forKey: Keys.selectedFriendID.rawValue)
        } else {
            userDefaults.removeValue(forKey: Keys.selectedFriendID.rawValue)
        }
    }

    private enum Keys: String {
        case selectedFriendID
    }
}
