//
//  FriendsLocalRepository.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import Foundation
import Spyable

@Spyable
public protocol FriendsLocalRepository: Sendable {
    func loadSelectedFriendID() -> FriendID?
    func storeSelectedFriendID(_ friendID: FriendID?)
}
