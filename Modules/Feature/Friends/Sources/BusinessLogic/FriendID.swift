//
//  FriendID.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import Tagged

public enum FriendIDTag {}

/// 친구 관계 식별 ID
///
/// 친구인 사용자 자체는 `UserID`로 식별한다.
public typealias FriendID = Tagged<FriendIDTag, String>
